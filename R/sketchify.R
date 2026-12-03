# Layer 3 - sketchify()
# One-call converter that transforms an existing ggplot2 object into a
# hand-drawn sketch plot without mutating the caller's original plot.
# Works on both ggplot2 3.5.x (S3 ggplot) and ggplot2 4.0.x (S7 ggplot) with
# zero static 4.0-only references and zero hard dependency on ggiraph or sf.

# Runtime check for ggplot objects compatible with ggplot2 3.5.x and 4.0.x.
#' @noRd
is_ggplot_obj <- function(x) {
  fn <- tryCatch(
    getExportedValue("ggplot2", "is_ggplot"),
    error = function(e) ggplot2::is.ggplot
  )
  fn(x)
}

# Shallow-copy a LayerInstance environment so replacing geom/geom_params/
# aes_params never mutates the caller's original plot.
#' @noRd
clone_layer <- function(layer) {
  env <- list2env(
    as.list.environment(layer, all.names = TRUE),
    parent = parent.env(layer)
  )
  class(env) <- class(layer)
  env
}

# Ordered mapping from source Geom class names to ggsketch GeomSketch* objects.
# Most-specific classes MUST precede their superclasses (e.g., all
# GeomInteractive* before standard Geom*; GeomCol/GeomBar/GeomTile before
# GeomRect; GeomDensity before GeomArea before GeomRibbon; GeomLine/GeomStep
# before GeomPath; GeomCurve/GeomSpoke before GeomSegment; GeomContourFilled
# before GeomPolygon).
#' @noRd
sketchify_interactive_map <- function() {
  list(
    list(from = "GeomInteractivePoint",   to = GeomSketchPointInteractive,   is_text = FALSE),
    list(from = "GeomInteractiveCol",     to = GeomSketchColInteractive,     is_text = FALSE),
    list(from = "GeomInteractiveBar",     to = GeomSketchColInteractive,     is_text = FALSE),
    list(from = "GeomInteractiveTile",    to = GeomSketchTileInteractive,    is_text = FALSE),
    list(from = "GeomInteractiveRect",    to = GeomSketchRectInteractive,    is_text = FALSE),
    list(from = "GeomInteractivePolygon", to = GeomSketchPolygonInteractive, is_text = FALSE),
    list(from = "GeomInteractiveDensity", to = GeomSketchDensityInteractive, is_text = FALSE),
    list(from = "GeomInteractiveArea",    to = GeomSketchAreaInteractive,    is_text = FALSE),
    list(from = "GeomInteractiveRibbon",  to = GeomSketchRibbonInteractive,  is_text = FALSE),
    list(from = "GeomInteractiveLine",    to = GeomSketchLineInteractive,    is_text = FALSE),
    list(from = "GeomInteractiveStep",    to = GeomSketchStepInteractive,    is_text = FALSE),
    list(from = "GeomInteractivePath",    to = GeomSketchPathInteractive,    is_text = FALSE),
    list(from = "GeomInteractiveSegment", to = GeomSketchSegmentInteractive, is_text = FALSE),
    list(from = "GeomInteractiveBoxplot", to = GeomSketchBoxplotInteractive, is_text = FALSE),
    list(from = "GeomInteractiveViolin",  to = GeomSketchViolinInteractive,  is_text = FALSE),
    list(from = "GeomInteractiveSmooth",  to = GeomSketchSmoothInteractive,  is_text = FALSE),
    list(from = "GeomInteractiveText",    to = GeomSketchTextInteractive,    is_text = TRUE),
    list(from = "GeomInteractiveLabel",   to = GeomSketchLabelInteractive,   is_text = TRUE),
    list(from = "GeomInteractiveSf",      to = GeomSketchSfInteractive,      is_text = FALSE)
  )
}

#' @noRd
sketchify_standard_map <- function() {
  list(
    list(from = "GeomCol",           to = GeomSketchCol,           is_text = FALSE),
    list(from = "GeomBar",           to = GeomSketchCol,           is_text = FALSE),
    list(from = "GeomTile",          to = GeomSketchTile,          is_text = FALSE),
    list(from = "GeomRect",          to = GeomSketchRect,          is_text = FALSE),
    list(from = "GeomPoint",         to = GeomSketchPoint,         is_text = FALSE),
    list(from = "GeomLine",          to = GeomSketchLine,          is_text = FALSE),
    list(from = "GeomStep",          to = GeomSketchStep,          is_text = FALSE),
    list(from = "GeomPath",          to = GeomSketchPath,          is_text = FALSE),
    list(from = "GeomCurve",         to = GeomSketchCurve,         is_text = FALSE),
    list(from = "GeomSpoke",         to = GeomSketchSpoke,         is_text = FALSE),
    list(from = "GeomSegment",       to = GeomSketchSegment,       is_text = FALSE),
    list(from = "GeomRug",           to = GeomSketchRug,           is_text = FALSE),
    list(from = "GeomDensity",       to = GeomSketchDensity,       is_text = FALSE),
    list(from = "GeomArea",          to = GeomSketchArea,          is_text = FALSE),
    list(from = "GeomRibbon",        to = GeomSketchRibbon,        is_text = FALSE),
    list(from = "GeomContourFilled", to = GeomSketchContourFilled, is_text = FALSE),
    list(from = "GeomPolygon",       to = GeomSketchPolygon,       is_text = FALSE),
    list(from = "GeomHex",           to = GeomSketchHex,           is_text = FALSE),
    list(from = "GeomBoxplot",       to = GeomSketchBoxplot,       is_text = FALSE),
    list(from = "GeomViolin",        to = GeomSketchViolin,        is_text = FALSE),
    list(from = "GeomDotplot",       to = GeomSketchDotplot,       is_text = FALSE),
    list(from = "GeomSmooth",        to = GeomSketchSmooth,        is_text = FALSE),
    list(from = "GeomErrorbar",      to = GeomSketchErrorbar,      is_text = FALSE),
    list(from = "GeomCrossbar",      to = GeomSketchCrossbar,      is_text = FALSE),
    list(from = "GeomLinerange",     to = GeomSketchLinerange,     is_text = FALSE),
    list(from = "GeomPointrange",    to = GeomSketchPointrange,    is_text = FALSE),
    list(from = "GeomAbline",        to = GeomSketchAbline,        is_text = FALSE),
    list(from = "GeomHline",         to = GeomSketchHline,         is_text = FALSE),
    list(from = "GeomVline",         to = GeomSketchVline,         is_text = FALSE),
    list(from = "GeomSf",            to = GeomSketchSf,            is_text = FALSE),
    list(from = "GeomText",          to = NULL,                    is_text = TRUE),
    list(from = "GeomLabel",         to = NULL,                    is_text = TRUE)
  )
}

# Resolve a source geom ggproto to its sketch target entry.
#' @noRd
resolve_sketch_target <- function(geom) {
  cls <- class(geom)
  if (any(grepl("^GeomSketch", cls))) {
    return(list(status = "already_sketch"))
  }

  for (entry in sketchify_interactive_map()) {
    if (inherits(geom, entry$from)) {
      return(list(status = "convert", target = entry$to, is_text = entry$is_text))
    }
  }

  # Avoid downgrading unsupported ggiraph interactive geoms to non-interactive
  # sketch geoms (which would drop interactivity and warn on interactive aes).
  if (any(grepl("^GeomInteractive", cls))) {
    return(list(status = "unsupported"))
  }

  # GeomMap and GeomAnnotationMap inherit from GeomPolygon but require a `map`
  # data frame and map_id aesthetic incompatible with GeomSketchPolygon.
  if (inherits(geom, "GeomMap")) {
    return(list(status = "unsupported"))
  }

  for (entry in sketchify_standard_map()) {
    if (inherits(geom, entry$from)) {
      return(list(status = "convert", target = entry$to, is_text = entry$is_text))
    }
  }

  list(status = "unsupported")
}

# Check whether an aesthetic is already mapped at the layer or inherited plot level.
#' @noRd
is_aes_mapped <- function(layer, aes_name, plot_mapping) {
  (aes_name %in% names(layer$mapping)) ||
    (isTRUE(layer$inherit.aes) && aes_name %in% names(plot_mapping))
}

# Source geoms whose layers ggplot2 can flip to a horizontal orientation
# (orientation = "y" / flipped_aes). No GeomSketch* target draws flipped data,
# so horizontal layers of these geoms are left unchanged.
#' @noRd
sketchify_flippable_geoms <- function() {
  c("GeomBar", "GeomCol", "GeomBoxplot", "GeomViolin", "GeomRibbon",
    "GeomArea", "GeomDensity", "GeomCrossbar", "GeomErrorbar",
    "GeomLinerange", "GeomPointrange", "GeomSmooth", "GeomLine", "GeomStep")
}

# Detect a horizontally oriented layer of a flippable source geom.
#' @noRd
is_horizontal_layer <- function(layer, layer_index,
                                plot_mapping = NULL,
                                get_built = NULL) {
  if (!inherits(layer$geom, sketchify_flippable_geoms())) {
    return(FALSE)
  }

  gp_or <- layer$geom_params[["orientation"]]
  sp_or <- layer$stat_params[["orientation"]]

  # Fast path: explicit orientation parameter
  if (identical(gp_or, "y") || identical(sp_or, "y")) {
    return(TRUE)
  }
  if (identical(gp_or, "x") || identical(sp_or, "x")) {
    return(FALSE)
  }

  # Fast path for GeomBar / GeomInteractiveBar (excluding GeomCol subclasses):
  # single-axis mapping determines orientation without building the plot.
  if (inherits(layer$geom, "GeomBar") && !inherits(layer$geom, "GeomCol")) {
    has_x <- is_aes_mapped(layer, "x", plot_mapping)
    has_y <- is_aes_mapped(layer, "y", plot_mapping)
    if (has_y && !has_x) {
      return(TRUE)
    }
    if (has_x && !has_y) {
      return(FALSE)
    }
  }

  # Lines and steps only flip with an explicit orientation = "y", so they never
  # need the build fallback.
  if (inherits(layer$geom, c("GeomLine", "GeomStep"))) {
    return(FALSE)
  }

  # Fallback path when orientation is NA/NULL: inspect built layer data once.
  if (is.function(get_built)) {
    built <- get_built()
    if (!is.null(built) && length(built$data) >= layer_index) {
      ld <- built$data[[layer_index]]
      if (is.data.frame(ld) && "flipped_aes" %in% names(ld) &&
          isTRUE(any(ld[["flipped_aes"]]))) {
        return(TRUE)
      }
    }
  }

  FALSE
}

# Reference default geom_params of a source Geom's constructor so
# warn_unsupported = TRUE only reports parameters the caller actually changed.
#' @noRd
sketchify_default_geom_params <- function(geom) {
  cls1    <- class(geom)[[1L]]
  is_int  <- grepl("^GeomInteractive", cls1)
  base_nm <- sub("^Geom(Interactive)?", "", cls1)
  fn_nm   <- paste0("geom_", tolower(gsub("([a-z0-9])([A-Z])", "\\1_\\2", base_nm)))
  ns <- if (is_int) {
    if (!requireNamespace("ggiraph", quietly = TRUE)) return(list())
    fn_nm <- paste0(fn_nm, "_interactive")
    asNamespace("ggiraph")
  } else {
    asNamespace("ggplot2")
  }
  fn <- get0(fn_nm, envir = ns, mode = "function", inherits = FALSE)
  if (!is.null(fn)) {
    def_layer <- tryCatch(
      suppressMessages(suppressWarnings(fn())),
      error = function(e) NULL
    )
    if (!is.null(def_layer) && is.environment(def_layer)) {
      return(def_layer[["geom_params"]] %||% list())
    }
  }
  list()
}

# Convert one cloned layer to its sketch counterpart and inject accepted sketch
# parameters cleanly without triggering unknown-parameter warnings.
#' @noRd
sketchify_layer <- function(layer, layer_index, sketch_params,
                            plot_mapping = NULL,
                            warn_unsupported = FALSE,
                            get_built = NULL) {
  layer <- clone_layer(layer)
  res   <- resolve_sketch_target(layer$geom)

  if (identical(res$status, "already_sketch")) {
    return(layer)
  }

  if (identical(res$status, "unsupported")) {
    if (isTRUE(warn_unsupported)) {
      cli::cli_inform(
        "Layer {layer_index} ({.cls {class(layer$geom)[[1L]]}}) has no sketch counterpart; left unchanged."
      )
    }
    return(layer)
  }

  # Plain GeomText / GeomLabel stay as ggplot2's text geoms and receive the
  # handwriting font family when unset (matching geom_sketch_text()).
  if (is.null(res$target)) {
    if (isTRUE(res$is_text) &&
        is.null(layer$aes_params[["family"]]) &&
        !is_aes_mapped(layer, "family", plot_mapping)) {
      fam <- resolve_label_family(NULL)
      if (nzchar(fam)) layer$aes_params[["family"]] <- fam
    }
    return(layer)
  }

  target <- res$target

  # No GeomSketch* target draws flipped (horizontal) data, so leave those
  # layers as they are.
  if (is_horizontal_layer(layer, layer_index,
                          plot_mapping = plot_mapping,
                          get_built = get_built)) {
    if (isTRUE(warn_unsupported)) {
      cli::cli_inform(
        "Layer {layer_index} ({.cls {class(layer$geom)[[1L]]}}) is horizontally oriented; left unchanged."
      )
    }
    return(layer)
  }

  target_params <- setdiff(target$parameters(extra = TRUE), "...")
  target_aes    <- target$aesthetics()

  # Inform about non-internal source parameters explicitly set by the caller
  # (ignoring untouched constructor defaults) that are dropped on conversion.
  if (isTRUE(warn_unsupported) && length(layer$geom_params) > 0L) {
    def_gp <- sketchify_default_geom_params(layer$geom)
    dropped <- setdiff(
      names(layer$geom_params),
      c(target_params, "na.rm", ".ipar", "orientation",
        "outlier.shape", "outlier_gp")
    )
    dropped <- dropped[vapply(dropped, function(nm) {
      val <- layer$geom_params[[nm]]
      if (is.null(val)) return(FALSE)
      if (nm %in% names(def_gp) && identical(val, def_gp[[nm]])) return(FALSE)
      TRUE
    }, logical(1L))]
    if (length(dropped) > 0L) {
      cli::cli_inform(
        "Layer {layer_index} ({.cls {class(layer$geom)[[1L]]}}): dropped unsupported parameter(s) {.field {dropped}}."
      )
    }
  }

  # Retain only existing geom_params accepted by the target sketch geom so
  # ggplot2 never warns about source-only parameters (e.g. just, lineend,
  # orientation, outlier_gp, .ipar).
  gp <- layer$geom_params
  if (length(gp) > 0L) {
    gp <- gp[intersect(names(gp), target_params)]
  } else {
    gp <- list()
  }

  # Translate ggplot2's outlier.shape = NA (3.5) / outlier_gp$shape = NA (4.0)
  # into GeomSketchBoxplot's `outliers = FALSE`.
  if (inherits(target, "GeomSketchBoxplot")) {
    out_shape <- layer$geom_params[["outlier.shape"]]
    out_gp    <- layer$geom_params[["outlier_gp"]]
    hide_outliers <- (length(out_shape) == 1L && is.na(out_shape)) ||
      (!is.null(out_gp) && is.list(out_gp) &&
       length(out_gp[["shape"]]) == 1L && is.na(out_gp[["shape"]]))
    if (hide_outliers) {
      gp$outliers <- FALSE
    }
  }

  layer_seed <- seed_offset(sketch_params$base_seed, (layer_index - 1L) * 101L)
  layer_rough <- if (inherits(target, c("GeomSketchPoint", "GeomSketchPointrange"))) {
    sketch_params$roughness * 0.5
  } else {
    sketch_params$roughness
  }
  layer_fill_style <- if (identical(sketch_params$fill_style, "watercolor") &&
                          inherits(target, c("GeomSketchPoint", "GeomSketchPointrange"))) {
    NULL
  } else {
    sketch_params$fill_style
  }
  cand <- list(
    roughness     = layer_rough,
    bowing        = sketch_params$bowing,
    n_passes      = sketch_params$n_passes,
    seed          = layer_seed,
    fill_style    = layer_fill_style,
    hachure_angle = sketch_params$hachure_angle,
    hachure_gap   = sketch_params$hachure_gap,
    fill_weight   = sketch_params$fill_weight
  )
  if (!is.null(sketch_params$medium)) {
    cand$medium <- sketch_params$medium
  }

  for (nm in names(cand)) {
    val <- cand[[nm]]
    if (nm %in% c("roughness", "medium", "fill_style") && nm %in% target_aes) {
      if (!is.null(val) &&
          is.null(layer$aes_params[[nm]]) &&
          !is_aes_mapped(layer, nm, plot_mapping)) {
        layer$aes_params[[nm]] <- val
        if (nm %in% names(gp)) {
          gp[[nm]] <- NULL
        }
      }
    } else if (nm %in% target_params) {
      if (!is.null(val)) gp[[nm]] <- val
    }
  }

  if (isTRUE(res$is_text) &&
      is.null(layer$aes_params[["family"]]) &&
      !is_aes_mapped(layer, "family", plot_mapping)) {
    fam <- resolve_label_family(NULL)
    if (nzchar(fam)) layer$aes_params[["family"]] <- fam
  }

  layer$geom        <- target
  layer$geom_params <- gp
  layer
}

# Layout settings carried from a complete source theme onto the sketch theme,
# e.g. the legend.position of theme_minimal() + theme(legend.position = "none").
# Only values that differ from ggplot2::theme_grey() are carried, so a
# built-in complete theme on its own carries nothing; fonts, colours and
# gridlines come from the sketch theme.
#' @noRd
sketchify_theme_layout <- function(th) {
  ref <- ggplot2::theme_grey()
  out <- list()

  for (nm in c("legend.position", "legend.position.inside", "legend.direction",
               "legend.justification", "legend.location", "legend.box",
               "legend.box.just", "plot.title.position",
               "plot.caption.position", "plot.tag.position", "aspect.ratio")) {
    val <- th[[nm]]
    if (!is.null(val) && !identical(val, ref[[nm]])) out[[nm]] <- val
  }

  # Hidden titles and axis labels.
  for (nm in c("legend.title", "axis.title.x", "axis.title.y",
               "axis.text.x", "axis.text.y")) {
    if (inherits(th[[nm]], "element_blank") &&
        !inherits(ref[[nm]], "element_blank")) {
      out[[nm]] <- ggplot2::element_blank()
    }
  }

  # Rotated or re-justified axis labels.
  for (nm in c("axis.text.x", "axis.text.y", "axis.text.x.bottom",
               "axis.text.x.top", "axis.text.y.left", "axis.text.y.right")) {
    el <- th[[nm]]
    if (!inherits(el, "element_text") || !is.null(out[[nm]])) next
    ref_el <- ref[[nm]]
    args <- list()
    for (prop in c("angle", "hjust", "vjust")) {
      val     <- el[[prop]]
      ref_val <- if (inherits(ref_el, "element_text")) ref_el[[prop]] else NULL
      if (!is.null(val) && !identical(val, ref_val)) args[[prop]] <- val
    }
    if (length(args) > 0L) out[[nm]] <- do.call(ggplot2::element_text, args)
  }

  if (length(out) == 0L) return(NULL)
  do.call(ggplot2::theme, out)
}

# Coerce a plot$theme (which in ggplot2 3.5 can be a plain unclassed list after
# `+ theme(...)`) into a proper `theme` object suitable for `+`.
#' @noRd
as_ggplot_theme <- function(th) {
  if (inherits(th, "theme")) return(th)
  args <- as.list(th)
  nms  <- names(args)
  if (is.null(nms)) return(NULL)
  args <- args[nzchar(nms)]
  if (length(args) == 0L) return(NULL)
  do.call(ggplot2::theme, args)
}

# Base font size of a complete source theme, or NULL when it has none.
#' @noRd
sketchify_theme_base_size <- function(th) {
  txt  <- th[["text"]]
  size <- if (inherits(txt, "element_text")) txt[["size"]] else NULL
  if (is.numeric(size) && length(size) == 1L && is.finite(size) && size > 0) {
    size
  } else {
    NULL
  }
}

# Convert a plot's coordinate system to its sketch counterpart when supported,
# leaving CoordFixed, CoordFlip, CoordTrans/CoordTransform, CoordRadial,
# reversed cartesian coords, and already-sketch coords untouched.
#' @noRd
sketchify_coord <- function(co, seed) {
  if (is.null(co)) return(co)
  if (inherits(co, c("CoordSketch", "CoordSketchPolar", "CoordSketchSf"))) {
    return(co)
  }

  if (inherits(co, "CoordSf")) {
    return(coord_sketch_sf(
      xlim    = co$limits$x,
      ylim    = co$limits$y,
      crs     = co$crs,
      datum   = co$datum,
      expand  = co$expand,
      clip    = co$clip,
      default = isTRUE(co$default),
      seed    = seed
    ))
  }

  if (inherits(co, "CoordPolar")) {
    return(coord_sketch_polar(
      theta     = co$theta,
      start     = co$start,
      direction = co$direction,
      clip      = co$clip,
      seed      = seed
    ))
  }

  # In ggplot2 >= 4.0, coord_fixed() is a CoordCartesian with non-NULL `ratio`,
  # and coord_cartesian(reverse = ...) sets `reverse` to a non-"none" string.
  is_plain_cartesian <- identical(class(co)[[1L]], "CoordCartesian") &&
    is.null(co$ratio) &&
    (is.null(co$reverse) || identical(co$reverse, "none"))

  if (is_plain_cartesian) {
    return(coord_sketch(
      xlim    = co$limits$x,
      ylim    = co$limits$y,
      expand  = co$expand,
      clip    = co$clip,
      default = isTRUE(co$default),
      seed    = seed
    ))
  }

  co
}

#' Convert an existing ggplot2 plot into a hand-drawn sketch
#'
#' `sketchify()` takes any existing [ggplot2::ggplot()] object and converts its
#' layers, coordinate system, and theme into hand-drawn `ggsketch` equivalents
#' in a single call. The original plot object is never modified.
#'
#' All standard `ggplot2` geoms with a `ggsketch` counterpart (bars, columns,
#' histograms, tiles, rectangles, points, lines, steps, paths, segments,
#' curves, spokes, rugs, densities, areas, ribbons, polygons, filled contours,
#' hex bins, boxplots, violins, dotplots, smooths, errorbars, crossbars,
#' lineranges, pointranges, reference lines, `sf` maps, and text/labels) as well
#' as interactive \pkg{ggiraph} layers (`geom_*_interactive()`) are converted
#' automatically. Layers that already use a `ggsketch` geom are left unchanged,
#' so calling `sketchify()` twice is idempotent. Unknown or third-party geoms
#' pass through untouched. Horizontal layers (`orientation = "y"`, such as
#' `geom_bar(aes(y = class))`, `geom_boxplot(aes(hwy, class))` or horizontal
#' error bars and point ranges) also stay as they are, because the sketch geoms
#' draw vertically only.
#'
#' The theme is replaced by [theme_sketch()] (or the `style` preset). Tweaks
#' added with [ggplot2::theme()] alone are re-applied on top. When the plot
#' uses a complete theme such as [ggplot2::theme_minimal()], only its base
#' font size and its layout settings carry over: legend position, direction
#' and justification, title and caption position, aspect ratio, hidden
#' titles or axis labels, and the angle and justification of axis labels.
#'
#' @param plot A [ggplot2::ggplot()] object to convert.
#' @param roughness Non-negative numeric roughness passed to converted layers
#'   (default `1`; `0` draws straight lines).
#' @param bowing Non-negative numeric line bowing passed to converted layers
#'   (default `1`).
#' @param n_passes Positive integer number of ink passes (default `2L`).
#' @param seed Optional integer seed for reproducible wobble. `NULL` uses
#'   `getOption("ggsketch.seed", 1L)`. Multi-layer plots receive staggered
#'   per-layer seeds derived from `seed` so layers do not share identical
#'   wobble.
#' @param fill_style Optional fill pattern override for filled layers, one of
#'   `"hachure"`, `"cross_hatch"`, `"zigzag"`, `"zigzag_line"`, `"scribble"`,
#'   `"dots"`, `"dashed"`, `"stipple"`, `"pencil_shade"`, `"solid"`, or
#'   `"watercolor"`. `NULL` (default) preserves each target sketch geom's own
#'   default fill style; supplying a character string overrides the fill style
#'   on filled layers where `fill_style` is not already mapped.
#' @param hachure_angle Angle of hachure fill lines in degrees (default `45`).
#' @param hachure_gap Optional spacing between hachure lines; `NULL` (default)
#'   chooses an automatic gap.
#' @param fill_weight Stroke weight multiplier for fill patterns (default
#'   `0.5`).
#' @param medium Optional drawing medium from [sketch_media()] (e.g. `"pencil"`,
#'   `"chalk"`, `"brush"`, `"marker"`) applied to layers that support drawing
#'   media. `NULL` (default) keeps each geom's default `"pen"`.
#' @param theme Logical. If `TRUE` (default) and `style` is `NULL`, apply
#'   [theme_sketch()] with `rough_frame`, `paper`, and `seed`. Ignored when
#'   `style` is supplied.
#' @param rough_frame Logical. If `TRUE`, draw gridlines, panel border, axis
#'   ticks, and facet strips hand-drawn via `theme_sketch(rough_frame = TRUE)`
#'   or `sketch_style(..., rough_frame = TRUE)`. Default `FALSE`.
#' @param paper Paper ground from [sketch_papers()] (default `"none"`), passed
#'   to [theme_sketch()] when `theme = TRUE` and `style = NULL`.
#' @param style Optional style preset from [sketch_styles()] (e.g.
#'   `"chalkboard"`, `"notebook"`, `"blueprint"`, `"field_notes"`, `"graphite"`,
#'   `"whiteboard"`). Applied with `palette = FALSE` so any existing colour or
#'   fill scales on `plot` are preserved.
#' @param coord Logical. If `TRUE` (default), convert plain Cartesian, polar,
#'   and `sf` coordinate systems to [coord_sketch()], [coord_sketch_polar()],
#'   and [coord_sketch_sf()] respectively. Fixed-ratio, flipped, transformed,
#'   radial, and already-sketch coordinate systems are left unchanged.
#' @param warn_unsupported Logical. If `TRUE`, emit an informational message
#'   for each layer whose geom has no `ggsketch` counterpart, is horizontally
#'   oriented, or drops unsupported source parameters. Default `FALSE`.
#' @return A new [ggplot2::ggplot()] object with sketch layers, coordinate
#'   system, and theme applied.
#' @family sketch-style
#' @export
#' @examples
#' library(ggplot2)
#'
#' p <- ggplot(mtcars, aes(wt, mpg, colour = factor(cyl))) +
#'   geom_point(size = 2.5) +
#'   geom_smooth(method = "lm", formula = y ~ x, se = FALSE)
#'
#' sketchify(p, seed = 1L)
#'
#' # Combine with a style preset, rough frame, and pencil medium:
#' sketchify(p, style = "field_notes", medium = "pencil",
#'           rough_frame = TRUE, seed = 1L)
sketchify <- function(plot,
                      roughness        = 1,
                      bowing           = 1,
                      n_passes         = 2L,
                      seed             = NULL,
                      fill_style       = NULL,
                      hachure_angle    = 45,
                      hachure_gap      = NULL,
                      fill_weight      = 0.5,
                      medium           = NULL,
                      theme            = TRUE,
                      rough_frame      = FALSE,
                      paper            = "none",
                      style            = NULL,
                      coord            = TRUE,
                      warn_unsupported = FALSE) {
  if (!is_ggplot_obj(plot)) {
    cli::cli_abort("{.arg plot} must be a {.cls ggplot} object.")
  }
  if (!is.numeric(roughness) || length(roughness) != 1L ||
      is.na(roughness) || !is.finite(roughness) || roughness < 0) {
    cli::cli_abort("{.arg roughness} must be a single finite number >= 0.")
  }
  if (!is.numeric(bowing) || length(bowing) != 1L ||
      is.na(bowing) || !is.finite(bowing) || bowing < 0) {
    cli::cli_abort("{.arg bowing} must be a single finite number >= 0.")
  }
  if (!is.numeric(n_passes) || length(n_passes) != 1L ||
      is.na(n_passes) || !is.finite(n_passes) || n_passes < 1) {
    cli::cli_abort("{.arg n_passes} must be a single finite number >= 1.")
  }
  if (!is.null(seed) && (!is.numeric(seed) || length(seed) != 1L ||
      is.na(seed) || !is.finite(seed))) {
    cli::cli_abort("{.arg seed} must be {.code NULL} or a single finite number.")
  }
  if (!is.null(fill_style)) {
    check_fill_style(fill_style)
  }
  if (!is.numeric(hachure_angle) || length(hachure_angle) != 1L ||
      is.na(hachure_angle) || !is.finite(hachure_angle)) {
    cli::cli_abort("{.arg hachure_angle} must be a single finite number.")
  }
  if (!is.null(hachure_gap) && (!is.numeric(hachure_gap) ||
      length(hachure_gap) != 1L || is.na(hachure_gap) ||
      !is.finite(hachure_gap) || hachure_gap <= 0)) {
    cli::cli_abort("{.arg hachure_gap} must be {.code NULL} or a single positive number.")
  }
  if (!is.numeric(fill_weight) || length(fill_weight) != 1L ||
      is.na(fill_weight) || !is.finite(fill_weight) || fill_weight <= 0) {
    cli::cli_abort("{.arg fill_weight} must be a single positive finite number.")
  }
  if (!is.null(medium)) {
    check_medium(medium)
  }
  check_paper(paper)
  if (!is.null(style)) {
    if (!is.character(style) || length(style) != 1L ||
        !style %in% sketch_styles()) {
      cli::cli_abort(
        "{.arg style} must be one of {.or {sketch_styles()}}, not {.val {style}}."
      )
    }
  }
  for (flag_nm in c("theme", "rough_frame", "coord", "warn_unsupported")) {
    val <- get(flag_nm)
    if (!is.logical(val) || length(val) != 1L || is.na(val)) {
      cli::cli_abort("{.arg {flag_nm}} must be {.code TRUE} or {.code FALSE}.")
    }
  }

  base_seed <- resolve_seed(seed)
  sketch_params <- list(
    roughness     = as.double(roughness),
    bowing        = as.double(bowing),
    n_passes      = as.integer(n_passes),
    base_seed     = base_seed,
    fill_style    = fill_style,
    hachure_angle = as.double(hachure_angle),
    hachure_gap   = hachure_gap,
    fill_weight   = as.double(fill_weight),
    medium        = medium
  )

  orig_theme <- plot$theme
  out <- plot
  # Clone mutable ScalesList environment so downstream `+ scale_*()` on `out`
  # can never mutate the caller's original `plot`.
  if (!is.null(out$scales) && is.function(out$scales$clone)) {
    out$scales <- out$scales$clone()
  }

  # Lazy cached build for horizontal-orientation fallback detection (at most
  # once per sketchify() call, and only when a candidate layer needs it). The
  # build runs on a copy with cloned scales and layers, because ggplot_build()
  # trains scales and stores computed_* fields on each layer, and preserves the
  # caller's `.Random.seed`.
  built_done  <- FALSE
  built_cache <- NULL
  get_built <- function() {
    if (!built_done) {
      built_done  <<- TRUE
      probe <- plot
      if (!is.null(probe$scales) && is.function(probe$scales$clone)) {
        probe$scales <- probe$scales$clone()
      }
      probe$layers <- lapply(plot$layers, clone_layer)
      built_cache <<- withr::with_preserve_seed(suppressMessages(suppressWarnings(
        tryCatch(ggplot2::ggplot_build(probe), error = function(e) NULL)
      )))
    }
    built_cache
  }

  # Clone and convert every layer without mutating the original plot's layers.
  if (length(out$layers) > 0L) {
    out$layers <- lapply(seq_along(out$layers), function(i) {
      sketchify_layer(
        out$layers[[i]],
        layer_index      = i,
        sketch_params    = sketch_params,
        plot_mapping     = out$mapping,
        warn_unsupported = warn_unsupported,
        get_built        = get_built
      )
    })
  }

  # Coordinate system conversion (assigned directly to avoid replacement notes).
  if (isTRUE(coord)) {
    out$coordinates <- sketchify_coord(out$coordinates, seed = seed)
  }

  # Theme / style application. A complete source theme (theme_bw(base_size =
  # 20), ...) passes on its base font size.
  orig_complete <- length(orig_theme) > 0L &&
    isTRUE(attr(orig_theme, "complete"))
  size_args <- list()
  if (orig_complete) {
    base_size <- sketchify_theme_base_size(orig_theme)
    if (!is.null(base_size)) size_args$base_size <- base_size
  }

  theme_applied <- FALSE
  if (!is.null(style)) {
    out <- out + do.call(sketch_style, c(
      list(style, palette = FALSE, rough_frame = rough_frame, seed = seed),
      size_args
    ))
    theme_applied <- TRUE
  } else if (isTRUE(theme)) {
    out <- out + do.call(theme_sketch, c(
      list(rough_frame = rough_frame, paper = paper, seed = seed),
      size_args
    ))
    theme_applied <- TRUE
  }

  # Preserve user-supplied theme() tweaks (e.g. legend.position, rotated axis
  # labels). A non-complete theme is re-applied whole; a complete theme such
  # as theme_minimal() + theme(legend.position = "none") is replaced by the
  # sketch theme, keeping only its layout settings.
  if (theme_applied && length(orig_theme) > 0L) {
    if (!orig_complete) {
      th_obj <- as_ggplot_theme(orig_theme)
      if (!is.null(th_obj)) out <- out + th_obj
    } else {
      layout <- sketchify_theme_layout(orig_theme)
      if (!is.null(layout)) out <- out + layout
    }
  }

  out
}
