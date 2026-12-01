# Layer 3 - geom_sketch_density() (P4-T3)
# A kernel-density curve drawn as a sketchy filled area. Reuses GeomSketchArea
# for the default pen path; when a non-pen `medium` is requested, draws the
# filled polygon interior plus the upper density curve in that medium.

# ---- GeomSketchDensity ------------------------------------------------------

#' @rdname geom_sketch_density
#' @export
GeomSketchDensity <- ggplot2::ggproto(
  "GeomSketchDensity", GeomSketchArea,

  optional_aes = "medium",

  parameters = function(self, extra = FALSE) {
    c("roughness", "bowing", "n_passes", "seed",
      "fill_style", "hachure_angle", "hachure_gap", "fill_weight",
      "fill_roughness", "fill_seed", "medium", "na.rm")
  },

  draw_group = function(data, panel_params, coord,
                         roughness      = 1,
                         bowing         = 1,
                         n_passes       = 2L,
                         seed           = NULL,
                         fill_style     = "hachure",
                         hachure_angle  = 45,
                         hachure_gap    = NULL,
                         fill_weight    = 0.5,
                         fill_roughness = NULL,
                         fill_seed      = NULL,
                         medium         = "pen",
                         ...) {
    if (nrow(data) < 2L) return(nullGrob())

    first <- data[1L, , drop = FALSE]
    med   <- if (!is.null(first$medium)) as.character(first$medium) else medium
    check_medium(med)

    if (identical(med, "pen")) {
      return(GeomSketchArea$draw_group(
        data, panel_params, coord,
        roughness = roughness, bowing = bowing, n_passes = n_passes,
        seed = seed, fill_style = fill_style, hachure_angle = hachure_angle,
        hachure_gap = hachure_gap, fill_weight = fill_weight,
        fill_roughness = fill_roughness, fill_seed = fill_seed, ...
      ))
    }

    data <- data[order(data$x), , drop = FALSE]
    sp   <- resolve_sketch_params(roughness, bowing, n_passes, seed)
    poly <- data.frame(
      x = c(data$x, rev(data$x)),
      y = c(data$ymax, rev(data$ymin))
    )
    coords   <- coord$transform(poly, panel_params)
    fill_col <- scales::alpha(first$fill, first$alpha)

    fill_grob <- sketch_polygon_grob(
      x              = coords$x,
      y              = coords$y,
      roughness      = sp$roughness,
      bowing         = sp$bowing,
      n_passes       = sp$n_passes,
      seed           = sp$seed,
      fill_style     = fill_style,
      hachure_angle  = hachure_angle,
      hachure_gap    = hachure_gap,
      fill_weight    = fill_weight,
      fill_roughness = fill_roughness,
      fill_seed      = fill_seed,
      fill_gp        = gpar(col = fill_col, lineend = "round"),
      outline_gp     = gpar(col = NA)
    )

    curve   <- coord$transform(data.frame(x = data$x, y = data$ymax), panel_params)
    out_col <- if (is.na(first$colour)) "black" else first$colour
    line_grob <- sketch_medium_grob(
      x         = curve$x,
      y         = curve$y,
      medium    = med,
      colour    = out_col,
      linewidth = first$linewidth,
      linetype  = first$linetype,
      alpha     = first$alpha,
      roughness = sp$roughness,
      bowing    = sp$bowing,
      n_passes  = sp$n_passes,
      seed      = sp$seed
    )

    grid::gList(fill_grob, line_grob)
  }
)

#' Sketchy density geom
#'
#' Draws a kernel density estimate as a hand-drawn filled area - the sketch
#' analogue of [ggplot2::geom_density()].  Drawing is delegated to
#' `GeomSketchDensity` (a thin subclass of [GeomSketchArea]); the kernel
#' density is computed by [ggplot2::stat_density()].
#'
#' @inheritParams geom_sketch_ribbon
#' @param outline.type Kept for signature parity with [ggplot2::geom_density()];
#'   ignored (the rough outline always traces the full band).
#' @param medium Drawing medium for the density curve outline: one of
#'   [sketch_media()]. `NULL` (default) uses `"pen"`, matching
#'   [GeomSketchArea]; any other medium draws the upper density curve through
#'   the variable-width stroke engine while preserving the polygon fill.
#' @return A `ggplot2` layer (a `LayerInstance` object) that can be added to a
#'   plot with `+`.
#' @family sketch-geoms
#' @export
#' @examples
#' library(ggplot2)
#' ggplot(faithful, aes(eruptions)) +
#'   geom_sketch_density(fill = "khaki", seed = 1L) +
#'   theme_sketch()
geom_sketch_density <- function(mapping       = NULL,
                                 data          = NULL,
                                 stat          = "density",
                                 position      = "identity",
                                 ...,
                                 roughness     = 1,
                                 bowing        = 1,
                                 n_passes      = 2L,
                                 seed          = NULL,
                                 fill_style    = "hachure",
                                 hachure_angle = 45,
                                 hachure_gap   = NULL,
                                 fill_weight   = 0.5,
                                 outline.type  = "full",
                                 medium        = NULL,
                                 na.rm         = FALSE,
                                 show.legend   = NA,
                                 inherit.aes   = TRUE) {
  params <- list(
    roughness     = roughness,
    bowing        = bowing,
    n_passes      = as.integer(n_passes),
    seed          = seed,
    fill_style    = fill_style,
    hachure_angle = hachure_angle,
    hachure_gap   = hachure_gap,
    fill_weight   = fill_weight,
    na.rm         = na.rm,
    ...
  )
  if (!is.null(medium)) params$medium <- medium
  ggplot2::layer(
    data        = data,
    mapping     = mapping,
    stat        = stat,
    geom        = GeomSketchDensity,
    position    = position,
    show.legend = show.legend,
    inherit.aes = inherit.aes,
    params      = params
  )
}
