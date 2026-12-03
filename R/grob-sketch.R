# Layer 2 - sketch grobs with makeContent() (P2-T1)
# Roughening happens in inch space inside makeContent() (R4, T-CORE-05).

# Pick element `i` from each component of a gpar, recycling scalars. Aesthetics
# (colour, lwd, alpha, ...) arrive as per-row vectors when a single draw call
# covers many shapes (e.g. a continuous colour scale = one group); applying the
# whole vector to each shape's grob would make grid use only the first value, so
# every shape would share one colour. Subsetting per shape fixes that.
#' @noRd
index_gpar <- function(gp, i) {
  parts <- unclass(gp)
  if (length(parts) == 0L) return(gp)
  parts <- lapply(parts, function(v) {
    if (length(v) > 1L) v[[((i - 1L) %% length(v)) + 1L]] else v
  })
  do.call(grid::gpar, parts)
}

# The batched form of index_gpar(): shape i's value of every per-shape
# component (recycled the same way), repeated for each of its `each` strokes,
# so a single polylineGrob(id = ) can draw what used to be one grob per stroke.
#' @noRd
stroke_gpar <- function(gp, n, each = 1L) {
  parts <- unclass(gp)
  if (length(parts) == 0L) return(gp)
  parts <- lapply(parts, function(v) {
    if (length(v) > 1L) rep(v[((seq_len(n) - 1L) %% length(v)) + 1L], each = each)
    else v
  })
  do.call(grid::gpar, parts)
}

# Multiply a colour's existing alpha channel by `factor` (in [0, 1]).
# Preserves user-supplied transparency (e.g. `scales::alpha("tomato", 0.3)`
# from ggplot2's `alpha` aesthetic) when layering translucent watercolour washes
# and granulation specks. Returns NA_character_ when `col` is NA or the
# effective alpha is <= 0.
#' @noRd
mul_alpha <- function(col, factor) {
  if (length(col) == 0L || all(is.na(col))) return(NA_character_)
  if (!is.numeric(factor) || length(factor) == 0L || all(!is.finite(factor))) {
    return(rep(NA_character_, length(col)))
  }
  rgba <- grDevices::col2rgb(col, alpha = TRUE)
  a    <- (rgba[4L, ] / 255) * factor
  out  <- rep(NA_character_, length(col))
  keep <- !is.na(col) & is.finite(a) & a > 0
  if (any(keep)) {
    out[keep] <- scales::alpha(col[keep], pmin(1, a[keep]))
  }
  out
}

# Sweep-line wet-on-wet pigment bleed across overlapping wash polygons/ellipses.
# Precomputes bounding boxes, sorts by xmin to break early once x-intervals
# separate, and caps processed overlapping pairs via `ggsketch.max_bleed_pairs`
# so dense multi-shape watercolour plots stay fast.
#' @noRd
wash_bleed_grobs <- function(wash_polys, ph = NULL) {
  n_w <- length(wash_polys)
  if (n_w < 2L) return(list())

  max_opt <- getOption("ggsketch.max_bleed_pairs", 200L)
  if (!is.numeric(max_opt) || length(max_opt) != 1L || is.na(max_opt)) {
    max_pairs <- 200L
  } else if (is.infinite(max_opt)) {
    max_pairs <- if (max_opt > 0) .Machine$integer.max else 0L
  } else if (max_opt < 1) {
    max_pairs <- 0L
  } else {
    max_pairs <- as.integer(floor(max_opt))
  }
  if (max_pairs <= 0L) return(list())

  xmin <- vapply(wash_polys, function(p) min(p$x), numeric(1L))
  xmax <- vapply(wash_polys, function(p) max(p$x), numeric(1L))
  ymin <- vapply(wash_polys, function(p) min(p$y), numeric(1L))
  ymax <- vapply(wash_polys, function(p) max(p$y), numeric(1L))
  ord  <- order(xmin)

  # First pass: fast sweep-line to collect all bbox-overlapping candidate pairs.
  cand_lo <- integer(0L)
  cand_hi <- integer(0L)
  for (ii in seq_len(n_w - 1L)) {
    ia <- ord[ii]
    for (jj in seq.int(ii + 1L, n_w)) {
      jb <- ord[jj]
      if (xmin[jb] > xmax[ia] + 0.05) break
      if (ymax[ia] + 0.05 < ymin[jb] || ymax[jb] + 0.05 < ymin[ia]) next
      cand_lo <- c(cand_lo, min(ia, jb))
      cand_hi <- c(cand_hi, max(ia, jb))
    }
  }

  n_cand <- length(cand_lo)
  if (n_cand == 0L) return(list())

  # Evenly subsample across all candidate overlaps when exceeding max_pairs so
  # dense plots never concentrate wet-on-wet bleed on the left side only.
  if (n_cand > max_pairs) {
    keep_idx <- unique(as.integer(round(seq(1, n_cand, length.out = max_pairs))))
    cand_lo  <- cand_lo[keep_idx]
    cand_hi  <- cand_hi[keep_idx]
  }

  out <- list()
  for (k in seq_along(cand_lo)) {
    lo <- cand_lo[k]; hi <- cand_hi[k]
    a <- wash_polys[[lo]]; b <- wash_polys[[hi]]
    bl <- wash_bleed(a$x, a$y, b$x, b$y, a$col, b$col,
                     seed = seed_offset(a$seed, hi * 131L))
    if (is.null(bl)) next
    if (!is.null(ph)) {
      n_bl <- as.integer(floor(ph$fill * length(bl$x)))
      if (n_bl <= 0L) next
      idx_bl <- seq_len(n_bl)
      bl$x <- bl$x[idx_bl]; bl$y <- bl$y[idx_bl]; bl$r <- bl$r[idx_bl]
    }
    bleed_col <- mul_alpha(bl$fill, 0.12 * min(a$alpha, b$alpha))
    if (is.na(bleed_col)) next
    out[[length(out) + 1L]] <- circleGrob(
      x  = unit(bl$x, "inches"), y = unit(bl$y, "inches"),
      r  = unit(bl$r, "inches"),
      gp = gpar(fill = bleed_col, col = NA)
    )
  }
  out
}

# ---- sketch_path_grob -------------------------------------------------------

#' Create a sketchy path grob
#'
#' A `grid` grob that re-roughens its path at actual render resolution in
#' `makeContent()`. Coordinates are in npc \[0,1\]; roughening is performed in
#' device inches.
#'
#' @param x,y Numeric vectors of npc \[0,1\] coordinates.
#' @param id Integer vector grouping coordinates into separate polylines (same
#'   semantics as `grid::polylineGrob`). `NULL` treats all points as one path.
#' @param roughness,bowing,n_passes,seed Sketch parameters.
#' @param gp A `grid::gpar()` object controlling line aesthetics.
#' @param name,vp Passed to `grid::grob()`.
#' @return A `SketchPathGrob` (a grid grob subclass).
#' @family grob-layer
#' @export
sketch_path_grob <- function(x, y,
                              id        = NULL,
                              roughness = 1,
                              bowing    = 1,
                              n_passes  = 2L,
                              seed      = NULL,
                              gp        = gpar(),
                              name      = NULL,
                              vp        = NULL) {
  seed <- resolve_seed(seed)
  gTree(
    x = x, y = y, id = id,
    roughness = roughness, bowing = bowing, n_passes = as.integer(n_passes),
    seed = seed,
    gp = gp, name = name, vp = vp,
    tremor = resolve_tremor(),
    cl = "SketchPathGrob"
  )
}

#' @method makeContent SketchPathGrob
#' @export
makeContent.SketchPathGrob <- function(x) {
  local_tremor(x$tremor)
  if (length(x$x) == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }

  # Convert to inches (roughening is in inch space, R4). Coordinates may be
  # plain numeric (treated as npc) or grid units (e.g. from theme elements).
  xi <- if (is.unit(x$x)) as.numeric(convertX(x$x, "inches")) else
    as.numeric(convertX(unit(x$x, "npc"), "inches"))
  yi <- if (is.unit(x$y)) as.numeric(convertY(x$y, "inches")) else
    as.numeric(convertY(unit(x$y, "npc"), "inches"))

  # Split into groups
  id <- x$id %||% rep(1L, length(xi))
  groups <- split(seq_along(xi), id)

  children <- vector("list", length(groups) * max(1L, x$n_passes))
  ci <- 0L
  rev_t <- current_reveal()

  for (g in seq_along(groups)) {
    idx  <- groups[[g]]
    gx   <- xi[idx]
    gy   <- yi[idx]
    fin  <- is.finite(gx) & is.finite(gy)
    gx   <- gx[fin]
    gy   <- gy[fin]
    if (length(gx) == 0L || x$n_passes < 1L) next
    gp_g <- index_gpar(x$gp, g)

    if (length(gx) < 2L) {
      if (!is.null(rev_t) && rev_t <= 0) next
      # Single point - draw a tiny ellipse marker
      ci <- ci + 1L
      children[[ci]] <- circleGrob(
        x = unit(gx, "inches"), y = unit(gy, "inches"),
        r = unit(0.005, "npc"),
        gp = gp_g
      )
      next
    }

    passes <- roughen_polyline(
      gx, gy,
      roughness = x$roughness,
      bowing    = x$bowing,
      n_passes  = x$n_passes,
      seed      = seed_offset(x$seed, g * 37L)
    )
    if (!is.null(rev_t)) {
      passes <- reveal_strokes(passes, rev_t)
    }

    for (pass in passes) {
      ci <- ci + 1L
      children[[ci]] <- polylineGrob(
        x  = unit(pass[, "x"], "inches"),
        y  = unit(pass[, "y"], "inches"),
        gp = gp_g
      )
    }
  }

  if (ci == 0L) return(setChildren(x, gList(nullGrob())))
  setChildren(x, do.call(gList, children[seq_len(ci)]))
}

# ---- sketch_polygon_grob ----------------------------------------------------

#' Default hachure pitch for a drawn shape, in device inches
#'
#' 15% of the shape's smaller drawn extent, clamped to \[0.04, 0.15\] inches, so
#' both huge and sliver shapes keep a readable stroke texture. Picked at draw
#' time from device coordinates: a pitch derived from data or npc units
#' degenerates (a wide flat bar gets a few huge strokes escaping it, a small
#' polygon a near-solid smear).
#' @param x,y Vertex coordinates in inches (non-finite values are ignored).
#' @return A single gap in inches.
#' @noRd
auto_hachure_gap <- function(x, y) {
  if (!any(is.finite(x)) || !any(is.finite(y))) return(0.04)
  extent <- min(diff(range(x, finite = TRUE)), diff(range(y, finite = TRUE)))
  min(max(0.15 * extent, 0.04), 0.15)
}

#' Resolve a grob's `hachure_gap`: `NULL` (or non-finite / `NA`) picks
#' `auto_hachure_gap()`, an explicit gap (inches) is kept, floored so a zero
#' gap can't stall the filler.
#' @noRd
resolve_hachure_gap <- function(gap, x, y) {
  if (is.null(gap) || !is.numeric(gap) || length(gap) != 1L || !is.finite(gap)) {
    return(auto_hachure_gap(x, y))
  }
  max(as.double(gap), 1e-3)
}

#' Create a sketchy polygon grob with optional hachure fill
#'
#' @param x,y Numeric npc \[0,1\] coordinates.
#' @param id Group IDs (same semantics as `grid::polygonGrob`).
#' @param roughness,bowing,n_passes,seed Sketch parameters for the outline.
#' @param fill_gp `gpar()` for fill lines (`col` sets fill-line colour).
#' @param outline_gp `gpar()` for the rough outline stroke.
#' @param fill_style,hachure_angle,hachure_gap,fill_weight Fill parameters
#'   (`hachure_gap` in device inches; `NULL` picks 15% of the shape's smaller
#'   drawn extent, clamped to \[0.04, 0.15\] inches).
#' @param fill_roughness Roughness of the fill strokes. `NULL` (default) ties it
#'   to the outline as `roughness * 0.5`; set a number to control the fill
#'   texture independently of the outline.
#' @param fill_seed Seed for the fill strokes. `NULL` (default) derives it from
#'   `seed`; set an integer to vary the fill pattern without moving the outline.
#' @param name,vp Passed to `grid::grob()`.
#' @return A `SketchPolygonGrob` grob subclass.
#' @family grob-layer
#' @export
sketch_polygon_grob <- function(x, y,
                                 id             = NULL,
                                 roughness      = 1,
                                 bowing         = 1,
                                 n_passes       = 2L,
                                 seed           = NULL,
                                 fill_gp        = gpar(),
                                 outline_gp     = gpar(),
                                 fill_style     = "hachure",
                                 hachure_angle  = 45,
                                 hachure_gap    = NULL,
                                 fill_weight    = 0.5,
                                 fill_roughness = NULL,
                                 fill_seed      = NULL,
                                 name           = NULL,
                                 vp             = NULL) {
  seed <- resolve_seed(seed)
  gTree(
    x = x, y = y, id = id,
    roughness = roughness, bowing = bowing, n_passes = as.integer(n_passes),
    seed = seed,
    fill_gp = fill_gp, outline_gp = outline_gp,
    fill_style = fill_style, hachure_angle = hachure_angle,
    hachure_gap = hachure_gap, fill_weight = fill_weight,
    fill_roughness = fill_roughness, fill_seed = fill_seed,
    name = name, vp = vp,
    tremor = resolve_tremor(),
    cl = "SketchPolygonGrob"
  )
}

#' @method makeContent SketchPolygonGrob
#' @export
makeContent.SketchPolygonGrob <- function(x) {
  local_tremor(x$tremor)
  if (length(x$x) == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }

  xi <- as.numeric(convertX(unit(x$x, "npc"), "inches"))
  yi <- as.numeric(convertY(unit(x$y, "npc"), "inches"))

  id     <- x$id %||% rep(1L, length(xi))
  groups <- split(seq_along(xi), id)

  children   <- list()
  wash_grain <- current_wash_grain()                   # paper-tooth coupling (C3)
  wash_polys <- list()                                # for wet-on-wet bleed (C2)
  rev_t      <- current_reveal()
  ph         <- if (!is.null(rev_t)) reveal_phases(rev_t) else NULL

  # Drop non-finite vertices (Inf/NaN from unbounded data or bad transforms)
  # so no downstream fill/stroke comparison hits an NA. A group left with no
  # finite vertices is simply skipped.
  shapes <- lapply(groups, function(idx) {
    fin <- is.finite(xi[idx]) & is.finite(yi[idx])
    list(x = xi[idx][fin], y = yi[idx][fin])
  })
  # Every group's fill gap up front, so the stroke governor can thin the whole
  # grob's fill evenly.
  if (!is.null(x$fill_style) && !x$fill_style %in% c("solid", "watercolor")) {
    gaps <- vapply(shapes, function(s) {
      if (length(s$x)) resolve_hachure_gap(x$hachure_gap, s$x, s$y) else 1
    }, numeric(1L))
    gaps <- govern_fill_gaps(lapply(shapes, list), gaps, x$hachure_angle,
                             x$fill_style)
  }

  for (g in seq_along(groups)) {
    gx   <- shapes[[g]]$x
    gy   <- shapes[[g]]$y
    if (length(gx) == 0L) next
    s_base       <- seed_offset(x$seed, g * 37L)
    fill_gp_g    <- index_gpar(x$fill_gp, g)
    outline_gp_g <- index_gpar(x$outline_gp, g)
    rough_g      <- if (length(x$roughness) > 1L) {
      x$roughness[[((g - 1L) %% length(x$roughness)) + 1L]]
    } else {
      x$roughness
    }

    # Roughened, closed outline. Computed first so the "solid" fill can reuse it
    # as the fill boundary (keeping the hand-drawn edge). Explicit seed offsets
    # mean the draw order does not change the RNG stream.
    passes <- NULL
    if (length(gx) >= 2L && x$n_passes >= 1L) {
      cx <- c(gx, gx[1L])
      cy <- c(gy, gy[1L])
      passes <- roughen_polyline(
        cx, cy,
        roughness = rough_g,
        bowing    = x$bowing,
        n_passes  = x$n_passes,
        seed      = seed_offset(s_base, 2000L)
      )
    }

    # Fill roughness/seed default to a function of the outline's, but can be set
    # independently (NULL keeps the historical coupling).
    fill_rough <- x$fill_roughness %||% (rough_g * 0.5)
    fill_base  <- if (is.null(x$fill_seed)) s_base
                  else seed_offset(resolve_seed(x$fill_seed), g * 37L)

    # --- fill ---
    if (identical(x$fill_style, "watercolor")) {
      # Translucent stacked washes instead of stroked fill lines.
      base_col <- fill_gp_g$col
      gp_alpha <- fill_gp_g$alpha %||% 1
      if (is.na(gp_alpha)) gp_alpha <- 1
      if (length(base_col) && !is.na(base_col) && (is.null(ph) || ph$fill > 0)) {
        layer_col <- mul_alpha(base_col, 0.13 * gp_alpha)
        gran_col  <- mul_alpha(base_col, 0.18 * gp_alpha)
        if (!is.na(layer_col)) {
          wash <- watercolor_wash(
            gx, gy,
            granulation = 0.4,
            grain = wash_grain,
            seed = seed_offset(fill_base, 1000L)
          )
          w_layers <- wash$washes
          if (!is.null(ph) && length(w_layers) > 0L) {
            n_keep <- min(length(w_layers),
                          as.integer(ceiling(ph$fill * length(w_layers))))
            w_layers <- w_layers[seq_len(n_keep)]
          }
          for (poly in w_layers) {
            children[[length(children) + 1L]] <- polygonGrob(
              x  = unit(poly[, "x"], "inches"),
              y  = unit(poly[, "y"], "inches"),
              gp = gpar(fill = layer_col, col = NA)
            )
          }
          if (!is.null(wash$granules) && !is.na(gran_col)) {
            gr <- wash$granules
            if (!is.null(ph)) {
              n_gr <- as.integer(floor(ph$fill * length(gr$x)))
              if (n_gr > 0L) {
                idx_gr <- seq_len(n_gr)
                children[[length(children) + 1L]] <- circleGrob(
                  x  = unit(gr$x[idx_gr], "inches"),
                  y  = unit(gr$y[idx_gr], "inches"),
                  r  = unit(gr$r[idx_gr], "inches"),
                  gp = gpar(fill = gran_col, col = NA)
                )
              }
            } else {
              children[[length(children) + 1L]] <- circleGrob(
                x  = unit(gr$x, "inches"), y = unit(gr$y, "inches"),
                r  = unit(gr$r, "inches"),
                gp = gpar(fill = gran_col, col = NA)
              )
            }
          }
          # Record this region so overlapping washes can bleed into each other.
          base_a <- (grDevices::col2rgb(base_col, alpha = TRUE)[4L, 1L] / 255) *
            gp_alpha
          wash_polys[[length(wash_polys) + 1L]] <-
            list(x = gx, y = gy, col = base_col, seed = fill_base,
                 alpha = base_a)
        }
      }
    } else if (!is.null(x$fill_style) && x$fill_style != "solid") {
      if (is.null(ph) || ph$fill > 0) {
        fill_segs <- sketch_fill(
          gx, gy,
          fill_style    = x$fill_style,
          hachure_gap   = gaps[[g]],
          hachure_angle = x$hachure_angle,
          fill_weight   = x$fill_weight,
          roughness     = fill_rough,
          bowing        = 0,
          seed          = seed_offset(fill_base, 1000L)
        )
        if (!is.null(ph)) {
          fill_segs <- reveal_strokes(fill_segs, ph$fill)
        }

        fill_gp_seg     <- fill_gp_g
        fill_gp_seg$lwd <- x$fill_weight * ggplot2::.pt

        for (seg in fill_segs) {
          children[[length(children) + 1L]] <- polylineGrob(
            x  = unit(seg[, "x"], "inches"),
            y  = unit(seg[, "y"], "inches"),
            gp = fill_gp_seg
          )
        }
      }
    } else if (identical(x$fill_style, "solid") && length(gx) >= 2L) {
      # Solid fill: paint the roughened boundary with the fill colour. Skipped
      # when there is no fill (col NA) so outline-only stays outline-only.
      if (is.null(ph) || ph$fill > 0) {
        solid_col <- fill_gp_g$col
        if (!is.null(ph) && length(solid_col) && !is.na(solid_col)) {
          solid_col <- mul_alpha(solid_col, ph$fill)
        }
        if (length(solid_col) && !is.na(solid_col)) {
          if (length(passes) > 0L) {
            fp <- passes[[1L]]
            fx <- fp[, "x"]; fy <- fp[, "y"]
          } else {
            fx <- gx; fy <- gy
          }
          children[[length(children) + 1L]] <- polygonGrob(
            x  = unit(fx, "inches"),
            y  = unit(fy, "inches"),
            gp = gpar(fill = solid_col, col = NA)
          )
        }
      }
    }

    # --- rough outline (n_passes) ---
    if (length(passes) > 0L) {
      out_passes <- if (!is.null(ph)) reveal_strokes(passes, ph$outline) else passes
      for (pass in out_passes) {
        children[[length(children) + 1L]] <- polylineGrob(
          x  = unit(pass[, "x"], "inches"),
          y  = unit(pass[, "y"], "inches"),
          gp = outline_gp_g
        )
      }
    }
  }

  # --- wet-on-wet bleed (C2): mingle pigment where two washes overlap ---
  if (isTRUE(getOption("ggsketch.wash_bleed", TRUE)) &&
      length(wash_polys) >= 2L &&
      (is.null(ph) || ph$fill > 0)) {
    children <- c(children, wash_bleed_grobs(wash_polys, ph))
  }

  if (length(children) == 0L) children <- list(nullGrob())
  setChildren(x, do.call(gList, children))
}

# ---- sketch_ellipse_grob ----------------------------------------------------

#' Create a sketchy ellipse / circle grob
#'
#' Draws one or more roughened ellipses whose centres are in npc \[0,1\] and
#' whose radii are npc fractions of the viewport (converted to device inches in
#' `makeContent()`, so a "circle" in data units may appear elliptical on a
#' non-square panel - matching ggplot2's coordinate semantics).
#'
#' @param x,y Numeric npc centre coordinates (vectors).
#' @param rx,ry Numeric npc radii (vectors, recycled to `x`).
#' @param roughness,n_passes,seed Sketch parameters.
#' @param fill_style,hachure_angle,hachure_gap,fill_weight Fill parameters; set
#'   `fill_style = NULL` or `"solid"` for outline only. `"watercolor"` paints
#'   translucent stacked washes. `hachure_gap` is a fraction of each shape's
#'   diameter (its smaller axis); `NULL` (default) picks 15% of the drawn
#'   diameter in device inches, clamped to \[0.04, 0.15\] inches.
#' @param fill_roughness Roughness of the fill strokes. `NULL` (default) ties it
#'   to the outline as `roughness * 0.4`; set a number to control the fill
#'   texture independently of the outline.
#' @param fill_seed Seed for the fill strokes. `NULL` (default) derives it from
#'   `seed`; set an integer to vary the fill pattern without moving the outline.
#' @param fill_gp `gpar()` for the fill lines.
#' @param outline_gp `gpar()` for the rough outline stroke.
#' @param name,vp Passed to `grid::gTree()`.
#' @return A `SketchEllipseGrob` grob subclass.
#' @family grob-layer
#' @export
sketch_ellipse_grob <- function(x, y, rx, ry,
                                 roughness      = 1,
                                 n_passes       = 2L,
                                 seed           = NULL,
                                 fill_style     = NULL,
                                 hachure_angle  = 45,
                                 hachure_gap    = NULL,
                                 fill_weight    = 0.5,
                                 fill_roughness = NULL,
                                 fill_seed      = NULL,
                                 fill_gp        = gpar(),
                                 outline_gp     = gpar(),
                                 name           = NULL,
                                 vp             = NULL) {
  seed <- resolve_seed(seed)
  gTree(
    x = x, y = y, rx = rx, ry = ry,
    roughness = roughness, n_passes = as.integer(n_passes), seed = seed,
    fill_style = fill_style, hachure_angle = hachure_angle,
    hachure_gap = hachure_gap, fill_weight = fill_weight,
    fill_roughness = fill_roughness, fill_seed = fill_seed,
    fill_gp = fill_gp, outline_gp = outline_gp,
    name = name, vp = vp,
    tremor = resolve_tremor(),
    cl = "SketchEllipseGrob"
  )
}

#' @method makeContent SketchEllipseGrob
#' @export
makeContent.SketchEllipseGrob <- function(x) {
  local_tremor(x$tremor)
  if (length(x$x) == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }

  cx <- as.numeric(convertX(unit(x$x, "npc"), "inches"))
  cy <- as.numeric(convertY(unit(x$y, "npc"), "inches"))
  rx <- as.numeric(convertWidth(unit(x$rx, "npc"), "inches"))
  ry <- as.numeric(convertHeight(unit(x$ry, "npc"), "inches"))

  n      <- length(cx)
  rx     <- rep(rx, length.out = n)
  ry     <- rep(ry, length.out = n)
  rough_ <- rep(as.numeric(x$roughness), length.out = n)  # per-shape (mappable)
  rough_[!is.finite(rough_)] <- 0

  children      <- list()
  wash_grain    <- current_wash_grain()                   # paper-tooth coupling (C3)
  wash_ellipses <- list()                                # for wet-on-wet bleed (C2)
  rev_t         <- current_reveal()
  ph            <- if (!is.null(rev_t)) reveal_phases(rev_t) else NULL
  do_water <- identical(x$fill_style, "watercolor")
  do_fill  <- !is.null(x$fill_style) && !identical(x$fill_style, "solid") &&
              !do_water
  do_solid <- identical(x$fill_style, "solid")

  # Every outline in one batch up front (also each solid fill's boundary).
  keep    <- which(is.finite(cx) & is.finite(cy) & is.finite(rx) & is.finite(ry) &
                   rx > 0 & ry > 0)
  strokes <- rough_ellipses(
    cx[keep], cy[keep], rx[keep], ry[keep],
    roughness = pmax(rough_[keep], 0), n_passes = x$n_passes,
    seed = seed_offset(seed_offset(x$seed, keep * 71L), 2000L)
  )
  strokes <- tremor_strokes(
    strokes, resolve_tremor(), roughness = pmax(rough_[keep], 0),
    seed = seed_offset(seed_offset(x$seed, keep * 71L), 2000L),
    n_passes = max(x$n_passes, 1L)
  )
  shape_of <- (strokes$id - 1L) %/% max(x$n_passes, 1L) + 1L
  by_shape <- split(seq_along(strokes$id), factor(shape_of, seq_along(keep)))

  # Each hatched shape's boundary (a clean ellipse fed to the scan-line filler)
  # and gap up front, so the stroke governor can thin the whole grob's fill
  # evenly.
  if (do_fill) {
    th    <- seq(0, 2 * pi, length.out = 64L)
    bound <- lapply(keep, function(i) {
      list(x = cx[i] + rx[i] * cos(th), y = cy[i] + ry[i] * sin(th))
    })
    valid_gap <- !is.null(x$hachure_gap) && is.numeric(x$hachure_gap) &&
                 length(x$hachure_gap) == 1L && is.finite(x$hachure_gap)
    gaps  <- vapply(seq_along(keep), function(j) {
      i <- keep[j]
      if (!valid_gap) auto_hachure_gap(bound[[j]]$x, bound[[j]]$y)
      else max(x$hachure_gap * 2 * min(rx[i], ry[i]), 1e-3)
    }, numeric(1L))
    gaps  <- govern_fill_gaps(lapply(bound, list), gaps, x$hachure_angle,
                              x$fill_style)
  }

  for (j in seq_along(keep)) {
    i      <- keep[j]
    s_base <- seed_offset(x$seed, i * 71L)
    outline_gp_i <- index_gpar(x$outline_gp, i)  # per-shape colour (maps per row)
    fill_gp_i    <- index_gpar(x$fill_gp, i)

    rough_i <- max(rough_[i], 0)

    # Fill roughness/seed default to a function of the outline's, but can be set
    # independently (NULL keeps the historical coupling).
    fill_rough <- if (is.null(x$fill_roughness)) rough_i * 0.4
                  else x$fill_roughness[[((i - 1L) %% length(x$fill_roughness)) + 1L]]
    fill_base  <- if (is.null(x$fill_seed)) s_base
                  else seed_offset(resolve_seed(x$fill_seed), i * 71L)

    ix <- by_shape[[j]]   # this shape's outline vertices, all passes

    # --- fill ---
    if (do_water) {
      # Translucent stacked washes on a clean ellipse boundary.
      base_col <- fill_gp_i$col
      gp_alpha <- fill_gp_i$alpha %||% 1
      if (is.na(gp_alpha)) gp_alpha <- 1
      if (length(base_col) && !is.na(base_col) && (is.null(ph) || ph$fill > 0)) {
        layer_col <- mul_alpha(base_col, 0.13 * gp_alpha)
        gran_col  <- mul_alpha(base_col, 0.18 * gp_alpha)
        if (!is.na(layer_col)) {
          th <- seq(0, 2 * pi, length.out = 64L)
          bx <- cx[i] + rx[i] * cos(th)
          by <- cy[i] + ry[i] * sin(th)
          wash <- watercolor_wash(
            bx, by, granulation = 0.4, grain = wash_grain,
            seed = seed_offset(fill_base, 1000L)
          )
          w_layers <- wash$washes
          if (!is.null(ph) && length(w_layers) > 0L) {
            n_keep <- min(length(w_layers),
                          as.integer(ceiling(ph$fill * length(w_layers))))
            w_layers <- w_layers[seq_len(n_keep)]
          }
          for (poly in w_layers) {
            children[[length(children) + 1L]] <- polygonGrob(
              x  = unit(poly[, "x"], "inches"), y = unit(poly[, "y"], "inches"),
              gp = gpar(fill = layer_col, col = NA)
            )
          }
          if (!is.null(wash$granules) && !is.na(gran_col)) {
            gr <- wash$granules
            if (!is.null(ph)) {
              n_gr <- as.integer(floor(ph$fill * length(gr$x)))
              if (n_gr > 0L) {
                idx_gr <- seq_len(n_gr)
                children[[length(children) + 1L]] <- circleGrob(
                  x  = unit(gr$x[idx_gr], "inches"),
                  y  = unit(gr$y[idx_gr], "inches"),
                  r  = unit(gr$r[idx_gr], "inches"),
                  gp = gpar(fill = gran_col, col = NA)
                )
              }
            } else {
              children[[length(children) + 1L]] <- circleGrob(
                x  = unit(gr$x, "inches"), y = unit(gr$y, "inches"),
                r  = unit(gr$r, "inches"),
                gp = gpar(fill = gran_col, col = NA)
              )
            }
          }
          base_a <- (grDevices::col2rgb(base_col, alpha = TRUE)[4L, 1L] / 255) *
            gp_alpha
          wash_ellipses[[length(wash_ellipses) + 1L]] <-
            list(x = bx, y = by, col = base_col, seed = fill_base,
                 alpha = base_a)
        }
      }
    } else if (do_fill) {
      if (is.null(ph) || ph$fill > 0) {
        segs <- sketch_fill(
          bound[[j]]$x, bound[[j]]$y,
          fill_style    = x$fill_style,
          hachure_gap   = gaps[[j]],
          hachure_angle = x$hachure_angle,
          fill_weight   = x$fill_weight,
          roughness     = fill_rough,
          bowing        = 0,
          seed          = seed_offset(fill_base, 1000L)
        )
        if (!is.null(ph)) {
          segs <- reveal_strokes(segs, ph$fill)
        }
        fill_gp_seg     <- fill_gp_i
        fill_gp_seg$lwd <- x$fill_weight * ggplot2::.pt
        if (length(segs)) {
          children[[length(children) + 1L]] <- polylineGrob(
            x  = unit(unlist(lapply(segs, function(s) s[, "x"])), "inches"),
            y  = unit(unlist(lapply(segs, function(s) s[, "y"])), "inches"),
            id = rep(seq_along(segs), vapply(segs, nrow, integer(1L))),
            gp = fill_gp_seg
          )
        }
      }
    } else if (do_solid) {
      # paint the roughened boundary with the fill colour (skip when fill is NA)
      if (is.null(ph) || ph$fill > 0) {
        solid_col <- fill_gp_i$col
        if (!is.null(ph) && length(solid_col) && !is.na(solid_col)) {
          solid_col <- mul_alpha(solid_col, ph$fill)
        }
        if (length(solid_col) && !is.na(solid_col)) {
          if (length(ix)) {
            fp <- ix[strokes$id[ix] == strokes$id[ix[1L]]]
            fx <- strokes$x[fp]; fy <- strokes$y[fp]
          } else {
            th <- seq(0, 2 * pi, length.out = 65L)[-65L]
            fx <- cx[i] + rx[i] * cos(th)
            fy <- cy[i] + ry[i] * sin(th)
          }
          children[[length(children) + 1L]] <- polygonGrob(
            x = unit(fx, "inches"), y = unit(fy, "inches"),
            gp = gpar(fill = solid_col, col = NA)
          )
        }
      }
    }

    # --- roughened outline: this shape's passes in one grob ---
    if (length(ix)) {
      if (!is.null(ph)) {
        rf <- reveal_flat_strokes(strokes$x[ix], strokes$y[ix],
                                  strokes$id[ix], ph$outline)
        if (length(rf$x) > 0L) {
          children[[length(children) + 1L]] <- polylineGrob(
            x  = unit(rf$x, "inches"), y = unit(rf$y, "inches"),
            id = rf$id, gp = outline_gp_i
          )
        }
      } else {
        children[[length(children) + 1L]] <- polylineGrob(
          x  = unit(strokes$x[ix], "inches"), y = unit(strokes$y[ix], "inches"),
          id = strokes$id[ix], gp = outline_gp_i
        )
      }
    }
  }

  # --- wet-on-wet bleed (C2): mingle pigment where two ellipse washes overlap ---
  if (isTRUE(getOption("ggsketch.wash_bleed", TRUE)) &&
      length(wash_ellipses) >= 2L &&
      (is.null(ph) || ph$fill > 0)) {
    children <- c(children, wash_bleed_grobs(wash_ellipses, ph))
  }

  if (length(children) == 0L) children <- list(nullGrob())
  setChildren(x, do.call(gList, children))
}

# ---- sketch_wedge_grob ------------------------------------------------------

#' Create a sketchy pie/donut-wedge grob
#'
#' Draws one or more annular sectors (pie or donut slices) sharing a centre,
#' guaranteed circular regardless of panel shape: radii are taken as a fraction
#' of the smaller panel dimension and the geometry is assembled in device
#' inches inside `makeContent()`, then roughened. Each slice's roughened
#' boundary is also reused as the fill region so the hand-drawn edge is kept.
#'
#' @param x0,y0 Centre in npc \[0,1\] (scalars).
#' @param r,r0 Outer and inner radius as a fraction of the smaller panel
#'   dimension (`r0 = 0` gives a pie, `r0 > 0` a donut).
#' @param start,end Per-slice start/end angles in radians.
#' @param roughness,bowing,n_passes,seed Sketch parameters for the outline.
#' @param fill_style `"solid"` (default) paints each slice in its fill colour;
#'   any other style (`"hachure"`, ...) hatches it instead.
#' @param hachure_angle,hachure_gap,fill_weight Fill parameters (`hachure_gap`
#'   is a fraction of the smaller panel dimension; `NULL`, the default, picks
#'   15% of each slice's smaller drawn extent in device inches, clamped to
#'   \[0.04, 0.15\] inches).
#' @param fill_roughness Roughness of the fill strokes (recycled per slice).
#'   `NULL` (default) ties it to the outline as `roughness * 0.5`.
#' @param fill_seed Seed for the fill strokes. `NULL` (default) derives it from
#'   `seed`; set an integer to vary the fill pattern without moving the outline.
#' @param fill_gp `gpar()` for the fill (per-slice `col` recycled).
#' @param outline_gp `gpar()` for the rough outline (per-slice `col` recycled).
#' @param name,vp Passed to `grid::gTree()`.
#' @return A `SketchWedgeGrob` grob subclass.
#' @family grob-layer
#' @export
sketch_wedge_grob <- function(x0, y0, r, r0 = 0,
                              start, end,
                              roughness      = 1,
                              bowing         = 0.4,
                              n_passes       = 2L,
                              seed           = NULL,
                              fill_style     = "solid",
                              hachure_angle  = 45,
                              hachure_gap    = NULL,
                              fill_weight    = 0.5,
                              fill_roughness = NULL,
                              fill_seed      = NULL,
                              fill_gp        = gpar(),
                              outline_gp     = gpar(),
                              name           = NULL,
                              vp             = NULL) {
  seed <- resolve_seed(seed)
  gTree(
    x0 = x0, y0 = y0, r = r, r0 = r0, start = start, end = end,
    roughness = roughness, bowing = bowing, n_passes = as.integer(n_passes),
    seed = seed,
    fill_style = fill_style, hachure_angle = hachure_angle,
    hachure_gap = hachure_gap, fill_weight = fill_weight,
    fill_roughness = fill_roughness, fill_seed = fill_seed,
    fill_gp = fill_gp, outline_gp = outline_gp,
    name = name, vp = vp,
    tremor = resolve_tremor(),
    cl = "SketchWedgeGrob"
  )
}

#' @method makeContent SketchWedgeGrob
#' @export
makeContent.SketchWedgeGrob <- function(x) {
  local_tremor(x$tremor)
  n_slice <- length(x$start)
  if (n_slice == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }

  cxi  <- as.numeric(convertX(unit(x$x0, "npc"), "inches"))
  cyi  <- as.numeric(convertY(unit(x$y0, "npc"), "inches"))
  base <- min(as.numeric(convertWidth(unit(1, "npc"), "inches")),
              as.numeric(convertHeight(unit(1, "npc"), "inches")))
  r_in  <- x$r  * base
  r0_in <- x$r0 * base
  if (length(cxi) != 1L || length(cyi) != 1L || !is.finite(cxi) ||
      !is.finite(cyi) || !is.finite(r_in) || !is.finite(r0_in) ||
      r_in <= 0 || r0_in < 0 || r0_in >= r_in) {
    return(setChildren(x, gList(nullGrob())))
  }

  do_water   <- identical(x$fill_style, "watercolor")
  do_solid   <- !do_water && (is.null(x$fill_style) ||
                              identical(x$fill_style, "solid"))
  wash_grain <- current_wash_grain()
  rev_t      <- current_reveal()
  ph         <- if (!is.null(rev_t)) reveal_phases(rev_t) else NULL
  children   <- list()

  # Every slice's boundary up front, so the stroke governor can thin the whole
  # grob's fill evenly.
  drawn  <- which(is.finite(x$start) & is.finite(x$end) & x$start != x$end)
  slices <- vector("list", n_slice)
  for (i in drawn) {
    sect <- arc_sector(r0_in, r_in, x$start[i], x$end[i])
    slices[[i]] <- list(x = cxi + sect$x, y = cyi + sect$y)
  }
  gaps <- rep(1, n_slice)
  if (!do_solid && !do_water && length(drawn)) {
    valid_gap <- !is.null(x$hachure_gap) && is.numeric(x$hachure_gap) &&
                 length(x$hachure_gap) == 1L && is.finite(x$hachure_gap)
    gaps[drawn] <- vapply(slices[drawn], function(s) {
      if (!valid_gap) auto_hachure_gap(s$x, s$y)
      else max(x$hachure_gap * base, 1e-3)
    }, numeric(1L))
    gaps[drawn] <- govern_fill_gaps(lapply(slices[drawn], list), gaps[drawn],
                                    x$hachure_angle, x$fill_style)
  }

  for (i in drawn) {
    gx <- slices[[i]]$x
    gy <- slices[[i]]$y

    s_base       <- seed_offset(x$seed, i * 71L)
    outline_gp_i <- index_gpar(x$outline_gp, i)
    fill_gp_i    <- index_gpar(x$fill_gp, i)
    fill_base    <- if (is.null(x$fill_seed)) s_base
                    else seed_offset(resolve_seed(x$fill_seed), i * 71L)

    # Roughened, closed boundary (computed first so "solid" can reuse it).
    cxv    <- c(gx, gx[1L])
    cyv    <- c(gy, gy[1L])
    passes <- if (x$n_passes >= 1L) {
      roughen_polyline(
        cxv, cyv,
        roughness = max(x$roughness, 0), bowing = x$bowing,
        n_passes  = x$n_passes, seed = seed_offset(s_base, 2000L)
      )
    } else {
      list()
    }

    # --- fill ---
    if (do_water) {
      base_col <- fill_gp_i$col
      gp_alpha <- fill_gp_i$alpha %||% 1
      if (is.na(gp_alpha)) gp_alpha <- 1
      if (length(base_col) && !is.na(base_col) && (is.null(ph) || ph$fill > 0)) {
        layer_col <- mul_alpha(base_col, 0.13 * gp_alpha)
        gran_col  <- mul_alpha(base_col, 0.18 * gp_alpha)
        if (!is.na(layer_col)) {
          if (r0_in > 0) {
            if (abs(x$end[i] - x$start[i]) >= 2 * pi - 1e-6) {
              th <- seq(0, 2 * pi, length.out = 65L)[-65L]
              donut_rings <- list(
                list(x = cxi + r_in * cos(th),  y = cyi + r_in * sin(th)),
                list(x = cxi + r0_in * cos(th), y = cyi + r0_in * sin(th))
              )
            } else {
              donut_rings <- list(list(x = gx, y = gy))
            }
            wash <- watercolor_wash_multi(
              donut_rings, granulation = 0.4, grain = wash_grain,
              seed = seed_offset(fill_base, 1000L)
            )
            w_layers <- wash$washes
            if (!is.null(ph) && length(w_layers) > 0L) {
              n_keep <- min(length(w_layers),
                            as.integer(ceiling(ph$fill * length(w_layers))))
              w_layers <- w_layers[seq_len(n_keep)]
            }
            for (layer in w_layers) {
              fx <- unlist(lapply(layer, function(m) m[, "x"]))
              fy <- unlist(lapply(layer, function(m) m[, "y"]))
              id <- rep(seq_along(layer), vapply(layer, nrow, integer(1L)))
              children[[length(children) + 1L]] <- pathGrob(
                x = unit(fx, "inches"), y = unit(fy, "inches"), id = id,
                rule = "evenodd",
                gp = gpar(fill = layer_col, col = NA)
              )
            }
            if (!is.null(wash$granules) && !is.na(gran_col)) {
              gr <- wash$granules
              if (!is.null(ph)) {
                n_gr <- as.integer(floor(ph$fill * length(gr$x)))
                if (n_gr > 0L) {
                  idx_gr <- seq_len(n_gr)
                  children[[length(children) + 1L]] <- circleGrob(
                    x = unit(gr$x[idx_gr], "inches"),
                    y = unit(gr$y[idx_gr], "inches"),
                    r = unit(gr$r[idx_gr], "inches"),
                    gp = gpar(fill = gran_col, col = NA)
                  )
                }
              } else {
                children[[length(children) + 1L]] <- circleGrob(
                  x = unit(gr$x, "inches"), y = unit(gr$y, "inches"),
                  r = unit(gr$r, "inches"),
                  gp = gpar(fill = gran_col, col = NA)
                )
              }
            }
          } else {
            wash <- watercolor_wash(
              gx, gy, granulation = 0.4, grain = wash_grain,
              seed = seed_offset(fill_base, 1000L)
            )
            w_layers <- wash$washes
            if (!is.null(ph) && length(w_layers) > 0L) {
              n_keep <- min(length(w_layers),
                            as.integer(ceiling(ph$fill * length(w_layers))))
              w_layers <- w_layers[seq_len(n_keep)]
            }
            for (poly in w_layers) {
              children[[length(children) + 1L]] <- polygonGrob(
                x  = unit(poly[, "x"], "inches"),
                y  = unit(poly[, "y"], "inches"),
                gp = gpar(fill = layer_col, col = NA)
              )
            }
            if (!is.null(wash$granules) && !is.na(gran_col)) {
              gr <- wash$granules
              if (!is.null(ph)) {
                n_gr <- as.integer(floor(ph$fill * length(gr$x)))
                if (n_gr > 0L) {
                  idx_gr <- seq_len(n_gr)
                  children[[length(children) + 1L]] <- circleGrob(
                    x = unit(gr$x[idx_gr], "inches"),
                    y = unit(gr$y[idx_gr], "inches"),
                    r = unit(gr$r[idx_gr], "inches"),
                    gp = gpar(fill = gran_col, col = NA)
                  )
                }
              } else {
                children[[length(children) + 1L]] <- circleGrob(
                  x = unit(gr$x, "inches"), y = unit(gr$y, "inches"),
                  r = unit(gr$r, "inches"),
                  gp = gpar(fill = gran_col, col = NA)
                )
              }
            }
          }
        }
      }
    } else if (do_solid) {
      if (is.null(ph) || ph$fill > 0) {
        solid_col <- fill_gp_i$col
        if (!is.null(ph) && length(solid_col) && !is.na(solid_col)) {
          solid_col <- mul_alpha(solid_col, ph$fill)
        }
        if (length(solid_col) && !is.na(solid_col)) {
          if (length(passes) > 0L) {
            fp <- passes[[1L]]
            fx <- fp[, "x"]; fy <- fp[, "y"]
          } else {
            fx <- gx; fy <- gy
          }
          children[[length(children) + 1L]] <- polygonGrob(
            x  = unit(fx, "inches"),
            y  = unit(fy, "inches"),
            gp = gpar(fill = solid_col, col = NA)
          )
        }
      }
    } else {
      if (is.null(ph) || ph$fill > 0) {
        fill_rough <- if (is.null(x$fill_roughness)) max(x$roughness, 0) * 0.5
                      else rep_len(x$fill_roughness, n_slice)[i]
        segs <- sketch_fill(
          gx, gy,
          fill_style    = x$fill_style,
          hachure_gap   = gaps[[i]],
          hachure_angle = x$hachure_angle,
          fill_weight   = x$fill_weight,
          roughness     = fill_rough,
          bowing        = 0,
          seed          = seed_offset(fill_base, 1000L)
        )
        if (!is.null(ph)) {
          segs <- reveal_strokes(segs, ph$fill)
        }
        fgp     <- fill_gp_i
        fgp$lwd <- x$fill_weight * ggplot2::.pt
        for (seg in segs) {
          children[[length(children) + 1L]] <- polylineGrob(
            x = unit(seg[, "x"], "inches"), y = unit(seg[, "y"], "inches"),
            gp = fgp
          )
        }
      }
    }

    # --- roughened outline ---
    out_passes <- if (!is.null(ph)) reveal_strokes(passes, ph$outline) else passes
    for (pass in out_passes) {
      children[[length(children) + 1L]] <- polylineGrob(
        x = unit(pass[, "x"], "inches"), y = unit(pass[, "y"], "inches"),
        gp = outline_gp_i
      )
    }
  }

  if (length(children) == 0L) children <- list(nullGrob())
  setChildren(x, do.call(gList, children))
}

# ---- arrowhead grobs (shared by arrow + callout) ----------------------------

# Turn one arrowhead() result into roughened grobs: stroke the open paths, fill
# the closed ones, paint the dot. `col` strokes/fills (a single arrow colour);
# `lwd` sets the stroke weight. Used by both the arrow and callout grobs so every
# head style is available everywhere.
arrowhead_grobs <- function(tipx, tipy, angle, head_len, half_angle, style,
                            roughness, n_passes, seed, gp, reveal = NULL) {
  if (is.null(reveal)) {
    rv <- current_reveal()
    if (!is.null(rv)) {
      ph <- reveal_phases(rv)
      if (ph$outline < 0.85) return(list())
    }
  } else if (reveal <= 0) {
    return(list())
  }
  ah  <- arrowhead(tipx, tipy, angle, head_len, half_angle = half_angle,
                   style = style)
  out <- list()
  rough <- max(roughness, 0) * 0.6

  for (k in seq_along(ah$strokes)) {
    s <- ah$strokes[[k]]
    if (n_passes < 1L) next
    passes <- roughen_polyline(s[, "x"], s[, "y"], roughness = rough,
                               bowing = 0, n_passes = n_passes,
                               seed = seed_offset(seed, 200L + (k - 1L) * 17L))
    if (!is.null(reveal)) passes <- reveal_strokes(passes, reveal)
    for (pass in passes) {
      out[[length(out) + 1L]] <- polylineGrob(
        x = unit(pass[, "x"], "inches"), y = unit(pass[, "y"], "inches"),
        gp = gp
      )
    }
  }
  poly_col <- if (!is.null(reveal) && length(gp$col) && !is.na(gp$col)) {
    mul_alpha(gp$col, reveal)
  } else {
    gp$col
  }
  for (k in seq_along(ah$polygons)) {
    p <- ah$polygons[[k]]
    rp <- roughen_polyline(c(p[, "x"], p[1L, "x"]), c(p[, "y"], p[1L, "y"]),
                           roughness = rough, bowing = 0, n_passes = 1L,
                           seed = seed_offset(seed, 200L + (k - 1L) * 17L))[[1L]]
    out[[length(out) + 1L]] <- polygonGrob(
      x = unit(rp[, "x"], "inches"), y = unit(rp[, "y"], "inches"),
      gp = gpar(fill = poly_col, col = poly_col, lwd = gp$lwd %||% 1)
    )
  }
  if (!is.null(ah$dots)) {
    out[[length(out) + 1L]] <- circleGrob(
      x = unit(ah$dots$x, "inches"), y = unit(ah$dots$y, "inches"),
      r = unit(ah$dots$r, "inches"),
      gp = gpar(fill = poly_col, col = NA)
    )
  }
  out
}

# Resolve the head style: an explicit `arrow_head` wins; otherwise map the
# historical `arrow_type` ("open"/"closed") onto the new vocabulary.
resolve_arrow_head <- function(arrow_head, arrow_type) {
  if (!is.null(arrow_head)) return(arrow_head)
  switch(arrow_type %||% "open",
    closed = "triangle_filled",
    "triangle_open"
  )
}

# ---- sketch_arrow_grob ------------------------------------------------------

#' Create a sketchy arrow grob
#'
#' Draws one or more hand-drawn arrows. The shaft is a quadratic Bezier (so it
#' can curve) and the arrowhead is roughened and oriented to the curve's end
#' tangent, both assembled in device inches so the head stays crisp and
#' correctly angled on any panel shape. The arrowhead size can adapt to the
#' shaft length.
#'
#' @param x0,y0 Shaft start in npc \[0,1\] (vectors, one per arrow).
#' @param cx,cy Quadratic-Bezier control point in npc (vectors). For a straight
#'   arrow pass the chord midpoint.
#' @param x1,y1 Shaft end / arrow tip in npc (vectors).
#' @param roughness,bowing,n_passes,seed Sketch parameters.
#' @param arrow_length Arrowhead length in inches. `NULL` (default) adapts it to
#'   the shaft length.
#' @param arrow_angle Half-angle of the arrowhead in degrees. Default 25.
#' @param arrow_type `"open"` (default) draws a two-stroke V; `"closed"` draws a
#'   filled rough triangle. Superseded by `arrow_head`; kept for back-compat.
#' @param arrow_head Head style, one of [sketch_arrowheads()]
#'   (`"triangle_open"`, `"triangle_filled"`, `"barb"`, `"fishtail"`, `"dot"`,
#'   `"bar"`). `NULL` (default) derives it from `arrow_type`.
#' @param ends Which end(s) carry a head: `"last"` (default), `"first"`, or
#'   `"both"`.
#' @param gp A `grid::gpar()` for the strokes (per-arrow `col` recycled).
#' @param name,vp Passed to `grid::gTree()`.
#' @return A `SketchArrowGrob` grob subclass.
#' @family grob-layer
#' @export
sketch_arrow_grob <- function(x0, y0, cx, cy, x1, y1,
                              roughness    = 1,
                              bowing       = 1,
                              n_passes     = 2L,
                              seed         = NULL,
                              arrow_length = NULL,
                              arrow_angle  = 25,
                              arrow_type   = "open",
                              arrow_head   = NULL,
                              ends         = "last",
                              gp           = gpar(),
                              name         = NULL,
                              vp           = NULL) {
  seed <- resolve_seed(seed)
  gTree(
    x0 = x0, y0 = y0, cx = cx, cy = cy, x1 = x1, y1 = y1,
    roughness = roughness, bowing = bowing, n_passes = as.integer(n_passes),
    seed = seed,
    arrow_length = arrow_length, arrow_angle = arrow_angle,
    arrow_type = arrow_type, arrow_head = arrow_head, ends = ends,
    gp = gp, name = name, vp = vp,
    tremor = resolve_tremor(),
    cl = "SketchArrowGrob"
  )
}

#' @method makeContent SketchArrowGrob
#' @export
makeContent.SketchArrowGrob <- function(x) {
  local_tremor(x$tremor)
  n_arr <- length(x$x0)
  if (n_arr == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }

  to_in_x <- function(v) as.numeric(convertX(unit(v, "npc"), "inches"))
  to_in_y <- function(v) as.numeric(convertY(unit(v, "npc"), "inches"))
  x0i <- to_in_x(x$x0); y0i <- to_in_y(x$y0)
  cxi <- to_in_x(x$cx); cyi <- to_in_y(x$cy)
  x1i <- to_in_x(x$x1); y1i <- to_in_y(x$y1)

  half     <- x$arrow_angle * pi / 180
  style    <- resolve_arrow_head(x$arrow_head, x$arrow_type)
  ends     <- x$ends %||% "last"
  rev_t    <- current_reveal()
  children <- list()

  for (i in seq_len(n_arr)) {
    if (!all(is.finite(c(x0i[i], y0i[i], cxi[i], cyi[i], x1i[i], y1i[i])))) next
    if (!is.null(rev_t) && rev_t <= 0) next
    s_base <- seed_offset(x$seed, i * 53L)
    gp_i   <- index_gpar(x$gp, i)

    # --- shaft: sample the quadratic Bezier in inches, then roughen ---
    t  <- seq(0, 1, length.out = 40L)
    bx <- (1 - t)^2 * x0i[i] + 2 * (1 - t) * t * cxi[i] + t^2 * x1i[i]
    by <- (1 - t)^2 * y0i[i] + 2 * (1 - t) * t * cyi[i] + t^2 * y1i[i]

    shaft <- if (x$n_passes >= 1L) {
      roughen_polyline(
        bx, by,
        roughness = max(x$roughness, 0), bowing = x$bowing,
        n_passes  = x$n_passes, seed = seed_offset(s_base, 100L)
      )
    } else {
      list()
    }
    if (!is.null(rev_t)) shaft <- reveal_strokes(shaft, rev_t)
    for (pass in shaft) {
      children[[length(children) + 1L]] <- polylineGrob(
        x = unit(pass[, "x"], "inches"), y = unit(pass[, "y"], "inches"),
        gp = gp_i
      )
    }

    shaft_len <- sqrt((x1i[i] - x0i[i])^2 + (y1i[i] - y0i[i])^2)
    head_len  <- x$arrow_length %||% max(0.07, min(0.2, shaft_len * 0.22))

    # --- arrowhead(s): orient to the end tangent (P1 - control) ---
    add_head <- function(tipx, tipy, ang, soff, head_rev = NULL) {
      hg <- arrowhead_grobs(tipx, tipy, ang, head_len, half, style,
                            x$roughness, x$n_passes, seed_offset(s_base, soff),
                            gp_i, reveal = head_rev)
      children <<- c(children, hg)
    }
    if (ends %in% c("last", "both")) {
      tx <- x1i[i] - cxi[i]; ty <- y1i[i] - cyi[i]
      if (abs(tx) < 1e-9 && abs(ty) < 1e-9) {
        tx <- x1i[i] - x0i[i]; ty <- y1i[i] - y0i[i]
      }
      h_rev <- if (is.null(rev_t)) NULL else max(0, (rev_t - 0.7) / 0.3)
      add_head(x1i[i], y1i[i], atan2(ty, tx), 200L, h_rev)
    }
    if (ends %in% c("first", "both")) {
      tx <- x0i[i] - cxi[i]; ty <- y0i[i] - cyi[i]
      if (abs(tx) < 1e-9 && abs(ty) < 1e-9) {
        tx <- x0i[i] - x1i[i]; ty <- y0i[i] - y1i[i]
      }
      h_rev <- if (is.null(rev_t)) NULL else min(1, rev_t / 0.3)
      add_head(x0i[i], y0i[i], atan2(ty, tx), 300L, h_rev)
    }
  }

  if (length(children) == 0L) children <- list(nullGrob())
  setChildren(x, do.call(gList, children))
}

# ---- sketch_callout_grob ----------------------------------------------------

#' Create a sketchy callout grob (boxed label + leader arrow)
#'
#' Draws a handwriting label inside a roughened rounded box and a leader arrow
#' from the box to a target point. The box auto-sizes to the label at draw time
#' (device-space text metrics) and the leader leaves from the box edge nearest
#' the target.
#'
#' @param x,y Box centre in npc \[0,1\] (scalars).
#' @param xend,yend Target point in npc the leader points at (scalars). Pass
#'   `NA` for both to draw a boxed label with no leader.
#' @param label Label text.
#' @param padding Box padding around the text, in inches. Default 0.06.
#' @param corner_radius Box corner rounding (fraction of half-side). Default 0.3.
#' @param roughness,bowing,n_passes,seed Sketch parameters.
#' @param arrow_length,arrow_angle Leader arrowhead size (see
#'   [sketch_arrow_grob()]).
#' @param arrow_head Leader head style (see [sketch_arrowheads()]); `NULL` = the
#'   open V.
#' @param leader Leader routing: `"straight"` (default), `"elbow"` (horizontal
#'   then vertical) or `"curved"` (a bowed Bezier).
#' @param curvature Bow size when `leader = "curved"`. Default 0.3.
#' @param text_gp,box_gp,arrow_gp `gpar()`s for the label, the box (outline; its
#'   `fill` paints the box), and the leader.
#' @param name,vp Passed to `grid::gTree()`.
#' @return A `SketchCalloutGrob` grob subclass.
#' @family grob-layer
#' @export
sketch_callout_grob <- function(x, y, xend, yend, label,
                                padding       = 0.06,
                                corner_radius = 0.3,
                                roughness     = 1,
                                bowing        = 0.6,
                                n_passes      = 2L,
                                seed          = NULL,
                                arrow_length  = NULL,
                                arrow_angle   = 25,
                                arrow_head    = NULL,
                                leader        = "straight",
                                curvature     = 0.3,
                                text_gp       = gpar(),
                                box_gp        = gpar(),
                                arrow_gp      = gpar(),
                                name          = NULL,
                                vp            = NULL) {
  seed <- resolve_seed(seed)
  gTree(
    x = x, y = y, xend = xend, yend = yend, label = label,
    padding = padding, corner_radius = corner_radius,
    roughness = roughness, bowing = bowing, n_passes = as.integer(n_passes),
    seed = seed, arrow_length = arrow_length, arrow_angle = arrow_angle,
    arrow_head = arrow_head, leader = leader, curvature = curvature,
    text_gp = text_gp, box_gp = box_gp, arrow_gp = arrow_gp,
    name = name, vp = vp,
    tremor = resolve_tremor(),
    cl = "SketchCalloutGrob"
  )
}

#' @method makeContent SketchCalloutGrob
#' @export
makeContent.SketchCalloutGrob <- function(x) {
  local_tremor(x$tremor)
  if (length(x$x) == 0L || length(x$y) == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }
  xi <- as.numeric(convertX(unit(x$x[1L], "npc"), "inches"))
  yi <- as.numeric(convertY(unit(x$y[1L], "npc"), "inches"))
  if (!is.finite(xi) || !is.finite(yi)) {
    return(setChildren(x, gList(nullGrob())))
  }

  pad <- x$padding
  if (!is.numeric(pad) || length(pad) != 1L || !is.finite(pad) || pad < 0) {
    pad <- 0.06
  }
  cr <- x$corner_radius
  if (!is.numeric(cr) || length(cr) != 1L || !is.finite(cr) || cr < 0) {
    cr <- 0.3
  }

  # Box sized to the label (device-space metrics).
  tg <- grid::textGrob(as.character(x$label), gp = x$text_gp)
  tw <- as.numeric(convertWidth(grid::grobWidth(tg), "inches"))
  th <- as.numeric(convertHeight(grid::grobHeight(tg), "inches"))
  hw <- tw / 2 + pad
  hh <- th / 2 + pad

  rr <- rounded_rect_xy(xi - hw, xi + hw, yi - hh, yi + hh,
                        rx = cr * hw, ry = cr * hh)
  passes <- if (x$n_passes >= 1L) {
    roughen_polyline(
      c(rr$x, rr$x[1L]), c(rr$y, rr$y[1L]),
      roughness = max(x$roughness, 0), bowing = x$bowing,
      n_passes  = x$n_passes, seed = seed_offset(x$seed, 2000L)
    )
  } else {
    list()
  }

  children <- list()
  rev_t    <- current_reveal()
  ph       <- if (!is.null(rev_t)) reveal_phases(rev_t) else NULL

  # --- leader arrow (drawn first, so the box sits on top of its start) ---
  if (length(x$xend) && length(x$yend) &&
      is.finite(x$xend[1L]) && is.finite(x$yend[1L])) {
    xe <- as.numeric(convertX(unit(x$xend[1L], "npc"), "inches"))
    ye <- as.numeric(convertY(unit(x$yend[1L], "npc"), "inches"))
    # Skip the leader/arrowhead when the target lies inside the label box.
    if (is.finite(xe) && is.finite(ye) &&
        (abs(xe - xi) > hw || abs(ye - yi) > hh)) {
      ang <- atan2(ye - yi, xe - xi)
      # Exit point on the box edge toward the target.
      sc <- min(hw / max(abs(cos(ang)), 1e-6), hh / max(abs(sin(ang)), 1e-6))
      sx <- xi + cos(ang) * sc
      sy <- yi + sin(ang) * sc

      if (sqrt((xe - sx)^2 + (ye - sy)^2) > 1e-3) {
        lp <- leader_path(sx, sy, xe, ye, style = x$leader %||% "straight",
                          curvature = x$curvature %||% 0.3)
        shaft <- if (x$n_passes >= 1L) {
          roughen_polyline(
            lp$x, lp$y,
            roughness = max(x$roughness, 0), bowing = x$bowing,
            n_passes  = x$n_passes, seed = seed_offset(x$seed, 100L)
          )
        } else {
          list()
        }
        if (!is.null(ph)) shaft <- reveal_strokes(shaft, ph$outline)
        for (pass in shaft) {
          children[[length(children) + 1L]] <- polylineGrob(
            x = unit(pass[, "x"], "inches"), y = unit(pass[, "y"], "inches"),
            gp = x$arrow_gp
          )
        }
        spd   <- x$arrow_angle * pi / 180
        hl    <- x$arrow_length %||%
          max(0.07, min(0.18, sqrt((xe - sx)^2 + (ye - sy)^2) * 0.22))
        style <- resolve_arrow_head(x$arrow_head, "open")
        h_rev <- if (is.null(ph)) NULL else max(0, (ph$outline - 0.6) / 0.4)
        children <- c(children, arrowhead_grobs(
          xe, ye, lp$angle, hl, spd, style, x$roughness, x$n_passes,
          seed_offset(x$seed, 200L), x$arrow_gp, reveal = h_rev
        ))
      }
    }
  }

  # --- box fill ---
  box_fill <- x$box_gp$fill
  if (length(box_fill) && !is.na(box_fill) && (is.null(ph) || ph$fill > 0)) {
    if (!is.null(ph)) box_fill <- mul_alpha(box_fill, ph$fill)
    if (!is.na(box_fill)) {
      if (length(passes) > 0L) {
        fp <- passes[[1L]]
        fx <- fp[, "x"]; fy <- fp[, "y"]
      } else {
        fx <- rr$x; fy <- rr$y
      }
      children[[length(children) + 1L]] <- polygonGrob(
        x = unit(fx, "inches"), y = unit(fy, "inches"),
        gp = gpar(fill = box_fill, col = NA)
      )
    }
  }

  # --- box outline ---
  out_gp <- x$box_gp
  out_gp$fill <- NA
  out_passes <- if (!is.null(ph)) reveal_strokes(passes, ph$outline) else passes
  for (pass in out_passes) {
    children[[length(children) + 1L]] <- polylineGrob(
      x = unit(pass[, "x"], "inches"), y = unit(pass[, "y"], "inches"),
      gp = out_gp
    )
  }

  # --- label ---
  if (is.null(ph) || ph$fill > 0) {
    lbl_gp <- x$text_gp
    if (!is.null(ph)) {
      lbl_col <- mul_alpha(lbl_gp$col %||% "black", ph$fill)
      if (!is.na(lbl_col)) lbl_gp$col <- lbl_col
    }
    children[[length(children) + 1L]] <- grid::textGrob(
      as.character(x$label),
      x = unit(xi, "inches"), y = unit(yi, "inches"),
      gp = lbl_gp
    )
  }

  if (length(children) == 0L) children <- list(nullGrob())
  setChildren(x, do.call(gList, children))
}

# ---- sketch_note_grob / sketch_tape_grob ------------------------------------

#' Create a sketchy sticky-note grob
#'
#' Draws a handwriting label on a tilted square of paper: a faint shadow, the
#' paper inside a roughened outline, the label turned with the note, and
#' optional strips of tape with torn ends across its top. The note sizes to the
#' label at draw time (device-space text metrics).
#'
#' @param x,y Note centre in npc \[0,1\] (scalars).
#' @param label Label text; `"\n"` breaks lines.
#' @param width,height Note size in inches. `NULL` (the default) fits a square
#'   to the label, at least 0.6 inches a side; give `width` alone for a square
#'   of that side.
#' @param angle Tilt in degrees, anticlockwise. Default 0.
#' @param padding Space around the label, in inches. Default 0.12.
#' @param shadow Draw a faint shadow under the note? Default `TRUE`.
#' @param tape Tape: `"top"` (a strip across the top edge, the default),
#'   `"corners"` (a strip across each top corner) or `"none"`.
#' @param roughness,bowing,n_passes,seed Sketch parameters for the outline.
#' @param text_gp,note_gp,tape_gp `gpar()`s for the label, the note (its `col`
#'   the outline, its `fill` the paper) and the tape (its `fill`).
#' @param name,vp Passed to `grid::gTree()`.
#' @return A `SketchNoteGrob` grob subclass.
#' @family grob-layer
#' @export
sketch_note_grob <- function(x, y, label,
                             width     = NULL,
                             height    = NULL,
                             angle     = 0,
                             padding   = 0.12,
                             shadow    = TRUE,
                             tape      = "top",
                             roughness = 0.6,
                             bowing    = 0.5,
                             n_passes  = 2L,
                             seed      = NULL,
                             text_gp   = gpar(),
                             note_gp   = gpar(col = "grey15", fill = "#FFF176"),
                             tape_gp   = gpar(fill = "#E3D6AFB3"),
                             name      = NULL,
                             vp        = NULL) {
  tape <- rlang::arg_match0(tape, c("top", "corners", "none"))
  gTree(
    x = x, y = y, label = label, width = width, height = height,
    angle = angle, padding = padding, shadow = isTRUE(shadow), tape = tape,
    roughness = roughness, bowing = bowing, n_passes = as.integer(n_passes),
    seed = resolve_seed(seed), text_gp = text_gp, note_gp = note_gp,
    tape_gp = tape_gp, name = name, vp = vp,
    tremor = resolve_tremor(),
    cl = "SketchNoteGrob"
  )
}

#' @method makeContent SketchNoteGrob
#' @export
makeContent.SketchNoteGrob <- function(x) {
  local_tremor(x$tremor)
  if (length(x$x) != 1L || length(x$y) != 1L) {
    return(setChildren(x, gList()))
  }
  xi <- as.numeric(convertX(unit(x$x, "npc"), "inches"))
  yi <- as.numeric(convertY(unit(x$y, "npc"), "inches"))
  if (!is.finite(xi) || !is.finite(yi)) return(setChildren(x, gList()))

  if (!is.numeric(x$padding) || length(x$padding) != 1L ||
      !is.finite(x$padding) || x$padding < 0) {
    return(setChildren(x, gList()))
  }
  if (!is.numeric(x$angle) || length(x$angle) != 1L || !is.finite(x$angle)) {
    return(setChildren(x, gList()))
  }
  if (!is.null(x$width) && (!is.numeric(x$width) || length(x$width) != 1L ||
                            !is.finite(x$width) || x$width <= 0)) {
    return(setChildren(x, gList()))
  }
  if (!is.null(x$height) && (!is.numeric(x$height) || length(x$height) != 1L ||
                             !is.finite(x$height) || x$height <= 0)) {
    return(setChildren(x, gList()))
  }

  tg <- grid::textGrob(as.character(x$label), gp = x$text_gp)
  tw <- as.numeric(convertWidth(grid::grobWidth(tg), "inches"))
  th <- as.numeric(convertHeight(grid::grobHeight(tg), "inches"))
  w  <- x$width %||% max(tw + 2 * x$padding, th + 2 * x$padding, 0.6)
  h  <- x$height %||% w
  angle <- x$angle

  children <- list()
  rev_t    <- current_reveal()
  ph       <- if (!is.null(rev_t)) reveal_phases(rev_t) else NULL
  if (x$shadow && (is.null(ph) || ph$fill > 0)) {
    # Offset down and right, and a little longer at the bottom, where the
    # paper lifts off the page.
    sh <- note_corners_xy(xi + 0.025, yi - 0.04, w * 1.01, h * 1.03, angle)
    sh_col <- if (!is.null(ph)) mul_alpha("#00000021", ph$fill) else "#00000021"
    if (!is.na(sh_col)) {
      children[[length(children) + 1L]] <- polygonGrob(
        x = unit(sh$x, "inches"), y = unit(sh$y, "inches"),
        gp = gpar(fill = sh_col, col = NA)
      )
    }
  }

  corners <- note_corners_xy(xi, yi, w, h, angle)
  passes <- if (x$n_passes >= 1L) {
    roughen_polyline(
      c(corners$x, corners$x[1L]), c(corners$y, corners$y[1L]),
      roughness = max(x$roughness, 0), bowing = x$bowing,
      n_passes  = x$n_passes, seed = seed_offset(x$seed, 3000L)
    )
  } else {
    list()
  }
  paper <- x$note_gp$fill
  if (length(paper) && !is.na(paper) && (is.null(ph) || ph$fill > 0)) {
    if (!is.null(ph)) paper <- mul_alpha(paper, ph$fill)
    if (!is.na(paper)) {
      if (length(passes) > 0L) {
        fx <- passes[[1L]][, "x"]; fy <- passes[[1L]][, "y"]
      } else {
        fx <- corners$x; fy <- corners$y
      }
      children[[length(children) + 1L]] <- polygonGrob(
        x = unit(fx, "inches"),
        y = unit(fy, "inches"),
        gp = gpar(fill = paper, col = NA)
      )
    }
  }
  out_gp <- x$note_gp
  out_gp$fill <- NA
  out_passes <- if (!is.null(ph)) reveal_strokes(passes, ph$outline) else passes
  for (pass in out_passes) {
    children[[length(children) + 1L]] <- polylineGrob(
      x = unit(pass[, "x"], "inches"), y = unit(pass[, "y"], "inches"),
      gp = out_gp
    )
  }

  if (is.null(ph) || ph$fill > 0) {
    lbl_gp <- x$text_gp
    if (!is.null(ph)) {
      lbl_col <- mul_alpha(lbl_gp$col %||% "black", ph$fill)
      if (!is.na(lbl_col)) lbl_gp$col <- lbl_col
    }
    children[[length(children) + 1L]] <- grid::textGrob(
      as.character(x$label), x = unit(xi, "inches"), y = unit(yi, "inches"),
      rot = angle, gp = lbl_gp
    )
  }

  if (x$tape != "none" && (is.null(ph) || ph$fill > 0)) {
    tape_w <- max(0.1, min(0.2, 0.25 * h))
    a <- angle * pi / 180
    if (x$tape == "top") {
      # Across the middle of the top edge, a few degrees off the note's tilt.
      mid  <- rotate_pts(0, h / 2, a)
      tilt <- within_seed(seed_offset(x$seed, 3100L), stats::runif(1L, -6, 6))
      strips <- list(list(cx = xi + mid$x, cy = yi + mid$y, len = 0.45 * w,
                          dir = a + tilt * pi / 180))
    } else {
      # Across each top corner, at right angles to its diagonal.
      tl <- rotate_pts(-w / 2, h / 2, a)
      tr <- rotate_pts(w / 2, h / 2, a)
      strips <- list(
        list(cx = xi + tl$x, cy = yi + tl$y, len = 0.32 * w, dir = a + pi / 4),
        list(cx = xi + tr$x, cy = yi + tr$y, len = 0.32 * w, dir = a - pi / 4)
      )
    }
    tape_gp <- x$tape_gp
    tape_gp$col <- NA
    if (!is.null(ph) && length(tape_gp$fill) && !is.na(tape_gp$fill)) {
      tape_gp$fill <- mul_alpha(tape_gp$fill, ph$fill)
    }
    if (is.null(ph) || (length(tape_gp$fill) && !is.na(tape_gp$fill))) {
      for (k in seq_along(strips)) {
        s  <- strips[[k]]
        dx <- cos(s$dir) * s$len / 2
        dy <- sin(s$dir) * s$len / 2
        xy <- torn_strip_xy(s$cx - dx, s$cy - dy, s$cx + dx, s$cy + dy,
                            width = tape_w, seed = seed_offset(x$seed, 3200L + k))
        if (is.null(xy)) next
        children[[length(children) + 1L]] <- polygonGrob(
          x = unit(xy$x, "inches"), y = unit(xy$y, "inches"), gp = tape_gp
        )
      }
    }
  }

  if (length(children) == 0L) children <- list(nullGrob())
  setChildren(x, do.call(gList, children))
}

#' Create a sketchy tape-strip grob
#'
#' Draws a strip of translucent tape with torn ends along the line from
#' `(x, y)` to `(xend, yend)`, the building block of [annotate_sketch_tape()].
#'
#' @param x,y,xend,yend The strip's ends in npc \[0,1\] (scalars).
#' @param width The strip's width in inches. Default 0.18.
#' @param seed Integer seed for the torn ends.
#' @param gp A `gpar()`; its `fill` colours the tape.
#' @param name,vp Passed to `grid::gTree()`.
#' @return A `SketchTapeGrob` grob subclass.
#' @family grob-layer
#' @export
sketch_tape_grob <- function(x, y, xend, yend,
                             width = 0.18,
                             seed  = NULL,
                             gp    = gpar(fill = "#E3D6AFB3"),
                             name  = NULL,
                             vp    = NULL) {
  gTree(
    x = x, y = y, xend = xend, yend = yend, width = width,
    seed = resolve_seed(seed), tape_gp = gp, name = name, vp = vp,
    cl = "SketchTapeGrob"
  )
}

#' @method makeContent SketchTapeGrob
#' @export
makeContent.SketchTapeGrob <- function(x) {
  if (length(x$x) != 1L || length(x$y) != 1L ||
      length(x$xend) != 1L || length(x$yend) != 1L ||
      !is.numeric(x$width) || length(x$width) != 1L || !is.finite(x$width)) {
    return(setChildren(x, gList()))
  }
  xi <- as.numeric(convertX(unit(c(x$x, x$xend), "npc"), "inches"))
  yi <- as.numeric(convertY(unit(c(x$y, x$yend), "npc"), "inches"))
  if (!all(is.finite(c(xi, yi)))) return(setChildren(x, gList()))
  rev_t <- current_reveal()
  if (!is.null(rev_t)) {
    rev_seg <- reveal_strokes(list(cbind(x = xi, y = yi)), rev_t)
    if (length(rev_seg) == 0L || nrow(rev_seg[[1L]]) < 2L) {
      return(setChildren(x, gList(nullGrob())))
    }
    xi <- rev_seg[[1L]][, "x"]
    yi <- rev_seg[[1L]][, "y"]
  }
  xy <- torn_strip_xy(xi[1L], yi[1L], xi[2L], yi[2L], width = x$width,
                      seed = x$seed)
  if (is.null(xy)) return(setChildren(x, gList()))
  gp <- x$tape_gp
  gp$col <- NA
  setChildren(x, gList(polygonGrob(
    x = unit(xy$x, "inches"), y = unit(xy$y, "inches"), gp = gp
  )))
}

# ---- sketch_band_grob -------------------------------------------------------

#' Create a sketchy filled-band grob (hole-aware region)
#'
#' Draws one filled region made of several rings (outer pieces and holes) - the
#' building block for filled contour / 2-D density bands. The whole region is
#' filled with a single hole-aware scan-line (so holes stay empty), and every
#' ring is stroked with a roughened outline. A `"solid"` fill paints the rings
#' with an even-odd rule.
#'
#' @param rings A list of rings, each a list with npc \[0,1\] `x` and `y` vertex
#'   vectors. The even-odd arrangement of outer pieces and holes is honoured.
#' @param roughness,bowing,n_passes,seed Sketch parameters for the outlines.
#' @param fill_style `"solid"` (default), `"hachure"`, `"cross_hatch"`, or
#'   `"watercolor"` (hole-aware translucent washes).
#' @param hachure_angle,hachure_gap,fill_weight Fill parameters (`hachure_gap`
#'   in device inches; `NULL` picks 15% of the region's smaller drawn extent,
#'   clamped to \[0.04, 0.15\] inches).
#' @param fill_roughness Roughness of the fill strokes. `NULL` (default) ties it
#'   to the outline as `roughness * 0.5`.
#' @param fill_seed Seed for the fill (hatching or washes). `NULL` (default)
#'   derives it from `seed`; set an integer to vary the fill pattern without
#'   moving the outline.
#' @param fill_col Fill colour (`NA` leaves the region empty).
#' @param outline_gp `gpar()` for the roughened ring outlines.
#' @param name,vp Passed to `grid::gTree()`.
#' @return A `SketchBandGrob` grob subclass.
#' @family grob-layer
#' @export
sketch_band_grob <- function(rings,
                             roughness      = 0.7,
                             bowing         = 0.5,
                             n_passes       = 2L,
                             seed           = NULL,
                             fill_style     = "solid",
                             hachure_angle  = 45,
                             hachure_gap    = 0.05,
                             fill_weight    = 0.5,
                             fill_roughness = NULL,
                             fill_seed      = NULL,
                             fill_col       = NA,
                             outline_gp     = gpar(),
                             name           = NULL,
                             vp             = NULL) {
  seed <- resolve_seed(seed)
  gTree(
    rings = rings,
    roughness = roughness, bowing = bowing, n_passes = as.integer(n_passes),
    seed = seed,
    fill_style = fill_style, hachure_angle = hachure_angle,
    hachure_gap = hachure_gap, fill_weight = fill_weight,
    fill_roughness = fill_roughness, fill_seed = fill_seed,
    fill_col = fill_col, outline_gp = outline_gp,
    name = name, vp = vp,
    tremor = resolve_tremor(),
    cl = "SketchBandGrob"
  )
}

#' @method makeContent SketchBandGrob
#' @export
makeContent.SketchBandGrob <- function(x) {
  local_tremor(x$tremor)
  rings <- x$rings
  if (length(rings) == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }

  # Convert every ring to inches; drop non-finite vertices and degenerate rings.
  rings_in <- lapply(rings, function(r) {
    rx <- as.numeric(convertX(unit(r$x, "npc"), "inches"))
    ry <- as.numeric(convertY(unit(r$y, "npc"), "inches"))
    fin <- is.finite(rx) & is.finite(ry)
    list(x = rx[fin], y = ry[fin])
  })
  rings_in <- rings_in[vapply(rings_in, function(r) length(r$x) >= 3L,
                              logical(1L))]
  if (length(rings_in) == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }

  # Roughen each ring once (closed). The first pass doubles as the fill boundary.
  passes_by_ring <- if (x$n_passes >= 1L) {
    lapply(seq_along(rings_in), function(k) {
      r <- rings_in[[k]]
      roughen_polyline(
        c(r$x, r$x[1L]), c(r$y, r$y[1L]),
        roughness = max(x$roughness, 0), bowing = x$bowing,
        n_passes  = x$n_passes, seed = seed_offset(x$seed, k * 37L + 2000L)
      )
    })
  } else {
    list()
  }

  children <- list()
  rev_t    <- current_reveal()
  ph       <- if (!is.null(rev_t)) reveal_phases(rev_t) else NULL
  do_water <- identical(x$fill_style, "watercolor")
  do_solid <- !do_water && (is.null(x$fill_style) ||
                            identical(x$fill_style, "solid"))
  has_fill <- length(x$fill_col) && !is.na(x$fill_col)
  fill_base <- if (is.null(x$fill_seed)) x$seed else resolve_seed(x$fill_seed)

  # --- fill ---
  if (has_fill && do_water) {
    # Hole-aware translucent washes: each layer is every ring, painted as one
    # even-odd path so holes stay empty.
    if (is.null(ph) || ph$fill > 0) {
      layer_col <- mul_alpha(x$fill_col, 0.13)
      gran_col  <- mul_alpha(x$fill_col, 0.18)
      if (!is.na(layer_col)) {
        wash <- watercolor_wash_multi(
          rings_in, granulation = 0.4, grain = current_wash_grain(),
          seed = seed_offset(fill_base, 1000L)
        )
        w_layers <- wash$washes
        if (!is.null(ph) && length(w_layers) > 0L) {
          n_keep <- min(length(w_layers),
                        as.integer(ceiling(ph$fill * length(w_layers))))
          w_layers <- w_layers[seq_len(n_keep)]
        }
        for (layer in w_layers) {
          fx <- unlist(lapply(layer, function(m) m[, "x"]))
          fy <- unlist(lapply(layer, function(m) m[, "y"]))
          id <- rep(seq_along(layer), vapply(layer, nrow, integer(1L)))
          children[[length(children) + 1L]] <- pathGrob(
            x = unit(fx, "inches"), y = unit(fy, "inches"), id = id,
            rule = "evenodd",
            gp = gpar(fill = layer_col, col = NA)
          )
        }
        if (!is.null(wash$granules) && !is.na(gran_col)) {
          gr <- wash$granules
          if (!is.null(ph)) {
            n_gr <- as.integer(floor(ph$fill * length(gr$x)))
            if (n_gr > 0L) {
              idx_gr <- seq_len(n_gr)
              children[[length(children) + 1L]] <- circleGrob(
                x  = unit(gr$x[idx_gr], "inches"),
                y  = unit(gr$y[idx_gr], "inches"),
                r  = unit(gr$r[idx_gr], "inches"),
                gp = gpar(fill = gran_col, col = NA)
              )
            }
          } else {
            children[[length(children) + 1L]] <- circleGrob(
              x  = unit(gr$x, "inches"), y = unit(gr$y, "inches"),
              r  = unit(gr$r, "inches"),
              gp = gpar(fill = gran_col, col = NA)
            )
          }
        }
      }
    }
  } else if (has_fill && do_solid) {
    # Even-odd polygon fill across all (roughened) rings keeps holes empty.
    if (is.null(ph) || ph$fill > 0) {
      solid_col <- if (!is.null(ph)) mul_alpha(x$fill_col, ph$fill) else x$fill_col
      if (!is.na(solid_col)) {
        if (length(passes_by_ring) > 0L &&
            all(vapply(passes_by_ring, length, integer(1L)) > 0L)) {
          fx <- unlist(lapply(passes_by_ring, function(p) p[[1L]][, "x"]))
          fy <- unlist(lapply(passes_by_ring, function(p) p[[1L]][, "y"]))
          id <- rep(seq_along(passes_by_ring),
                    vapply(passes_by_ring, function(p) nrow(p[[1L]]), integer(1L)))
        } else {
          fx <- unlist(lapply(rings_in, `[[`, "x"))
          fy <- unlist(lapply(rings_in, `[[`, "y"))
          id <- rep(seq_along(rings_in),
                    vapply(rings_in, function(r) length(r$x), integer(1L)))
        }
        children[[length(children) + 1L]] <- pathGrob(
          x = unit(fx, "inches"), y = unit(fy, "inches"), id = id,
          rule = "evenodd", gp = gpar(fill = solid_col, col = NA)
        )
      }
    }
  } else if (has_fill) {
    if (is.null(ph) || ph$fill > 0) {
      gap <- resolve_hachure_gap(
        x$hachure_gap,
        unlist(lapply(rings_in, `[[`, "x")),
        unlist(lapply(rings_in, `[[`, "y"))
      )
      gap <- govern_fill_gaps(list(rings_in), gap, x$hachure_angle,
                              x$fill_style, multi = TRUE)
      segs <- sketch_fill_multi(
        rings_in,
        fill_style    = x$fill_style,
        hachure_gap   = gap,
        hachure_angle = x$hachure_angle,
        fill_weight   = x$fill_weight,
        roughness     = x$fill_roughness %||% (max(x$roughness, 0) * 0.5),
        bowing        = 0,
        seed          = seed_offset(fill_base, 1000L)
      )
      if (!is.null(ph)) segs <- reveal_strokes(segs, ph$fill)
      fgp     <- gpar(col = x$fill_col, lineend = "round")
      fgp$lwd <- x$fill_weight * ggplot2::.pt
      for (seg in segs) {
        children[[length(children) + 1L]] <- polylineGrob(
          x = unit(seg[, "x"], "inches"), y = unit(seg[, "y"], "inches"),
          gp = fgp
        )
      }
    }
  }

  # --- roughened ring outlines (skipped when col is NA) ---
  if (length(x$outline_gp$col) && !is.na(x$outline_gp$col)) {
    for (passes in passes_by_ring) {
      out_passes <- if (!is.null(ph)) reveal_strokes(passes, ph$outline) else passes
      for (pass in out_passes) {
        children[[length(children) + 1L]] <- polylineGrob(
          x = unit(pass[, "x"], "inches"), y = unit(pass[, "y"], "inches"),
          gp = x$outline_gp
        )
      }
    }
  }

  if (length(children) == 0L) children <- list(nullGrob())
  setChildren(x, do.call(gList, children))
}

# ---- sketch_engrave_grob ----------------------------------------------------

#' Create a sketchy engraving grob (tonal cross-hatch by line density)
#'
#' Fills a region with [engrave_fill()]: a ladder of hatch layers whose
#' accumulated density follows a tone field, so the region shades continuously
#' from blank paper (light) to dense cross-hatch (dark) the way an etching does.
#' The hatch geometry is computed in device inches (so angles and wobble are
#' device-consistent); the `field` is supplied in npc \[0,1\] and sampled through
#' an inch-to-npc affine at draw time.
#'
#' @param rings A list of rings, each a list with npc \[0,1\] `x` and `y` vertex
#'   vectors bounding the region to engrave (even-odd holes honoured).
#' @param field A vectorised tone function `function(x, y)` taking npc \[0,1\]
#'   coordinates and returning tone in `[0, 1]` (0 = paper, 1 = darkest).
#' @param ladder A ladder from [engrave_ladder()]; `NULL` builds a default from
#'   the `ladder_*` parameters.
#' @param ladder_levels,ladder_base_gap,ladder_gap_ratio,ladder_base_angle,ladder_cross_after Ladder
#'   controls used when `ladder` is `NULL`. `ladder_base_gap` is an npc-x
#'   fraction (converted to inches at draw time).
#' @param roughness,bowing,seed Sketch parameters for the engraving strokes.
#' @param min_gap_in Hard pitch floor in inches: ladder layers finer than this
#'   are dropped, so the darkest tones cannot explode into a runaway number of
#'   strokes. Default 0.012. The layers that remain are also held to
#'   `getOption("ggsketch.max_strokes")` strokes in all: past it, every layer's
#'   pitch widens by one factor (see [ggsketch-package]).
#' @param gp `gpar()` for the engraving strokes (`col`, `lwd`).
#' @param name,vp Passed to `grid::gTree()`.
#' @return A `SketchEngraveGrob` grob subclass.
#' @family grob-layer
#' @export
sketch_engrave_grob <- function(rings, field,
                                ladder            = NULL,
                                ladder_levels     = 5L,
                                ladder_base_gap   = 0.08,
                                ladder_gap_ratio  = 0.62,
                                ladder_base_angle = 45,
                                ladder_cross_after = 3L,
                                roughness         = 0.5,
                                bowing            = 0.3,
                                seed              = NULL,
                                min_gap_in        = 0.012,
                                gp                = gpar(),
                                name              = NULL,
                                vp                = NULL) {
  seed <- resolve_seed(seed)
  gTree(
    rings = rings, field = field, ladder = ladder,
    ladder_levels = as.integer(ladder_levels),
    ladder_base_gap = ladder_base_gap, ladder_gap_ratio = ladder_gap_ratio,
    ladder_base_angle = ladder_base_angle,
    ladder_cross_after = as.integer(ladder_cross_after),
    roughness = roughness, bowing = bowing, seed = seed,
    min_gap_in = min_gap_in, gp = gp,
    name = name, vp = vp,
    cl = "SketchEngraveGrob"
  )
}

#' @method makeContent SketchEngraveGrob
#' @export
makeContent.SketchEngraveGrob <- function(x) {
  rings <- x$rings
  if (length(rings) == 0L || !is.function(x$field)) {
    return(setChildren(x, gList(nullGrob())))
  }

  # Rings npc -> inches.
  rings_in <- lapply(rings, function(r) {
    rx <- as.numeric(convertX(unit(r$x, "npc"), "inches"))
    ry <- as.numeric(convertY(unit(r$y, "npc"), "inches"))
    fin <- is.finite(rx) & is.finite(ry)
    list(x = rx[fin], y = ry[fin])
  })
  rings_in <- rings_in[vapply(rings_in, function(r) length(r$x) >= 3L,
                              logical(1L))]
  if (length(rings_in) == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }

  # Inch -> npc affine (npc-to-inch is affine per axis), so we can evaluate the
  # npc-domain field at inch-space sample points cheaply.
  x0 <- as.numeric(convertX(unit(0, "npc"), "inches"))
  x1 <- as.numeric(convertX(unit(1, "npc"), "inches"))
  y0 <- as.numeric(convertY(unit(0, "npc"), "inches"))
  y1 <- as.numeric(convertY(unit(1, "npc"), "inches"))
  ax <- x1 - x0; ay <- y1 - y0
  if (abs(ax) < 1e-9 || abs(ay) < 1e-9) {
    return(setChildren(x, gList(nullGrob())))
  }
  field_npc  <- x$field
  field_inch <- function(xi, yi) field_npc((xi - x0) / ax, (yi - y0) / ay)

  # Build the ladder in inch units, then apply the pitch floor.
  ladder <- x$ladder %||% engrave_ladder(
    n_levels    = x$ladder_levels,
    base_gap    = x$ladder_base_gap * abs(ax),   # npc-x fraction -> inches
    gap_ratio   = x$ladder_gap_ratio,
    base_angle  = x$ladder_base_angle,
    cross_after = x$ladder_cross_after
  )
  ladder <- Filter(function(l) l$gap >= x$min_gap_in, ladder)
  if (length(ladder) == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }
  # Past the stroke cap, widen every layer's pitch by one factor, so all the
  # tones survive (thinner) instead of the finest layers dropping out.
  gaps <- govern_fill_gaps(
    rep(list(rings_in), length(ladder)),
    vapply(ladder, function(l) l$gap, numeric(1L)),
    vapply(ladder, function(l) l$angle, numeric(1L)),
    "hachure"
  )
  for (k in seq_along(ladder)) ladder[[k]]$gap <- gaps[[k]]

  segs <- engrave_fill(rings_in, field_inch, ladder = ladder,
                       roughness = x$roughness, bowing = x$bowing,
                       seed = x$seed)
  rev_t <- current_reveal()
  if (!is.null(rev_t)) segs <- reveal_strokes(segs, rev_t)
  if (length(segs) == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }

  children <- lapply(segs, function(seg) {
    polylineGrob(x = unit(seg[, "x"], "inches"),
                 y = unit(seg[, "y"], "inches"), gp = x$gp)
  })
  setChildren(x, do.call(gList, children))
}

# ---- sketch_dotplot_grob ----------------------------------------------------

#' Create a sketchy dot-plot grob (stacked circular dots)
#'
#' Draws stacked roughened dots for a Wilkinson-style dot plot. The dot diameter
#' is taken from `dia` (an npc-x fraction = the bin width) and converted to
#' device inches at draw time, so every dot is a true circle whatever the panel
#' aspect, and stacks are built upward from `baseline` by that diameter.
#'
#' @param x Npc \[0,1\] x of each dot (its bin centre), one per dot.
#' @param stackpos Integer stack position of each dot within its bin (1 = first).
#' @param dia Dot diameter as an npc-x fraction (scalar; the bin width).
#' @param baseline Npc y the stacks grow from. Default 0.
#' @param stackratio Vertical spacing between stacked dots, as a fraction of the
#'   diameter. Default 1.
#' @param roughness,n_passes,seed Sketch parameters.
#' @param fill_gp `gpar()` for the solid dot fill (per-dot `col` recycled; `NA`
#'   leaves dots unfilled).
#' @param outline_gp `gpar()` for the roughened dot outline (per-dot `col`).
#' @param name,vp Passed to `grid::gTree()`.
#' @return A `SketchDotplotGrob` grob subclass.
#' @family grob-layer
#' @export
sketch_dotplot_grob <- function(x, stackpos,
                                dia,
                                baseline   = 0,
                                stackratio = 1,
                                roughness  = 0.5,
                                n_passes   = 2L,
                                seed       = NULL,
                                fill_gp    = gpar(),
                                outline_gp = gpar(),
                                name       = NULL,
                                vp         = NULL) {
  seed <- resolve_seed(seed)
  gTree(
    x = x, stackpos = stackpos, dia = dia, baseline = baseline,
    stackratio = stackratio, roughness = roughness,
    n_passes = as.integer(n_passes), seed = seed,
    fill_gp = fill_gp, outline_gp = outline_gp,
    name = name, vp = vp,
    cl = "SketchDotplotGrob"
  )
}

#' @method makeContent SketchDotplotGrob
#' @export
makeContent.SketchDotplotGrob <- function(x) {
  if (length(x$x) == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }

  cxi     <- as.numeric(convertX(unit(x$x, "npc"), "inches"))
  dia_in  <- as.numeric(convertWidth(unit(x$dia, "npc"), "inches"))
  base_in <- as.numeric(convertY(unit(x$baseline, "npc"), "inches"))
  if (length(dia_in) != 1L || !is.finite(dia_in) || dia_in <= 0 ||
      length(base_in) != 1L || !is.finite(base_in) ||
      !is.numeric(x$stackratio) || length(x$stackratio) != 1L ||
      !is.finite(x$stackratio)) {
    return(setChildren(x, gList(nullGrob())))
  }
  r <- dia_in / 2

  children <- list()
  rev_t    <- current_reveal()
  ph       <- if (!is.null(rev_t)) reveal_phases(rev_t) else NULL
  for (i in seq_along(cxi)) {
    if (!is.finite(cxi[i]) || i > length(x$stackpos) ||
        !is.finite(x$stackpos[i])) next
    cy <- base_in + (x$stackpos[i] - 0.5) * dia_in * x$stackratio
    s_i <- seed_offset(x$seed, i * 53L)
    outline_gp_i <- index_gpar(x$outline_gp, i)
    fill_gp_i    <- index_gpar(x$fill_gp, i)

    passes <- if (x$n_passes >= 1L) {
      rough_ellipse(
        cx = cxi[i], cy = cy, rx = r, ry = r,
        roughness = max(x$roughness, 0), n_passes = x$n_passes,
        seed = seed_offset(s_i, 2000L)
      )
    } else {
      list()
    }

    solid_col <- fill_gp_i$col
    if (length(solid_col) && !is.na(solid_col) && (is.null(ph) || ph$fill > 0)) {
      if (!is.null(ph)) solid_col <- mul_alpha(solid_col, ph$fill)
      if (!is.na(solid_col)) {
        if (length(passes) > 0L) {
          fp <- passes[[1L]]
          fx <- fp[, "x"]; fy <- fp[, "y"]
        } else {
          th <- seq(0, 2 * pi, length.out = 33L)[-33L]
          fx <- cxi[i] + r * cos(th)
          fy <- cy + r * sin(th)
        }
        children[[length(children) + 1L]] <- polygonGrob(
          x = unit(fx, "inches"), y = unit(fy, "inches"),
          gp = gpar(fill = solid_col, col = NA)
        )
      }
    }
    out_passes <- if (!is.null(ph)) reveal_strokes(passes, ph$outline) else passes
    for (pass in out_passes) {
      children[[length(children) + 1L]] <- polylineGrob(
        x = unit(pass[, "x"], "inches"), y = unit(pass[, "y"], "inches"),
        gp = outline_gp_i
      )
    }
  }

  if (length(children) == 0L) children <- list(nullGrob())
  setChildren(x, do.call(gList, children))
}
