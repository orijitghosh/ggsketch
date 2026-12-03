# Layer 3 - geom_sketch_connector() / annotate_sketch_connector() (v2.2)
# Excalidraw-style auto-anchored box connectors with orthogonal/elbow/curved/
# straight routing, per-side ports, drawing media, arrowheads, and midpoint
# label pills. Built on sketch_connector_grob().

# ---- Validation helper ------------------------------------------------------

check_connector_ports <- function(x, arg = rlang::caller_arg(x),
                                  call = rlang::caller_env()) {
  choices <- c("auto", "top", "bottom", "left", "right")
  if (!is.character(x) || length(x) == 0L || any(!x %in% choices)) {
    cli::cli_abort(
      "{.arg {arg}} must contain only {.or {choices}}.",
      call = call
    )
  }
  x
}

check_connector_routes <- function(x, arg = rlang::caller_arg(x),
                                   call = rlang::caller_env()) {
  choices <- c("orthogonal", "elbow", "curved", "straight")
  if (!is.character(x) || length(x) == 0L || any(!x %in% choices)) {
    cli::cli_abort(
      "{.arg {arg}} must contain only {.or {choices}}.",
      call = call
    )
  }
  x
}

# ---- GeomSketchConnector ----------------------------------------------------

#' @rdname geom_sketch_connector
#' @export
GeomSketchConnector <- ggplot2::ggproto(
  "GeomSketchConnector", ggplot2::Geom,

  required_aes = c("x", "y", "xend", "yend"),

  optional_aes = "medium",

  default_aes = ggplot2::aes(
    label     = NA,
    colour    = "black",
    fill      = "white",
    linewidth = 0.5,
    linetype  = 1,
    alpha     = NA,
    size      = 3.2
  ),

  draw_key = draw_key_sketch_medium,

  parameters = function(self, extra = FALSE) {
    c("from_width", "from_height", "to_width", "to_height",
      "from_label", "to_label", "padding", "box_size",
      "route", "port_from", "port_to", "curvature",
      "arrow_head", "ends", "arrow_length", "arrow_angle",
      "medium", "roughness", "bowing", "n_passes", "seed",
      "family", "label_bg", "na.rm")
  },

  draw_panel = function(data, panel_params, coord,
                        from_width   = 0,
                        from_height  = 0,
                        to_width     = 0,
                        to_height    = 0,
                        from_label   = NULL,
                        to_label     = NULL,
                        padding      = 0.06,
                        box_size     = 3.88,
                        route        = "orthogonal",
                        port_from    = "auto",
                        port_to      = "auto",
                        curvature    = 0.25,
                        arrow_head   = "triangle_open",
                        ends         = "last",
                        arrow_length = NULL,
                        arrow_angle  = 25,
                        medium       = "pen",
                        roughness    = 0.8,
                        bowing       = 0.6,
                        n_passes     = 2L,
                        seed         = NULL,
                        family       = NULL,
                        label_bg     = NULL,
                        ...) {
    if (nrow(data) == 0L) return(nullGrob())
    sp  <- resolve_sketch_params(roughness, bowing, n_passes, seed)
    fam <- resolve_label_family(family)

    n <- nrow(data)
    row_med <- if (!is.null(data$medium)) as.character(data$medium) else
      rep_len(medium, n)
    for (m in unique(row_med)) check_medium(m)

    route_vec <- rep_len(check_connector_routes(route), n)
    pf_vec    <- rep_len(check_connector_ports(port_from), n)
    pt_vec    <- rep_len(check_connector_ports(port_to), n)
    ends_vec  <- rep_len(ends, n)
    head_vec  <- rep_len(arrow_head, n)
    curv_vec  <- rep_len(curvature, n)
    fw_vec    <- rep_len(from_width, n)
    fh_vec    <- rep_len(from_height, n)
    tw_vec    <- rep_len(to_width, n)
    th_vec    <- rep_len(to_height, n)
    fl_vec    <- if (is.null(from_label)) NULL else rep_len(from_label, n)
    tl_vec    <- if (is.null(to_label))   NULL else rep_len(to_label, n)
    pad_vec   <- rep_len(padding, n)
    bsz_vec   <- rep_len(box_size, n)

    p0 <- coord$transform(data.frame(x = data$x,    y = data$y),    panel_params)
    p1 <- coord$transform(data.frame(x = data$xend, y = data$yend), panel_params)

    grobs <- lapply(seq_len(n), function(i) {
      bg_i <- if (!is.null(label_bg)) {
        rep_len(label_bg, n)[i]
      } else {
        scales::alpha(data$fill[i], data$alpha[i])
      }
      sketch_connector_grob(
        x = p0$x[i], y = p0$y[i],
        xend = p1$x[i], yend = p1$y[i],
        label = data$label[i],
        from_width  = fw_vec[i], from_height = fh_vec[i],
        to_width    = tw_vec[i], to_height   = th_vec[i],
        from_label  = if (is.null(fl_vec)) NULL else fl_vec[i],
        to_label    = if (is.null(tl_vec)) NULL else tl_vec[i],
        padding     = pad_vec[i],
        route       = route_vec[i],
        port_from   = pf_vec[i],
        port_to     = pt_vec[i],
        curvature   = curv_vec[i],
        arrow_head  = head_vec[i],
        ends        = ends_vec[i],
        arrow_length = arrow_length,
        arrow_angle  = arrow_angle,
        medium       = row_med[i],
        roughness    = sp$roughness,
        bowing       = sp$bowing,
        n_passes     = sp$n_passes,
        seed         = seed_offset(sp$seed, i * 53L),
        gp = outline_gpar(
          colour    = data$colour[i],
          linewidth = data$linewidth[i],
          linetype  = data$linetype[i],
          alpha     = data$alpha[i]
        ),
        label_gp = grid::gpar(
          col        = scales::alpha(data$colour[i], data$alpha[i]),
          fontfamily = fam,
          fontsize   = data$size[i] * ggplot2::.pt
        ),
        box_label_gp = grid::gpar(
          fontfamily = fam,
          fontsize   = bsz_vec[i] * ggplot2::.pt
        ),
        label_bg = bg_i
      )
    })
    do.call(gList, grobs)
  }
)

# ---- geom_sketch_connector --------------------------------------------------

#' Sketchy auto-anchored box connectors (Excalidraw-style flowchart edges)
#'
#' Draws hand-drawn connectors between boxes centred at `(x, y)` and
#' `(xend, yend)` with exact border anchoring, Excalidraw-style routing
#' (`"orthogonal"`, `"elbow"`, `"curved"`, `"straight"`), arrowheads at either
#' or both ends, optional drawing media (`"pen"`, `"marker"`, `"chalk"`, ...),
#' and an optional rounded pill `label` centred at the connector's exact
#' arc-length midpoint.
#'
#' Pairs naturally with [geom_sketch_callout()], [geom_sketch_note()], and
#' [geom_sketch_bubble()] for hand-drawn flowcharts and architecture diagrams.
#' For one-off edges, [annotate_sketch_connector()] is the easiest entry point.
#'
#' @param mapping Aesthetic mappings created by [ggplot2::aes()]. Requires `x`,
#'   `y`, `xend`, and `yend`; optionally map `label` (midpoint pill text),
#'   `fill` (midpoint pill background), or `medium`.
#' @param data Data with one row per connector.
#' @param stat Statistical transformation. Default `"identity"`.
#' @param position Position adjustment. Default `"identity"`.
#' @param from_width,from_height,to_width,to_height Explicit source/target box
#'   dimensions in **device inches** (not data units). Default `0` (a point
#'   anchor unless `from_label`/`to_label` is provided). Recycled across rows.
#' @param from_label,to_label Optional source/target box label strings used to
#'   auto-measure box widths/heights (measured at `box_size` plus
#'   `2 * padding`) when explicit extents are `0`.
#' @param padding Box padding in inches used with `from_label`/`to_label`.
#'   Default `0.06` (matching [geom_sketch_callout()]).
#' @param box_size Font size (in ggplot2 mm units) used when auto-measuring
#'   `from_label`/`to_label` anchor boxes. Default `3.88` matches
#'   [geom_sketch_callout()] while keeping the connector's own midpoint pill
#'   label at the `size` aesthetic default (`3.2`).
#' @param route Connector routing: `"orthogonal"` (default), `"elbow"`,
#'   `"curved"`, or `"straight"`.
#' @param port_from,port_to Departure and arrival box ports: `"auto"` (default),
#'   `"top"`, `"bottom"`, `"left"`, or `"right"`.
#' @param curvature Signed bow magnitude for `route = "curved"`. Default `0.25`.
#' @param arrow_head Arrowhead style, one of [sketch_arrowheads()]. Default
#'   `"triangle_open"`.
#' @param ends Which end(s) carry an arrowhead: `"last"` (default), `"first"`,
#'   `"both"`, or `"none"`.
#' @param arrow_length Arrowhead length in inches; `NULL` adapts to shaft
#'   length.
#' @param arrow_angle Half-angle of the arrowhead in degrees. Default `25`.
#' @param medium Drawing medium for the shaft: one of [sketch_media()]. `NULL`
#'   (default) uses `"pen"`, or honours a mapped `aes(medium = )`.
#' @param roughness Non-negative roughness (0 = clean). Default `0.8`.
#' @param bowing Non-negative bowing multiplier. Default `0.6`.
#' @param n_passes Number of stroke passes. Default `2L`.
#' @param seed Integer seed. `NULL` uses `getOption("ggsketch.seed", 1L)`.
#' @param family Font family for midpoint labels. Defaults to the same family as
#'   [theme_sketch()] (`getOption("ggsketch.base_family", "")`).
#' @param label_bg Optional override for the midpoint label pill background
#'   colour; `NULL` (default) uses the `fill` aesthetic (`"white"` by default).
#' @param na.rm Remove missing values silently? Default `FALSE`.
#' @param show.legend Logical; include in legend? Default `FALSE`.
#' @param inherit.aes Inherit aesthetics from the plot? Default `TRUE`.
#' @param ... Other arguments passed on to the layer.
#' @return A `ggplot2` layer object.
#' @family sketch-geoms
#' @export
#' @examples
#' library(ggplot2)
#' nodes <- data.frame(x = c(1, 3), y = c(1, 2), label = c("Input", "Model"))
#' edges <- data.frame(x = 1, y = 1, xend = 3, yend = 2, label = "fit")
#' ggplot() +
#'   geom_sketch_connector(
#'     aes(x, y, xend = xend, yend = yend, label = label),
#'     data = edges, from_label = "Input", to_label = "Model",
#'     route = "orthogonal", seed = 1L
#'   ) +
#'   geom_sketch_callout(aes(x, y, label = label), data = nodes, seed = 2L) +
#'   xlim(0, 4) + ylim(0, 3) +
#'   theme_sketch()
geom_sketch_connector <- function(mapping      = NULL,
                                  data         = NULL,
                                  stat         = "identity",
                                  position     = "identity",
                                  ...,
                                  from_width   = 0,
                                  from_height  = 0,
                                  to_width     = 0,
                                  to_height    = 0,
                                  from_label   = NULL,
                                  to_label     = NULL,
                                  padding      = 0.06,
                                  box_size     = 3.88,
                                  route        = "orthogonal",
                                  port_from    = "auto",
                                  port_to      = "auto",
                                  curvature    = 0.25,
                                  arrow_head   = "triangle_open",
                                  ends         = c("last", "first", "both", "none"),
                                  arrow_length = NULL,
                                  arrow_angle  = 25,
                                  medium       = NULL,
                                  roughness    = 0.8,
                                  bowing       = 0.6,
                                  n_passes     = 2L,
                                  seed         = NULL,
                                  family       = NULL,
                                  label_bg     = NULL,
                                  na.rm        = FALSE,
                                  show.legend  = FALSE,
                                  inherit.aes  = TRUE) {
  route     <- check_connector_routes(route)
  port_from <- check_connector_ports(port_from)
  port_to   <- check_connector_ports(port_to)
  ends      <- match.arg(ends)
  if (ends != "none") check_arrowhead(arrow_head)
  if (!is.null(medium)) check_medium(medium)

  params <- list(
    from_width = from_width, from_height = from_height,
    to_width = to_width, to_height = to_height,
    from_label = from_label, to_label = to_label,
    padding = padding, box_size = box_size, route = route,
    port_from = port_from, port_to = port_to, curvature = curvature,
    arrow_head = arrow_head, ends = ends,
    arrow_length = arrow_length, arrow_angle = arrow_angle,
    roughness = roughness, bowing = bowing, n_passes = as.integer(n_passes),
    seed = seed, family = family, label_bg = label_bg,
    na.rm = na.rm, ...
  )
  if (!is.null(medium)) params$medium <- medium

  ggplot2::layer(
    data = data, mapping = mapping, stat = stat, geom = GeomSketchConnector,
    position = position, show.legend = show.legend, inherit.aes = inherit.aes,
    params = params
  )
}

# ---- annotate_sketch_connector ----------------------------------------------

#' Add a one-off sketchy box connector annotation
#'
#' A thin wrapper around [geom_sketch_connector()] in the spirit of
#' [ggplot2::annotate()] (constant positions, `inherit.aes = FALSE`) that
#' preserves `Date`, `POSIXct`, and `factor` axis classes.
#'
#' @param x,y Source box centre coordinates in data units (vectors recycle).
#' @param xend,yend Target box centre coordinates in data units (vectors recycle).
#' @param label Optional midpoint label text (`NULL` draws a bare connector).
#' @param route Connector routing: `"orthogonal"` (default), `"elbow"`,
#'   `"curved"`, or `"straight"`.
#' @param seed Integer seed passed to [geom_sketch_connector()].
#' @param medium Drawing medium passed to [geom_sketch_connector()].
#' @param ... Other arguments passed on to [geom_sketch_connector()] (e.g.
#'   `from_width`, `to_width` in device inches, `from_label`, `to_label`,
#'   `port_from`, `port_to`, `arrow_head`, `ends`, `colour`, `fill`).
#' @return A `ggplot2` layer object.
#' @family sketch-geoms
#' @export
#' @examples
#' library(ggplot2)
#' ggplot() +
#'   annotate_sketch_connector(
#'     x = 1, y = 1, xend = 3, yend = 2,
#'     label = "next", from_width = 0.8, to_width = 0.8,
#'     route = "orthogonal", seed = 1L
#'   ) +
#'   annotate_sketch_bubble(x = 1, y = 1, label = "Start", seed = 2L) +
#'   annotate_sketch_bubble(x = 3, y = 2, label = "Done!", kind = "shout", seed = 3L) +
#'   xlim(0, 4) + ylim(0, 3) +
#'   theme_sketch()
annotate_sketch_connector <- function(x, y, xend, yend,
                                      label  = NULL,
                                      route  = "orthogonal",
                                      seed   = NULL,
                                      medium = NULL,
                                      ...) {
  has_label <- !is.null(label) && !all(is.na(label))
  pos <- list(x = x, y = y, xend = xend, yend = yend)
  if (has_label) pos$label <- label

  lens <- lengths(pos)
  n    <- max(lens)
  if (!all(lens %in% c(1L, n))) {
    cli::cli_abort(c(
      "Unequal connector aesthetic lengths.",
      i = "Each supplied argument must be length 1 or {n}."
    ))
  }

  # Use rep(..., length.out = n) rather than rep_len() to preserve Date /
  # POSIXct / factor S3 classes on axis columns.
  pos  <- lapply(pos, function(v) rep(v, length.out = n))
  data <- as.data.frame(pos, stringsAsFactors = FALSE)

  mapping <- ggplot2::aes(x = x, y = y, xend = xend, yend = yend)
  if (has_label) mapping$label <- rlang::sym("label")

  geom_sketch_connector(
    mapping = mapping, data = data, route = route,
    seed = seed, medium = medium, inherit.aes = FALSE, ...
  )
}
