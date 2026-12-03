# Layer 3 - sketchy legend keys (P5-T5)
# Custom draw_key functions so legends match the hand-drawn body of each geom.
# Each returns a grid grob drawn in the key viewport (npc [0,1]); the Layer-2
# grobs convert npc -> inches inside that viewport via makeContent().

#' Sketchy legend keys
#'
#' `draw_key_*` functions used by the sketch geoms so their legends render with
#' the same hand-drawn character.  Not called directly; passed as the `draw_key`
#' field of a geom (see [ggplot2::draw_key]).
#'
#' @param data A single-row data frame of the key's aesthetics.
#' @param params The layer's parameter list (roughness, seed, fill_style, ...).
#' @param size Key size in mm (unused; kept for the draw_key contract).
#' @return A grid grob.
#' @name draw_key_sketch
#' @keywords internal
NULL

#' @rdname draw_key_sketch
#' @export
draw_key_sketch_path <- function(data, params, size) {
  sketch_path_grob(
    x         = c(0.1, 0.4, 0.6, 0.9),
    y         = c(0.5, 0.55, 0.45, 0.5),
    roughness = params[["roughness"]] %||% 1,
    bowing    = params[["bowing"]] %||% 1,
    n_passes  = params[["n_passes"]] %||% 2L,
    seed      = params[["seed"]] %||% 1L,
    gp        = outline_gpar(
      colour    = data[["colour"]] %||% "black",
      linewidth = data[["linewidth"]] %||% 0.5,
      linetype  = data[["linetype"]] %||% 1,
      alpha     = data[["alpha"]] %||% NA
    )
  )
}

#' @rdname draw_key_sketch
#' @export
draw_key_sketch_medium <- function(data, params, size) {
  medium <- data[["medium"]] %||% params[["medium"]] %||% "pen"
  if (!is.character(medium) || length(medium) != 1L ||
      !medium %in% sketch_media()) {
    medium <- "pen"
  }
  sketch_medium_grob(
    x         = c(0.1, 0.4, 0.6, 0.9),
    y         = c(0.5, 0.55, 0.45, 0.5),
    medium    = medium,
    colour    = data[["colour"]] %||% "black",
    linewidth = data[["linewidth"]] %||% 0.5,
    linetype  = data[["linetype"]] %||% 1,
    alpha     = data[["alpha"]] %||% NA,
    roughness = params[["roughness"]] %||% 1,
    bowing    = params[["bowing"]] %||% 1,
    n_passes  = params[["n_passes"]] %||% 2L,
    seed      = params[["seed"]] %||% 1L
  )
}

#' @rdname draw_key_sketch
#' @export
draw_key_sketch_point <- function(data, params, size) {
  rough <- data[["roughness"]]
  if (is.null(rough) || length(rough) == 0L || all(is.na(rough))) {
    rough <- params[["roughness"]] %||% 0.5
  }
  fs_val <- data[["fill_style"]]
  fs <- if (!is.null(fs_val) && length(fs_val) >= 1L && !is.na(fs_val[1L])) {
    as.character(fs_val[1L])
  } else {
    params[["fill_style"]] %||% "solid"
  }
  alpha_val <- data[["alpha"]]
  if (is.null(alpha_val) || length(alpha_val) == 0L) alpha_val <- NA
  col_val <- data[["colour"]]
  if (is.null(col_val) || length(col_val) == 0L) col_val <- "black"
  fill_val <- data[["fill"]]
  if (is.null(fill_val) || length(fill_val) == 0L) fill_val <- NA
  sketch_point_grob(
    x              = 0.5,
    y              = 0.5,
    size           = (data[["size"]] %||% 1.5) * 1.2,
    roughness      = rough,
    n_passes       = params[["n_passes"]] %||% 2L,
    seed           = params[["seed"]] %||% 1L,
    shape          = point_shape(data[["shape"]]),
    fill           = scales::alpha(fill_val, alpha_val),
    fill_style     = fs,
    hachure_angle  = params[["hachure_angle"]] %||% 45,
    hachure_gap    = params[["hachure_gap"]],
    fill_weight    = params[["fill_weight"]] %||% 0.5,
    fill_roughness = params[["fill_roughness"]],
    fill_seed      = params[["fill_seed"]],
    gp             = gpar(
      col     = scales::alpha(col_val, alpha_val),
      lwd     = (data[["stroke"]] %||% 0.5) * ggplot2::.pt,
      lineend = "round"
    )
  )
}

#' @rdname draw_key_sketch
#' @export
draw_key_sketch_icon <- function(data, params, size) {
  col_val <- data[["colour"]]
  if (is.null(col_val) || length(col_val) == 0L) col_val <- "black"
  fill_val <- data[["fill"]]
  if (is.null(fill_val) || length(fill_val) == 0L) fill_val <- NA
  alpha_val <- data[["alpha"]]
  if (is.null(alpha_val) || length(alpha_val) == 0L) alpha_val <- NA
  paint <- if (all(is.na(fill_val)) && !isFALSE(params[["filled"]])) col_val else fill_val
  fs_val <- data[["fill_style"]]
  fs <- if (!is.null(fs_val) && length(fs_val) >= 1L && !is.na(fs_val[1L])) {
    as.character(fs_val[1L])
  } else {
    params[["fill_style"]] %||% "solid"
  }
  # ggplot2 sizes the key from `size`, so it grows to fit the icon's box.
  sketch_icon_grob(
    x              = 0.5,
    y              = 0.5,
    icon           = data[["icon"]] %||% "person",
    size           = (data[["size"]] %||% 6) / 25.4,
    angle          = data[["angle"]] %||% 0,
    roughness      = data[["roughness"]] %||% 1,
    n_passes       = params[["n_passes"]] %||% 2L,
    seed           = params[["seed"]] %||% 1L,
    paint          = scales::alpha(paint, alpha_val),
    fill_style     = fs,
    hachure_angle  = params[["hachure_angle"]] %||% 45,
    hachure_gap    = params[["hachure_gap"]],
    fill_weight    = params[["fill_weight"]] %||% 0.5,
    fill_roughness = params[["fill_roughness"]],
    fill_seed      = params[["fill_seed"]],
    gp             = gpar(
      col = scales::alpha(col_val, alpha_val),
      lwd = (data[["stroke"]] %||% 0.5) * ggplot2::.pt
    )
  )
}

#' @rdname draw_key_sketch
#' @export
draw_key_sketch_polygon <- function(data, params, size) {
  fs_val <- data[["fill_style"]]
  fs <- if (!is.null(fs_val) && length(fs_val) >= 1L && !is.na(fs_val[1L])) {
    as.character(fs_val[1L])
  } else {
    params[["fill_style"]] %||% "hachure"
  }
  if (!fs %in% sketch_fill_styles()) fs <- "hachure"
  fill_val <- data[["fill"]]
  has_fill <- !is.null(fill_val) && length(fill_val) > 0L && !all(is.na(fill_val))
  alpha_val <- data[["alpha"]]
  if (is.null(alpha_val) || length(alpha_val) == 0L) alpha_val <- NA
  key_gap  <- if (fs %in% c("dots", "stipple")) {
    0.09
  } else if (fs %in% c("dashed", "cross_hatch", "zigzag", "zigzag_line",
                       "scribble", "pencil_shade")) {
    0.14
  } else {
    0.22
  }
  sketch_polygon_grob(
    x             = c(0.12, 0.88, 0.88, 0.12),
    y             = c(0.12, 0.12, 0.88, 0.88),
    roughness     = params[["roughness"]] %||% 1,
    bowing        = params[["bowing"]] %||% 1,
    n_passes      = params[["n_passes"]] %||% 2L,
    seed          = params[["seed"]] %||% 1L,
    fill_style    = if (has_fill) fs else "solid",
    hachure_angle = params[["hachure_angle"]] %||% 45,
    hachure_gap   = key_gap,
    fill_weight   = params[["fill_weight"]] %||% 0.5,
    fill_gp       = gpar(
      col = scales::alpha(if (has_fill) fill_val else "grey65", alpha_val),
      lineend = "round"
    ),
    outline_gp    = outline_gpar(
      colour    = data[["colour"]] %||% "black",
      linewidth = data[["linewidth"]] %||% 0.5,
      linetype  = data[["linetype"]] %||% 1,
      alpha     = alpha_val
    )
  )
}

#' @rdname draw_key_sketch
#' @export
draw_key_sketch_boxplot <- function(data, params, size) {
  fs_val <- data[["fill_style"]]
  fs <- if (!is.null(fs_val) && length(fs_val) >= 1L && !is.na(fs_val[1L])) {
    as.character(fs_val[1L])
  } else {
    params[["fill_style"]] %||% "solid"
  }
  if (!fs %in% sketch_fill_styles()) fs <- "solid"

  fill_val <- data[["fill"]]
  has_fill <- !is.null(fill_val) && !all(is.na(fill_val))
  key_gap  <- if (fs %in% c("dots", "stipple")) {
    0.09
  } else if (fs %in% c("dashed", "cross_hatch", "zigzag", "zigzag_line",
                       "scribble", "pencil_shade")) {
    0.14
  } else {
    0.22
  }

  rough    <- params[["roughness"]] %||% 0.8
  bowing   <- params[["bowing"]] %||% 1
  n_passes <- params[["n_passes"]] %||% 2L
  seed     <- resolve_seed(params[["seed"]] %||% 1L)
  colour   <- data[["colour"]] %||% "grey20"
  lw       <- data[["linewidth"]] %||% 0.5
  lty      <- data[["linetype"]] %||% 1
  alpha    <- data[["alpha"]]

  whisker_gp <- outline_gpar(
    colour    = colour,
    linewidth = lw,
    linetype  = lty,
    alpha     = alpha
  )
  median_gp <- outline_gpar(
    colour    = colour,
    linewidth = lw * 1.6,
    linetype  = lty,
    alpha     = alpha
  )

  lower_whisker <- sketch_path_grob(
    x         = c(0.5, 0.5),
    y         = c(0.1, 0.25),
    roughness = rough,
    bowing    = bowing * 0.5,
    n_passes  = n_passes,
    seed      = seed_offset(seed, 1L),
    gp        = whisker_gp
  )
  upper_whisker <- sketch_path_grob(
    x         = c(0.5, 0.5),
    y         = c(0.75, 0.9),
    roughness = rough,
    bowing    = bowing * 0.5,
    n_passes  = n_passes,
    seed      = seed_offset(seed, 2L),
    gp        = whisker_gp
  )
  box <- sketch_polygon_grob(
    x              = c(0.15, 0.85, 0.85, 0.15),
    y              = c(0.25, 0.25, 0.75, 0.75),
    roughness      = rough,
    bowing         = bowing,
    n_passes       = n_passes,
    seed           = seed_offset(seed, 3L),
    fill_style     = fs,
    hachure_angle  = params[["hachure_angle"]] %||% 45,
    hachure_gap    = key_gap,
    fill_weight    = params[["fill_weight"]] %||% 0.5,
    fill_roughness = params[["fill_roughness"]],
    fill_seed      = params[["fill_seed"]],
    fill_gp        = gpar(
      col     = if (has_fill) scales::alpha(fill_val, alpha %||% NA) else NA,
      lineend = "round"
    ),
    outline_gp     = whisker_gp
  )
  median_line <- sketch_path_grob(
    x         = c(0.15, 0.85),
    y         = c(0.5, 0.5),
    roughness = rough,
    bowing    = bowing * 0.2,
    n_passes  = n_passes,
    seed      = seed_offset(seed, 4L),
    gp        = median_gp
  )

  grid::grobTree(lower_whisker, upper_whisker, box, median_line)
}
