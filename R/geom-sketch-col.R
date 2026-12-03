# Layer 3 - geom_sketch_col() / geom_sketch_bar() (P3-T2)
# Each bar is a roughened polygon with hachure fill via sketch_polygon_grob().

# ---- GeomSketchCol ----------------------------------------------------------

#' @rdname geom_sketch_col
#' @export
GeomSketchCol <- ggplot2::ggproto(
  "GeomSketchCol", ggplot2::Geom,

  required_aes = c("x", "y"),

  default_aes = ggplot2::aes(
    colour      = "black",
    fill        = "grey65",
    linewidth   = 0.5,
    linetype    = 1,
    alpha       = NA,
    roughness   = 1,
    fill_style  = "hachure"
  ),

  draw_key = draw_key_sketch_polygon,

  # roughness and fill_style are mappable aesthetics (per bar); the rest stay layer params.
  parameters = function(self, extra = FALSE) {
    c("bowing", "n_passes", "seed",
      "hachure_angle", "hachure_gap", "fill_weight", "fill_roughness", "fill_seed", "width",
      "corner_radius", "na.rm")
  },

  setup_data = function(data, params) {
    data$width <- data$width %||%
      params$width %||%
      (ggplot2::resolution(data$x, FALSE) * 0.9)
    transform(
      data,
      xmin  = x - width / 2,
      xmax  = x + width / 2,
      ymin  = pmin(y, 0),
      ymax  = pmax(y, 0),
      width = NULL
    )
  },

  draw_panel = function(data, panel_params, coord,
                         roughness     = 1,
                         bowing        = 1,
                         n_passes      = 2L,
                         seed          = NULL,
                         fill_style    = "hachure",
                         hachure_angle = 45,
                         hachure_gap    = NULL,
                         fill_weight    = 0.5,
                         fill_roughness = NULL,
                         fill_seed      = NULL,
                         corner_radius  = 0,
                         ...) {
    if (nrow(data) == 0L) return(nullGrob())

    sp <- resolve_sketch_params(roughness, bowing, n_passes, seed)
    n_rows <- nrow(data)
    fs_vec <- rep_len(
      resolve_row_fill_style(data$fill_style, fill_style %||% "hachure"),
      n_rows
    )

    pts_list <- lapply(seq_len(n_rows), function(i) {
      row <- data[i, , drop = FALSE]
      bnd <- rect_boundary(row$xmin, row$xmax, row$ymin, row$ymax, corner_radius)
      # Under a nonlinear coord (e.g. coord_polar) straight edges must bend:
      # add intermediate vertices so the transform can curve them into arcs.
      if (!coord$is_linear()) bnd <- densify_closed(bnd$x, bnd$y)
      coord$transform(
        data.frame(x = bnd$x, y = bnd$y, stringsAsFactors = FALSE),
        panel_params
      )
    })

    make_single <- function(i) {
      row      <- data[i, , drop = FALSE]
      pts      <- pts_list[[i]]
      fill_col <- scales::alpha(row$fill, row$alpha)
      out_col  <- scales::alpha(row$colour, row$alpha)
      r_i      <- if (!is.null(row$roughness)) max(row$roughness, 0) else sp$roughness

      sketch_polygon_grob(
        x             = pts$x,
        y             = pts$y,
        roughness     = r_i,
        bowing        = sp$bowing,
        n_passes      = sp$n_passes,
        seed          = seed_offset(sp$seed, i * 97L),
        fill_style    = fs_vec[i],
        hachure_angle = hachure_angle,
        hachure_gap    = hachure_gap,
        fill_weight    = fill_weight,
        fill_roughness = fill_roughness,
        fill_seed      = fill_seed,
        fill_gp        = gpar(col = fill_col, lineend = "round"),
        outline_gp    = gpar(
          col = out_col,
          lwd = row$linewidth * ggplot2::.pt,
          lty = row$linetype,
          lineend = "round",
          linejoin = "round"
        )
      )
    }

    wc_idx <- which(fs_vec == "watercolor")
    if (!has_interactive_cols(data) && length(wc_idx) == n_rows &&
        length(wc_idx) >= 2L && has_polygon_overlap(pts_list)) {
      wc_firsts <- lapply(wc_idx, function(i) data[i, , drop = FALSE])
      wc_rough  <- if (!is.null(data$roughness)) {
        pmax(data$roughness[wc_idx], 0)
      } else {
        sp$roughness
      }
      return(batch_watercolor_polygons(
        pts_list, wc_firsts, sp,
        roughness_vec  = wc_rough,
        hachure_angle  = hachure_angle,
        hachure_gap    = hachure_gap,
        fill_weight    = fill_weight,
        fill_roughness = fill_roughness,
        fill_seed      = fill_seed
      ))
    }

    grobs <- lapply(seq_len(n_rows), make_single)
    do.call(gList, grobs)
  }
)

# ---- geom_sketch_col --------------------------------------------------------

#' Sketchy column / bar geom
#'
#' Draws vertical bars with a hand-drawn roughened outline and an optional
#' hachure, cross-hatch, zigzag, dots, or dashed fill pattern.  Use
#' `geom_sketch_col()` when the bar heights are already in the data; use
#' `geom_sketch_bar()` to count observations automatically.
#'
#' @param mapping Set of aesthetic mappings created by [ggplot2::aes()].
#' @param data Data to display.
#' @param stat Statistical transformation.  Default `"identity"` for
#'   `geom_sketch_col()`; `"count"` for `geom_sketch_bar()`.
#' @param position Position adjustment.  Default `"stack"`.
#' @param roughness Non-negative roughness (0 = straight lines). A mappable
#'   aesthetic (default 1): pass a constant, or map it per bar with
#'   `aes(roughness = )` (rescaled by [scale_roughness_continuous()]).
#' @param bowing Non-negative bowing multiplier. Default 1.
#' @param n_passes Number of stroke passes. Default 2.
#' @param seed Integer seed. `NULL` uses `getOption("ggsketch.seed", 1L)`.
#' @param fill_style Fill pattern: one of `"hachure"`, `"cross_hatch"`,
#'   `"zigzag"`, `"zigzag_line"`, `"scribble"`, `"dots"`, `"dashed"`,
#'   `"stipple"`, `"pencil_shade"`, `"solid"`, or `"watercolor"`. A mappable
#'   aesthetic: `NULL` (default) uses the geom default (`"hachure"`), or map it
#'   per bar with `aes(fill_style = )` (see [scale_fill_style_discrete()]).
#' @param hachure_angle Fill line angle in degrees. Default 45.
#' @param hachure_gap Fill line gap in device inches (`NULL` = 15% of the
#'   bar's smaller drawn side, clamped to \[0.04, 0.15\] inches).
#'   Very fine fills are thinned to `getOption("ggsketch.max_strokes")`
#'   strokes; see [ggsketch-package].
#' @param fill_weight Stroke weight for fill lines. Default 0.5.
#' @param corner_radius Corner rounding as a fraction \[0, 1\] of each
#'   half-side. `0` (default) is square; a small value (e.g. `0.2`) gives
#'   gently rounded bars.
#' @param width Bar width override. `NULL` uses 90% of resolution.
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
#' df <- data.frame(x = c("A","B","C","D"), y = c(3, 5, 2, 6))
#' ggplot(df, aes(x, y)) +
#'   geom_sketch_col(fill_style = "hachure", seed = 1L) +
#'   theme_sketch()
geom_sketch_col <- function(mapping       = NULL,
                              data          = NULL,
                              stat          = "identity",
                              position      = "stack",
                              ...,
                              roughness     = NULL,
                              bowing        = 1,
                              n_passes      = 2L,
                              seed          = NULL,
                              fill_style    = NULL,
                              hachure_angle = 45,
                              hachure_gap   = NULL,
                              fill_weight   = 0.5,
                              width         = NULL,
                              corner_radius = 0,
                              na.rm         = FALSE,
                              show.legend   = NA,
                              inherit.aes   = TRUE) {
  if (!is.null(fill_style)) check_fill_style(fill_style)
  params <- list(
    bowing        = bowing,
    n_passes      = as.integer(n_passes),
    seed          = seed,
    hachure_angle = hachure_angle,
    hachure_gap   = hachure_gap,
    fill_weight   = fill_weight,
    width         = width,
    corner_radius = corner_radius,
    na.rm         = na.rm,
    ...
  )
  if (!is.null(roughness)) params$roughness <- roughness
  if (!is.null(fill_style)) params$fill_style <- fill_style
  ggplot2::layer(
    data        = data,
    mapping     = mapping,
    stat        = stat,
    geom        = GeomSketchCol,
    position    = position,
    show.legend = show.legend,
    inherit.aes = inherit.aes,
    params      = params
  )
}

# ---- GeomSketchChicklet -----------------------------------------------------
# Kept in this file (after GeomSketchCol) on purpose: it inherits GeomSketchCol,
# and the package has no Collate, so R/*.R loads alphabetically -- a separate
# geom-sketch-chicklet.R would sort *before* geom-sketch-col.R and fail to find
# its parent at load time.

#' @rdname geom_sketch_chicklet
#' @export
GeomSketchChicklet <- ggplot2::ggproto(
  "GeomSketchChicklet", GeomSketchCol,

  default_aes = ggplot2::aes(
    colour      = "black",
    fill        = "grey65",
    linewidth   = 0.5,
    linetype    = 1,
    alpha       = NA,
    roughness   = 1,
    fill_style  = "solid"
  ),

  parameters = function(self, extra = FALSE) {
    union(GeomSketchCol$parameters(), "segment_gap")
  },

  # Inset each stacked segment along y by `segment_gap` so the rounded pills read
  # as separate chicklets, then hand off to the parent's rounded-rect drawing.
  # `segment_gap` is a fraction of the panel's total drawn height, so every gap
  # is the same visual size regardless of segment value. Segments too short to
  # survive the inset are left flush (drawn full) rather than collapsed.
  draw_panel = function(data, panel_params, coord, ..., segment_gap = 0.02) {
    if (nrow(data) == 0L) return(nullGrob())

    if (segment_gap > 0) {
      rng <- diff(range(c(data$ymin, data$ymax)))
      d   <- segment_gap * rng / 2
      keep <- (data$ymax - data$ymin) > 2 * d
      data$ymin[keep] <- data$ymin[keep] + d
      data$ymax[keep] <- data$ymax[keep] - d
    }

    GeomSketchCol$draw_panel(data, panel_params, coord, ...)
  }
)

# ---- geom_sketch_chicklet ---------------------------------------------------

#' Sketchy chicklet chart
#'
#' Draws a stacked bar whose segments are separately rounded "chicklets" with a
#' small gap between them -- the hand-drawn take on `ggchicklet::geom_chicklet()`
#' (cf. `ggchicklet`). It is `geom_sketch_col()` with rounded corners on, a
#' `segment_gap` inset between stacked segments, and a solid fill by default. As
#' with `ggchicklet`, add [ggplot2::coord_flip()] for the classic horizontal
#' layout.
#'
#' @inheritParams geom_sketch_col
#' @param position Position adjustment. Default `"stack"`.
#' @param fill_style Fill style; see [geom_sketch_col()]. A mappable aesthetic:
#'   `NULL` (default) uses the geom default (`"solid"`) for the flat chicklet
#'   look; pass `"hachure"`, `"watercolor"`, etc. or map `aes(fill_style = )`.
#' @param corner_radius Corner rounding as a fraction \[0, 1\] of each
#'   half-side. Default `0.5`; `0` gives square segments.
#' @param segment_gap Gap between stacked segments, as a fraction of the panel's
#'   total drawn height. Default `0.02`; `0` stacks the pills flush.
#' @return A `ggplot2` layer object.
#' @family sketch-geoms
#' @export
#' @examples
#' library(ggplot2)
#' df <- expand.grid(week = factor(1:4), team = c("A", "B", "C"))
#' df$pct <- c(4, 3, 2, 5, 3, 4, 5, 2, 3, 3, 3, 4)
#' ggplot(df, aes(week, pct, fill = team)) +
#'   geom_sketch_chicklet(seed = 1L) +
#'   coord_flip() +
#'   theme_sketch()
geom_sketch_chicklet <- function(mapping       = NULL,
                                 data          = NULL,
                                 stat          = "identity",
                                 position      = "stack",
                                 ...,
                                 roughness     = NULL,
                                 bowing        = 1,
                                 n_passes      = 2L,
                                 seed          = NULL,
                                 fill_style    = NULL,
                                 hachure_angle = 45,
                                 hachure_gap   = NULL,
                                 fill_weight   = 0.5,
                                 width         = NULL,
                                 corner_radius = 0.5,
                                 segment_gap   = 0.02,
                                 na.rm         = FALSE,
                                 show.legend   = NA,
                                 inherit.aes   = TRUE) {
  if (!is.null(fill_style)) check_fill_style(fill_style)
  params <- list(
    bowing        = bowing,
    n_passes      = as.integer(n_passes),
    seed          = seed,
    hachure_angle = hachure_angle,
    hachure_gap   = hachure_gap,
    fill_weight   = fill_weight,
    width         = width,
    corner_radius = corner_radius,
    segment_gap   = segment_gap,
    na.rm         = na.rm,
    ...
  )
  if (!is.null(roughness)) params$roughness <- roughness
  if (!is.null(fill_style)) params$fill_style <- fill_style
  ggplot2::layer(
    data        = data,
    mapping     = mapping,
    stat        = stat,
    geom        = GeomSketchChicklet,
    position    = position,
    show.legend = show.legend,
    inherit.aes = inherit.aes,
    params      = params
  )
}

#' @rdname geom_sketch_col
#' @export
geom_sketch_bar <- function(mapping       = NULL,
                              data          = NULL,
                              stat          = "count",
                              position      = "stack",
                              ...,
                              roughness     = NULL,
                              bowing        = 1,
                              n_passes      = 2L,
                              seed          = NULL,
                              fill_style    = NULL,
                              hachure_angle = 45,
                              hachure_gap   = NULL,
                              fill_weight   = 0.5,
                              width         = NULL,
                              corner_radius = 0,
                              na.rm         = FALSE,
                              show.legend   = NA,
                              inherit.aes   = TRUE) {
  if (!is.null(fill_style)) check_fill_style(fill_style)
  params <- list(
    bowing        = bowing,
    n_passes      = as.integer(n_passes),
    seed          = seed,
    hachure_angle = hachure_angle,
    hachure_gap   = hachure_gap,
    fill_weight   = fill_weight,
    width         = width,
    corner_radius = corner_radius,
    na.rm         = na.rm,
    ...
  )
  if (!is.null(roughness)) params$roughness <- roughness
  if (!is.null(fill_style)) params$fill_style <- fill_style
  ggplot2::layer(
    data        = data,
    mapping     = mapping,
    stat        = stat,
    geom        = GeomSketchCol,
    position    = position,
    show.legend = show.legend,
    inherit.aes = inherit.aes,
    params      = params
  )
}
