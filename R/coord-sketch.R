# Layer 3 - coord_sketch() (v2)
# A drop-in coordinate system that roughens the whole frame, under ANY theme.
# Rather than reimplement gridline/axis layout (fragile across ggplot2 versions),
# it subclasses CoordCartesian and, at render time, swaps the relevant theme
# elements for their element_sketch_* counterparts, then defers to the parent
# method -- so all of ggplot2's positioning logic is reused and only the *drawing*
# of gridlines and ticks changes. This is the global, theme-independent companion
# to theme_sketch(rough_frame = TRUE) (which only acts inside theme_sketch).

# Child theme elements of a line-valued parent element.
#' @noRd
sketch_line_children <- function(name) {
  switch(name,
    panel.grid.major = c("panel.grid.major.x", "panel.grid.major.y"),
    panel.grid.minor = c("panel.grid.minor.x", "panel.grid.minor.y"),
    axis.ticks       = c("axis.ticks.x", "axis.ticks.y",
                         "axis.ticks.x.top", "axis.ticks.x.bottom",
                         "axis.ticks.y.left", "axis.ticks.y.right"),
    character(0L)
  )
}

# Replace a line-valued theme element (and any explicitly defined non-blank
# element_line children) with a roughened element_sketch_line, copying the
# resolved colour/linewidth/linetype/lineend so the frame keeps its look.
#' @noRd
sketchify_line_element <- function(theme, name, sk, seed) {
  cur <- tryCatch(ggplot2::calc_element(name, theme), error = function(e) NULL)
  if (!is.null(cur) && !inherits(cur, "element_blank") &&
      inherits(cur, "element_line")) {
    theme[[name]] <- element_sketch_line(
      colour    = cur$colour,
      linewidth = cur$linewidth,
      linetype  = cur$linetype,
      lineend   = cur$lineend,
      roughness = sk$roughness,
      bowing    = sk$bowing,
      n_passes  = sk$n_passes,
      seed      = seed
    )
  }

  children <- sketch_line_children(name)
  for (i in seq_along(children)) {
    ch  <- children[[i]]
    raw <- theme[[ch]]
    if (is.null(raw) || inherits(raw, "element_blank") ||
        !inherits(raw, "element_line")) {
      next
    }
    cur_ch <- tryCatch(ggplot2::calc_element(ch, theme), error = function(e) NULL)
    if (is.null(cur_ch) || inherits(cur_ch, "element_blank") ||
        !inherits(cur_ch, "element_line")) {
      next
    }
    theme[[ch]] <- element_sketch_line(
      colour    = cur_ch$colour,
      linewidth = cur_ch$linewidth,
      linetype  = cur_ch$linetype,
      lineend   = cur_ch$lineend,
      roughness = sk$roughness,
      bowing    = sk$bowing,
      n_passes  = sk$n_passes,
      seed      = seed_offset(seed, i * 17L)
    )
  }
  theme
}

#' @rdname coord_sketch
#' @format NULL
#' @usage NULL
#' @export
CoordSketch <- ggplot2::ggproto(
  "CoordSketch", ggplot2::CoordCartesian,

  render_bg = function(self, panel_params, theme) {
    if (isTRUE(self$sketch$grid)) {
      base <- resolve_seed(self$sketch$seed)
      theme <- sketchify_line_element(theme, "panel.grid.major", self$sketch,
                                      seed_offset(base, 11L))
      theme <- sketchify_line_element(theme, "panel.grid.minor", self$sketch,
                                      seed_offset(base, 29L))
    }
    ggplot2::ggproto_parent(ggplot2::CoordCartesian, self)$render_bg(
      panel_params, theme
    )
  },

  render_axis_h = function(self, panel_params, theme) {
    if (isTRUE(self$sketch$ticks)) {
      theme <- sketchify_line_element(theme, "axis.ticks", self$sketch,
                                      seed_offset(resolve_seed(self$sketch$seed),
                                                  101L))
    }
    ggplot2::ggproto_parent(ggplot2::CoordCartesian, self)$render_axis_h(
      panel_params, theme
    )
  },

  render_axis_v = function(self, panel_params, theme) {
    if (isTRUE(self$sketch$ticks)) {
      theme <- sketchify_line_element(theme, "axis.ticks", self$sketch,
                                      seed_offset(resolve_seed(self$sketch$seed),
                                                  211L))
    }
    ggplot2::ggproto_parent(ggplot2::CoordCartesian, self)$render_axis_v(
      panel_params, theme
    )
  }
)

#' A hand-drawn coordinate system
#'
#' A drop-in replacement for [ggplot2::coord_cartesian()] that draws the *frame*
#' hand-drawn: the panel gridlines and axis ticks are rendered as roughened
#' sketch grobs, so the frame matches the marks -- under any theme, not only
#' [theme_sketch()]. It reuses ggplot2's own gridline and axis layout and only
#' swaps how those elements are drawn, so limits, expansion, and clipping behave
#' exactly like `coord_cartesian()`.
#'
#' The panel *border* is a plot-level theme element (not part of the coordinate
#' system), so to roughen it as well, combine `coord_sketch()` with
#' `theme_sketch(rough_frame = TRUE)` or set
#' `panel.border = element_sketch_rect(...)`.
#'
#' @param xlim,ylim Limits for the x and y axes (as in
#'   [ggplot2::coord_cartesian()]).
#' @param expand If `TRUE` (default), add the standard expansion around the data.
#' @param default Is this the default coordinate system? Default `FALSE`.
#' @param clip Should drawing be clipped to the panel (`"on"`, default) or not
#'   (`"off"`)?
#' @param roughness,bowing,n_passes Sketch parameters for the frame. Gentle
#'   defaults suited to gridlines (`0.5`, `0.5`, `2`).
#' @param seed Integer seed for reproducible wobble. `NULL` uses
#'   `getOption("ggsketch.seed", 1L)`.
#' @param rough_grid,rough_ticks Roughen the gridlines / axis ticks? Both default
#'   `TRUE`; set one to `FALSE` to leave that element crisp.
#' @return A `ggproto` Coord object to add to a plot.
#' @family sketch-theme
#' @export
#' @examples
#' library(ggplot2)
#' # A rough frame under a plain (non-sketch) theme:
#' ggplot(mtcars, aes(wt, mpg)) +
#'   geom_sketch_point(seed = 1L) +
#'   coord_sketch(seed = 1L)
coord_sketch <- function(xlim        = NULL,
                         ylim        = NULL,
                         expand      = TRUE,
                         default     = FALSE,
                         clip        = "on",
                         roughness   = 0.5,
                         bowing      = 0.5,
                         n_passes    = 2L,
                         seed        = NULL,
                         rough_grid  = TRUE,
                         rough_ticks = TRUE) {
  ggplot2::ggproto(NULL, CoordSketch,
    limits  = list(x = xlim, y = ylim),
    expand  = expand,
    default = default,
    clip    = clip,
    sketch  = list(
      roughness = max(0, roughness),
      bowing    = max(0, bowing),
      n_passes  = as.integer(n_passes),
      seed      = seed,
      grid      = isTRUE(rough_grid),
      ticks     = isTRUE(rough_ticks)
    )
  )
}

# ---- coord_sketch_polar() ---------------------------------------------------

#' @rdname coord_sketch_polar
#' @format NULL
#' @usage NULL
#' @export
CoordSketchPolar <- ggplot2::ggproto(
  "CoordSketchPolar", ggplot2::CoordPolar,

  render_bg = function(self, panel_params, theme) {
    if (isTRUE(self$sketch$grid)) {
      base  <- resolve_seed(self$sketch$seed)
      theme <- sketchify_line_element(theme, "panel.grid.major", self$sketch,
                                      seed_offset(base, 11L))
      theme <- sketchify_line_element(theme, "panel.grid.minor", self$sketch,
                                      seed_offset(base, 29L))
    }
    ggplot2::ggproto_parent(ggplot2::CoordPolar, self)$render_bg(
      panel_params, theme
    )
  }
)

#' A hand-drawn polar coordinate system
#'
#' The polar companion to [coord_sketch()]: a drop-in replacement for
#' [ggplot2::coord_polar()] that draws the circular grid hand-drawn. The radial
#' and angular gridlines are rendered as roughened sketch grobs, so pie/rose
#' charts and circular bar plots get a frame that matches the marks -- under any
#' theme. It reuses all of ggplot2's polar layout and only swaps how the grid is
#' drawn.
#'
#' @param theta Variable mapped to angle (`"x"` or `"y"`). Default `"x"`.
#' @param start Offset of the starting point, in radians. Default 0.
#' @param direction `1` clockwise, `-1` anticlockwise. Default 1.
#' @param clip Should drawing be clipped to the panel (`"on"`, default) or not
#'   (`"off"`)?
#' @param roughness,bowing,n_passes Sketch parameters for the grid. Gentle
#'   defaults suited to gridlines (`0.5`, `0.5`, `2`).
#' @param seed Integer seed for reproducible wobble. `NULL` uses
#'   `getOption("ggsketch.seed", 1L)`.
#' @param rough_grid Roughen the gridlines? Default `TRUE`.
#' @return A `ggproto` Coord object to add to a plot.
#' @family sketch-theme
#' @export
#' @examples
#' library(ggplot2)
#' df <- data.frame(g = c("a", "b", "c", "d"), v = c(3, 5, 2, 4))
#' # A hand-drawn circular bar (rose) chart:
#' ggplot(df, aes(g, v, fill = g)) +
#'   geom_sketch_col(seed = 1L) +
#'   coord_sketch_polar(seed = 1L) +
#'   theme_sketch()
coord_sketch_polar <- function(theta      = "x",
                               start      = 0,
                               direction  = 1,
                               clip       = "on",
                               roughness  = 0.5,
                               bowing     = 0.5,
                               n_passes   = 2L,
                               seed       = NULL,
                               rough_grid = TRUE) {
  theta <- match.arg(theta, c("x", "y"))
  r     <- if (theta == "x") "y" else "x"
  ggplot2::ggproto(NULL, CoordSketchPolar,
    theta     = theta,
    r         = r,
    start     = start,
    direction = sign(direction),
    clip      = clip,
    sketch    = list(
      roughness = max(0, roughness),
      bowing    = max(0, bowing),
      n_passes  = as.integer(n_passes),
      seed      = seed,
      grid      = isTRUE(rough_grid)
    )
  )
}

# ---- coord_sketch_sf() ------------------------------------------------------
# coord_sf() draws its graticule with sf::st_as_grob() and only the colour,
# width and type of panel.grid.major, so a sketch line element there is never
# drawn. This coord draws the graticule through the element when it is a
# sketch line, and leaves everything else to coord_sf().

#' @rdname coord_sketch_sf
#' @format NULL
#' @usage NULL
#' @export
CoordSketchSf <- ggplot2::ggproto(
  "CoordSketchSf", ggplot2::CoordSf,

  render_bg = function(self, panel_params, theme) {
    if (isTRUE(self$sketch$grid)) {
      theme <- sketchify_line_element(theme, "panel.grid.major", self$sketch,
                                      seed_offset(resolve_seed(self$sketch$seed),
                                                  11L))
    }
    el <- ggplot2::calc_element("panel.grid.major", theme)
    lines <- graticule_lines(panel_params$graticule)
    if (!inherits(el, "element_sketch_line") || is.null(lines)) {
      return(ggplot2::ggproto_parent(ggplot2::CoordSf, self)$render_bg(
        panel_params, theme
      ))
    }
    grid::grobTree(
      ggplot2::element_render(theme, "panel.background"),
      ggplot2::element_render(theme, "panel.grid.major", x = lines$x,
                              y = lines$y, id.lengths = lines$lengths),
      name = grid::grobName(prefix = "grill")
    )
  },

  render_axis_h = function(self, panel_params, theme) {
    if (isTRUE(self$sketch$ticks)) {
      theme <- sketchify_line_element(theme, "axis.ticks", self$sketch,
                                      seed_offset(resolve_seed(self$sketch$seed),
                                                  101L))
    }
    ggplot2::ggproto_parent(ggplot2::CoordSf, self)$render_axis_h(
      panel_params, theme
    )
  },

  render_axis_v = function(self, panel_params, theme) {
    if (isTRUE(self$sketch$ticks)) {
      theme <- sketchify_line_element(theme, "axis.ticks", self$sketch,
                                      seed_offset(resolve_seed(self$sketch$seed),
                                                  211L))
    }
    ggplot2::ggproto_parent(ggplot2::CoordSf, self)$render_axis_v(
      panel_params, theme
    )
  }
)

#' The lines of a graticule, one run of vertices per line
#'
#' @param graticule The `graticule` of `coord_sf()`'s panel parameters, its
#'   geometry already rescaled to the panel.
#' @return A list of `x`, `y` and `lengths` (vertices per line), or `NULL` when
#'   there is no line to draw.
#' @noRd
graticule_lines <- function(graticule) {
  if (is.null(graticule) || !nrow(graticule)) return(NULL)
  geoms <- sf::st_geometry(graticule)
  runs <- lapply(seq_along(geoms), function(i) {
    xy <- sf::st_coordinates(geoms[[i]])
    if (!nrow(xy)) return(NULL)
    part <- xy[, grepl("^L", colnames(xy)), drop = FALSE]
    key <- paste(i, do.call(paste, as.data.frame(part)))
    data.frame(x = xy[, "X"], y = xy[, "Y"], key = key)
  })
  pts <- do.call(rbind, runs)
  if (is.null(pts)) return(NULL)
  lengths <- rle(pts$key)$lengths
  keep <- rep(lengths >= 2L, lengths)
  if (!any(keep)) return(NULL)
  list(x = pts$x[keep], y = pts$y[keep], lengths = lengths[lengths >= 2L])
}

#' A hand-drawn coordinate system for sf maps
#'
#' The sf companion to [coord_sketch()]: a drop-in replacement for
#' [ggplot2::coord_sf()] that draws the graticule (the lines of longitude and
#' latitude) and the axis ticks hand-drawn, under any theme. It projects and
#' lays out the map exactly as `coord_sf()` does and only swaps how those lines
#' are drawn.
#'
#' [geom_sketch_sf()] adds one of these by default, with `rough_grid` and
#' `rough_ticks` off: the graticule is then drawn hand-drawn only when the
#' theme's major grid lines are [element_sketch_line()]s, as under
#' `theme_sketch(rough_frame = TRUE)`, and crisp otherwise, as with
#' `coord_sf()`. A `coord_sf()` added to the plot replaces it, and draws a
#' crisp graticule under any theme; add `coord_sketch_sf()` instead to pick a
#' projection and keep the graticule hand-drawn.
#'
#' @param ... Arguments passed on to [ggplot2::coord_sf()], such as `crs`,
#'   `xlim`, `ylim`, `expand`, `datum`, `label_graticule`, `label_axes`,
#'   `default` and `clip`.
#' @param roughness,bowing,n_passes Sketch parameters for the graticule and
#'   ticks. Gentle defaults suited to gridlines (`0.5`, `0.5`, `2`).
#' @param seed Integer seed for reproducible wobble. `NULL` uses
#'   `getOption("ggsketch.seed", 1L)`.
#' @param rough_grid,rough_ticks Roughen the graticule / axis ticks under any
#'   theme? Both default `TRUE`. With `FALSE`, they are drawn as the theme
#'   draws its grid lines and ticks: hand-drawn when those are
#'   [element_sketch_line()]s, crisp otherwise.
#' @return A `ggproto` Coord object to add to a plot.
#' @family sketch-theme
#' @export
#' @examplesIf requireNamespace("sf", quietly = TRUE)
#' library(ggplot2)
#' nc <- sf::st_read(system.file("shape/nc.shp", package = "sf"), quiet = TRUE)
#' ggplot(nc) +
#'   geom_sketch_sf(fill = "grey85", seed = 1L) +
#'   coord_sketch_sf(crs = 32119, seed = 1L)
#'
#' # Under theme_sketch(rough_frame = TRUE) geom_sketch_sf()'s own coord
#' # draws the graticule hand-drawn too.
#' ggplot(nc) +
#'   geom_sketch_sf(fill = "grey85", seed = 1L) +
#'   theme_sketch(rough_frame = TRUE)
coord_sketch_sf <- function(...,
                            roughness   = 0.5,
                            bowing      = 0.5,
                            n_passes    = 2L,
                            seed        = NULL,
                            rough_grid  = TRUE,
                            rough_ticks = TRUE) {
  # coord_sf() checks and settles its own arguments, which differ between
  # ggplot2 versions; its fields then move onto this coord.
  fields <- as.list.environment(ggplot2::coord_sf(...), all.names = TRUE)
  fields$super <- NULL
  fields$sketch <- list(
    roughness = max(0, roughness),
    bowing    = max(0, bowing),
    n_passes  = as.integer(n_passes),
    seed      = seed,
    grid      = isTRUE(rough_grid),
    ticks     = isTRUE(rough_ticks)
  )
  do.call(ggplot2::ggproto, c(list(NULL, CoordSketchSf), fields))
}
