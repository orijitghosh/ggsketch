# Layer 3 - interactive sketch geoms for ggiraph.
# Each geom draws exactly as its sketch geom does; on ggiraph's svg device the
# strokes it draws carry the layer's tooltips, data ids and click actions.
# Kept in a file that sorts after the geom files: its ggprotos inherit from
# the sketch geoms' ggprotos.

# ggiraph's interactive aesthetics.
ipar_names <- c("data_id", "tooltip", "onclick", "hover_css", "selected_css",
                "tooltip_fill", "hover_nearest")

# ---- Layer constructors -----------------------------------------------------

#' Interactive sketch geoms for ggiraph
#'
#' Versions of the sketch geoms that take \pkg{ggiraph}'s interactive
#' aesthetics, such as `tooltip`, `data_id` and `onclick`: points
#' ([geom_sketch_point()]), bars ([geom_sketch_col()], [geom_sketch_bar()],
#' [geom_sketch_histogram()]), rectangles and tiles ([geom_sketch_rect()],
#' [geom_sketch_tile()]), shapes and areas ([geom_sketch_polygon()],
#' [geom_sketch_area()], [geom_sketch_ribbon()]), lines ([geom_sketch_line()],
#' [geom_sketch_path()], [geom_sketch_step()], [geom_sketch_segment()]),
#' [geom_sketch_boxplot()], [geom_sketch_text()], icons
#' ([geom_sketch_icon()]), waffles ([geom_sketch_waffle()]) and maps
#' ([geom_sketch_sf()]). Render the plot with [ggiraph::girafe()] to get an
#' interactive SVG in which every stroke of a bar, point, icon, line, box,
#' label or map feature shows its tooltip and highlights together on hover.
#'
#' The layers draw as their sketch geoms do. Like any discrete aesthetic, a
#' discrete `tooltip` or `data_id` splits the data into groups, so map one
#' that matches the groups the plot already has (the `fill` of a stacked bar,
#' say). A line, area or box takes the values of its group's first row; a bar,
#' rectangle, segment, point, icon or label takes its own, and a waffle's
#' cells take their category's first row.
#'
#' On ggiraph's SVG device each filled shape, point, icon and box also gets
#' an invisible area under its strokes, so the pointer reaches the tooltip
#' anywhere inside a hatched bar or an icon's box, not only on the lines. Each
#' line gets an invisible band about an eighth of an inch wide along it, so a
#' thin, wobbly stroke is easy to hover. ggiraph's hover and selection styles
#' colour the strokes; set them with [ggiraph::opts_hover()] and
#' [ggiraph::opts_selection()] in `girafe(options = )`.
#'
#' @param ... Arguments passed on to the matching sketch geom, plus
#'   ggiraph's interactive aesthetics: `tooltip`, `data_id`, `onclick`,
#'   `hover_css`, `selected_css`, `tooltip_fill` and `hover_nearest`. Map them
#'   in `aes()` (`aes(tooltip = name)`) or set them as constants
#'   (`tooltip = "A"`). See [ggiraph::interactive_parameters].
#' @return A layer, as from the matching sketch geom (for
#'   `geom_sketch_sf_interactive()`, the layer and a default
#'   [ggplot2::coord_sf()]).
#' @family sketch-geoms
#' @export
#' @examplesIf requireNamespace("ggiraph", quietly = TRUE)
#' library(ggplot2)
#' df <- data.frame(item = c("pens", "paper", "ink"), sold = c(12, 30, 7))
#' p <- ggplot(df, aes(item, sold)) +
#'   geom_sketch_col_interactive(
#'     aes(tooltip = paste(item, sold, sep = ": "), data_id = item),
#'     seed = 1L
#'   ) +
#'   theme_sketch()
#' ggiraph::girafe(ggobj = p)
#'
#' cars <- ggplot(mtcars, aes(wt, mpg)) +
#'   geom_sketch_point_interactive(
#'     aes(tooltip = rownames(mtcars), data_id = rownames(mtcars)),
#'     size = 3, seed = 1L
#'   )
#' ggiraph::girafe(ggobj = cars)
#'
#' trend <- ggplot(economics_long, aes(date, value01, colour = variable)) +
#'   geom_sketch_line_interactive(
#'     aes(tooltip = variable, data_id = variable),
#'     seed = 1L
#'   )
#' ggiraph::girafe(ggobj = trend)
geom_sketch_point_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_point, GeomSketchPointInteractive, ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_col_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_col, GeomSketchColInteractive, ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_bar_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_bar, GeomSketchColInteractive, ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_polygon_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_polygon, GeomSketchPolygonInteractive,
                           ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_sf_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_sf, GeomSketchSfInteractive, ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_histogram_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_histogram, GeomSketchColInteractive, ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_rect_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_rect, GeomSketchRectInteractive, ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_tile_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_tile, GeomSketchTileInteractive, ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_area_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_area, GeomSketchAreaInteractive, ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_ribbon_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_ribbon, GeomSketchRibbonInteractive, ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_line_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_line, GeomSketchLineInteractive, ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_path_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_path, GeomSketchPathInteractive, ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_step_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_step, GeomSketchStepInteractive, ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_segment_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_segment, GeomSketchSegmentInteractive,
                           ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_boxplot_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_boxplot, GeomSketchBoxplotInteractive,
                           ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_text_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_text, GeomSketchTextInteractive, ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_icon_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_icon, GeomSketchIconInteractive, ...)
}

#' @rdname geom_sketch_point_interactive
#' @export
geom_sketch_waffle_interactive <- function(...) {
  sketch_interactive_layer(geom_sketch_waffle, GeomSketchWaffleInteractive,
                           ...)
}

#' Build an interactive sketch layer
#'
#' Calls the sketch layer function without ggiraph's aesthetics, so it neither
#' warns about them nor drops them, then gives the layer the interactive geom
#' and puts the aesthetics back: mapped ones in its mapping, constants in its
#' fixed aesthetics.
#' @param layer_fun A sketch layer function, such as `geom_sketch_point`.
#' @param geom The interactive ggproto for it.
#' @param ... The user's arguments.
#' @noRd
sketch_interactive_layer <- function(layer_fun, geom, ...,
                                     call = rlang::caller_env()) {
  rlang::check_installed("ggiraph", "to draw interactive sketch layers.",
                         call = call)
  args <- rlang::list2(...)

  mapped <- NULL
  is_mapping <- vapply(args, inherits, logical(1L), what = "uneval")
  if (any(is_mapping)) {
    i <- which(is_mapping)[1L]
    mapping <- args[[i]]
    mapped <- mapping[intersect(names(mapping), ipar_names)]
    args[[i]] <- mapping[setdiff(names(mapping), ipar_names)]
  }
  set <- rlang::names2(args) %in% ipar_names
  constants <- args[set]
  args <- args[!set]

  interactive <- function(layer) {
    if (!inherits(layer, "LayerInstance")) return(layer)
    layer$geom <- geom
    if (length(mapped)) layer$mapping[names(mapped)] <- mapped
    if (length(constants)) layer$aes_params[names(constants)] <- constants
    layer
  }
  out <- do.call(layer_fun, args)
  if (inherits(out, "LayerInstance")) return(interactive(out))
  out[] <- lapply(out, interactive)
  out
}

# ---- Interactive ggprotos ---------------------------------------------------

#' @rdname geom_sketch_point_interactive
#' @format NULL
#' @usage NULL
#' @export
GeomSketchPointInteractive <- ggplot2::ggproto(
  "GeomSketchPointInteractive", GeomSketchPoint,

  optional_aes = ipar_names,

  draw_group = function(self, data, panel_params, coord, ...) {
    grob <- ggplot2::ggproto_parent(GeomSketchPoint, self)$draw_group(
      data, panel_params, coord, ...
    )
    tag_interactive(grob, data)
  }
)

#' @rdname geom_sketch_point_interactive
#' @format NULL
#' @usage NULL
#' @export
GeomSketchColInteractive <- ggplot2::ggproto(
  "GeomSketchColInteractive", GeomSketchCol,

  optional_aes = ipar_names,

  # One grob per bar, in the rows' order.
  draw_panel = function(self, data, panel_params, coord, ...) {
    grobs <- ggplot2::ggproto_parent(GeomSketchCol, self)$draw_panel(
      data, panel_params, coord, ...
    )
    tag_rows(grobs, data)
  }
)

#' @rdname geom_sketch_point_interactive
#' @format NULL
#' @usage NULL
#' @export
GeomSketchRectInteractive <- ggplot2::ggproto(
  "GeomSketchRectInteractive", GeomSketchRect,

  optional_aes = ipar_names,

  # One grob per rectangle, in the rows' order.
  draw_panel = function(self, data, panel_params, coord, ...) {
    grobs <- ggplot2::ggproto_parent(GeomSketchRect, self)$draw_panel(
      data, panel_params, coord, ...
    )
    tag_rows(grobs, data)
  }
)

#' @rdname geom_sketch_point_interactive
#' @format NULL
#' @usage NULL
#' @export
GeomSketchTileInteractive <- ggplot2::ggproto(
  "GeomSketchTileInteractive", GeomSketchTile,

  optional_aes = ipar_names,

  draw_panel = function(self, data, panel_params, coord, ...) {
    grobs <- ggplot2::ggproto_parent(GeomSketchTile, self)$draw_panel(
      data, panel_params, coord, ...
    )
    tag_rows(grobs, data)
  }
)

#' @rdname geom_sketch_point_interactive
#' @format NULL
#' @usage NULL
#' @export
GeomSketchPolygonInteractive <- ggplot2::ggproto(
  "GeomSketchPolygonInteractive", GeomSketchPolygon,

  optional_aes = ipar_names,

  draw_group = function(self, data, panel_params, coord, ...) {
    grob <- ggplot2::ggproto_parent(GeomSketchPolygon, self)$draw_group(
      data, panel_params, coord, ...
    )
    tag_interactive(grob, data, 1L)
  }
)

#' @rdname geom_sketch_point_interactive
#' @format NULL
#' @usage NULL
#' @export
GeomSketchRibbonInteractive <- ggplot2::ggproto(
  "GeomSketchRibbonInteractive", GeomSketchRibbon,

  optional_aes = ipar_names,

  draw_group = function(self, data, panel_params, coord, ...) {
    grob <- ggplot2::ggproto_parent(GeomSketchRibbon, self)$draw_group(
      data, panel_params, coord, ...
    )
    tag_interactive(grob, data, 1L)
  }
)

#' @rdname geom_sketch_point_interactive
#' @format NULL
#' @usage NULL
#' @export
GeomSketchAreaInteractive <- ggplot2::ggproto(
  "GeomSketchAreaInteractive", GeomSketchArea,

  optional_aes = ipar_names,

  draw_group = function(self, data, panel_params, coord, ...) {
    grob <- ggplot2::ggproto_parent(GeomSketchArea, self)$draw_group(
      data, panel_params, coord, ...
    )
    tag_interactive(grob, data, 1L)
  }
)

#' @rdname geom_sketch_point_interactive
#' @format NULL
#' @usage NULL
#' @export
GeomSketchPathInteractive <- ggplot2::ggproto(
  "GeomSketchPathInteractive", GeomSketchPath,

  optional_aes = c(GeomSketchPath$optional_aes, ipar_names),

  # The layer parameters come from GeomSketchPath's draw_group(), which this
  # one wraps with dots.
  parameters = function(self, extra = FALSE) {
    GeomSketchPath$parameters(extra)
  },

  draw_group = function(self, data, panel_params, coord, ...) {
    grob <- ggplot2::ggproto_parent(GeomSketchPath, self)$draw_group(
      data, panel_params, coord, ...
    )
    tag_interactive(grob, data, 1L)
  }
)

#' @rdname geom_sketch_point_interactive
#' @format NULL
#' @usage NULL
#' @export
GeomSketchLineInteractive <- ggplot2::ggproto(
  "GeomSketchLineInteractive", GeomSketchLine,

  optional_aes = c(GeomSketchLine$optional_aes, ipar_names),

  parameters = function(self, extra = FALSE) {
    GeomSketchLine$parameters(extra)
  },

  # GeomSketchLine sorts by x and draws one grob per group, in group order;
  # each takes its group's first row.
  draw_panel = function(self, data, panel_params, coord, ...) {
    grobs <- ggplot2::ggproto_parent(GeomSketchLine, self)$draw_panel(
      data, panel_params, coord, ...
    )
    data  <- data[order(data$x), , drop = FALSE]
    first <- vapply(split(seq_len(nrow(data)), data$group), `[`, integer(1L),
                    1L)
    tag_rows(grobs, data, first)
  }
)

#' @rdname geom_sketch_point_interactive
#' @format NULL
#' @usage NULL
#' @export
GeomSketchStepInteractive <- ggplot2::ggproto(
  "GeomSketchStepInteractive", GeomSketchStep,

  optional_aes = c(GeomSketchStep$optional_aes, ipar_names),

  draw_group = function(self, data, panel_params, coord, ...) {
    grob <- ggplot2::ggproto_parent(GeomSketchStep, self)$draw_group(
      data, panel_params, coord, ...
    )
    tag_interactive(grob, data[order(data$x), , drop = FALSE], 1L)
  }
)

#' @rdname geom_sketch_point_interactive
#' @format NULL
#' @usage NULL
#' @export
GeomSketchSegmentInteractive <- ggplot2::ggproto(
  "GeomSketchSegmentInteractive", GeomSketchSegment,

  optional_aes = c(GeomSketchSegment$optional_aes, ipar_names),

  # One grob per segment, in the rows' order.
  draw_panel = function(self, data, panel_params, coord, ...) {
    grobs <- ggplot2::ggproto_parent(GeomSketchSegment, self)$draw_panel(
      data, panel_params, coord, ...
    )
    tag_rows(grobs, data)
  }
)

#' @rdname geom_sketch_point_interactive
#' @format NULL
#' @usage NULL
#' @export
GeomSketchBoxplotInteractive <- ggplot2::ggproto(
  "GeomSketchBoxplotInteractive", GeomSketchBoxplot,

  optional_aes = ipar_names,

  # The box, whiskers, median and outliers of a group all take its values,
  # and the box can be hovered inside even when it has no fill.
  draw_group = function(self, data, panel_params, coord, ...) {
    grobs <- ggplot2::ggproto_parent(GeomSketchBoxplot, self)$draw_group(
      data, panel_params, coord, ...
    )
    if (inherits(grobs, "gList")) {
      grobs[] <- lapply(grobs, function(g) {
        if (inherits(g, "SketchPolygonGrob")) g$hit_unfilled <- TRUE
        g
      })
    }
    tag_interactive(grobs, data, 1L)
  }
)

#' @rdname geom_sketch_point_interactive
#' @format NULL
#' @usage NULL
#' @export
GeomSketchTextInteractive <- ggplot2::ggproto(
  "GeomSketchTextInteractive", ggplot2::GeomText,

  optional_aes = c(ggplot2::GeomText$optional_aes, ipar_names),

  parameters = function(self, extra = FALSE) {
    ggplot2::GeomText$parameters(extra)
  },

  # GeomText draws one text grob, a label per row. It goes in a tree so that
  # on ggiraph's device each label takes its own row's values.
  draw_panel = function(self, data, panel_params, coord, ...) {
    grob <- ggplot2::ggproto_parent(ggplot2::GeomText, self)$draw_panel(
      data, panel_params, coord, ...
    )
    if (!inherits(grob, "text")) return(grob)
    grob$owner <- seq_len(nrow(data))
    tag_interactive(gTree(children = gList(grob)), data)
  }
)

#' @rdname geom_sketch_point_interactive
#' @format NULL
#' @usage NULL
#' @export
GeomSketchSfInteractive <- ggplot2::ggproto(
  "GeomSketchSfInteractive", GeomSketchSf,

  optional_aes = ipar_names,

  # GeomSketchSf fills each feature's defaults from the point, path or polygon
  # geom, which know nothing of ggiraph, so constant tooltips are set here.
  use_defaults = function(self, data, params = list(),
                          modifiers = ggplot2::aes(), default_aes = NULL,
                          ...) {
    data <- ggplot2::ggproto_parent(GeomSketchSf, self)$use_defaults(
      data, params, modifiers, default_aes, ...
    )
    for (a in intersect(names(params), ipar_names)) {
      data[[a]] <- rep_len(params[[a]], nrow(data))
    }
    data
  }
)

#' @rdname geom_sketch_point_interactive
#' @format NULL
#' @usage NULL
#' @export
GeomSketchIconInteractive <- ggplot2::ggproto(
  "GeomSketchIconInteractive", GeomSketchIcon,

  optional_aes = ipar_names,

  parameters = function(self, extra = FALSE) {
    GeomSketchIcon$parameters(extra)
  },

  # One grob for all the icons; each path knows the row it draws.
  draw_panel = function(self, data, panel_params, coord, ...) {
    grob <- ggplot2::ggproto_parent(GeomSketchIcon, self)$draw_panel(
      data, panel_params, coord, ...
    )
    tag_interactive(grob, data)
  }
)

#' @rdname geom_sketch_point_interactive
#' @format NULL
#' @usage NULL
#' @export
GeomSketchWaffleInteractive <- ggplot2::ggproto(
  "GeomSketchWaffleInteractive", GeomSketchWaffle,

  optional_aes = ipar_names,

  # Squares are one grob per cell, in the rows' order; icons are one grob.
  draw_panel = function(self, data, panel_params, coord, ...) {
    grobs <- ggplot2::ggproto_parent(GeomSketchWaffle, self)$draw_panel(
      data, panel_params, coord, ...
    )
    if (inherits(grobs, "gList")) tag_rows(grobs, data)
    else tag_interactive(grobs, data)
  }
)

# ---- Interactive grobs ------------------------------------------------------

#' Give a sketch grob the ggiraph columns of the rows it draws
#'
#' @param grob A sketch grob, or a gList of them (each tagged with the same
#'   rows); any other grob is returned as it is.
#' @param data The layer data.
#' @param rows The rows the grob draws: one, or one per point of a point grob.
#' @return The grob, with the columns in `ipar` and the `SketchInteractive`
#'   class in front, or unchanged when `data` has none of them.
#' @noRd
tag_interactive <- function(grob, data, rows = seq_len(nrow(data))) {
  cols <- intersect(ipar_names, names(data))
  if (length(cols) == 0L) return(grob)
  if (inherits(grob, "gList")) {
    grob[] <- lapply(grob, tag_interactive, data = data, rows = rows)
    return(grob)
  }
  if (!inherits(grob, "gTree")) return(grob)
  grob$ipar <- rlang::set_names(lapply(cols, function(a) data[[a]][rows]), cols)
  class(grob) <- c("SketchInteractive", class(grob))
  grob
}

#' Tag the grobs of a row-wise sketch geom, one row each
#'
#' @param grobs The gList the geom draws.
#' @param data The layer data.
#' @param rows The row each grob draws.
#' @noRd
tag_rows <- function(grobs, data, rows = seq_len(nrow(data))) {
  if (!inherits(grobs, "gList")) return(grobs)
  for (i in seq_along(grobs)) {
    grobs[[i]] <- tag_interactive(grobs[[i]], data, rows[[i]])
  }
  grobs
}

#' @method makeContent SketchInteractive
#' @export
makeContent.SketchInteractive <- function(x) {
  x <- NextMethod()
  # Off ggiraph's device the layer draws exactly like its sketch geom.
  if (!identical(names(grDevices::dev.cur()), "dsvg_device")) return(x)
  kids <- c(hit_areas(x), unclass(x$children)[x$childrenOrder])
  kids <- lapply(kids, interactive_child, ipar = x$ipar)
  setChildren(x, do.call(gList, kids))
}

#' Invisible shapes under a sketch grob's strokes
#'
#' Hovering between the hatch lines of a filled shape, or inside a small open
#' point, should still reach its tooltip, so each filled shape and each point
#' gets a shape beneath it, and each line a band along it. They are painted
#' at the lowest alpha, not left empty: SVG gives no hover to an unpainted
#' shape, and ggiraph's hover styles only change the colour, leaving them
#' unseen.
#' @return A list of grobs, each with the `owner` of its elements.
#' @noRd
hit_areas <- function(x) {
  gp <- hit_gpar()
  if (inherits(x, "SketchPointGrob")) {
    n  <- length(x$x)
    y  <- rep_len(x$y, n)
    ok <- which(is.finite(x$x) & is.finite(y))
    if (length(ok) == 0L) return(list())
    hit <- circleGrob(
      x = unit(x$x[ok], "npc"), y = unit(y[ok], "npc"),
      r = unit(point_radius(x$size, n)[ok], "inches"), gp = gp
    )
    hit$owner <- ok
    return(list(hit))
  }
  if (inherits(x, "SketchIconGrob")) {
    # The box each icon draws in (only its own part, for a cut icon).
    d <- x$drawn
    if (is.null(d) || length(d$row) == 0L) return(list())
    hit <- polygonGrob(
      x = unit(as.vector(rbind(d$x0, d$x1, d$x1, d$x0)), "inches"),
      y = unit(as.vector(rbind(d$y0, d$y0, d$y1, d$y1)), "inches"),
      id = rep(seq_along(d$row), each = 4L), gp = gp
    )
    hit$owner <- rep(d$row, each = 4L)
    return(list(hit))
  }
  if (inherits(x, "SketchPolygonGrob")) {
    col <- x$fill_gp$col
    unfilled <- is.null(x$fill_style) || (!is.null(col) && all(is.na(col)))
    if (unfilled && !isTRUE(x$hit_unfilled)) return(list())
    return(list(polygonGrob(unit(x$x, "npc"), unit(x$y, "npc"), id = x$id,
                            gp = gp)))
  }
  if (inherits(x, "SketchBandGrob")) {
    if (!length(x$fill_col) || is.na(x$fill_col)) return(list())
    rings <- Filter(function(r) length(r$x) >= 3L, x$rings)
    if (length(rings) == 0L) return(list())
    n <- lengths(lapply(rings, `[[`, "x"))
    return(list(pathGrob(
      x = unit(unlist(lapply(rings, `[[`, "x")), "npc"),
      y = unit(unlist(lapply(rings, `[[`, "y")), "npc"),
      id = rep(seq_along(rings), n), pathId = rep(1L, sum(n)),
      rule = "evenodd", gp = gp
    )))
  }
  if (inherits(x, c("SketchPathGrob", "SketchStrokeGrob", "SketchSprayGrob"))) {
    return(line_hit_area(x$x, x$y, x$id, gp))
  }
  list()
}

#' The `gpar()` of the hit areas: white at the lowest alpha that still paints
#'
#' grid multiplies a tree's `alpha` into every colour its children draw (a
#' chalk line's strokes are translucent), and a colour whose alpha comes out
#' at zero is not painted at all. So the hit colour's alpha is picked from the
#' alpha in effect where it draws, to come out at 1/255.
#' @noRd
hit_gpar <- function() {
  a <- max(grid::get.gpar("alpha")$alpha %||% 1, 1 / 255)
  byte <- ceiling(1 / a)
  if (floor(a * byte) < 1) byte <- byte + 1
  col <- grDevices::rgb(255, 255, 255, min(byte, 255), maxColorValue = 255)
  gpar(fill = col, col = col)
}

#' An invisible band along a line
#'
#' One path made of a square-capped rectangle around every segment, filled
#' with the winding rule so overlaps at the joints stay filled. A filled path
#' rather than a wide stroke: a hover style that sets `stroke-width` would
#' shrink a stroke under the pointer, and it would flicker in and out.
#' @param x,y The line's vertices (npc numbers or units).
#' @param id Its stroke ids, as for `grid::polylineGrob()`.
#' @param gp The hit areas' `gpar()`.
#' @param width The band's width in inches.
#' @return A list of one path grob, or an empty list.
#' @noRd
line_hit_area <- function(x, y, id, gp, width = 0.125) {
  to_in <- function(v, conv) {
    if (is.unit(v)) as.numeric(conv(v, "inches"))
    else as.numeric(conv(unit(v, "npc"), "inches"))
  }
  xi <- to_in(x, convertX)
  yi <- to_in(y, convertY)
  n  <- length(xi)
  if (n < 2L) return(list())
  id <- id %||% rep(1L, n)
  o  <- order(match(id, unique(id)), method = "radix")
  a  <- o[-n]
  b  <- o[-1L]
  dx <- xi[b] - xi[a]
  dy <- yi[b] - yi[a]
  len <- sqrt(dx^2 + dy^2)
  ok <- id[a] == id[b] & is.finite(len) & len > 0
  if (!any(ok)) return(list())
  a <- a[ok]; b <- b[ok]
  h  <- width / 2
  ux <- dx[ok] / len[ok] * h
  uy <- dy[ok] / len[ok] * h
  x0 <- xi[a] - ux; y0 <- yi[a] - uy
  x1 <- xi[b] + ux; y1 <- yi[b] + uy
  qx <- rbind(x0 - uy, x1 - uy, x1 + uy, x0 + uy)
  qy <- rbind(y0 + ux, y1 + ux, y1 - ux, y0 - ux)
  list(pathGrob(
    x = unit(as.vector(qx), "inches"), y = unit(as.vector(qy), "inches"),
    id = rep(seq_along(a), each = 4L), pathId = rep(1L, 4L * length(a)),
    rule = "winding", gp = gp
  ))
}

#' Rebuild a drawn child as ggiraph's interactive grob
#'
#' ggiraph sets an attribute on each SVG element a grob draws, taking the
#' value at the first vertex of each line, polygon or path, or one value per
#' point or circle. So each child gets its owners' values per vertex (or per
#' element), its owners given by its `owner` field (one owner when there is
#' none).
#' @param child A grob drawn by a sketch grob.
#' @param ipar The sketch grob's ggiraph columns, one value per owner.
#' @noRd
interactive_child <- function(child, ipar) {
  values <- function(owner) {
    lapply(ipar, function(v) if (length(v) == 1L) rep(v, length(owner)) else v[owner])
  }
  if (inherits(child, "gTree")) {
    # A tree inside a tree (a chalk line's dust and core strokes, a text
    # layer's labels) is tagged in turn and draws its own children.
    child$ipar <- values(child$owner %||% 1L)
    class(child) <- c("SketchInteractive", class(child))
    return(child)
  }
  if (inherits(child, c("polyline", "polygon"))) {
    n <- length(child$x)
    run <- drawn_runs(child)
    if (length(run$index) == 0L) return(child)
    owner <- (child$owner %||% rep(1L, n))[run$index]
    args <- list(
      x = child$x[run$index], y = child$y[run$index], id = run$id,
      gp = row_gpar(child$gp, run$parent), name = child$name, vp = child$vp
    )
    if (inherits(child, "polyline")) {
      return(do.call(ggiraph::interactive_polyline_grob,
                     c(args, arrow = list(child$arrow), values(owner))))
    }
    return(do.call(ggiraph::interactive_polygon_grob, c(args, values(owner))))
  }
  if (inherits(child, "pathgrob")) {
    # One element per path: a path given only ids is a single path.
    n <- length(child$x)
    path <- child$pathId %||% rep(1L, n)
    owner <- child$owner %||% rep(1L, n)
    return(do.call(ggiraph::interactive_path_grob, c(
      list(x = child$x, y = child$y, id = child$id, id.lengths = child$id.lengths,
           pathId = path, rule = child$rule, gp = child$gp, name = child$name,
           vp = child$vp),
      values(owner)
    )))
  }
  if (inherits(child, "points")) {
    owner <- child$owner %||% rep(1L, length(child$x))
    return(do.call(ggiraph::interactive_points_grob, c(
      list(x = child$x, y = child$y, pch = child$pch, size = child$size,
           gp = child$gp, name = child$name, vp = child$vp),
      values(owner)
    )))
  }
  if (inherits(child, "circle")) {
    n <- max(length(child$x), length(child$y), length(child$r))
    owner <- child$owner %||% rep(1L, n)
    return(do.call(ggiraph::interactive_circle_grob, c(
      list(x = child$x, y = child$y, r = child$r, gp = child$gp,
           name = child$name, vp = child$vp),
      values(owner)
    )))
  }
  if (inherits(child, "text")) {
    owner <- child$owner %||% rep(1L, length(child$label))
    return(do.call(ggiraph::interactive_text_grob, c(
      list(label = child$label, x = child$x, y = child$y, just = child$just,
           hjust = child$hjust, vjust = child$vjust, rot = child$rot,
           check.overlap = child$check.overlap, gp = child$gp,
           name = child$name, vp = child$vp),
      values(owner)
    )))
  }
  child
}

#' The runs of vertices a line or polygon grob draws
#'
#' grid draws each id in id order and breaks it at a missing vertex, and the
#' SVG device skips a run of one vertex, so ggiraph's one value per id would
#' miss the elements actually drawn. This numbers the drawn runs instead.
#' @param child A polyline or polygon grob.
#' @return `list(index, id, parent)`: the vertices drawn, in order; their run
#'   number; and each run's original id position (to pick its `gp` values).
#' @noRd
drawn_runs <- function(child) {
  xv <- as.numeric(child$x)
  yv <- as.numeric(child$y)
  n  <- length(xv)
  id <- child$id %||%
    (if (!is.null(child$id.lengths)) rep(seq_along(child$id.lengths), child$id.lengths)) %||%
    rep(1L, n)
  pos <- match(id, sort(unique(id)))
  o   <- order(pos, method = "radix")
  ok  <- is.finite(xv[o]) & is.finite(yv[o])
  start <- c(TRUE, pos[o][-1L] != pos[o][-n] | !ok[-n])
  run <- cumsum(start)[ok]
  o   <- o[ok]
  # A run needs two vertices to be drawn.
  keep <- run %in% run[duplicated(run)]
  o   <- o[keep]
  run <- run[keep]
  first <- !duplicated(run)
  list(index = o, id = cumsum(first), parent = pos[o][first])
}
