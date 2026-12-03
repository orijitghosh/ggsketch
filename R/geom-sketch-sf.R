# Tier B flagship: geom_sketch_sf() - hand-drawn simple-features maps.
#
# Built the way ggplot2's own geom_sf() is: layer_sf() and stat_sf() find the
# geometry column and its bounding box, and coord_sf() projects it and draws
# the graticule. GeomSketchSf then walks each feature's geometry (already
# projected and rescaled by the coord) into rings, lines and points and draws
# them with the sketch grobs: polygons as hole-aware bands, lines as sketch
# paths, points as rough ellipses. Each geometry kind takes its default
# aesthetics from the matching sketch geom. The walk reads the sfg structure
# directly, so sf itself is only needed to have sf data at all.

# ---- geometry extraction (structure walk, no sf functions needed) -----------

# An sfg's class is c("XY", "<TYPE>", "sfg"); unclass() exposes the nested
# matrices/vectors. We pull (multi)polygon rings, (multi)line pieces, and
# (multi)points without any coordinate-reference maths.
sfg_type <- function(g) class(g)[[2L]]

sfg_rings <- function(g) {
  m <- unclass(g)
  switch(sfg_type(g),
    POLYGON      = m,                 # list of ring matrices
    MULTIPOLYGON = do.call(c, m),     # flatten polygons -> list of rings
    list()
  )
}

sfg_lines <- function(g) {
  m <- unclass(g)
  switch(sfg_type(g),
    LINESTRING      = list(m),
    MULTILINESTRING = m,
    list()
  )
}

sfg_points <- function(g) {
  m <- unclass(g)
  switch(sfg_type(g),
    POINT      = matrix(m, nrow = 1L),
    MULTIPOINT = m,
    matrix(numeric(0), 0L, 2L)
  )
}

# The rings, line pieces and points of one feature, gathering the members of a
# GEOMETRYCOLLECTION.
sfg_parts <- function(g) {
  if (sfg_type(g) == "GEOMETRYCOLLECTION") {
    parts <- lapply(unclass(g), sfg_parts)
    return(list(
      rings  = do.call(c, lapply(parts, `[[`, "rings")),
      lines  = do.call(c, lapply(parts, `[[`, "lines")),
      points = do.call(rbind, c(list(matrix(numeric(0), 0L, 2L)),
                                lapply(parts, `[[`, "points")))
    ))
  }
  list(rings = sfg_rings(g), lines = sfg_lines(g),
       points = sfg_points(g)[, 1:2, drop = FALSE])
}

# Every vertex of a geometry column as flat vectors: its x and y, the feature
# (row) it belongs to, its piece (a ring, a line, or a feature's points;
# numbered across the column) and that piece's kind.
sf_vertices <- function(geometry) {
  parts <- lapply(geometry, sfg_parts)
  mats  <- lapply(parts, function(p) c(p$rings, p$lines, list(p$points)))
  kinds <- lapply(parts, function(p) {
    c(rep("ring", length(p$rings)), rep("line", length(p$lines)), "point")
  })
  per_feature <- lengths(mats)
  mats <- unlist(mats, recursive = FALSE)
  if (length(mats) == 0L) {
    return(list(x = numeric(0), y = numeric(0), feature = integer(0),
                piece = integer(0), kind = character(0)))
  }
  rows <- vapply(mats, NROW, integer(1L))
  xy   <- do.call(rbind, lapply(mats, function(m) m[, 1:2, drop = FALSE]))
  list(
    x       = as.numeric(xy[, 1L]),
    y       = as.numeric(xy[, 2L]),
    feature = rep(rep(seq_along(geometry), per_feature), rows),
    piece   = rep(seq_along(mats), rows),
    kind    = rep(unlist(kinds, use.names = FALSE), rows)
  )
}

# Which sketch geom supplies a feature's defaults: "point", "line", "other"
# (polygons) or "collection". Legend keys on ggplot2 >= 4.0 carry the layer's
# legend type ("point", "line", "other" or "polygon") as their geometry.
sf_kind <- function(geometry) {
  if (is.null(geometry)) return(NULL)
  type <- if (is.character(geometry)) geometry else
    vapply(geometry, sfg_type, character(1L), USE.NAMES = FALSE)
  kind <- rep("other", length(type))
  kind[type %in% c("point", "POINT", "MULTIPOINT")] <- "point"
  kind[type %in% c("line", "LINESTRING", "MULTILINESTRING", "CIRCULARSTRING",
                   "COMPOUNDCURVE", "MULTICURVE", "CURVE")] <- "line"
  kind[type %in% c("collection", "GEOMETRYCOLLECTION")] <- "collection"
  kind
}

# Legend keys on ggplot2 < 4.0 arrive without a geometry column, so the key's
# missing aesthetics come from the matching sketch geom here instead. Only
# constant defaults apply; theme lookups (ggplot2 >= 4.0) never reach here.
sf_key_defaults <- function(data, geom) {
  defaults <- geom$default_aes
  for (nm in setdiff(names(defaults), names(data))) {
    value <- defaults[[nm]]
    if (rlang::is_quosure(value)) value <- rlang::quo_get_expr(value)
    if (!is.null(value) && !is.call(value) && !is.symbol(value)) {
      data[[nm]] <- value
    }
  }
  data
}

# ---- GeomSketchSfPolygon (hole-aware) ---------------------------------------

# A hole-aware ring geom on plain x/y (rings split by `subgroup`). Its
# default_aes are the polygon defaults geom_sketch_sf() uses.

#' @rdname geom_sketch_sf
#' @export
GeomSketchSfPolygon <- ggplot2::ggproto(
  "GeomSketchSfPolygon", ggplot2::Geom,

  required_aes = c("x", "y"),

  default_aes = ggplot2::aes(
    colour     = "grey30",
    fill       = "grey80",
    linewidth  = 0.4,
    linetype   = 1,
    alpha      = NA,
    subgroup   = NULL,
    fill_style = "hachure"
  ),

  draw_key = draw_key_sketch_polygon,

  parameters = function(self, extra = FALSE) {
    c("roughness", "bowing", "n_passes", "seed",
      "hachure_angle", "hachure_gap", "fill_weight",
      "fill_roughness", "fill_seed", "na.rm")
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
                         ...) {
    if (nrow(data) < 3L) return(nullGrob())
    coords <- coord$transform(data, panel_params)
    sp     <- resolve_sketch_params(roughness, bowing, n_passes, seed)
    first  <- data[1L, , drop = FALSE]
    fs     <- resolve_row_fill_style(first$fill_style, fill_style)[1L]

    # Split into rings by subgroup (holes / multipolygon parts); the band grob
    # fills with an even-odd rule so nested rings cut out as holes.
    sg <- coords$subgroup %||% rep(1L, nrow(coords))
    rings <- lapply(split(seq_len(nrow(coords)), sg), function(ix) {
      list(x = coords$x[ix], y = coords$y[ix])
    })
    rings <- Filter(function(r) length(r$x) >= 3L, rings)
    if (length(rings) == 0L) return(nullGrob())

    sketch_band_grob(
      rings          = rings,
      roughness      = sp$roughness, bowing = sp$bowing,
      n_passes       = sp$n_passes,  seed   = sp$seed,
      fill_style     = fs, hachure_angle = hachure_angle,
      hachure_gap    = hachure_gap, fill_weight = fill_weight,
      fill_roughness = fill_roughness, fill_seed = fill_seed,
      fill_col       = scales::alpha(first$fill, first$alpha),
      outline_gp     = gpar(
        col = scales::alpha(first$colour, first$alpha),
        lwd = first$linewidth * ggplot2::.pt,
        lty = first$linetype, lineend = "round", linejoin = "round"
      )
    )
  }
)

# ---- GeomSketchSf -----------------------------------------------------------

#' @rdname geom_sketch_sf
#' @export
GeomSketchSf <- ggplot2::ggproto(
  "GeomSketchSf", ggplot2::Geom,

  required_aes = "geometry",

  # The colours, widths, point sizes and shapes depend on each feature's
  # geometry, so they are filled in per kind by use_defaults() below.
  default_aes = ggplot2::aes(
    shape      = NULL,
    colour     = NULL,
    fill       = NULL,
    size       = NULL,
    linewidth  = NULL,
    linetype   = 1,
    alpha      = NA,
    stroke     = 0.5,
    fill_style = NULL
  ),

  # Points take geom_sketch_point()'s defaults, lines geom_sketch_path()'s and
  # polygons GeomSketchSfPolygon's. A geometry collection gets the polygon
  # defaults plus a point size.
  use_defaults = function(self, data, params = list(),
                          modifiers = ggplot2::aes(), default_aes = NULL,
                          ...) {
    has_da <- "default_aes" %in% names(formals(ggplot2::Geom$use_defaults))
    call_ud <- function(geom, d, da = default_aes) {
      if (has_da) {
        geom$use_defaults(d, params, modifiers, default_aes = da, ...)
      } else {
        geom$use_defaults(d, params, modifiers, ...)
      }
    }
    kind <- sf_kind(data$geometry)
    if (is.null(kind)) {
      return(call_ud(ggplot2::ggproto_parent(ggplot2::Geom, self), data))
    }
    geoms <- list(point = GeomSketchPoint, line = GeomSketchPath,
                  other = GeomSketchSfPolygon,
                  collection = GeomSketchSfPolygon)
    index <- split(seq_len(nrow(data)), factor(kind, names(geoms)))
    cols  <- setdiff(names(data), "geometry")
    out   <- data
    for (k in names(geoms)) {
      rows <- index[[k]]
      if (length(rows) == 0L) next
      if (k == "collection") {
        coll_aes <- default_aes
        if (is.null(coll_aes)) {
          coll_aes <- GeomSketchSfPolygon$default_aes
          pt_aes   <- GeomSketchPoint$default_aes
          for (nm in setdiff(names(pt_aes), c(names(coll_aes), "roughness"))) {
            coll_aes[[nm]] <- pt_aes[[nm]]
          }
        }
        if (has_da) {
          part <- ggplot2::ggproto_parent(ggplot2::Geom, self)$use_defaults(
            data[rows, cols, drop = FALSE], params, modifiers,
            default_aes = coll_aes, ...
          )
        } else {
          coll_geom <- ggplot2::ggproto(NULL, GeomSketchSfPolygon,
                                        default_aes = coll_aes)
          part <- coll_geom$use_defaults(
            data[rows, cols, drop = FALSE], params, modifiers, ...
          )
        }
      } else {
        part <- call_ud(geoms[[k]], data[rows, cols, drop = FALSE])
      }
      part$roughness <- NULL  # points follow the layer's roughness instead
      for (nm in names(part)) {
        if (is.null(out[[nm]])) {
          out[[nm]] <- part[[nm]][rep(NA_integer_, nrow(out))]
        }
        out[[nm]][rows] <- part[[nm]]
      }
    }
    out
  },

  handle_na = function(self, data, params) data,

  parameters = function(self, extra = FALSE) {
    c("legend", "roughness", "bowing", "n_passes", "seed",
      "hachure_angle", "hachure_gap", "fill_weight",
      "fill_roughness", "fill_seed", "na.rm")
  },

  draw_key = function(data, params, size) {
    switch(params$legend %||% "other",
      point = {
        params$roughness  <- (params$roughness %||% 1) * 0.5
        params$fill_style <- "solid"
        key_data <- sf_key_defaults(data, GeomSketchPoint)
        key_data$roughness <- NULL
        key_data$fill_style <- "solid"
        draw_key_sketch_point(key_data, params, size)
      },
      line = draw_key_sketch_path(sf_key_defaults(data, GeomSketchPath),
                                  params, size),
      draw_key_sketch_polygon(sf_key_defaults(data, GeomSketchSfPolygon),
                              params, size)
    )
  },

  draw_panel = function(self, data, panel_params, coord, legend = NULL,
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
                        na.rm          = FALSE) {
    n <- nrow(data)
    if (n == 0L) return(nullGrob())

    # coord_sf() projects the geometry column and rescales it to npc itself;
    # any other coord gets the vertices as plain x/y positions.
    on_sf <- inherits(coord, "CoordSf")
    if (on_sf) data <- coord$transform(data, panel_params)
    v <- sf_vertices(data$geometry)
    if (!on_sf && length(v$x)) {
      xy  <- coord$transform(data.frame(x = v$x, y = v$y), panel_params)
      v$x <- xy$x
      v$y <- xy$y
    }
    ok <- is.finite(v$x) & is.finite(v$y)
    v  <- lapply(v, `[`, ok)
    sp <- resolve_sketch_params(roughness, bowing, n_passes, seed)

    # An interactive layer (geom_sketch_sf_interactive()) gives each grob the
    # tooltip and other ggiraph columns of the features it draws.
    tag <- if (inherits(self, "GeomSketchSfInteractive")) {
      function(grob, f) tag_interactive(grob, data, f)
    } else {
      function(grob, f) grob
    }

    # Points are roughened at half the layer's roughness: the default 1 gives
    # the 0.5 that geom_sketch_point() uses.
    point_grob <- function(ix, seed) {
      f <- v$feature[ix]
      tag(sketch_point_grob(
        x = v$x[ix], y = v$y[ix],
        size      = (data$size %||% rep(1.5, n))[f],
        roughness = sp$roughness * 0.5,
        n_passes  = sp$n_passes,
        seed      = seed,
        shape     = point_shape((data$shape %||% rep(1, n))[f]),
        fill      = scales::alpha((data[["fill"]] %||% rep(NA, n))[f], data$alpha[f]),
        gp        = gpar(
          col     = scales::alpha(data$colour[f], data$alpha[f]),
          lwd     = (data$stroke %||% rep(0.5, n))[f] * ggplot2::.pt,
          lineend = "round"
        )
      ), f)
    }

    feature_grobs <- function(i, ix) {
      s    <- seed_offset(sp$seed, (i - 1L) * 97L)
      kind <- v$kind[ix]
      gp   <- outline_gpar(data$colour[i], data$linewidth[i] %||% 0.5,
                           data$linetype[i] %||% 1, data$alpha[i])
      out  <- list()

      # Holes and multipolygon parts are rings of one band, filled even-odd.
      ring <- ix[kind == "ring"]
      rings <- lapply(unname(split(ring, v$piece[ring])), function(r) {
        list(x = v$x[r], y = v$y[r])
      })
      rings <- Filter(function(r) length(r$x) >= 3L, rings)
      if (length(rings)) {
        fs_i <- resolve_row_fill_style(
          if (!is.null(data[["fill_style"]])) data[["fill_style"]][i],
          fill_style
        )[1L]
        out <- c(out, list(tag(sketch_band_grob(
          rings          = rings,
          roughness      = sp$roughness, bowing = sp$bowing,
          n_passes       = sp$n_passes,  seed   = s,
          fill_style     = fs_i, hachure_angle = hachure_angle,
          hachure_gap    = hachure_gap, fill_weight = fill_weight,
          fill_roughness = fill_roughness,
          fill_seed      = if (!is.null(fill_seed))
            seed_offset(resolve_seed(fill_seed), (i - 1L) * 97L),
          fill_col       = scales::alpha(data[["fill"]][i] %||% NA, data$alpha[i]),
          outline_gp     = gp
        ), i)))
      }
      line <- ix[kind == "line"]
      if (length(line)) {
        out <- c(out, list(tag(sketch_path_grob(
          v$x[line], v$y[line], id = v$piece[line],
          roughness = sp$roughness, bowing = sp$bowing,
          n_passes = sp$n_passes, seed = seed_offset(s, 1L), gp = gp
        ), i)))
      }
      pts <- ix[kind == "point"]
      if (length(pts)) out <- c(out, list(point_grob(pts, seed_offset(s, 2L))))
      out
    }

    # Draw in data order. Runs of consecutive point features share one batched
    # point grob; every other feature is drawn on its own.
    by_feature <- split(seq_along(v$x), factor(v$feature, seq_len(n)))
    point_only <- vapply(by_feature, function(ix) {
      length(ix) > 0L && all(v$kind[ix] == "point")
    }, logical(1L), USE.NAMES = FALSE)
    run <- cumsum(!point_only | !c(FALSE, point_only[-n]))
    grobs <- lapply(unname(split(seq_len(n), run)), function(f) {
      if (point_only[[f[1L]]]) {
        list(point_grob(unlist(by_feature[f], use.names = FALSE),
                        seed_offset(sp$seed, (f[1L] - 1L) * 97L)))
      } else {
        feature_grobs(f, by_feature[[f]])
      }
    })
    grobs <- do.call(c, grobs)
    if (length(grobs) == 0L) return(nullGrob())
    gTree(children = do.call(gList, grobs))
  }
)

# ---- geom_sketch_sf ---------------------------------------------------------

#' Sketchy simple-features (sf) maps
#'
#' A hand-drawn take on [ggplot2::geom_sf()]. Roughens the boundaries of sf
#' geometry: `(MULTI)POLYGON` features are filled with a hole-aware hachure (or
#' any `fill_style`), `(MULTI)LINESTRING` features become sketch paths, and
#' `(MULTI)POINT` features become sketch points. One layer draws whichever
#' geometry types are present, geometry collections included.
#'
#' Requires the \pkg{sf} package. Like `geom_sf()` the layer is built on
#' [ggplot2::stat_sf()] and [ggplot2::coord_sf()]: it finds the geometry column
#' of the plot's or the layer's data on its own (so `ggplot(my_sf) +
#' geom_sketch_sf()` works), the map is drawn in the data's coordinate
#' reference system or the one given to `coord_sf(crs = )`, and `coord_sf()`
#' draws the graticule. Under another coord, such as `coord_fixed()`, the
#' geometry is drawn unprojected in its own units.
#'
#' The layer's default coord is a [coord_sketch_sf()] that draws the graticule
#' hand-drawn when the theme's major grid lines are [element_sketch_line()]s,
#' as under `theme_sketch(rough_frame = TRUE)`, and crisp otherwise. To set a
#' projection and keep that, add `coord_sketch_sf(crs = )` rather than
#' `coord_sf(crs = )`; `coord_sketch_sf()` also roughens the graticule under
#' any theme.
#'
#' Unmapped aesthetics default per geometry: polygons take a grey hachure with
#' a dark outline, lines and points the defaults of [geom_sketch_path()] and
#' [geom_sketch_point()].
#'
#' @param mapping Aesthetic mappings created by [ggplot2::aes()], referring to
#'   columns of the data (e.g. `aes(fill = pop)`). The geometry column is found
#'   automatically; map `geometry` only to pick a different one.
#' @param data An `sf` object, or a bare `sfc` geometry column. `NULL` (the
#'   default) uses the plot's data.
#' @param stat,position The statistical transformation and position
#'   adjustment; as for [ggplot2::geom_sf()].
#' @param fill_style Fill style for polygon features: one of
#'   [sketch_fill_styles()] (including `"watercolor"`). `NULL` (default) uses
#'   `default_aes` (`"hachure"`), or map it per feature with
#'   `aes(fill_style = )` and [scale_fill_style_discrete()].
#' @param roughness,bowing,n_passes,seed Sketch parameters; see
#'   [geom_sketch_path()]. Points are roughened at half `roughness`.
#' @param na.rm Remove missing values silently? Default `FALSE`.
#' @param show.legend Logical, or one of `"point"`, `"line"` or `"polygon"` to
#'   choose the kind of legend key, as for `geom_sf()`.
#' @param inherit.aes If `TRUE` (the default, as for `geom_sf()`), combine the
#'   layer's mapping with the plot's.
#' @param ... Other arguments passed on to [ggplot2::layer_sf()]: fixed
#'   aesthetics such as `colour = "navy"` or `linewidth = 0.3`, and the fill
#'   parameters `hachure_angle`, `hachure_gap` (device inches; `NULL` picks 15%
#'   of each polygon's smaller drawn extent, clamped to \[0.04, 0.15\] inches),
#'   `fill_weight`, `fill_roughness` and `fill_seed` (see
#'   [geom_sketch_polygon()]).
#' @return A list holding the layer and a default coord, a
#'   [coord_sketch_sf()] (a [ggplot2::coord_sf()] that draws the graticule as
#'   the theme draws its grid lines), as `geom_sf()` returns; add it to a plot
#'   with `+`.
#' @family sketch-geoms
#' @export
#' @examplesIf requireNamespace("sf", quietly = TRUE)
#' library(ggplot2)
#' nc <- sf::st_read(system.file("shape/nc.shp", package = "sf"), quiet = TRUE)
#' ggplot(nc) +
#'   geom_sketch_sf(aes(fill = AREA), seed = 1L) +
#'   scale_fill_viridis_c() +
#'   theme_void()
#'
#' # coord_sf() projects the map
#' ggplot(nc[1:20, ]) +
#'   geom_sketch_sf(fill_style = "cross_hatch", seed = 2L) +
#'   coord_sf(crs = 32119)
#'
#' # coord_sketch_sf() projects it too, with a hand-drawn graticule
#' ggplot(nc[1:20, ]) +
#'   geom_sketch_sf(fill_style = "cross_hatch", seed = 2L) +
#'   coord_sketch_sf(crs = 32119, seed = 2L)
geom_sketch_sf <- function(mapping     = ggplot2::aes(),
                           data        = NULL,
                           stat        = "sf",
                           position    = "identity",
                           ...,
                           fill_style  = NULL,
                           roughness   = 1,
                           bowing      = 1,
                           n_passes    = 2L,
                           seed        = NULL,
                           na.rm       = FALSE,
                           show.legend = NA,
                           inherit.aes = TRUE) {
  if (!requireNamespace("sf", quietly = TRUE)) {
    cli::cli_abort(c(
      "{.pkg sf} is required for {.fn geom_sketch_sf}.",
      "i" = 'Install it with {.run install.packages("sf")}.'
    ))
  }
  if (!is.null(fill_style)) check_fill_style(fill_style)
  if (inherits(data, "sfc")) data <- sf::st_sf(geometry = data)
  if (is.data.frame(data) &&
      !any(vapply(data, inherits, logical(1L), what = "sfc"))) {
    cli::cli_abort(c(
      "{.arg data} must be an {.cls sf} object or an {.cls sfc} geometry column.",
      "i" = "Leave it out to use the plot's data, e.g. {.code ggplot(my_sf) + geom_sketch_sf()}."
    ))
  }

  params <- rlang::list2(
    roughness = roughness, bowing = bowing,
    n_passes = as.integer(n_passes), seed = seed, na.rm = na.rm, ...
  )
  if (!is.null(fill_style)) params$fill_style <- fill_style

  c(
    ggplot2::layer_sf(
      geom        = GeomSketchSf,
      data        = data,
      mapping     = mapping,
      stat        = stat,
      position    = position,
      show.legend = show.legend,
      inherit.aes = inherit.aes,
      params      = params
    ),
    coord_sketch_sf(default = TRUE, rough_grid = FALSE, rough_ticks = FALSE)
  )
}
