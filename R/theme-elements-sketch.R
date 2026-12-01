# Layer 3 - rough theme elements (v1.4)
# Hand-drawn gridlines, panel borders and axis ticks. `element_grob()` is an S3
# generic (UseMethod) in both ggplot2 3.5 and 4.0, so we prepend an
# "element_sketch_*" S3 class to a normal element and supply the method. ggplot2
# 4.0 elements are S7 and do not allow `$<-`, so the sketch parameters are stored
# as attributes (these survive theme-element merging; verified on 4.0.3).

# ---- attribute helpers ------------------------------------------------------

#' @noRd
sk_set_attrs <- function(el, roughness, bowing, n_passes, seed) {
  attr(el, "sk_roughness") <- roughness
  attr(el, "sk_bowing")    <- bowing
  attr(el, "sk_n_passes")  <- as.integer(n_passes)
  attr(el, "sk_seed")      <- seed
  el
}

#' @noRd
sk_get <- function(el, name, default) {
  v <- attr(el, name, exact = TRUE)
  if (is.null(v)) default else v
}

# ---- constructors -----------------------------------------------------------

#' Hand-drawn theme elements
#'
#' Sketch counterparts of [ggplot2::element_line()] and [ggplot2::element_rect()].
#' Use them in [ggplot2::theme()] (or via `theme_sketch(rough_frame = TRUE)`) to
#' render gridlines, panel borders, and axis ticks with the same wobbly,
#' double-stroke look as the geoms. They accept the usual element arguments plus
#' the shared sketch parameters (`roughness`, `bowing`, `n_passes`, `seed`).
#'
#' @param colour,color Line/border colour.
#' @param linewidth Line width.
#' @param linetype Line type.
#' @param lineend Line end style.
#' @param fill Fill colour (`element_sketch_rect()` only). `NA` draws the
#'   outline only - the usual choice for a panel border.
#' @param roughness,bowing,n_passes,seed Sketch parameters (see
#'   [geom_sketch_path()]). Defaults are gentle, suited to a frame.
#' @param ... Passed to the underlying ggplot2 element constructor.
#' @return A ggplot2 theme element carrying an `element_sketch_*` subclass.
#' @family sketch-theme
#' @export
#' @examples
#' library(ggplot2)
#' ggplot(mtcars, aes(wt, mpg)) +
#'   geom_sketch_point(seed = 1L) +
#'   theme_sketch() +
#'   theme(panel.grid.major = element_sketch_line(colour = "grey80", seed = 7L))
element_sketch_line <- function(colour    = NULL,
                                linewidth = NULL,
                                linetype  = NULL,
                                lineend   = NULL,
                                color     = NULL,
                                roughness = 0.5,
                                bowing    = 0.5,
                                n_passes  = 2L,
                                seed      = NULL,
                                ...) {
  if (!is.null(color)) colour <- color
  el <- ggplot2::element_line(colour = colour, linewidth = linewidth,
                              linetype = linetype, lineend = lineend, ...)
  el <- sk_set_attrs(el, roughness, bowing, n_passes, seed)
  class(el) <- c("element_sketch_line", class(el))
  el
}

#' @rdname element_sketch_line
#' @export
element_sketch_rect <- function(fill      = NULL,
                                colour    = NULL,
                                linewidth = NULL,
                                linetype  = NULL,
                                color     = NULL,
                                roughness = 0.6,
                                bowing    = 0.4,
                                n_passes  = 2L,
                                seed      = NULL,
                                ...) {
  if (!is.null(color)) colour <- color
  el <- ggplot2::element_rect(fill = fill, colour = colour,
                              linewidth = linewidth, linetype = linetype, ...)
  el <- sk_set_attrs(el, roughness, bowing, n_passes, seed)
  class(el) <- c("element_sketch_rect", class(el))
  el
}

# ---- merge_element compatibility (ggplot2 3.5 & 4.0+) -----------------------

#' Register merge_element methods for element_sketch_* theme elements
#'
#' On ggplot2 >= 4.0, `ggplot2::merge_element()` is an S7 double-dispatch
#' generic that rejects merging a plain `element_line()` / `element_rect()` onto
#' a subclassed `element_sketch_*` element. Registering S7 methods at load time
#' (via runtime lookups, so there are no static references to 4.0-only or S7
#' symbols) lets users override properties with `+ theme(...)` while preserving
#' the sketch class and attributes. On ggplot2 3.5.x, registers equivalent S3
#' methods.
#' @noRd
register_sketch_merge_methods <- function() {
  sketch_classes <- c("element_sketch_line", "element_sketch_rect",
                      "element_sketch_paper")

  if (has_theme_geom_defaults()) {
    if (!isNamespaceLoaded("S7")) return(invisible(NULL))

    S7_method_set <- getExportedValue("S7", "method<-")
    S7_new_s3     <- getExportedValue("S7", "new_S3_class")
    S7_props      <- getExportedValue("S7", "props")
    S7_props_set  <- getExportedValue("S7", "props<-")
    merge_generic <- getExportedValue("ggplot2", "merge_element")
    line_cls      <- getExportedValue("ggplot2", "element_line")
    rect_cls      <- getExportedValue("ggplot2", "element_rect")

    merge_fn <- function(new, old, ...) {
      if (inherits(new, sketch_classes)) {
        p_new <- S7_props(new)
        idx   <- names(p_new)[lengths(p_new) == 0L]
        if (length(idx) > 0L) {
          p_old <- S7_props(old)
          idx   <- intersect(idx, names(p_old))
          p_new[idx] <- p_old[idx]
          new <- S7_props_set(new, value = p_new)
        }
        return(new)
      }
      p_new <- S7_props(new)
      p_old <- S7_props(old)
      idx   <- intersect(names(p_new)[lengths(p_new) > 0L], names(p_old))
      if (length(idx) > 0L) {
        p_old[idx] <- p_new[idx]
        old <- S7_props_set(old, value = p_old)
      }
      old
    }

    suppressMessages({
      S7_method_set(merge_generic,
                    list(line_cls, S7_new_s3("element_sketch_line")),
                    merge_fn)
      S7_method_set(merge_generic,
                    list(rect_cls, S7_new_s3("element_sketch_rect")),
                    merge_fn)
      S7_method_set(merge_generic,
                    list(rect_cls, S7_new_s3("element_sketch_paper")),
                    merge_fn)
    })
  } else {
    merge_s3 <- function(new, old, ...) {
      if (is.null(old) || inherits(old, "element_blank")) return(new)
      idx <- vapply(new, is.null, logical(1L))
      idx <- intersect(names(new)[idx], names(old))
      if (length(idx) > 0L) new[idx] <- old[idx]
      new
    }
    ns_gg <- asNamespace("ggplot2")
    for (cls in sketch_classes) {
      registerS3method("merge_element", cls, merge_s3, envir = ns_gg)
    }
  }
  invisible(NULL)
}

# ---- element_grob methods ---------------------------------------------------

#' SketchPathGrob subclass that filters non-finite resolved units at draw time
#' @noRd
sketch_line_element_grob <- function(x, y, id = NULL,
                                     roughness = 0.5, bowing = 0.5,
                                     n_passes = 2L, seed = NULL,
                                     gp = gpar(), name = NULL, vp = NULL) {
  g <- sketch_path_grob(
    x = x, y = y, id = id,
    roughness = roughness, bowing = bowing,
    n_passes = n_passes, seed = seed,
    gp = gp, name = name, vp = vp
  )
  class(g) <- c("SketchLineElementGrob", class(g))
  g
}

#' @method makeContent SketchLineElementGrob
#' @export
makeContent.SketchLineElementGrob <- function(x) {
  if (length(x$x) == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }

  xi <- if (is.unit(x$x)) as.numeric(convertX(x$x, "inches")) else
    as.numeric(convertX(unit(x$x, "npc"), "inches"))
  yi <- if (is.unit(x$y)) as.numeric(convertY(x$y, "inches")) else
    as.numeric(convertY(unit(x$y, "npc"), "inches"))

  id     <- x$id %||% rep(1L, length(xi))
  finite <- is.finite(xi) & is.finite(yi)
  if (!all(finite)) {
    keep <- !(id %in% unique(id[!finite]))
    if (!any(keep)) return(setChildren(x, gList(nullGrob())))
    xi <- xi[keep]
    yi <- yi[keep]
    id <- id[keep]
  }

  x$x  <- unit(xi, "inches")
  x$y  <- unit(yi, "inches")
  x$id <- id
  makeContent.SketchPathGrob(x)
}

#' @exportS3Method ggplot2::element_grob
element_grob.element_sketch_line <- function(element, x = 0:1, y = 0:1,
                                             colour = NULL, linewidth = NULL,
                                             linetype = NULL, lineend = NULL,
                                             default.units = "npc",
                                             id.lengths = NULL, ...) {
  n <- max(length(x), length(y))
  if (n == 0L) return(ggplot2::zeroGrob())
  if (length(x) != n) x <- rep(x, length.out = n)
  if (length(y) != n) y <- rep(y, length.out = n)

  id <- if (!is.null(id.lengths)) rep.int(seq_along(id.lengths), id.lengths) else rep(1L, n)

  # Plain numeric coordinates can be checked without opening a device; compound
  # grid units may embed NA inside arithmetic expressions, so those are checked
  # after unit resolution inside makeContent.SketchLineElementGrob().
  if (!is.unit(x) && !is.unit(y)) {
    finite <- is.finite(x) & is.finite(y)
    if (!all(finite)) {
      keep <- !(id %in% unique(id[!finite]))
      if (!any(keep)) return(ggplot2::zeroGrob())
      x  <- x[keep]
      y  <- y[keep]
      id <- id[keep]
    }
  }

  gp <- outline_gpar(
    colour    = colour    %||% element$colour    %||% "grey20",
    linewidth = linewidth %||% element$linewidth %||% 0.5,
    linetype  = linetype  %||% element$linetype  %||% 1
  )
  gp$lineend <- lineend %||% element$lineend %||% "round"

  # Honour the requested units (gridlines pass numeric npc; ticks pass units).
  xs <- if (is.unit(x)) x else unit(x, default.units)
  ys <- if (is.unit(y)) y else unit(y, default.units)

  sketch_line_element_grob(
    x = xs, y = ys, id = id,
    roughness = sk_get(element, "sk_roughness", 0.5),
    bowing    = sk_get(element, "sk_bowing", 0.5),
    n_passes  = sk_get(element, "sk_n_passes", 2L),
    seed      = sk_get(element, "sk_seed", NULL),
    gp = gp
  )
}

#' @exportS3Method ggplot2::element_grob
element_grob.element_sketch_rect <- function(element, x = 0.5, y = 0.5,
                                             width = 1, height = 1,
                                             fill = NULL, colour = NULL,
                                             linewidth = NULL, linetype = NULL,
                                             default.units = "npc",
                                             ...) {
  fill   <- fill   %||% element$fill
  colour <- colour %||% element$colour

  n <- max(length(x), length(y), length(width), length(height))
  if (n == 0L) return(ggplot2::zeroGrob())

  xu <- if (is.unit(x))      x      else unit(x, default.units)
  yu <- if (is.unit(y))      y      else unit(y, default.units)
  wu <- if (is.unit(width))  width  else unit(width, default.units)
  hu <- if (is.unit(height)) height else unit(height, default.units)

  if (length(xu) != n) xu <- rep(xu, length.out = n)
  if (length(yu) != n) yu <- rep(yu, length.out = n)
  if (length(wu) != n) wu <- rep(wu, length.out = n)
  if (length(hu) != n) hu <- rep(hu, length.out = n)

  has_fill <- !is.null(fill) && !all(is.na(fill))
  has_col  <- !is.null(colour) && !all(is.na(colour))
  grobs <- list()

  # Solid background fill (kept ruler-straight so the paper reaches the corners);
  # only the outline is roughened.
  if (has_fill) {
    grobs[[length(grobs) + 1L]] <- rectGrob(
      x = xu, y = yu, width = wu, height = hu,
      gp = gpar(fill = fill, col = NA)
    )
  }

  if (has_col) {
    xl <- xu - 0.5 * wu
    xr <- xu + 0.5 * wu
    yb <- yu - 0.5 * hu
    yt <- yu + 0.5 * hu

    seq_n <- seq_len(n)
    x_idx <- as.vector(rbind(seq_n, n + seq_n, n + seq_n, seq_n, seq_n))
    y_idx <- as.vector(rbind(seq_n, seq_n, n + seq_n, n + seq_n, seq_n))
    px    <- grid::unit.c(xl, xr)[x_idx]
    py    <- grid::unit.c(yb, yt)[y_idx]
    id    <- rep(seq_n, each = 5L)

    gp <- outline_gpar(
      colour    = colour,
      linewidth = linewidth %||% element$linewidth %||% 0.8,
      linetype  = linetype  %||% element$linetype  %||% 1
    )
    if (!is.null(element$linejoin)) gp$linejoin <- element$linejoin

    # Match historical sketch_polygon_grob outline seed offset (+2000L).
    base_seed <- sk_get(element, "sk_seed", NULL)
    if (is.null(base_seed) || (length(base_seed) == 1L && is.na(base_seed))) {
      base_seed <- getOption("ggsketch.seed", default = 1L)
    }

    grobs[[length(grobs) + 1L]] <- sketch_line_element_grob(
      x = px, y = py, id = id,
      roughness = sk_get(element, "sk_roughness", 0.6),
      bowing    = sk_get(element, "sk_bowing", 0.4),
      n_passes  = sk_get(element, "sk_n_passes", 2L),
      seed      = seed_offset(base_seed, 2000L),
      gp        = gp
    )
  }

  if (length(grobs) == 0L) return(ggplot2::zeroGrob())
  do.call(grid::grobTree, grobs)
}
