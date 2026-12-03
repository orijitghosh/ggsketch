# Layer 3 - geom_sketch_polygon() (P4-T1)
# Concave-safe hachure fill + rough outline. Exercises the AET scan-line fill
# (P1-T7) on arbitrary polygons via sketch_polygon_grob().

# ---- shared panel-batching helpers ------------------------------------------

#' Check whether layer data carries ggiraph interactive aesthetics
#' @noRd
has_interactive_cols <- function(data) {
  any(c("data_id", "tooltip", "onclick", "hover_css", "selected_css",
        "tooltip_fill", "hover_nearest") %in% names(data))
}

#' Check whether at least two transformed polygons have strictly overlapping bboxes
#' @noRd
has_polygon_overlap <- function(polys) {
  n <- length(polys)
  if (n < 2L) return(FALSE)
  x0 <- vapply(polys, function(p) suppressWarnings(min(p$x, na.rm = TRUE)), numeric(1L))
  x1 <- vapply(polys, function(p) suppressWarnings(max(p$x, na.rm = TRUE)), numeric(1L))
  y0 <- vapply(polys, function(p) suppressWarnings(min(p$y, na.rm = TRUE)), numeric(1L))
  y1 <- vapply(polys, function(p) suppressWarnings(max(p$y, na.rm = TRUE)), numeric(1L))
  ok <- is.finite(x0) & is.finite(x1) & is.finite(y0) & is.finite(y1)
  if (sum(ok) < 2L) return(FALSE)
  x0 <- x0[ok]; x1 <- x1[ok]; y0 <- y0[ok]; y1 <- y1[ok]
  m  <- length(x0)
  for (i in seq_len(m - 1L)) {
    j <- seq.int(i + 1L, m)
    if (any(pmin(x1[i], x1[j]) > pmax(x0[i], x0[j]) &
            pmin(y1[i], y1[j]) > pmax(y0[i], y0[j]))) {
      return(TRUE)
    }
  }
  FALSE
}

#' Build a single multi-group watercolour SketchPolygonGrob from transformed polygons
#' @noRd
batch_watercolor_polygons <- function(polys, firsts, sp,
                                      roughness_vec     = NULL,
                                      hachure_angle     = 45,
                                      hachure_gap       = NULL,
                                      fill_weight       = 0.5,
                                      fill_roughness    = NULL,
                                      fill_seed         = NULL,
                                      out_cols_override = NULL) {
  n_g <- length(polys)
  xs  <- unlist(lapply(polys, `[[`, "x"), use.names = FALSE)
  ys  <- unlist(lapply(polys, `[[`, "y"), use.names = FALSE)
  ids <- rep(seq_len(n_g), vapply(polys, function(p) length(p$x), integer(1L)))

  fill_cols <- vapply(firsts, function(r) {
    as.character(scales::alpha(r$fill %||% NA, r$alpha %||% NA))[1L]
  }, character(1L))
  out_cols <- if (!is.null(out_cols_override)) {
    out_cols_override
  } else {
    vapply(firsts, function(r) {
      as.character(scales::alpha(r$colour %||% NA, r$alpha %||% NA))[1L]
    }, character(1L))
  }
  lwds <- vapply(firsts, function(r) {
    as.numeric((r$linewidth %||% 0.5) * ggplot2::.pt)[1L]
  }, numeric(1L))
  ltys <- lapply(firsts, function(r) r$linetype %||% 1)
  ltys <- if (all(vapply(ltys, is.numeric, logical(1L)))) {
    unlist(ltys, use.names = FALSE)
  } else {
    vapply(ltys, function(v) as.character(v)[1L], character(1L))
  }

  sketch_polygon_grob(
    x              = xs,
    y              = ys,
    id             = ids,
    roughness      = roughness_vec %||% sp$roughness,
    bowing         = sp$bowing,
    n_passes       = sp$n_passes,
    seed           = sp$seed,
    fill_style     = "watercolor",
    hachure_angle  = hachure_angle,
    hachure_gap    = hachure_gap,
    fill_weight    = fill_weight,
    fill_roughness = fill_roughness,
    fill_seed      = fill_seed,
    fill_gp        = gpar(col = fill_cols, lineend = "round"),
    outline_gp     = gpar(
      col      = out_cols,
      lwd      = lwds,
      lty      = ltys,
      lineend  = "round",
      linejoin = "round"
    )
  )
}

# ---- GeomSketchPolygon ------------------------------------------------------

#' @rdname geom_sketch_polygon
#' @export
GeomSketchPolygon <- ggplot2::ggproto(
  "GeomSketchPolygon", ggplot2::Geom,

  required_aes = c("x", "y"),

  default_aes = ggplot2::aes(
    colour     = "black",
    fill       = "grey65",
    linewidth  = 0.5,
    linetype   = 1,
    alpha      = NA,
    fill_style = "hachure"
  ),

  draw_key = draw_key_sketch_polygon,

  parameters = function(self, extra = FALSE) {
    c("roughness", "bowing", "n_passes", "seed",
      "hachure_angle", "hachure_gap", "fill_weight", "fill_roughness", "fill_seed", "na.rm")
  },

  draw_panel = function(self, data, panel_params, coord,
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
                         ...) {
    if (nrow(data) == 0L) return(nullGrob())
    if (has_interactive_cols(data)) {
      return(ggplot2::ggproto_parent(ggplot2::Geom, self)$draw_panel(
        data, panel_params, coord,
        roughness = roughness, bowing = bowing, n_passes = n_passes,
        seed = seed, fill_style = fill_style, hachure_angle = hachure_angle,
        hachure_gap = hachure_gap, fill_weight = fill_weight,
        fill_roughness = fill_roughness, fill_seed = fill_seed, ...
      ))
    }

    grp_f  <- factor(data$group, levels = unique(data$group))
    groups <- split(data, grp_f)
    fs_vec <- vapply(groups, function(d) {
      resolve_row_fill_style(d$fill_style, fill_style %||% "hachure")[1L]
    }, character(1L))
    valid  <- vapply(groups, function(d) nrow(d) >= 3L, logical(1L))
    wc_idx <- which(valid & fs_vec == "watercolor")

    if (length(wc_idx) < 2L || length(wc_idx) != length(groups)) {
      return(ggplot2::ggproto_parent(ggplot2::Geom, self)$draw_panel(
        data, panel_params, coord,
        roughness = roughness, bowing = bowing, n_passes = n_passes,
        seed = seed, fill_style = fill_style, hachure_angle = hachure_angle,
        hachure_gap = hachure_gap, fill_weight = fill_weight,
        fill_roughness = fill_roughness, fill_seed = fill_seed, ...
      ))
    }

    sp <- resolve_sketch_params(roughness, bowing, n_passes, seed)
    wc_polys  <- lapply(groups[wc_idx], function(d) coord$transform(d, panel_params))
    wc_firsts <- lapply(groups[wc_idx], function(d) d[1L, , drop = FALSE])
    batch_watercolor_polygons(
      wc_polys, wc_firsts, sp,
      hachure_angle  = hachure_angle,
      hachure_gap    = hachure_gap,
      fill_weight    = fill_weight,
      fill_roughness = fill_roughness,
      fill_seed      = fill_seed
    )
  },

  draw_group = function(data, panel_params, coord,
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
                         ...) {
    n <- nrow(data)
    if (n < 3L) return(nullGrob())

    coords <- coord$transform(data, panel_params)
    sp     <- resolve_sketch_params(roughness, bowing, n_passes, seed)

    first    <- data[1L, , drop = FALSE]
    fs       <- resolve_row_fill_style(first$fill_style, fill_style %||% "hachure")[1L]
    fill_col <- scales::alpha(first$fill, first$alpha)
    out_col  <- scales::alpha(first$colour, first$alpha)

    sketch_polygon_grob(
      x             = coords$x,
      y             = coords$y,
      roughness     = sp$roughness,
      bowing        = sp$bowing,
      n_passes      = sp$n_passes,
      seed          = sp$seed,
      fill_style    = fs,
      hachure_angle = hachure_angle,
      hachure_gap    = hachure_gap,
      fill_weight    = fill_weight,
      fill_roughness = fill_roughness,
      fill_seed      = fill_seed,
      fill_gp        = gpar(col = fill_col, lineend = "round"),
      outline_gp    = gpar(
        col = out_col,
        lwd = first$linewidth * ggplot2::.pt,
        lty = first$linetype,
        lineend = "round",
        linejoin = "round"
      )
    )
  }
)

# ---- geom_sketch_polygon ----------------------------------------------------

#' Sketchy polygon geom
#'
#' Draws closed polygons with a hand-drawn roughened outline and a hachure /
#' cross-hatch / zigzag / dots / dashed / solid fill.  Concave polygons are
#' filled correctly via the Active-Edge-Table scan-line algorithm.  Equivalent
#' to [ggplot2::geom_polygon()] with a sketch aesthetic.
#'
#' @param mapping Set of aesthetic mappings created by [ggplot2::aes()].
#' @param data Data to display.
#' @param stat Statistical transformation. Default `"identity"`.
#' @param position Position adjustment. Default `"identity"`.
#' @param roughness Non-negative roughness (0 = straight). Default 1.
#' @param bowing Non-negative bowing multiplier. Default 1.
#' @param n_passes Number of stroke passes. Default 2.
#' @param seed Integer seed. `NULL` uses `getOption("ggsketch.seed", 1L)`.
#' @param fill_style Fill pattern: one of `"hachure"`, `"cross_hatch"`,
#'   `"zigzag"`, `"zigzag_line"`, `"scribble"`, `"dots"`, `"dashed"`,
#'   `"stipple"`, `"pencil_shade"`, `"solid"`, or `"watercolor"`. A mappable
#'   aesthetic: `NULL` (default) uses the geom default (`"hachure"`), or map it
#'   per polygon with `aes(fill_style = )` (see [scale_fill_style_discrete()]).
#' @param hachure_angle Fill line angle in degrees. Default 45.
#' @param hachure_gap Fill line gap in device inches (`NULL` = 15% of the
#'   polygon's smaller drawn extent, clamped to \[0.04, 0.15\] inches).
#'   Very fine fills are thinned to `getOption("ggsketch.max_strokes")`
#'   strokes; see [ggsketch-package].
#' @param fill_weight Stroke weight for fill lines. Default 0.5.
#' @param na.rm Remove missing values silently? Default `FALSE`.
#' @param show.legend Logical; include in legend?
#' @param inherit.aes Override default aesthetics?
#' @param ... Other arguments passed on to the layer. These include
#'   `fill_roughness`, the roughness of the fill strokes (`NULL`, the default,
#'   ties it to the outline as `roughness * 0.5`), and `fill_seed`, the seed
#'   of the fill (`NULL` derives it from `seed`; set an integer to reshuffle
#'   the fill without moving the outline).
#' @return A `ggplot2` layer object.
#' @family sketch-geoms
#' @export
#' @examples
#' library(ggplot2)
#' tri <- data.frame(x = c(0, 1, 0.5), y = c(0, 0, 1))
#' ggplot(tri, aes(x, y)) +
#'   geom_sketch_polygon(fill = "skyblue", seed = 1L) +
#'   theme_sketch()
geom_sketch_polygon <- function(mapping       = NULL,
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
    roughness     = roughness,
    bowing        = bowing,
    n_passes      = as.integer(n_passes),
    seed          = seed,
    hachure_angle = hachure_angle,
    hachure_gap   = hachure_gap,
    fill_weight   = fill_weight,
    na.rm         = na.rm,
    ...
  )
  if (!is.null(fill_style)) params$fill_style <- fill_style
  ggplot2::layer(
    data        = data,
    mapping     = mapping,
    stat        = stat,
    geom        = GeomSketchPolygon,
    position    = position,
    show.legend = show.legend,
    inherit.aes = inherit.aes,
    params      = params
  )
}
