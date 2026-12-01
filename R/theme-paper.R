# Layer 2/3 - paper ground theme element (v2)
# element_sketch_paper() is a panel-background element that paints a simulated
# paper ground (ruled / graph / dotted / aged / blueprint / chalkboard / kraft /
# legal pad / index card / whiteboard) behind the data. Like the other sketch
# elements it prepends an "element_sketch_*" S3 class and supplies an
# element_grob method returning a Layer-2 SketchPaperGrob whose makeContent()
# measures the live panel viewport at draw time.

# Internal per-viewport state for automatic paper-to-wash/stroke grain coupling
# without mutating global options().
.sketch_state <- new.env(parent = emptyenv())
.sketch_state$grains <- new.env(parent = emptyenv())

#' Current device + viewport key for per-viewport state
#'
#' Avoids calling `grid::current.vpPath()` when no graphics device is active
#' (`dev.cur() == 1L`), so querying the key never opens `Rplots.pdf`.
#' @noRd
current_vp_key <- function() {
  dev <- grDevices::dev.cur()
  if (identical(as.integer(dev), 1L)) return("1|")
  vp <- tryCatch(as.character(grid::current.vpPath()),
                 error = function(e) "")
  if (length(vp) == 0L) vp <- ""
  paste0(dev, "|", vp[[1L]])
}

#' Active paper grain for the current viewport
#'
#' Returns an explicit `getOption("ggsketch.wash_grain")` if non-`NULL`;
#' otherwise returns the paper grain recorded for the active device and viewport
#' path by `makeContent.SketchPaperGrob()`, or `0` when none is active.
#' @return Numeric grain factor in `[0, 1]`.
#' @noRd
current_wash_grain <- function() {
  opt <- getOption("ggsketch.wash_grain")
  if (!is.null(opt)) return(opt)
  if (is.null(.sketch_state$grains)) return(0)
  key <- current_vp_key()
  if (exists(key, envir = .sketch_state$grains, inherits = FALSE)) {
    get(key, envir = .sketch_state$grains, inherits = FALSE)
  } else {
    0
  }
}

#' Register an idempotent grid.newpage hook that clears per-viewport paper grains
#' @noRd
register_newpage_hook <- function() {
  if (is.null(.sketch_state$grains)) {
    .sketch_state$grains <- new.env(parent = emptyenv())
  }
  hook <- function(...) {
    if (!is.null(.sketch_state$grains)) {
      rm(list = ls(.sketch_state$grains, all.names = TRUE),
         envir = .sketch_state$grains)
    }
  }
  attr(hook, "ggsketch_clear_grains") <- TRUE
  existing <- getHook("grid.newpage")
  if (is.null(existing)) {
    existing <- list()
  } else if (is.function(existing)) {
    existing <- list(existing)
  }
  keep <- !vapply(existing, function(h) {
    isTRUE(attr(h, "ggsketch_clear_grains"))
  }, logical(1L))
  setHook("grid.newpage", c(existing[keep], list(hook)), action = "replace")
  invisible(NULL)
}

#' Paper-ground theme element
#'
#' A panel-background element that paints a simulated paper texture behind the
#' data: ruled notebook lines, a graph grid, a dot grid, aged blotches, a
#' blueprint / chalkboard / kraft ground, a yellow legal pad, a ruled index
#' card, or a whiteboard with faint ghosts of wiped-off marker. Use it as `panel.background` in
#' [ggplot2::theme()], or -- more simply -- via `theme_sketch(paper = )`.
#' Everything is drawn as vector primitives, so it reproduces on every device.
#'
#' @param kind A paper from [sketch_papers()].
#' @param ground Optional override for the ground (fill) colour.
#' @param seed Integer seed for the aged blotches.
#' @param ... Passed to [ggplot2::element_rect()].
#' @return A ggplot2 theme element carrying an `element_sketch_paper` subclass.
#' @family sketch-paper
#' @export
#' @examples
#' library(ggplot2)
#' ggplot(mtcars, aes(wt, mpg)) +
#'   geom_sketch_point(seed = 1L) +
#'   theme_sketch() +
#'   theme(panel.background = element_sketch_paper("graph"))
element_sketch_paper <- function(kind = "notebook", ground = NULL,
                                 seed = NULL, ...) {
  check_paper(kind)
  base_ground <- ground %||% (paper_spec(kind)$ground %||% NA)
  el <- ggplot2::element_rect(fill = base_ground, colour = NA, ...)
  attr(el, "sk_paper_kind")   <- kind
  attr(el, "sk_paper_ground") <- ground
  attr(el, "sk_seed")         <- seed
  class(el) <- c("element_sketch_paper", class(el))
  el
}

#' @exportS3Method ggplot2::element_grob
element_grob.element_sketch_paper <- function(element, x = 0.5, y = 0.5,
                                              width = 1, height = 1,
                                              fill = NULL, colour = NULL,
                                              linewidth = NULL, linetype = NULL,
                                              default.units = "npc",
                                              ...) {
  kind <- sk_get(element, "sk_paper_kind", "notebook")
  if (identical(kind, "none")) return(ggplot2::zeroGrob())

  ground     <- fill %||% element$fill %||% sk_get(element, "sk_paper_ground", NULL)
  border_col <- colour %||% element$colour
  border_lwd <- linewidth %||% element$linewidth %||% 0.5
  border_lty <- linetype %||% element$linetype %||% 1

  gTree(
    kind          = kind,
    ground        = ground,
    seed          = sk_get(element, "sk_seed", NULL),
    x             = x,
    y             = y,
    width         = width,
    height        = height,
    default.units = default.units,
    colour        = border_col,
    linewidth     = border_lwd,
    linetype      = border_lty,
    cl            = "SketchPaperGrob"
  )
}

#' @method makeContent SketchPaperGrob
#' @export
makeContent.SketchPaperGrob <- function(x) {
  if (identical(x$kind, "none")) {
    return(setChildren(x, gList(nullGrob())))
  }

  # Couple watercolour wash / medium stroke feathering to this paper's tooth
  # for this panel viewport only, without mutating global options().
  if (is.null(.sketch_state$grains)) {
    .sketch_state$grains <- new.env(parent = emptyenv())
  }
  .sketch_state$grains[[current_vp_key()]] <- paper_grain(x$kind)

  du <- x$default.units %||% "npc"
  xu <- if (is.unit(x$x))      x$x      else unit(x$x, du)
  yu <- if (is.unit(x$y))      x$y      else unit(x$y, du)
  wu <- if (is.unit(x$width))  x$width  else unit(x$width, du)
  hu <- if (is.unit(x$height)) x$height else unit(x$height, du)

  # Physical panel size sets the ruling pitch; measured at draw time so
  # resizing updates the ruling spacing.
  w_in <- tryCatch(as.numeric(convertWidth(wu, "inches")),  error = function(e) 6)
  h_in <- tryCatch(as.numeric(convertHeight(hu, "inches")), error = function(e) 4)
  if (!is.finite(w_in) || w_in <= 0) w_in <- 6
  if (!is.finite(h_in) || h_in <= 0) h_in <- 4

  cx_in <- tryCatch(as.numeric(convertX(xu, "inches")), error = function(e) w_in / 2)
  cy_in <- tryCatch(as.numeric(convertY(yu, "inches")), error = function(e) h_in / 2)
  if (!is.finite(cx_in)) cx_in <- w_in / 2
  if (!is.finite(cy_in)) cy_in <- h_in / 2
  x0_in <- cx_in - w_in / 2
  y0_in <- cy_in - h_in / 2

  prim <- paper_primitives(x$kind, width_in = w_in, height_in = h_in,
                           seed = x$seed)
  if (is.null(prim)) return(setChildren(x, gList(nullGrob())))

  ground <- x$ground %||% prim$ground
  grobs  <- list()

  # Ground fill.
  if (!is.null(ground) && !is.na(ground)) {
    grobs[[length(grobs) + 1L]] <- rectGrob(
      x = xu, y = yu, width = wu, height = hu,
      gp = gpar(fill = ground, col = NA)
    )
  }

  # Aged blotches / whiteboard ghosts (under the ruling).
  for (b in prim$blotches %||% list()) {
    grobs[[length(grobs) + 1L]] <- polygonGrob(
      x = unit(x0_in + b$x * w_in, "inches"),
      y = unit(y0_in + b$y * h_in, "inches"),
      gp = gpar(fill = b$fill, col = NA)
    )
  }

  # Ruling / grid line groups.
  for (s in prim$segs) {
    grobs[[length(grobs) + 1L]] <- segmentsGrob(
      x0 = unit(x0_in + s$x0 * w_in, "inches"),
      y0 = unit(y0_in + s$y0 * h_in, "inches"),
      x1 = unit(x0_in + s$x1 * w_in, "inches"),
      y1 = unit(y0_in + s$y1 * h_in, "inches"),
      gp = gpar(col = s$colour, lwd = s$lwd)
    )
  }

  # Dot grid.
  if (!is.null(prim$dots)) {
    d <- prim$dots
    grobs[[length(grobs) + 1L]] <- circleGrob(
      x = unit(x0_in + d$x * w_in, "inches"),
      y = unit(y0_in + d$y * h_in, "inches"),
      r = unit(d$r_in, "inches"),
      gp = gpar(fill = d$colour, col = NA)
    )
  }

  # Optional border if colour was explicitly set / merged.
  if (!is.null(x$colour) && !is.na(x$colour)) {
    grobs[[length(grobs) + 1L]] <- rectGrob(
      x = xu, y = yu, width = wu, height = hu,
      gp = gpar(
        fill = NA,
        col  = x$colour,
        lwd  = (x$linewidth %||% 0.5) * ggplot2::.pt,
        lty  = x$linetype %||% 1
      )
    )
  }

  if (length(grobs) == 0L) return(setChildren(x, gList(nullGrob())))
  setChildren(x, do.call(gList, grobs))
}
