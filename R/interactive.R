# Layer 3 - interactive sketch geoms for ggiraph.
# Each geom draws exactly as its sketch geom does; on ggiraph's svg device the
# strokes it draws carry the layer's tooltips, data ids and click actions.
# Kept in a file that sorts after the geom files: its ggprotos inherit from
# GeomSketchPoint, GeomSketchCol, GeomSketchPolygon and GeomSketchSf.

# ggiraph's interactive aesthetics.
ipar_names <- c("data_id", "tooltip", "onclick", "hover_css", "selected_css",
                "tooltip_fill", "hover_nearest")

# ---- Layer constructors -----------------------------------------------------

#' Interactive sketch geoms for ggiraph
#'
#' Versions of [geom_sketch_point()], [geom_sketch_col()],
#' [geom_sketch_bar()], [geom_sketch_polygon()] and [geom_sketch_sf()] that
#' take \pkg{ggiraph}'s interactive aesthetics, such as `tooltip`, `data_id`
#' and `onclick`. Render the plot with [ggiraph::girafe()] to get an
#' interactive SVG in which every stroke of a bar, point, polygon or map
#' feature shows its tooltip and highlights together on hover.
#'
#' The layers draw as their sketch geoms do. Like any discrete aesthetic, a
#' discrete `tooltip` or `data_id` splits the data into groups, so map one
#' that matches the groups the plot already has (the `fill` of a stacked bar,
#' say). On ggiraph's SVG device
#' each filled shape (and each point) also gets an invisible area under its
#' strokes, so the pointer reaches the tooltip anywhere inside a hatched bar,
#' not only on the lines. ggiraph's hover and selection styles colour the
#' strokes; set them with [ggiraph::opts_hover()] and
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
    if (!inherits(grobs, "gList")) return(grobs)
    for (i in seq_along(grobs)) {
      grobs[[i]] <- tag_interactive(grobs[[i]], data, i)
    }
    grobs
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

# ---- Interactive grobs ------------------------------------------------------

#' Give a sketch grob the ggiraph columns of the rows it draws
#'
#' @param grob A sketch grob; any other grob is returned as it is.
#' @param data The layer data.
#' @param rows The rows the grob draws: one, or one per point of a point grob.
#' @return The grob, with the columns in `ipar` and the `SketchInteractive`
#'   class in front, or unchanged when `data` has none of them.
#' @noRd
tag_interactive <- function(grob, data, rows = seq_len(nrow(data))) {
  cols <- intersect(ipar_names, names(data))
  if (length(cols) == 0L || !inherits(grob, "gTree")) return(grob)
  grob$ipar <- rlang::set_names(lapply(cols, function(a) data[[a]][rows]), cols)
  class(grob) <- c("SketchInteractive", class(grob))
  grob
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
#' gets a shape beneath it. They are painted at the lowest alpha, not left
#' empty: SVG gives no hover to an unpainted shape, and ggiraph's hover styles
#' only change the colour, leaving them unseen.
#' @return A list of grobs, each with the `owner` of its elements.
#' @noRd
hit_areas <- function(x) {
  gp <- gpar(fill = "#FFFFFF01", col = "#FFFFFF01")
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
  if (inherits(x, "SketchPolygonGrob")) {
    col <- x$fill_gp$col
    if (is.null(x$fill_style) || (!is.null(col) && all(is.na(col)))) {
      return(list())
    }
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
  list()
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
