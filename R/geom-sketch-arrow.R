# Layer 3 - geom_sketch_arrow() / annotate_sketch_arrow() (v1.7 annotation toolkit)
# A hand-drawn arrow from (x, y) to (xend, yend) with an optional handwriting
# label at the source end. "Content-aware": the shaft curvature defaults to a
# pleasing automatic bow, the arrowhead orients itself to the curve's end
# tangent, and the label justifies itself away from the target so it never sits
# under the shaft.

# Internal grob that draws only the roughened arrowhead(s) in device inches,
# matching SketchArrowGrob's orientation and adaptive sizing when the shaft is
# rendered through a non-pen drawing medium.
sketch_arrowhead_grob <- function(x0, y0, cx, cy, x1, y1,
                                  roughness    = 1,
                                  n_passes     = 2L,
                                  seed         = NULL,
                                  arrow_length = NULL,
                                  arrow_angle  = 25,
                                  arrow_type   = "open",
                                  arrow_head   = NULL,
                                  ends         = "last",
                                  gp           = gpar(),
                                  name         = NULL,
                                  vp           = NULL) {
  seed <- resolve_seed(seed)
  gTree(
    x0 = x0, y0 = y0, cx = cx, cy = cy, x1 = x1, y1 = y1,
    roughness = roughness, n_passes = as.integer(n_passes),
    seed = seed,
    arrow_length = arrow_length, arrow_angle = arrow_angle,
    arrow_type = arrow_type, arrow_head = arrow_head, ends = ends,
    gp = gp, name = name, vp = vp,
    tremor = resolve_tremor(),
    cl = "SketchArrowHeadGrob"
  )
}

#' @method makeContent SketchArrowHeadGrob
#' @export
makeContent.SketchArrowHeadGrob <- function(x) {
  local_tremor(x$tremor)
  n_arr <- length(x$x0)
  if (n_arr == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }

  to_in_x <- function(v) as.numeric(convertX(unit(v, "npc"), "inches"))
  to_in_y <- function(v) as.numeric(convertY(unit(v, "npc"), "inches"))
  x0i <- to_in_x(x$x0); y0i <- to_in_y(x$y0)
  cxi <- to_in_x(x$cx); cyi <- to_in_y(x$cy)
  x1i <- to_in_x(x$x1); y1i <- to_in_y(x$y1)

  half     <- x$arrow_angle * pi / 180
  style    <- resolve_arrow_head(x$arrow_head, x$arrow_type)
  ends     <- x$ends %||% "last"
  children <- list()

  for (i in seq_len(n_arr)) {
    if (!all(is.finite(c(x0i[i], y0i[i], cxi[i], cyi[i], x1i[i], y1i[i])))) next
    s_base <- seed_offset(x$seed, i * 53L)
    gp_i   <- index_gpar(x$gp, i)

    shaft_len <- sqrt((x1i[i] - x0i[i])^2 + (y1i[i] - y0i[i])^2)
    head_len  <- x$arrow_length %||% max(0.07, min(0.2, shaft_len * 0.22))

    add_head <- function(tipx, tipy, ang, soff) {
      hg <- arrowhead_grobs(tipx, tipy, ang, head_len, half, style,
                            x$roughness, x$n_passes, seed_offset(s_base, soff),
                            gp_i)
      children <<- c(children, hg)
    }
    if (ends %in% c("last", "both")) {
      tx <- x1i[i] - cxi[i]; ty <- y1i[i] - cyi[i]
      if (abs(tx) < 1e-9 && abs(ty) < 1e-9) {
        tx <- x1i[i] - x0i[i]; ty <- y1i[i] - y0i[i]
      }
      add_head(x1i[i], y1i[i], atan2(ty, tx), 200L)
    }
    if (ends %in% c("first", "both")) {
      tx <- x0i[i] - cxi[i]; ty <- y0i[i] - cyi[i]
      if (abs(tx) < 1e-9 && abs(ty) < 1e-9) {
        tx <- x0i[i] - x1i[i]; ty <- y0i[i] - y1i[i]
      }
      add_head(x0i[i], y0i[i], atan2(ty, tx), 300L)
    }
  }

  if (length(children) == 0L) children <- list(nullGrob())
  setChildren(x, do.call(gList, children))
}

# ---- GeomSketchArrow --------------------------------------------------------

#' @rdname geom_sketch_arrow
#' @export
GeomSketchArrow <- ggplot2::ggproto(
  "GeomSketchArrow", ggplot2::Geom,

  required_aes = c("x", "y", "xend", "yend"),

  optional_aes = "medium",

  default_aes = ggplot2::aes(
    label     = NA,
    colour    = "black",
    linewidth = 0.5,
    linetype  = 1,
    alpha     = NA,
    size      = 3.88
  ),

  draw_key = draw_key_sketch_medium,

  parameters = function(self, extra = FALSE) {
    c("roughness", "bowing", "n_passes", "seed", "curvature",
      "arrow_length", "arrow_angle", "arrow_type", "arrow_head", "ends",
      "family", "label_gap", "medium", "na.rm")
  },

  draw_panel = function(data, panel_params, coord,
                         curvature    = "auto",
                         roughness    = 1,
                         bowing       = 1,
                         n_passes     = 2L,
                         seed         = NULL,
                         arrow_length = NULL,
                         arrow_angle  = 25,
                         arrow_type   = "open",
                         arrow_head   = NULL,
                         ends         = "last",
                         family       = NULL,
                         label_gap    = 0.012,
                         medium       = "pen",
                         ...) {
    if (nrow(data) == 0L) return(nullGrob())
    sp  <- resolve_sketch_params(roughness, bowing, n_passes, seed)
    fam <- resolve_label_family(family)

    row_med <- if (!is.null(data$medium)) as.character(data$medium) else
      rep_len(medium, nrow(data))
    for (m in unique(row_med)) check_medium(m)

    p0 <- coord$transform(data.frame(x = data$x,    y = data$y),    panel_params)
    p1 <- coord$transform(data.frame(x = data$xend, y = data$yend), panel_params)
    x0 <- p0$x; y0 <- p0$y
    x1 <- p1$x; y1 <- p1$y
    dx <- x1 - x0; dy <- y1 - y0

    # Content-aware curvature: a gentle, consistent bow whose side follows the
    # direction of travel. A numeric `curvature` overrides it (0 = straight).
    if (identical(curvature, "auto")) {
      k <- ifelse(sign(dx) == 0, 0.3, 0.3 * sign(dx))
    } else {
      k <- rep(as.numeric(curvature), length.out = length(dx))
    }
    mx <- (x0 + x1) / 2; my <- (y0 + y1) / 2
    cx <- mx - dy * k * 0.5
    cy <- my + dx * k * 0.5

    if (all(row_med == "pen")) {
      arrow_grob <- sketch_arrow_grob(
        x0 = x0, y0 = y0, cx = cx, cy = cy, x1 = x1, y1 = y1,
        roughness = sp$roughness, bowing = sp$bowing, n_passes = sp$n_passes,
        seed = sp$seed,
        arrow_length = arrow_length, arrow_angle = arrow_angle,
        arrow_type = arrow_type, arrow_head = arrow_head, ends = ends,
        gp = gpar(col = scales::alpha(data$colour, data$alpha),
                  lwd = data$linewidth * ggplot2::.pt,
                  lineend = "round", linejoin = "round")
      )
      grobs <- list(arrow_grob)
    } else {
      t <- seq(0, 1, length.out = 40L)
      grobs <- list()
      head_alpha <- vapply(seq_len(nrow(data)), function(i) {
        spec <- medium_spec(row_med[i])
        a    <- data$alpha[i]
        if (is.na(a)) spec$alpha_mult else a * spec$alpha_mult
      }, numeric(1L))
      for (i in seq_len(nrow(data))) {
        bx <- (1 - t)^2 * x0[i] + 2 * (1 - t) * t * cx[i] + t^2 * x1[i]
        by <- (1 - t)^2 * y0[i] + 2 * (1 - t) * t * cy[i] + t^2 * y1[i]
        grobs[[length(grobs) + 1L]] <- sketch_medium_grob(
          x = bx, y = by,
          medium = row_med[i],
          colour = data$colour[i],
          linewidth = data$linewidth[i],
          linetype = data$linetype[i],
          alpha = data$alpha[i],
          roughness = sp$roughness,
          bowing = sp$bowing,
          n_passes = sp$n_passes,
          seed = seed_offset(seed_offset(sp$seed, i * 53L), 100L)
        )
      }
      grobs[[length(grobs) + 1L]] <- sketch_arrowhead_grob(
        x0 = x0, y0 = y0, cx = cx, cy = cy, x1 = x1, y1 = y1,
        roughness = sp$roughness, n_passes = sp$n_passes, seed = sp$seed,
        arrow_length = arrow_length, arrow_angle = arrow_angle,
        arrow_type = arrow_type, arrow_head = arrow_head, ends = ends,
        gp = gpar(col = scales::alpha(data$colour, head_alpha),
                  lwd = data$linewidth * ggplot2::.pt,
                  lineend = "round", linejoin = "round")
      )
    }

    for (i in seq_len(nrow(data))) {
      lab <- data$label[i]
      if (is.null(lab) || is.na(lab) || !nzchar(as.character(lab))) next
      sx <- if (dx[i] == 0) 0 else sign(dx[i])
      sy <- if (dy[i] == 0) 0 else sign(dy[i])
      grobs[[length(grobs) + 1L]] <- grid::textGrob(
        label = as.character(lab),
        x = unit(x0[i] - sx * label_gap, "npc"),
        y = unit(y0[i] - sy * label_gap, "npc"),
        hjust = 0.5 + 0.5 * sx,
        vjust = 0.5 + 0.5 * sy,
        gp = grid::gpar(
          col = scales::alpha(data$colour[i], data$alpha[i]),
          fontfamily = fam,
          fontsize = data$size[i] * ggplot2::.pt
        )
      )
    }
    do.call(gList, grobs)
  }
)

# ---- geom_sketch_arrow ------------------------------------------------------

#' Sketchy content-aware arrows
#'
#' Draws a hand-drawn arrow from `(x, y)` to `(xend, yend)`, with an optional
#' handwriting `label` at the source. It is "content-aware" in three ways:
#'
#' * the shaft curvature defaults to an automatic, pleasing bow whose side
#'   follows the direction of travel (`curvature = "auto"`);
#' * the arrowhead is roughened and oriented to the curve's *end tangent*, so it
#'   always points at the target however the shaft bends;
#' * the label justifies itself away from the target, so it never sits under the
#'   shaft.
#'
#' For one-off annotations, [annotate_sketch_arrow()] is the easiest entry point.
#'
#' @param mapping Aesthetic mappings created by [ggplot2::aes()]. Requires `x`,
#'   `y`, `xend`, `yend`; `label` is optional.
#' @param data Data with one row per arrow.
#' @param stat Statistical transformation. Default `"identity"`.
#' @param position Position adjustment. Default `"identity"`.
#' @param curvature Shaft bend. `"auto"` (default) picks a gentle bow; a number
#'   sets it explicitly (`0` straight, positive/negative bow to either side).
#' @param roughness Non-negative roughness (0 = clean). Default 1.
#' @param bowing Non-negative bowing multiplier. Default 1.
#' @param n_passes Number of stroke passes. Default 2.
#' @param seed Integer seed. `NULL` uses `getOption("ggsketch.seed", 1L)`.
#' @param medium Drawing medium for the arrow shaft: one of [sketch_media()].
#'   `NULL` (default) uses `"pen"`, the classic constant-width double stroke.
#' @param arrow_length Arrowhead length in inches. `NULL` (default) adapts it to
#'   the shaft length.
#' @param arrow_angle Half-angle of the arrowhead in degrees. Default 25.
#' @param arrow_type `"open"` (default) draws a two-stroke V; `"closed"` draws a
#'   filled rough triangle. Superseded by `arrow_head`; kept for back-compat.
#' @param arrow_head Arrowhead style, one of [sketch_arrowheads()]:
#'   `"triangle_open"`, `"triangle_filled"`, `"barb"` (swept harpoon barbs),
#'   `"fishtail"` (forked swallowtail), `"dot"` (a blob) or `"bar"` (a
#'   perpendicular tick). `NULL` (default) derives it from `arrow_type`.
#' @param ends Which end(s) carry a head: `"last"` (default), `"first"` or
#'   `"both"` (a double-headed arrow).
#' @param family Font family for the label. Defaults to the same family as
#'   [theme_sketch()] (`getOption("ggsketch.base_family", "")`, i.e. the device
#'   default), so the label matches the plot's other text; set
#'   `options(ggsketch.base_family = "auto")` for a handwriting face, or pass an
#'   explicit family here.
#' @param label_gap Gap between the label anchor and the source point, in npc.
#'   Default `0.012`.
#' @param na.rm Remove missing values silently? Default `FALSE`.
#' @param show.legend Logical; include in legend? Default `FALSE`.
#' @param inherit.aes Inherit aesthetics from the plot? Default `TRUE`.
#' @param ... Other arguments passed on to the layer.
#' @return A `ggplot2` layer object.
#' @family sketch-geoms
#' @export
#' @examples
#' library(ggplot2)
#' ggplot(mtcars, aes(wt, mpg)) +
#'   geom_sketch_point(seed = 1L) +
#'   annotate_sketch_arrow(x = 4.5, y = 30, xend = 5.25, yend = 18,
#'                         label = "heavy & thirsty", seed = 2L) +
#'   theme_sketch()
geom_sketch_arrow <- function(mapping      = NULL,
                              data         = NULL,
                              stat         = "identity",
                              position     = "identity",
                              ...,
                              curvature    = "auto",
                              roughness    = 1,
                              bowing       = 1,
                              n_passes     = 2L,
                              seed         = NULL,
                              medium       = NULL,
                              arrow_length = NULL,
                              arrow_angle  = 25,
                              arrow_type   = "open",
                              arrow_head   = NULL,
                              ends         = "last",
                              family       = NULL,
                              label_gap    = 0.012,
                              na.rm        = FALSE,
                              show.legend  = FALSE,
                              inherit.aes  = TRUE) {
  params <- list(
    curvature = curvature, roughness = roughness, bowing = bowing,
    n_passes = as.integer(n_passes), seed = seed,
    arrow_length = arrow_length, arrow_angle = arrow_angle,
    arrow_type = arrow_type, arrow_head = arrow_head, ends = ends,
    family = family, label_gap = label_gap,
    na.rm = na.rm, ...
  )
  if (!is.null(medium)) params$medium <- medium
  ggplot2::layer(
    data = data, mapping = mapping, stat = stat, geom = GeomSketchArrow,
    position = position, show.legend = show.legend, inherit.aes = inherit.aes,
    params = params
  )
}

# ---- annotate_sketch_arrow --------------------------------------------------

#' Add a one-off sketchy arrow annotation
#'
#' The easiest way to point at something: a single hand-drawn arrow (with an
#' optional handwriting label) that does not inherit the plot's aesthetics. A
#' thin wrapper around [geom_sketch_arrow()] in the spirit of
#' [ggplot2::annotate()].
#'
#' @param x,y Source point (where the label sits). Numeric, recycled.
#' @param xend,yend Target point (where the arrow points). Numeric, recycled.
#' @param label Optional text shown at the source. `NULL` draws a bare arrow.
#' @param curvature,roughness,arrow_type,seed,medium Passed to
#'   [geom_sketch_arrow()].
#' @param ... Other arguments passed on to [geom_sketch_arrow()] (e.g.
#'   `colour`, `linewidth`, `arrow_length`, `family`).
#' @return A `ggplot2` layer object.
#' @family sketch-geoms
#' @export
#' @examples
#' library(ggplot2)
#' ggplot(faithful, aes(eruptions, waiting)) +
#'   geom_sketch_point(seed = 1L) +
#'   annotate_sketch_arrow(x = 2.2, y = 90, xend = 1.9, yend = 75,
#'                         label = "short bursts", colour = "#C0392B",
#'                         seed = 3L) +
#'   theme_sketch()
annotate_sketch_arrow <- function(x, y, xend, yend,
                                  label     = NULL,
                                  curvature = "auto",
                                  roughness = 1,
                                  arrow_type = "open",
                                  seed      = NULL,
                                  medium    = NULL,
                                  ...) {
  pos <- list(x = x, y = y, xend = xend, yend = yend, label = label)
  pos <- pos[lengths(pos) > 0L]
  lens <- lengths(pos)
  n    <- max(lens)
  if (!all(lens %in% c(1L, n))) {
    cli::cli_abort(c(
      "Unequal arrow aesthetic lengths.",
      i = "Each of {.arg x}, {.arg y}, {.arg xend}, {.arg yend}, {.arg label} \\
           must be length 1 or {n}."
    ))
  }
  data <- as.data.frame(lapply(pos, rep_len, length.out = n),
                        stringsAsFactors = FALSE)

  mapping <- ggplot2::aes(x = x, y = y, xend = xend, yend = yend)
  if (!is.null(label)) mapping$label <- rlang::sym("label")

  geom_sketch_arrow(
    mapping = mapping, data = data,
    curvature = curvature, roughness = roughness, arrow_type = arrow_type,
    seed = seed, medium = medium, inherit.aes = FALSE, ...
  )
}
