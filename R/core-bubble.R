# Layer 1 - comic bubble outlines & box-anchored connector routing (v2.2)
# Pure geometry in inch (or any consistent Euclidean) space.
# Zero grid:: or ggplot2:: calls (T-ARCH-01). Fully deterministic & seed-safe.

# ---- Internal geometry helpers ----------------------------------------------

#' Validate a single finite scalar numeric
#' @noRd
check_bubble_scalar <- function(x, positive = FALSE, non_negative = FALSE,
                                arg = rlang::caller_arg(x),
                                call = rlang::caller_env()) {
  bad <- !is.numeric(x) || length(x) != 1L || !is.finite(x) ||
    (positive && x <= 0) || (non_negative && x < 0)
  if (bad) {
    qual <- if (positive) "positive " else if (non_negative) "non-negative " else ""
    cli::cli_abort(
      "{.arg {arg}} must be a single finite {qual}numeric value.",
      call = call
    )
  }
  as.double(x)
}

#' Uniform-radius rounded rectangle CCW perimeter (open, no duplicate end point)
#' @noRd
bubble_rounded_rect <- function(cx, cy, w, h, corner_radius = 0.35, n_corner = 8L) {
  xmin <- cx - w / 2
  xmax <- cx + w / 2
  ymin <- cy - h / 2
  ymax <- cy + h / 2
  cr   <- min(max(as.double(corner_radius), 0), 1)
  r    <- cr * min(w, h) / 2

  if (r <= 1e-12) {
    return(list(
      x = c(xmin, xmax, xmax, xmin),
      y = c(ymin, ymin, ymax, ymax)
    ))
  }

  mk_arc <- function(acx, acy, a0, a1) {
    th <- seq(a0, a1, length.out = n_corner)
    list(x = acx + r * cos(th), y = acy + r * sin(th))
  }

  br <- mk_arc(xmax - r, ymin + r, -pi / 2, 0)
  tr <- mk_arc(xmax - r, ymax - r,  0,      pi / 2)
  tl <- mk_arc(xmin + r, ymax - r,  pi / 2, pi)
  bl <- mk_arc(xmin + r, ymin + r,  pi,     3 * pi / 2)

  px <- c(br$x, tr$x, tl$x, bl$x)
  py <- c(br$y, tr$y, tl$y, bl$y)

  # Remove consecutive near-duplicate vertices (e.g. when r == w/2 or r == h/2).
  n <- length(px)
  keep <- rep(TRUE, n)
  for (i in seq_len(n)) {
    prev <- if (i == 1L) n else i - 1L
    if ((px[i] - px[prev])^2 + (py[i] - py[prev])^2 < 1e-18) {
      keep[i] <- FALSE
    }
  }
  list(x = px[keep], y = py[keep])
}

#' Cumulative arc-length along a closed ring (returns open coords + closed s_cum)
#' @noRd
ring_arclen <- function(px, py) {
  n <- length(px)
  if (n >= 2L && (px[n] - px[1L])^2 + (py[n] - py[1L])^2 < 1e-18) {
    px <- px[-n]
    py <- py[-n]
  }
  cx <- c(px, px[1L])
  cy <- c(py, py[1L])
  seg <- sqrt(diff(cx)^2 + diff(cy)^2)
  s_cum <- c(0, cumsum(seg))
  list(x = px, y = py, cx = cx, cy = cy, seg = seg, s = s_cum, L = s_cum[length(s_cum)])
}

#' Interpolate a point at arc-length s_target (wrapped modulo L) on a closed ring
#' @noRd
ring_point_at_s <- function(info, s_target) {
  L <- info$L
  s_mod <- s_target %% L
  idx <- max(1L, min(length(info$seg), findInterval(s_mod, info$s)))
  seg_l <- info$seg[idx]
  frac <- if (seg_l > 1e-12) (s_mod - info$s[idx]) / seg_l else 0
  frac <- min(max(frac, 0), 1)
  c(
    x = info$cx[idx] + frac * (info$cx[idx + 1L] - info$cx[idx]),
    y = info$cy[idx] + frac * (info$cy[idx + 1L] - info$cy[idx])
  )
}

#' Outermost intersection of ray (cx, cy) -> (tx, ty) with a closed polygon ring
#' @noRd
ray_polygon_exit <- function(cx, cy, tx, ty, px, py) {
  dx <- tx - cx
  dy <- ty - cy
  if (dx^2 + dy^2 < 1e-18) return(NULL)

  info <- ring_arclen(px, py)
  m <- length(info$seg)
  best_t <- -Inf
  best_s <- NA_real_
  best_x <- NA_real_
  best_y <- NA_real_

  for (i in seq_len(m)) {
    ax <- info$cx[i];      ay <- info$cy[i]
    ex <- info$cx[i + 1L] - ax
    ey <- info$cy[i + 1L] - ay
    denom <- dx * ey - dy * ex
    if (abs(denom) < 1e-12) next
    rx <- ax - cx
    ry <- ay - cy
    t_ray <- (rx * ey - ry * ex) / denom
    u_seg <- (rx * dy - ry * dx) / denom
    if (t_ray > 1e-9 && u_seg >= -1e-9 && u_seg <= 1 + 1e-9) {
      u_clamped <- min(max(u_seg, 0), 1)
      if (t_ray > best_t) {
        best_t <- t_ray
        best_s <- info$s[i] + u_clamped * info$seg[i]
        best_x <- cx + t_ray * dx
        best_y <- cy + t_ray * dy
      }
    }
  }

  if (!is.finite(best_t) || best_t <= 0) return(NULL)
  list(t = best_t, s = best_s, x = best_x, y = best_y, info = info)
}

#' Splice a triangular speech tail into a convex CCW perimeter ring
#' @noRd
splice_speech_tail <- function(px, py, cx, cy, w, h, tx, ty, tail_width) {
  hit <- ray_polygon_exit(cx, cy, tx, ty, px, py)
  info <- if (is.null(hit)) ring_arclen(px, py) else hit$info

  # Target inside or on the bubble -> no tail.
  if (is.null(hit) || hit$t >= 1 - 1e-6) {
    return(list(x = info$cx, y = info$cy))
  }

  d_out <- sqrt((tx - hit$x)^2 + (ty - hit$y)^2)
  if (d_out <= 1e-4 * min(w, h)) {
    return(list(x = info$cx, y = info$cy))
  }

  L <- info$L
  half_bw <- min(max(tail_width * min(w, h), 0.16 * sqrt(w * h)) / 2, L * 0.14)

  # Ensure positive CCW orientation of the tail triangle (p1, T, p2).
  p1 <- NULL; p2 <- NULL; s1 <- 0; s2 <- 0
  for (attempt in seq_len(6L)) {
    s1 <- (hit$s - half_bw) %% L
    s2 <- (hit$s + half_bw) %% L
    p1 <- ring_point_at_s(info, s1)
    p2 <- ring_point_at_s(info, s2)
    cross <- (tx - p1[["x"]]) * (p2[["y"]] - p1[["y"]]) -
             (ty - p1[["y"]]) * (p2[["x"]] - p1[["x"]])
    if (cross > 1e-12) break
    half_bw <- half_bw * 0.5
  }

  # Keep perimeter vertices strictly between s2 and s1 going CCW.
  s_verts <- info$s[seq_along(info$x)]
  span <- (s1 - s2) %% L
  d_fwd <- (s_verts - s2) %% L
  keep <- which(d_fwd > 1e-9 & d_fwd < span - 1e-9)
  ord  <- keep[order(d_fwd[keep])]

  out_x <- c(p2[["x"]], info$x[ord], p1[["x"]], tx, p2[["x"]])
  out_y <- c(p2[["y"]], info$y[ord], p1[["y"]], ty, p2[["y"]])
  list(x = out_x, y = out_y)
}

#' Build a scalloped cloud perimeter around a rounded box
#' @noRd
thought_cloud_ring <- function(cx, cy, w, h, corner_radius, n_scallops) {
  base <- bubble_rounded_rect(cx, cy, w, h,
                              corner_radius = max(min(corner_radius, 1), 0.25),
                              n_corner = 10L)
  info <- ring_arclen(base$x, base$y)
  n_sc <- max(3L, as.integer(n_scallops))
  s_anc <- seq(0, info$L, length.out = n_sc + 1L)[-(n_sc + 1L)]

  anc_x <- numeric(n_sc)
  anc_y <- numeric(n_sc)
  for (k in seq_len(n_sc)) {
    pt <- ring_point_at_s(info, s_anc[k])
    anc_x[k] <- pt[["x"]]
    anc_y[k] <- pt[["y"]]
  }

  n_arc <- 7L
  xs <- vector("list", n_sc)
  ys <- vector("list", n_sc)

  for (k in seq_len(n_sc)) {
    j <- if (k == n_sc) 1L else k + 1L
    x0 <- anc_x[k]; y0 <- anc_y[k]
    x1 <- anc_x[j]; y1 <- anc_y[j]
    dx <- x1 - x0;  dy <- y1 - y0
    chord <- sqrt(dx^2 + dy^2)
    if (chord < 1e-12) {
      xs[[k]] <- x0; ys[[k]] <- y0
      next
    }
    # Right-hand unit normal of CCW chord points outward.
    nx <-  dy / chord
    ny <- -dx / chord
    mx <- (x0 + x1) / 2
    my <- (y0 + y1) / 2
    bulge <- 0.42 * chord
    rad   <- (chord^2 / 4 + bulge^2) / (2 * bulge)
    ox    <- mx + (bulge - rad) * nx
    oy    <- my + (bulge - rad) * ny

    a0 <- atan2(y0 - oy, x0 - ox)
    a1 <- atan2(y1 - oy, x1 - ox)
    delta <- (a1 - a0) %% (2 * pi)
    # Verify arc midpoint bulges along outward normal.
    mid_dot <- cos(a0 + delta / 2) * nx + sin(a0 + delta / 2) * ny
    if (mid_dot < 0) {
      delta <- delta - 2 * pi
    }

    th <- seq(a0, a0 + delta, length.out = n_arc + 1L)[-(n_arc + 1L)]
    xs[[k]] <- ox + rad * cos(th)
    ys[[k]] <- oy + rad * sin(th)
  }

  rx <- unlist(xs, use.names = FALSE)
  ry <- unlist(ys, use.names = FALSE)
  list(x = c(rx, rx[1L]), y = c(ry, ry[1L]))
}

# ---- Exported Layer-1 functions ---------------------------------------------

#' Build a comic speech, thought, or shout bubble outline
#'
#' Pure-geometry generator for three classic comic/Excalidraw bubble shapes
#' centred at `(cx, cy)` with nominal width `w` and height `h`:
#'
#' * `"speech"`: a rounded rectangle; when finite `(tail_x, tail_y)` lies
#'   outside the box, a clean triangular speech tail pointing to `(tail_x, tail_y)`
#'   is spliced directly into the perimeter so the bubble is one continuous
#'   closed polygon.
#' * `"thought"`: a scalloped cloud of `n_scallops` smooth outward circular
#'   bumps around the rounded box, plus (when `(tail_x, tail_y)` lies outside
#'   the cloud) a `trail` of three shrinking thought circles heading from the
#'   cloud rim toward `(tail_x, tail_y)`.
#' * `"shout"`: an alternating outer/inner-radius comic starburst polygon with
#'   `n_spikes` outer peaks.
#'
#' Deterministic and seed-safe (does not touch `.Random.seed`). No `grid` or
#' `ggplot2` dependency.
#'
#' @param cx,cy Bubble centre coordinates (e.g. device inches).
#' @param w,h Nominal bubble width and height (finite positive scalars).
#' @param tail_x,tail_y Optional target coordinates for the speech tail or
#'   thought-circle trail. `NA_real_` (default) omits the tail/trail.
#' @param kind Bubble style: `"speech"` (default), `"thought"`, or `"shout"`.
#'   Note that `"shout"` has no tail or trail and ignores `tail_x`/`tail_y`.
#' @param corner_radius Corner rounding as a fraction of `min(w, h) / 2` in
#'   `[0, 1]`. Default `0.35`.
#' @param tail_width Speech tail base width as a fraction of `min(w, h)`.
#'   Default `0.22`.
#' @param n_scallops Number of cloud bumps for `kind = "thought"`. Default `14L`.
#' @param n_spikes Number of outer peaks for `kind = "shout"`. Default `14L`.
#' @return A list with two elements:
#'   * `ring`: `list(x = numeric(), y = numeric())`, a closed polygon ring.
#'   * `trail`: a list of thought-trail circles (`list(cx, cy, r)`), empty for
#'     `"speech"`, `"shout"`, or a `"thought"` bubble without an external tail.
#' @family sketch-core
#' @export
#' @examples
#' bubble_outline(0, 0, w = 2, h = 1, tail_x = -0.6, tail_y = -1.2,
#'                kind = "speech")
#' bubble_outline(0, 0, w = 2, h = 1, tail_x = 1.5, tail_y = -1.1,
#'                kind = "thought")
#' bubble_outline(0, 0, w = 2, h = 1, kind = "shout", n_spikes = 12L)
bubble_outline <- function(cx, cy, w, h,
                           tail_x        = NA_real_,
                           tail_y        = NA_real_,
                           kind          = c("speech", "thought", "shout"),
                           corner_radius = 0.35,
                           tail_width    = 0.22,
                           n_scallops    = 14L,
                           n_spikes      = 14L) {
  kind <- match.arg(kind)
  cx <- check_bubble_scalar(cx)
  cy <- check_bubble_scalar(cy)
  w  <- check_bubble_scalar(w, positive = TRUE)
  h  <- check_bubble_scalar(h, positive = TRUE)
  corner_radius <- check_bubble_scalar(corner_radius, non_negative = TRUE)
  tail_width    <- check_bubble_scalar(tail_width, positive = TRUE)
  n_scallops    <- as.integer(check_bubble_scalar(n_scallops, positive = TRUE))
  n_spikes      <- as.integer(check_bubble_scalar(n_spikes, positive = TRUE))
  if (n_scallops < 3L) {
    cli::cli_abort("{.arg n_scallops} must be at least 3.")
  }
  if (n_spikes < 3L) {
    cli::cli_abort("{.arg n_spikes} must be at least 3.")
  }

  has_tail <- is.numeric(tail_x) && length(tail_x) == 1L && is.finite(tail_x) &&
              is.numeric(tail_y) && length(tail_y) == 1L && is.finite(tail_y)

  if (kind == "speech") {
    rr <- bubble_rounded_rect(cx, cy, w, h, corner_radius = corner_radius)
    if (has_tail) {
      ring <- splice_speech_tail(rr$x, rr$y, cx, cy, w, h,
                                 as.double(tail_x), as.double(tail_y),
                                 tail_width)
    } else {
      ring <- list(x = c(rr$x, rr$x[1L]), y = c(rr$y, rr$y[1L]))
    }
    return(list(ring = ring, trail = list()))
  }

  if (kind == "thought") {
    ring  <- thought_cloud_ring(cx, cy, w, h, corner_radius = corner_radius,
                                n_scallops = n_scallops)
    trail <- list()
    if (has_tail) {
      tx <- as.double(tail_x); ty <- as.double(tail_y)
      hit <- ray_polygon_exit(cx, cy, tx, ty, ring$x, ring$y)
      if (!is.null(hit) && hit$t < 1 - 1e-6) {
        d_trail <- sqrt((tx - hit$x)^2 + (ty - hit$y)^2)
        if (d_trail > 1e-4 * min(w, h)) {
          r_max <- min(min(w, h) * 0.13, d_trail * 0.16)
          fracs <- c(0.25, 0.58, 0.88)
          radii <- r_max * c(1.0, 0.68, 0.42)
          trail <- lapply(seq_len(3L), function(k) {
            list(
              cx = hit$x + fracs[k] * (tx - hit$x),
              cy = hit$y + fracs[k] * (ty - hit$y),
              r  = radii[k]
            )
          })
        }
      }
    }
    return(list(ring = ring, trail = trail))
  }

  # kind == "shout": alternating outer/inner-radius comic starburst.
  m    <- 2L * n_spikes
  th   <- seq(0, 2 * pi, length.out = m + 1L)[-(m + 1L)]
  mult <- rep_len(c(1.18, 0.82), m)
  rx   <- cx + (w / 2) * mult * cos(th)
  ry   <- cy + (h / 2) * mult * sin(th)
  list(
    ring  = list(x = c(rx, rx[1L]), y = c(ry, ry[1L])),
    trail = list()
  )
}

# ---- Connector routing ------------------------------------------------------

#' Resolve box border anchor and outward unit normal for a named port
#' @noRd
port_anchor <- function(cx, cy, w, h, port) {
  switch(port,
    right  = list(x = cx + w / 2, y = cy,         ux =  1, uy =  0),
    left   = list(x = cx - w / 2, y = cy,         ux = -1, uy =  0),
    top    = list(x = cx,         y = cy + h / 2, ux =  0, uy =  1),
    bottom = list(x = cx,         y = cy - h / 2, ux =  0, uy = -1)
  )
}

#' Simplify consecutive duplicate vertices on a polyline while keeping endpoints
#' @noRd
dedup_polyline <- function(px, py) {
  n <- length(px)
  if (n <= 2L) return(list(x = px, y = py))
  keep <- rep(TRUE, n)
  last_x <- px[1L]; last_y <- py[1L]
  for (i in 2L:(n - 1L)) {
    if ((px[i] - last_x)^2 + (py[i] - last_y)^2 < 1e-18) {
      keep[i] <- FALSE
    } else {
      last_x <- px[i]; last_y <- py[i]
    }
  }
  px <- px[keep]; py <- py[keep]
  # Also drop penultimate point if identical to the last endpoint (unless only 2)
  m <- length(px)
  if (m > 2L && (px[m] - px[m - 1L])^2 + (py[m] - py[m - 1L])^2 < 1e-18) {
    px <- px[-(m - 1L)]; py <- py[-(m - 1L)]
  }
  list(x = px, y = py)
}

#' Compute exact arc-length midpoint along a polyline
#' @noRd
polyline_midpoint <- function(px, py) {
  n <- length(px)
  if (n == 0L) return(c(x = NA_real_, y = NA_real_))
  if (n == 1L) return(c(x = px[1L], y = py[1L]))
  seg <- sqrt(diff(px)^2 + diff(py)^2)
  total <- sum(seg)
  if (!is.finite(total) || total <= 1e-12) {
    return(c(x = (px[1L] + px[n]) / 2, y = (py[1L] + py[n]) / 2))
  }
  s_cum <- c(0, cumsum(seg))
  half  <- total / 2
  idx   <- max(1L, min(n - 1L, findInterval(half, s_cum)))
  sl    <- seg[idx]
  frac  <- if (sl > 1e-12) (half - s_cum[idx]) / sl else 0
  frac  <- min(max(frac, 0), 1)
  c(
    x = px[idx] + frac * (px[idx + 1L] - px[idx]),
    y = py[idx] + frac * (py[idx + 1L] - py[idx])
  )
}

#' Route a diagram connector between two box borders
#'
#' Computes exact departure and arrival anchors on the borders of source box
#' `(x0, y0, w0, h0)` and target box `(x1, y1, w1, h1)` and routes a clean
#' Excalidraw-style polyline between them (`"orthogonal"`, `"elbow"`, `"curved"`,
#' or `"straight"`), together with the exact arc-length midpoint for edge
#' labels. Pure geometry; no `grid` or `ggplot2` dependency.
#'
#' @param x0,y0 Source box centre coordinates.
#' @param w0,h0 Source box width and height (default `0`, a point anchor).
#' @param x1,y1 Target box centre coordinates.
#' @param w1,h1 Target box width and height (default `0`, a point anchor).
#' @param route Routing style: `"orthogonal"` (default, 2-bend Z- or U-route
#'   leaving and entering ports perpendicularly), `"elbow"` (1-bend L-route),
#'   `"curved"` (24-point quadratic Bezier bowed by `curvature`), or `"straight"`.
#' @param port_from,port_to Departure and arrival box sides: `"auto"` (default,
#'   picks horizontal `"left"`/`"right"` when `|dx| >= |dy|` and vertical
#'   `"top"`/`"bottom"` otherwise; for `route = "elbow"`, `"auto"` picks a
#'   perpendicular arrival/departure pair so the L-route enters the target face
#'   cleanly, and runs straight between the facing sides when the source
#'   centre lies within the target's width or height), `"top"`, `"bottom"`,
#'   `"left"`, or `"right"`.
#' @param curvature Signed bow magnitude for `route = "curved"`. Default `0.25`.
#' @return A list with:
#'   * `x`, `y`: numeric vectors of routed path vertices.
#'   * `mid_x`, `mid_y`: exact arc-length midpoint along the path.
#'   * `from`, `to`: length-2 numeric vectors `c(ax0, ay0)` and `c(ax1, ay1)`.
#' @family sketch-core
#' @export
#' @examples
#' connector_path(0, 0, w0 = 1, h0 = 0.5, x1 = 3, y1 = 1.5, w1 = 1, h1 = 0.5,
#'                route = "orthogonal")
connector_path <- function(x0, y0, w0 = 0, h0 = 0,
                           x1, y1, w1 = 0, h1 = 0,
                           route     = c("orthogonal", "elbow", "curved", "straight"),
                           port_from = c("auto", "top", "bottom", "left", "right"),
                           port_to   = c("auto", "top", "bottom", "left", "right"),
                           curvature = 0.25) {
  route     <- match.arg(route)
  port_from <- match.arg(port_from)
  port_to   <- match.arg(port_to)

  x0 <- check_bubble_scalar(x0)
  y0 <- check_bubble_scalar(y0)
  w0 <- check_bubble_scalar(w0, non_negative = TRUE)
  h0 <- check_bubble_scalar(h0, non_negative = TRUE)
  x1 <- check_bubble_scalar(x1)
  y1 <- check_bubble_scalar(y1)
  w1 <- check_bubble_scalar(w1, non_negative = TRUE)
  h1 <- check_bubble_scalar(h1, non_negative = TRUE)
  curvature <- check_bubble_scalar(curvature)

  dx <- x1 - x0
  dy <- y1 - y0

  # An elbow between boxes that are apart on one axis and overlap on the
  # other (the source centre lies within the target's span) runs straight
  # between the facing sides: an L-bend would enter the target from inside.
  elbow_straight <- NULL
  if (route == "elbow" && port_to == "auto") {
    apart_v <- abs(dy) > (h0 + h1) / 2 + 1e-9
    apart_h <- abs(dx) > (w0 + w1) / 2 + 1e-9
    if (apart_v && abs(dx) < w1 / 2 - 1e-9) {
      face <- if (dy > 0) "top" else "bottom"
      if (port_from %in% c("auto", face)) elbow_straight <- "vertical"
    } else if (apart_h && abs(dy) < h1 / 2 - 1e-9) {
      face <- if (dx > 0) "right" else "left"
      if (port_from %in% c("auto", face)) elbow_straight <- "horizontal"
    }
  }

  pf <- if (port_from == "auto") {
    if (route == "elbow" && port_to != "auto") {
      if (port_to %in% c("left", "right")) {
        if (abs(dy) > 1e-9) {
          if (dy > 0) "top" else "bottom"
        } else {
          if (dx >= 0) "right" else "left"
        }
      } else {
        if (abs(dx) > 1e-9) {
          if (dx > 0) "right" else "left"
        } else {
          if (dy >= 0) "top" else "bottom"
        }
      }
    } else if (abs(dx) >= abs(dy)) {
      if (dx >= 0) "right" else "left"
    } else {
      if (dy >= 0) "top" else "bottom"
    }
  } else {
    port_from
  }

  pt <- if (port_to == "auto") {
    if (route == "elbow") {
      if (pf %in% c("left", "right")) {
        if (abs(dy) > 1e-9) {
          if (dy > 0) "bottom" else "top"
        } else {
          if (dx >= 0) "left" else "right"
        }
      } else {
        if (abs(dx) > 1e-9) {
          if (dx > 0) "left" else "right"
        } else {
          if (dy >= 0) "bottom" else "top"
        }
      }
    } else if (abs(dx) >= abs(dy)) {
      if (dx >= 0) "left" else "right"
    } else {
      if (dy >= 0) "bottom" else "top"
    }
  } else {
    port_to
  }

  if (identical(elbow_straight, "vertical")) {
    pf <- if (dy > 0) "top" else "bottom"
    pt <- if (dy > 0) "bottom" else "top"
  } else if (identical(elbow_straight, "horizontal")) {
    pf <- if (dx > 0) "right" else "left"
    pt <- if (dx > 0) "left" else "right"
  }

  a0  <- port_anchor(x0, y0, w0, h0, pf)
  a1  <- port_anchor(x1, y1, w1, h1, pt)
  ax0 <- a0$x; ay0 <- a0$y
  ax1 <- a1$x; ay1 <- a1$y
  # The straight elbow meets the target side opposite the source anchor.
  if (identical(elbow_straight, "vertical"))   ax1 <- ax0
  if (identical(elbow_straight, "horizontal")) ay1 <- ay0

  if (route == "straight") {
    px <- c(ax0, ax1)
    py <- c(ay0, ay1)
  } else if (route == "curved") {
    mx    <- (ax0 + ax1) / 2
    my    <- (ay0 + ay1) / 2
    cdx   <- ax1 - ax0
    cdy   <- ay1 - ay0
    ctrlx <- mx - cdy * curvature * 0.5
    ctrly <- my + cdx * curvature * 0.5
    t     <- seq(0, 1, length.out = 24L)
    px    <- (1 - t)^2 * ax0 + 2 * (1 - t) * t * ctrlx + t^2 * ax1
    py    <- (1 - t)^2 * ay0 + 2 * (1 - t) * t * ctrly + t^2 * ay1
  } else if (route == "elbow") {
    if (!is.null(elbow_straight)) {
      px <- c(ax0, ax1)
      py <- c(ay0, ay1)
    } else if (pf %in% c("left", "right")) {
      px <- c(ax0, ax1, ax1)
      py <- c(ay0, ay0, ay1)
    } else {
      px <- c(ax0, ax0, ax1)
      py <- c(ay0, ay1, ay1)
    }
    dd <- dedup_polyline(px, py)
    px <- dd$x; py <- dd$y
  } else {
    # route == "orthogonal": leaves pf perpendicularly & enters pt perpendicularly
    pf_h <- pf %in% c("left", "right")
    pt_h <- pt %in% c("left", "right")
    span_ref <- max(abs(ax1 - ax0), abs(ay1 - ay0), w0, h0, w1, h1)
    stub <- if (span_ref > 1e-9) max(0.15 * span_ref, 0.08) else 0

    if (pf == pt) {
      # U-route on same side
      if (pf == "top") {
        y_out <- max(ay0, ay1) + stub
        px <- c(ax0, ax0, ax1, ax1)
        py <- c(ay0, y_out, y_out, ay1)
      } else if (pf == "bottom") {
        y_out <- min(ay0, ay1) - stub
        px <- c(ax0, ax0, ax1, ax1)
        py <- c(ay0, y_out, y_out, ay1)
      } else if (pf == "right") {
        x_out <- max(ax0, ax1) + stub
        px <- c(ax0, x_out, x_out, ax1)
        py <- c(ay0, ay0, ay1, ay1)
      } else {
        x_out <- min(ax0, ax1) - stub
        px <- c(ax0, x_out, x_out, ax1)
        py <- c(ay0, ay0, ay1, ay1)
      }
    } else if (pf_h && pt_h) {
      # Opposite horizontal ports (left <-> right)
      same_y <- abs(ay1 - ay0) <= 1e-9
      ahead <- if (same_y) {
        (pf == "right" && ax1 >= ax0) || (pf == "left" && ax1 <= ax0)
      } else {
        (pf == "right" && ax1 > ax0 + 1e-9) || (pf == "left" && ax1 < ax0 - 1e-9)
      }
      if (ahead) {
        mx <- (ax0 + ax1) / 2
        px <- c(ax0, mx, mx, ax1)
        py <- c(ay0, ay0, ay1, ay1)
      } else {
        sx0 <- ax0 + a0$ux * stub
        sx1 <- ax1 + a1$ux * stub
        my  <- if (abs(ay1 - ay0) > 1e-6) (ay0 + ay1) / 2 else ay0 + max(h0, h1) / 2 + stub
        px  <- c(ax0, sx0, sx0, sx1, sx1, ax1)
        py  <- c(ay0, ay0, my,  my,  ay1, ay1)
      }
    } else if (!pf_h && !pt_h) {
      # Opposite vertical ports (top <-> bottom)
      same_x <- abs(ax1 - ax0) <= 1e-9
      ahead <- if (same_x) {
        (pf == "top" && ay1 >= ay0) || (pf == "bottom" && ay1 <= ay0)
      } else {
        (pf == "top" && ay1 > ay0 + 1e-9) || (pf == "bottom" && ay1 < ay0 - 1e-9)
      }
      if (ahead) {
        my <- (ay0 + ay1) / 2
        px <- c(ax0, ax0, ax1, ax1)
        py <- c(ay0, my,  my,  ay1)
      } else {
        sy0 <- ay0 + a0$uy * stub
        sy1 <- ay1 + a1$uy * stub
        mx  <- if (abs(ax1 - ax0) > 1e-6) (ax0 + ax1) / 2 else ax0 + max(w0, w1) / 2 + stub
        px  <- c(ax0, ax0, mx,  mx,  ax1, ax1)
        py  <- c(ay0, sy0, sy0, sy1, sy1, ay1)
      }
    } else if (pf_h && !pt_h) {
      # Horizontal departure -> vertical arrival
      fwd_ok <- (ax1 - ax0) * a0$ux > 1e-9 && (ay1 - ay0) * (-a1$uy) > 1e-9
      if (fwd_ok) {
        px <- c(ax0, ax1, ax1)
        py <- c(ay0, ay0, ay1)
      } else {
        sx0 <- ax0 + a0$ux * stub
        sy1 <- ay1 + a1$uy * stub
        px  <- c(ax0, sx0, sx0, ax1, ax1)
        py  <- c(ay0, ay0, sy1, sy1, ay1)
      }
    } else {
      # Vertical departure -> horizontal arrival
      fwd_ok <- (ay1 - ay0) * a0$uy > 1e-9 && (ax1 - ax0) * (-a1$ux) > 1e-9
      if (fwd_ok) {
        px <- c(ax0, ax0, ax1)
        py <- c(ay0, ay1, ay1)
      } else {
        sy0 <- ay0 + a0$uy * stub
        sx1 <- ax1 + a1$ux * stub
        px  <- c(ax0, ax0, sx1, sx1, ax1)
        py  <- c(ay0, sy0, sy0, ay1, ay1)
      }
    }
    dd <- dedup_polyline(px, py)
    px <- dd$x; py <- dd$y
  }

  if (length(px) < 2L) {
    px <- c(ax0, ax1)
    py <- c(ay0, ay1)
  }

  mid <- polyline_midpoint(px, py)
  list(
    x        = px,
    y        = py,
    mid_x    = mid[["x"]],
    mid_y    = mid[["y"]],
    from     = c(ax0, ay0),
    to       = c(ax1, ay1),
    from_dir = c(-a0$ux, -a0$uy),
    to_dir   = c(-a1$ux, -a1$uy)
  )
}
