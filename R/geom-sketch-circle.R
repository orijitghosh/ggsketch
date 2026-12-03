# Layer 3 - geom_sketch_circle() / geom_sketch_ellipse() (P5-T1)
# Annotation-style rough circles/ellipses sized in data units via
# sketch_ellipse_grob() (radius converted to device inches in makeContent).

# ---- GeomSketchEllipse ------------------------------------------------------

#' @rdname geom_sketch_circle
#' @export
GeomSketchEllipse <- ggplot2::ggproto(
  "GeomSketchEllipse", ggplot2::Geom,

  required_aes = c("x", "y", "a", "b"),

  default_aes = ggplot2::aes(
    colour     = "black",
    fill       = NA,
    linewidth  = 0.5,
    linetype   = 1,
    alpha      = NA,
    roughness  = 1,
    fill_style = "hachure"
  ),

  draw_key = draw_key_sketch_polygon,

  # roughness and fill_style are mappable aesthetics (per shape); the rest stay layer params.
  parameters = function(self, extra = FALSE) {
    c("bowing", "n_passes", "seed",
      "hachure_angle", "hachure_gap", "fill_weight", "fill_roughness", "fill_seed", "na.rm")
  },

  # Expose the bounding box so position scales expand to fit whole ellipses.
  setup_data = function(data, params) {
    data$xmin <- data$x - data$a
    data$xmax <- data$x + data$a
    data$ymin <- data$y - data$b
    data$ymax <- data$y + data$b
    data
  },

  draw_panel = function(data, panel_params, coord,
                         roughness     = 1,
                         bowing        = 1,
                         n_passes      = 2L,
                         seed          = NULL,
                         fill_style    = "hachure",
                         hachure_angle = 45,
                         hachure_gap   = NULL,
                         fill_weight    = 0.5,
                         fill_roughness = NULL,
                         fill_seed      = NULL,
                         ...) {
    if (nrow(data) == 0L) return(nullGrob())

    sp <- resolve_sketch_params(roughness, bowing, n_passes, seed)

    # Transform centre and centre+radius to npc; radius = difference in npc.
    centre <- coord$transform(
      data.frame(x = data$x, y = data$y), panel_params
    )
    edge_x <- coord$transform(
      data.frame(x = data$x + data$a, y = data$y), panel_params
    )
    edge_y <- coord$transform(
      data.frame(x = data$x, y = data$y + data$b), panel_params
    )
    rx <- abs(edge_x$x - centre$x)
    ry <- abs(edge_y$y - centre$y)

    n_rows <- nrow(data)
    fs_vec <- rep_len(
      resolve_row_fill_style(data$fill_style, fill_style %||% "hachure"),
      n_rows
    )
    has_fill <- !all(is.na(data$fill))
    if (!has_fill) fs_vec[] <- "solid"

    u_styles <- unique(fs_vec)
    make_ell <- function(idx, st, sd) {
      r_sub <- if (!is.null(data$roughness)) pmax(data$roughness[idx], 0) else sp$roughness
      sketch_ellipse_grob(
        x             = centre$x[idx],
        y             = centre$y[idx],
        rx            = rx[idx],
        ry            = ry[idx],
        roughness     = r_sub,
        n_passes      = sp$n_passes,
        seed          = sd,
        fill_style    = st,
        hachure_angle = hachure_angle,
        hachure_gap    = hachure_gap,
        fill_weight    = fill_weight,
        fill_roughness = fill_roughness,
        fill_seed      = fill_seed,
        fill_gp        = gpar(
          col = scales::alpha(data$fill[idx], data$alpha[idx]), lineend = "round"
        ),
        outline_gp    = gpar(
          col = scales::alpha(data$colour[idx], data$alpha[idx]),
          lwd = data$linewidth[idx[1L]] * ggplot2::.pt,
          lty = data$linetype[idx[1L]],
          lineend = "round", linejoin = "round"
        )
      )
    }

    if (length(u_styles) == 1L) {
      return(make_ell(seq_len(n_rows), u_styles[1L], sp$seed))
    }

    grobs <- lapply(seq_len(n_rows), function(i) {
      make_ell(i, fs_vec[i], seed_offset(sp$seed, i * 37L))
    })
    do.call(gList, grobs)
  }
)

# ---- GeomSketchCircle -------------------------------------------------------

#' @rdname geom_sketch_circle
#' @export
GeomSketchCircle <- ggplot2::ggproto(
  "GeomSketchCircle", GeomSketchEllipse,

  required_aes = c("x", "y", "r"),

  setup_data = function(data, params) {
    data$a <- data$r
    data$b <- data$r
    data$xmin <- data$x - data$r
    data$xmax <- data$x + data$r
    data$ymin <- data$y - data$r
    data$ymax <- data$y + data$r
    data
  }
)

# ---- constructors -----------------------------------------------------------

#' Sketchy circle and ellipse geoms
#'
#' `geom_sketch_circle()` draws roughened circles of radius `r` (data units);
#' `geom_sketch_ellipse()` draws ellipses with semi-axes `a` (x) and `b` (y).
#' Radii are in data units, so on a non-square panel a circle appears
#' elliptical - use [ggplot2::coord_equal()] for true circles.  These are
#' annotation-style geoms (cf. `ggforce::geom_circle()`).
#'
#' @param mapping Set of aesthetic mappings created by [ggplot2::aes()].
#'   `geom_sketch_circle()` needs `x`, `y`, `r`; `geom_sketch_ellipse()` needs
#'   `x`, `y`, `a`, `b`.
#' @param data Data to display.
#' @param stat Statistical transformation. Default `"identity"`.
#' @param position Position adjustment. Default `"identity"`.
#' @param roughness Non-negative roughness (0 = clean). A mappable aesthetic
#'   (default 1): pass a constant, or map it per shape with `aes(roughness = )`
#'   (rescaled by [scale_roughness_continuous()]).
#' @param bowing Non-negative bowing multiplier. Default 1.
#' @param n_passes Number of stroke passes. Default 2.
#' @param seed Integer seed. `NULL` uses `getOption("ggsketch.seed", 1L)`.
#' @param fill_style Fill pattern when `fill` is supplied: one of `"hachure"`,
#'   `"cross_hatch"`, `"zigzag"`, `"zigzag_line"`, `"scribble"`, `"dots"`,
#'   `"dashed"`, `"stipple"`, `"pencil_shade"`, `"solid"`, or `"watercolor"`. A
#'   mappable aesthetic: `NULL` (default) uses the geom default (`"hachure"`),
#'   or map it per shape with `aes(fill_style = )` (see
#'   [scale_fill_style_discrete()]).
#' @param hachure_angle Fill line angle in degrees. Default 45.
#' @param hachure_gap Fill line gap. `NULL` (default) picks it at draw time:
#'   15% of the drawn diameter (the smaller axis, for an ellipse) in device
#'   inches, clamped to \[0.04, 0.15\] inches, as for every other filled geom.
#'   A number is a fraction of the shape's diameter (smaller axis), so `0.07`
#'   gives the 2.0 look.
#'   Very fine fills are thinned to `getOption("ggsketch.max_strokes")`
#'   strokes; see [ggsketch-package].
#' @param fill_weight Stroke weight for fill lines. Default 0.5.
#' @param na.rm Remove missing values silently? Default `FALSE`.
#' @param show.legend Logical; include in legend?
#' @param inherit.aes Override default aesthetics?
#' @param ... Other arguments passed on to the layer, such as
#'   `fill_roughness` and `fill_seed`, which set the fill's roughness and seed
#'   apart from the outline's (see [geom_sketch_polygon()]).
#' @return A `ggplot2` layer object.
#' @family sketch-geoms
#' @export
#' @examples
#' library(ggplot2)
#' df <- data.frame(x = c(1, 3), y = c(1, 2), r = c(0.5, 1))
#' ggplot(df, aes(x, y, r = r)) +
#'   geom_sketch_circle(fill = "gold", seed = 1L) +
#'   coord_equal() + theme_sketch()
geom_sketch_circle <- function(mapping       = NULL,
                                data          = NULL,
                                stat          = "identity",
                                position      = "identity",
                                ...,
                                roughness     = NULL,
                                bowing        = 1,
                                n_passes      = 2L,
                                seed          = NULL,
                                fill_style    = NULL,
                                hachure_angle = 45,
                                hachure_gap   = NULL,
                                fill_weight   = 0.5,
                                na.rm         = FALSE,
                                show.legend   = NA,
                                inherit.aes   = TRUE) {
  if (!is.null(fill_style)) check_fill_style(fill_style)
  params <- list(
    bowing = bowing, n_passes = as.integer(n_passes),
    seed = seed, hachure_angle = hachure_angle,
    hachure_gap = hachure_gap, fill_weight = fill_weight, na.rm = na.rm, ...
  )
  if (!is.null(roughness)) params$roughness <- roughness
  if (!is.null(fill_style)) params$fill_style <- fill_style
  ggplot2::layer(
    data = data, mapping = mapping, stat = stat, geom = GeomSketchCircle,
    position = position, show.legend = show.legend, inherit.aes = inherit.aes,
    params = params
  )
}

#' @rdname geom_sketch_circle
#' @export
geom_sketch_ellipse <- function(mapping       = NULL,
                                 data          = NULL,
                                 stat          = "identity",
                                 position      = "identity",
                                 ...,
                                 roughness     = 1,
                                 bowing        = 1,
                                 n_passes      = 2L,
                                 seed          = NULL,
                                 fill_style    = NULL,
                                 hachure_angle = 45,
                                 hachure_gap   = NULL,
                                 fill_weight   = 0.5,
                                 na.rm         = FALSE,
                                 show.legend   = NA,
                                 inherit.aes   = TRUE) {
  if (!is.null(fill_style)) check_fill_style(fill_style)
  params <- list(
    bowing = bowing, n_passes = as.integer(n_passes),
    seed = seed, hachure_angle = hachure_angle,
    hachure_gap = hachure_gap, fill_weight = fill_weight, na.rm = na.rm, ...
  )
  if (!is.null(roughness)) params$roughness <- roughness
  if (!is.null(fill_style)) params$fill_style <- fill_style
  ggplot2::layer(
    data = data, mapping = mapping, stat = stat, geom = GeomSketchEllipse,
    position = position, show.legend = show.legend, inherit.aes = inherit.aes,
    params = params
  )
}
