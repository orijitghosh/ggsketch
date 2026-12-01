# Layer 1 - derived fill styles (P1-T8)
# No grid:: or ggplot2:: (T-ARCH-01).

#' Dispatch fill-style to the appropriate Layer-1 fill function
#'
#' @param px,py Polygon vertices (inch space).
#' @param fill_style Character: one of `"hachure"`, `"cross_hatch"`,
#'   `"zigzag"`, `"zigzag_line"`, `"dots"`, `"dashed"`, `"solid"`.
#' @param hachure_gap Gap between fill lines (inches). Default 0.1.
#' @param hachure_angle Base fill angle (degrees). Default 45.
#' @param fill_weight Thickness weight (passed to caller for gpar). Default 1.
#' @param roughness,bowing Sketch params for fill lines. Defaults 0.5, 0.
#' @param seed Integer seed.
#' @return List of 2-column (x,y) matrices representing fill stroke segments,
#'   OR `NULL` for `"solid"` (solid fill handled by polygon fill colour).
#' @family sketch-core
#' @export
sketch_fill <- function(px, py,
                         fill_style    = "hachure",
                         hachure_gap   = 0.1,
                         hachure_angle = 45,
                         fill_weight   = 1,
                         roughness     = 0.5,
                         bowing        = 0,
                         seed          = NULL) {
  check_fill_style(fill_style)
  if (!fill_style %in% c("solid", "watercolor")) {
    check_hachure_gap(hachure_gap)
  }
  seed <- resolve_seed(seed)

  switch(fill_style,
    hachure      = hachure_fill(px, py, hachure_gap, hachure_angle,
                                roughness, bowing, seed),
    cross_hatch  = cross_hatch_fill(px, py, hachure_gap, hachure_angle,
                                    roughness, bowing, seed),
    zigzag       = zigzag_fill(px, py, hachure_gap, hachure_angle,
                               roughness, bowing, seed),
    zigzag_line  = zigzag_line_fill(px, py, hachure_gap, hachure_angle,
                                    roughness, bowing, seed),
    scribble     = scribble_fill(px, py, hachure_gap, hachure_angle,
                                 roughness, bowing, seed),
    dots         = dots_fill(px, py, hachure_gap, hachure_angle,
                             roughness, seed),
    dashed       = dashed_fill(px, py, hachure_gap, hachure_angle,
                               roughness, bowing, seed),
    stipple      = stipple_fill(px, py, hachure_gap, roughness, seed),
    pencil_shade = pencil_shade_fill(px, py, hachure_gap, hachure_angle,
                                     roughness, bowing, seed),
    watercolor   = list(),
    solid        = NULL
  )
}

#' Dispatch fill-style for a multi-ring (hole-aware) region
#'
#' The band counterpart of [sketch_fill()]: fills a region described by several
#' rings (outer pieces and holes) with one shared scan-line so holes are
#' excluded. Supports every stroked fill style (`"hachure"`, `"cross_hatch"`,
#' `"zigzag"`, `"zigzag_line"`, `"scribble"`, `"dots"`, `"dashed"`, `"stipple"`,
#' and `"pencil_shade"`); `"solid"` returns `NULL` (painted by an even-odd
#' polygon fill in the grob) and `"watercolor"` returns an empty list (painted
#' by [watercolor_wash_multi()] in the grob).
#'
#' @param rings A list of rings (see [hachure_fill_multi()]).
#' @inheritParams sketch_fill
#' @return List of fill-line segments, or `NULL` for `"solid"`.
#' @family sketch-core
#' @export
sketch_fill_multi <- function(rings,
                               fill_style    = "hachure",
                               hachure_gap   = 0.1,
                               hachure_angle = 45,
                               fill_weight   = 1,
                               roughness     = 0.5,
                               bowing        = 0,
                               seed          = NULL) {
  check_fill_style(fill_style)
  if (!fill_style %in% c("solid", "watercolor")) {
    check_hachure_gap(hachure_gap)
  }
  seed <- resolve_seed(seed)

  switch(fill_style,
    solid        = NULL,
    watercolor   = list(),
    hachure      = hachure_fill_multi(rings, hachure_gap, hachure_angle,
                                      roughness, bowing, seed),
    cross_hatch  = c(
      hachure_fill_multi(rings, hachure_gap, hachure_angle,
                         roughness, bowing, seed_offset(seed, 0L)),
      hachure_fill_multi(rings, hachure_gap, hachure_angle + 90,
                         roughness, bowing, seed_offset(seed, 500L))
    ),
    zigzag       = zigzag_fill_multi(rings, hachure_gap, hachure_angle,
                                     roughness, bowing, seed),
    zigzag_line  = zigzag_line_fill_multi(rings, hachure_gap, hachure_angle,
                                          roughness, bowing, seed),
    scribble     = scribble_fill_multi(rings, hachure_gap, hachure_angle,
                                       roughness, bowing, seed),
    dots         = dots_fill_multi(rings, hachure_gap, hachure_angle,
                                   roughness, seed),
    dashed       = dashed_fill_multi(rings, hachure_gap, hachure_angle,
                                     roughness, bowing, seed),
    stipple      = stipple_fill_multi(rings, hachure_gap, roughness, seed),
    pencil_shade = pencil_shade_fill_multi(rings, hachure_gap, hachure_angle,
                                           roughness, bowing, seed)
  )
}

# ---- cross_hatch ------------------------------------------------------------

#' Cross-hatch fill: hachure at angle theta and theta+90 deg
#' @noRd
cross_hatch_fill <- function(px, py, gap, angle, roughness, bowing, seed) {
  a <- hachure_fill(px, py, gap, angle,       roughness, bowing,
                    seed_offset(seed, 0L))
  b <- hachure_fill(px, py, gap, angle + 90,  roughness, bowing,
                    seed_offset(seed, 500L))
  c(a, b)
}

# ---- zigzag -----------------------------------------------------------------

#' Zigzag fill: hachure lines + diagonal connectors between them
#' @noRd
zigzag_fill <- function(px, py, gap, angle, roughness, bowing, seed) {
  lines <- hachure_fill(px, py, gap, angle, roughness, bowing,
                         seed_offset(seed, 0L))
  if (length(lines) < 2L) return(lines)

  connectors <- vector("list", length(lines) - 1L)
  for (i in seq_len(length(lines) - 1L)) {
    seg_i   <- lines[[i]]
    seg_ip1 <- lines[[i + 1L]]
    # Connect end of line i to start of line i+1
    # End = last row of seg_i; Start = first row of seg_ip1
    x0 <- seg_i[nrow(seg_i), "x"]; y0 <- seg_i[nrow(seg_i), "y"]
    x1 <- seg_ip1[1L, "x"];        y1 <- seg_ip1[1L, "y"]
    if (roughness > 0) {
      s <- seed_offset(seed, 1000L + i * 7L)
      connectors[[i]] <- within_seed(s,
        roughen_segment(x0, y0, x1, y1, roughness * 0.5, bowing)
      )
    } else {
      connectors[[i]] <- matrix(c(x0, x1, y0, y1), nrow = 2L, ncol = 2L,
                                 dimnames = list(NULL, c("x", "y")))
    }
  }
  c(lines, connectors)
}

# ---- zigzag_line ------------------------------------------------------------

#' Zigzag-line fill: connectors only (no fill lines), producing a continuous
#' zigzag path
#' @noRd
zigzag_line_fill <- function(px, py, gap, angle, roughness, bowing, seed) {
  lines <- hachure_fill(px, py, gap, angle, 0, 0,
                         seed_offset(seed, 0L))
  if (length(lines) == 0L) return(list())

  # Build one continuous zigzag path from alternating ends of fill lines
  all_pts <- vector("list", length(lines))
  for (i in seq_along(lines)) {
    seg <- lines[[i]]
    if (i %% 2L == 0L) seg <- seg[rev(seq_len(nrow(seg))), , drop = FALSE]
    all_pts[[i]] <- seg
  }
  pts <- do.call(rbind, all_pts)

  if (roughness > 0) {
    within_seed(seed_offset(seed, 2000L),
      roughen_polyline(pts[, "x"], pts[, "y"],
                       roughness, bowing, n_passes = 1L,
                       seed = seed_offset(seed, 2000L), tremor = NULL)
    )
  } else {
    list(pts)
  }
}

# ---- scribble ---------------------------------------------------------------

#' Scribble fill: one continuous winding stroke that overshoots the boundary,
#' like quickly scribbling to fill a shape by hand.
#' @noRd
scribble_fill <- function(px, py, gap, angle, roughness, bowing, seed) {
  lines <- hachure_fill(px, py, gap, angle, 0, 0, seed_offset(seed, 0L))
  if (length(lines) == 0L) return(list())

  # Liveliness floor: scribbles read as scribbles even when fill roughness is low.
  rough <- max(roughness, 0.6)

  within_seed(seed_offset(seed, 2000L), {
    pts <- vector("list", length(lines))
    for (i in seq_along(lines)) {
      seg <- lines[[i]]
      a   <- seg[1L, ]
      b   <- seg[nrow(seg), ]
      d   <- c(b[["x"]] - a[["x"]], b[["y"]] - a[["y"]])
      len <- sqrt(sum(d^2))
      if (len > 1e-9) {
        u   <- d / len
        os  <- gap * 0.6
        a   <- c(x = a[["x"]] - u[1L] * os * stats::runif(1L, 0.2, 1),
                 y = a[["y"]] - u[2L] * os * stats::runif(1L, 0.2, 1))
        b   <- c(x = b[["x"]] + u[1L] * os * stats::runif(1L, 0.2, 1),
                 y = b[["y"]] + u[2L] * os * stats::runif(1L, 0.2, 1))
      }
      # Alternate direction so the stroke is continuous (boustrophedon).
      pts[[i]] <- if (i %% 2L == 0L) rbind(b, a) else rbind(a, b)
    }
    path <- do.call(rbind, pts)
    if (nrow(path) < 2L) return(list())
    roughen_polyline(path[, "x"], path[, "y"], rough, bowing,
                     n_passes = 1L, seed = seed_offset(seed, 3000L),
                     tremor = NULL)
  })
}

# ---- dots -------------------------------------------------------------------

#' Sample tiny rough circles along a list of straight scan-line segments
#' @noRd
dots_from_lines <- function(lines, gap, roughness, seed) {
  if (length(lines) == 0L) return(list())

  dot_r  <- gap * 0.15  # dot radius as fraction of gap
  result <- vector("list", length(lines) * 10L)  # pre-allocate generously
  ri     <- 0L

  for (seg in lines) {
    # Sample points along each hachure line at spacing = gap
    x0 <- seg[1L, "x"]; y0 <- seg[1L, "y"]
    x1 <- seg[nrow(seg), "x"]; y1 <- seg[nrow(seg), "y"]
    seg_len <- sqrt((x1 - x0)^2 + (y1 - y0)^2)
    if (seg_len < 1e-9) next
    n_dots <- max(1L, floor(seg_len / gap))
    ts <- seq(0, 1, length.out = n_dots + 1L)

    for (t in ts) {
      cx_dot <- x0 + t * (x1 - x0)
      cy_dot <- y0 + t * (y1 - y0)
      ri <- ri + 1L
      s  <- seed_offset(seed, 3000L + ri * 13L)
      result[[ri]] <- within_seed(s,
        rough_ellipse(cx_dot, cy_dot, dot_r, dot_r,
                      roughness = roughness * 0.5,
                      n_passes = 1L, seed = s)[[1L]]
      )
    }
  }
  result[seq_len(ri)]
}

#' Dots fill: tiny circles sampled along hachure lines
#' @noRd
dots_fill <- function(px, py, gap, angle, roughness, seed) {
  lines <- hachure_fill(px, py, gap, angle, 0, 0,
                         seed_offset(seed, 0L))
  dots_from_lines(lines, gap, roughness, seed)
}

#' Dots fill over a multi-ring (even-odd) region
#' @noRd
dots_fill_multi <- function(rings, gap, angle, roughness, seed) {
  lines <- hachure_fill_multi(rings, gap, angle, 0, 0,
                               seed_offset(seed, 0L))
  dots_from_lines(lines, gap, roughness, seed)
}

# ---- dashed -----------------------------------------------------------------

#' Break straight scan-line segments into alternating filled / blank dashes
#' @noRd
dashed_from_lines <- function(lines, gap, roughness, bowing, seed) {
  if (length(lines) == 0L) return(list())

  result <- vector("list", length(lines) * 5L)
  ri     <- 0L
  dash   <- gap * 0.8

  for (seg in lines) {
    x0 <- seg[1L, "x"]; y0 <- seg[1L, "y"]
    x1 <- seg[nrow(seg), "x"]; y1 <- seg[nrow(seg), "y"]
    seg_len <- sqrt((x1 - x0)^2 + (y1 - y0)^2)
    if (seg_len < 1e-9) next

    dx <- (x1 - x0) / seg_len; dy <- (y1 - y0) / seg_len
    t  <- 0
    on <- TRUE
    while (t < seg_len) {
      t2 <- min(t + dash, seg_len)
      if (on) {
        ax <- x0 + t  * dx; ay <- y0 + t  * dy
        bx <- x0 + t2 * dx; by <- y0 + t2 * dy
        ri <- ri + 1L
        s  <- seed_offset(seed, 4000L + ri * 11L)
        result[[ri]] <- within_seed(s,
          roughen_segment(ax, ay, bx, by, roughness * 0.5, bowing)
        )
      }
      t  <- t2
      on <- !on
    }
  }
  result[seq_len(ri)]
}

#' Dashed fill: alternating filled / blank sections on each hachure line
#' @noRd
dashed_fill <- function(px, py, gap, angle, roughness, bowing, seed) {
  lines <- hachure_fill(px, py, gap, angle, 0, 0,
                         seed_offset(seed, 0L))
  dashed_from_lines(lines, gap, roughness, bowing, seed)
}

#' Dashed fill over a multi-ring (even-odd) region
#' @noRd
dashed_fill_multi <- function(rings, gap, angle, roughness, bowing, seed) {
  lines <- hachure_fill_multi(rings, gap, angle, 0, 0,
                               seed_offset(seed, 0L))
  dashed_from_lines(lines, gap, roughness, bowing, seed)
}

# ---- multi-ring connector helpers (zigzag / zigzag_line / scribble) ---------

#' Test if points lie inside a multi-ring region (even-odd parity)
#' @noRd
point_in_rings <- function(px_test, py_test, rings) {
  inside <- rep(FALSE, length(px_test))
  for (r in rings) {
    fin <- is.finite(r$x) & is.finite(r$y)
    rx <- r$x[fin]; ry <- r$y[fin]
    if (length(rx) >= 3L) {
      inside <- xor(inside, point_in_polygon(px_test, py_test, rx, ry))
    }
  }
  inside
}

#' Test whether a connector between two scan-line endpoints stays inside a
#' multi-ring region (without crossing holes or gaps between disjoint pieces).
#' Endpoints are nudged slightly inward along their host segments so boundary-
#' hugging connectors on straight edges are not rejected by ray-casting.
#' @noRd
connector_inside_rings <- function(ax, ay, a_other_x, a_other_y,
                                   bx, by, b_other_x, b_other_y,
                                   rings, n_sample = 7L) {
  da <- sqrt((a_other_x - ax)^2 + (a_other_y - ay)^2)
  db <- sqrt((b_other_x - bx)^2 + (b_other_y - by)^2)
  if (da > 1e-12) {
    ea <- min(1e-4, 0.05 * da) / da
    ax <- ax + ea * (a_other_x - ax)
    ay <- ay + ea * (a_other_y - ay)
  }
  if (db > 1e-12) {
    eb <- min(1e-4, 0.05 * db) / db
    bx <- bx + eb * (b_other_x - bx)
    by <- by + eb * (b_other_y - by)
  }
  ts <- seq(0.1, 0.9, length.out = n_sample)
  mx <- ax + ts * (bx - ax)
  my <- ay + ts * (by - ay)
  all(point_in_rings(mx, my, rings))
}

#' Group straight multi-ring scan-line segments into hole-safe boustrophedon
#' chains (adjacent scan-line spans connected only when the connector stays
#' inside the multi-ring region).
#' @noRd
chain_multi_lines <- function(lines, rings, gap, angle) {
  n <- length(lines)
  if (n == 0L) return(list())

  th <- angle * pi / 180
  ca <- cos(th); sa <- sin(th)
  sx <- vapply(lines, function(m) m[1L, "x"], numeric(1L))
  sy <- vapply(lines, function(m) m[1L, "y"], numeric(1L))
  ex <- vapply(lines, function(m) m[nrow(m), "x"], numeric(1L))
  ey <- vapply(lines, function(m) m[nrow(m), "y"], numeric(1L))
  row_id <- as.integer(round((-sa * sx + ca * sy) / gap))

  used   <- logical(n)
  chains <- list()
  for (start in seq_len(n)) {
    if (used[start]) next
    used[start] <- TRUE
    ch   <- start
    cur  <- start
    step <- 1L
    repeat {
      cands <- which(!used & row_id == row_id[cur] + 1L)
      if (!length(cands)) break
      if (step %% 2L == 1L) {
        ax <- ex[cur]; ay <- ey[cur]; aox <- sx[cur]; aoy <- sy[cur]
        bx_v <- ex[cands]; by_v <- ey[cands]
        box_v <- sx[cands]; boy_v <- sy[cands]
      } else {
        ax <- sx[cur]; ay <- sy[cur]; aox <- ex[cur]; aoy <- ey[cur]
        bx_v <- sx[cands]; by_v <- sy[cands]
        box_v <- ex[cands]; boy_v <- ey[cands]
      }
      ord <- order((bx_v - ax)^2 + (by_v - ay)^2)
      picked <- NA_integer_
      for (idx in ord) {
        if (connector_inside_rings(ax, ay, aox, aoy,
                                   bx_v[idx], by_v[idx],
                                   box_v[idx], boy_v[idx], rings)) {
          picked <- cands[idx]
          break
        }
      }
      if (is.na(picked)) break
      used[picked] <- TRUE
      ch   <- c(ch, picked)
      cur  <- picked
      step <- step + 1L
    }
    chains[[length(chains) + 1L]] <- ch
  }
  chains
}

#' Zigzag fill over a multi-ring (even-odd) region
#' @noRd
zigzag_fill_multi <- function(rings, gap, angle, roughness, bowing, seed) {
  lines <- hachure_fill_multi(rings, gap, angle, roughness, bowing,
                               seed_offset(seed, 0L))
  n <- length(lines)
  if (n < 2L) return(lines)

  straight <- if (roughness > 0) {
    hachure_fill_multi(rings, gap, angle, 0, 0, seed_offset(seed, 0L))
  } else {
    lines
  }
  if (length(straight) != n) return(lines)

  th <- angle * pi / 180
  ca <- cos(th); sa <- sin(th)
  sx <- vapply(straight, function(m) m[1L, "x"], numeric(1L))
  sy <- vapply(straight, function(m) m[1L, "y"], numeric(1L))
  ex <- vapply(straight, function(m) m[nrow(m), "x"], numeric(1L))
  ey <- vapply(straight, function(m) m[nrow(m), "y"], numeric(1L))
  row_id <- as.integer(round((-sa * sx + ca * sy) / gap))

  paired     <- logical(n)
  connectors <- list()
  ci         <- 0L
  for (i in seq_len(n)) {
    cands <- which(!paired & row_id == row_id[i] + 1L)
    if (!length(cands)) next
    ord <- order((sx[cands] - ex[i])^2 + (sy[cands] - ey[i])^2)
    for (idx in ord) {
      j <- cands[idx]
      if (connector_inside_rings(ex[i], ey[i], sx[i], sy[i],
                                 sx[j], sy[j], ex[j], ey[j], rings)) {
        paired[j] <- TRUE
        seg_i <- lines[[i]]
        seg_j <- lines[[j]]
        x0 <- seg_i[nrow(seg_i), "x"]; y0 <- seg_i[nrow(seg_i), "y"]
        x1 <- seg_j[1L, "x"];          y1 <- seg_j[1L, "y"]
        ci <- ci + 1L
        if (roughness > 0) {
          s <- seed_offset(seed, 1000L + ci * 7L)
          connectors[[ci]] <- within_seed(s,
            roughen_segment(x0, y0, x1, y1, roughness * 0.5, bowing)
          )
        } else {
          connectors[[ci]] <- matrix(c(x0, x1, y0, y1), nrow = 2L, ncol = 2L,
                                     dimnames = list(NULL, c("x", "y")))
        }
        break
      }
    }
  }
  c(lines, connectors)
}

#' Zigzag-line fill over a multi-ring (even-odd) region
#' @noRd
zigzag_line_fill_multi <- function(rings, gap, angle, roughness, bowing, seed) {
  lines <- hachure_fill_multi(rings, gap, angle, 0, 0,
                               seed_offset(seed, 0L))
  if (length(lines) == 0L) return(list())

  chains <- chain_multi_lines(lines, rings, gap, angle)
  out    <- vector("list", length(chains))
  for (c_idx in seq_along(chains)) {
    ch <- chains[[c_idx]]
    all_pts <- vector("list", length(ch))
    for (k in seq_along(ch)) {
      seg <- lines[[ch[k]]]
      if (k %% 2L == 0L) seg <- seg[rev(seq_len(nrow(seg))), , drop = FALSE]
      all_pts[[k]] <- seg
    }
    pts <- do.call(rbind, all_pts)
    if (roughness > 0) {
      s <- seed_offset(seed, 2000L + (c_idx - 1L) * 13L)
      out[[c_idx]] <- within_seed(s,
        roughen_polyline(pts[, "x"], pts[, "y"],
                         roughness, bowing, n_passes = 1L,
                         seed = s, tremor = NULL)[[1L]]
      )
    } else {
      out[[c_idx]] <- pts
    }
  }
  out
}

#' Scribble fill over a multi-ring (even-odd) region
#' @noRd
scribble_fill_multi <- function(rings, gap, angle, roughness, bowing, seed) {
  lines <- hachure_fill_multi(rings, gap, angle, 0, 0, seed_offset(seed, 0L))
  if (length(lines) == 0L) return(list())

  chains <- chain_multi_lines(lines, rings, gap, angle)
  rough  <- max(roughness, 0.6)

  within_seed(seed_offset(seed, 2000L), {
    out <- list()
    for (c_idx in seq_along(chains)) {
      ch  <- chains[[c_idx]]
      pts <- vector("list", length(ch))
      for (k in seq_along(ch)) {
        seg <- lines[[ch[k]]]
        a   <- seg[1L, ]
        b   <- seg[nrow(seg), ]
        d   <- c(b[["x"]] - a[["x"]], b[["y"]] - a[["y"]])
        len <- sqrt(sum(d^2))
        if (len > 1e-9) {
          u  <- d / len
          os <- gap * 0.6
          a  <- c(x = a[["x"]] - u[1L] * os * stats::runif(1L, 0.2, 1),
                  y = a[["y"]] - u[2L] * os * stats::runif(1L, 0.2, 1))
          b  <- c(x = b[["x"]] + u[1L] * os * stats::runif(1L, 0.2, 1),
                  y = b[["y"]] + u[2L] * os * stats::runif(1L, 0.2, 1))
        }
        pts[[k]] <- if (k %% 2L == 0L) rbind(b, a) else rbind(a, b)
      }
      path <- do.call(rbind, pts)
      if (nrow(path) < 2L) next
      s <- seed_offset(seed, 3000L + (c_idx - 1L) * 13L)
      out[[length(out) + 1L]] <- roughen_polyline(
        path[, "x"], path[, "y"], rough, bowing,
        n_passes = 1L, seed = s, tremor = NULL
      )[[1L]]
    }
    out
  })
}

# ---- stipple ----------------------------------------------------------------

#' Stipple fill: random interior dots (pointillist tone)
#'
#' Unlike `dots` (circles on a hachure grid), stipple scatters tiny rough dots
#' at random points inside the region, so the texture reads as an even tone with
#' no visible lattice. Density scales with `1 / gap^2`.
#' @noRd
stipple_fill <- function(px, py, gap, roughness, seed) {
  fin <- is.finite(px) & is.finite(py)
  px <- px[fin]; py <- py[fin]
  if (length(px) < 3L) return(list())
  minx <- min(px); maxx <- max(px); miny <- min(py); maxy <- max(py)
  area <- abs(sum(px * c(py[-1L], py[1L]) - c(px[-1L], px[1L]) * py)) / 2
  n    <- min(3000L, max(1L, as.integer(area / (gap * gap) * 1.1)))
  dot_r <- gap * 0.12

  within_seed(seed_offset(seed, 6100L), {
    gx <- stats::runif(n, minx, maxx)
    gy <- stats::runif(n, miny, maxy)
    keep <- point_in_polygon(gx, gy, px, py)
    gx <- gx[keep]; gy <- gy[keep]
    if (!length(gx)) return(list())
    lapply(seq_along(gx), function(i) {
      s <- seed_offset(seed, 6100L + i * 7L)
      within_seed(s, rough_ellipse(gx[i], gy[i], dot_r, dot_r,
                                   roughness = roughness * 0.5,
                                   n_passes = 1L, seed = s)[[1L]])
    })
  })
}

# ---- pencil_shade -----------------------------------------------------------

# Randomly trim each hachure stroke at both ends and roughen it twice, so a
# block of them reads as separate grainy pencil strokes rather than a ruled fill.
#' @noRd
trim_pencil <- function(lines, roughness, bowing, seed, soff) {
  if (length(lines) == 0L) return(list())
  within_seed(seed_offset(seed, soff), {
    out <- list()
    for (i in seq_along(lines)) {
      seg <- lines[[i]]
      a <- seg[1L, ]; b <- seg[nrow(seg), ]
      d <- c(b[["x"]] - a[["x"]], b[["y"]] - a[["y"]])
      len <- sqrt(sum(d^2))
      if (len < 1e-9) next
      u  <- d / len
      ax <- a[["x"]] + u[1L] * len * stats::runif(1L, 0, 0.18)
      ay <- a[["y"]] + u[2L] * len * stats::runif(1L, 0, 0.18)
      bx <- b[["x"]] - u[1L] * len * stats::runif(1L, 0, 0.18)
      by <- b[["y"]] - u[2L] * len * stats::runif(1L, 0, 0.18)
      out <- c(out, roughen_polyline(c(ax, bx), c(ay, by),
                                     roughness = max(roughness, 0.4),
                                     bowing = bowing, n_passes = 2L,
                                     seed = seed_offset(seed, soff + i * 13L),
                                     tremor = NULL))
    }
    out
  })
}

#' Stipple over a multi-ring (even-odd) region
#' @noRd
stipple_fill_multi <- function(rings, gap, roughness, seed) {
  rings <- lapply(rings, function(r) {
    fin <- is.finite(r$x) & is.finite(r$y)
    list(x = r$x[fin], y = r$y[fin])
  })
  rings <- Filter(function(r) length(r$x) >= 3L, rings)
  if (!length(rings)) return(list())
  allx <- unlist(lapply(rings, `[[`, "x")); ally <- unlist(lapply(rings, `[[`, "y"))
  minx <- min(allx); maxx <- max(allx); miny <- min(ally); maxy <- max(ally)
  n     <- min(3000L, max(1L, as.integer((maxx - minx) * (maxy - miny) /
                                         (gap * gap) * 1.1)))
  dot_r <- gap * 0.12
  within_seed(seed_offset(seed, 6100L), {
    gx <- stats::runif(n, minx, maxx); gy <- stats::runif(n, miny, maxy)
    keep <- rep(FALSE, n)
    for (r in rings) keep <- xor(keep, point_in_polygon(gx, gy, r$x, r$y))
    gx <- gx[keep]; gy <- gy[keep]
    if (!length(gx)) return(list())
    lapply(seq_along(gx), function(i) {
      s <- seed_offset(seed, 6100L + i * 7L)
      within_seed(s, rough_ellipse(gx[i], gy[i], dot_r, dot_r,
                                   roughness = roughness * 0.5,
                                   n_passes = 1L, seed = s)[[1L]])
    })
  })
}

#' Pencil shade over a multi-ring (even-odd) region
#' @noRd
pencil_shade_fill_multi <- function(rings, gap, angle, roughness, bowing, seed) {
  base  <- hachure_fill_multi(rings, gap, angle, 0, 0, seed_offset(seed, 0L))
  cross <- hachure_fill_multi(rings, gap * 1.7, angle + 18, 0, 0,
                              seed_offset(seed, 500L))
  c(trim_pencil(base, roughness, bowing, seed, 7000L),
    trim_pencil(cross, roughness, bowing, seed, 8000L))
}

#' Pencil-shade fill: fine graphite strokes, trimmed and cross-shaded
#'
#' Soft directional shading: the primary hachure strokes are randomly trimmed at
#' both ends (so they read as separate pencil strokes, not a ruled fill) and a
#' sparser cross set is laid at a small angle for depth. Multi-pass roughening
#' gives the grainy graphite edge.
#' @noRd
pencil_shade_fill <- function(px, py, gap, angle, roughness, bowing, seed) {
  base  <- hachure_fill(px, py, gap, angle, 0, 0, seed_offset(seed, 0L))
  cross <- hachure_fill(px, py, gap * 1.7, angle + 18, 0, 0,
                        seed_offset(seed, 500L))
  c(trim_pencil(base, roughness, bowing, seed, 7000L),
    trim_pencil(cross, roughness, bowing, seed, 8000L))
}

# ---- curve-fill bridge (P1-T9) ----------------------------------------------

#' Flatten a closed Bezier boundary to a polygon, then fill
#'
#' For area/ribbon/density geoms: converts a curved boundary (list of Bezier
#' control-point sets) into a polygon approximation, then applies `sketch_fill`.
#'
#' @param bezier_list List of 4-element lists, each with `P0`, `P1`, `P2`,
#'   `P3` (each a length-2 c(x,y) vector in inch space). The list describes a
#'   closed path.
#' @param tol Flatness tolerance for flattening. Default 1e-3.
#' @param rdp_eps RDP epsilon. Default 1e-4.
#' @param ... Passed to `sketch_fill`.
#' @return List of fill-line segments (same structure as `sketch_fill`).
#' @family sketch-core
#' @export
curve_fill <- function(bezier_list,
                        tol     = 1e-3,
                        rdp_eps = 1e-4,
                        ...) {
  # Flatten each Bezier segment to a polyline and concatenate
  pts_list <- lapply(bezier_list, function(b) {
    pts <- flatten_bezier(b$P0[1L], b$P0[2L],
                           b$P1[1L], b$P1[2L],
                           b$P2[1L], b$P2[2L],
                           b$P3[1L], b$P3[2L],
                           tol = tol)
    rdp_reduce(pts, rdp_eps)
  })

  # Concatenate (drop duplicate junction points)
  poly <- do.call(rbind, lapply(seq_along(pts_list), function(k) {
    p <- pts_list[[k]]
    if (k > 1L) p[-1L, , drop = FALSE] else p
  }))

  sketch_fill(poly[, "x"], poly[, "y"], ...)
}
