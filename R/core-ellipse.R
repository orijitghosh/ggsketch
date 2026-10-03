# Layer 1 - rough ellipse / circle (P1-T4)
# No grid:: or ggplot2:: (T-ARCH-01).

#' Roughen an ellipse into one or more sketch stroke paths
#'
#' Generates points around the ellipse, roughens them, and connects them with
#' a smooth path (sampled cubic Bezier between consecutive point-pairs).
#' Deliberately leaves a small gap at the close point ("ends don't meet"
#' hand-drawn effect).
#'
#' @param cx,cy Centre coordinates in inch space.
#' @param rx,ry Semi-axis radii in inches (rx = horizontal, ry = vertical).
#' @param roughness Non-negative roughness parameter. Default 1.
#' @param n_passes Number of stroke overlays. Default 2.
#' @param seed Integer seed for reproducibility.
#' @return List of `n_passes` 2-column (x, y) matrices of stroke points.
#' @family sketch-core
#' @export
rough_ellipse <- function(cx, cy, rx, ry,
                           roughness = 1,
                           n_passes  = 2L,
                           seed      = NULL) {
  s <- rough_ellipses(cx, cy, rx, ry, roughness = roughness,
                      n_passes = n_passes,
                      seed = if (is.null(seed)) NULL else seed[[1L]])
  lapply(unname(split(seq_along(s$id), s$id)), function(i) {
    matrix(c(s$x[i], s$y[i]), ncol = 2L, dimnames = list(NULL, c("x", "y")))
  })
}

#' Roughen many ellipses in one batch
#'
#' The engine behind [rough_ellipse()]: ellipse `e` drawn with seed `seed[e]`
#' gets exactly the strokes `rough_ellipse()` gives it, but the random draws for
#' every stroke are taken in one batch (the caller's RNG state is saved and
#' restored once, not per stroke) and the geometry is vector arithmetic, so
#' thousands of points cost little more than a handful.
#'
#' Per stroke: jittered angles around the ellipse (the second and later passes
#' start half a step round), each vertex pushed by a small random offset, and
#' the loop closed onto its second vertex rather than its first, so the ends
#' overshoot instead of meeting.
#'
#' @param cx,cy,rx,ry Centres and semi-axes in inches (recycled).
#' @param roughness Per-ellipse roughness (recycled).
#' @param n_passes Strokes per ellipse.
#' @param seed Per-ellipse seeds (recycled); `NULL` uses the default seed.
#' @return A list of stroke vertices `x`, `y` and their stroke number `id`,
#'   ellipse-major: ellipse 1's passes first, then ellipse 2's, and so on.
#' @noRd
rough_ellipses <- function(cx, cy, rx, ry,
                           roughness = 1,
                           n_passes  = 2L,
                           seed      = NULL) {
  m        <- length(cx)
  n_passes <- as.integer(n_passes)
  if (m == 0L || n_passes < 1L) {
    return(list(x = numeric(0), y = numeric(0), id = integer(0)))
  }
  cy <- rep_len(cy, m)
  rx <- rep_len(rx, m)
  ry <- rep_len(ry, m)
  # Per-vertex roughness is a small fraction so the ellipse keeps its shape.
  pt_rough <- rep_len(roughness, m) * 0.1
  seed <- if (is.null(seed)) rep(resolve_seed(NULL), m)
          else vapply(rep_len(seed, m), resolve_seed, integer(1L))

  # Adaptive point count: enough points per inch of arc (spec section 3.1)
  mean_radius <- sqrt((rx^2 + ry^2) / 2)
  n_pts <- as.integer(pmin(pmax(10L, ceiling(pi * mean_radius / 0.1)), 200L))

  ell  <- rep(seq_len(m), each = n_passes)
  pass <- rep(seq_len(n_passes), times = m)
  n    <- n_pts[ell]
  rough_stroke <- pt_rough[ell] > 0

  # Each stroke's own seeded stream: n angle jitters, then an angle and a
  # radius per vertex when it is roughened.
  draws <- unlist(within_seeds(seed_offset(seed[ell], (pass - 1L) * 1000L),
    function(k) {
      jitter <- stats::runif(n[k], -pi / n[k], pi / n[k])
      if (rough_stroke[k]) c(jitter, stats::runif(2L * n[k])) else jitter
    }), use.names = FALSE)
  is_jitter <- rep(rep(c(TRUE, FALSE), length(n)),
                   times = as.vector(rbind(n, ifelse(rough_stroke, 2L * n, 0L))))

  # Evenly spaced angles (one seq() per distinct point count), shifted half a
  # step on later passes, then jittered.
  counts <- unique(n)
  steps  <- lapply(counts, function(k) seq(0, 2 * pi, length.out = k + 1L)[-1L])
  theta  <- unlist(steps[match(n, counts)], use.names = FALSE) +
    rep(ifelse(pass == 1L, 0, pi / n), n)
  theta  <- theta + draws[is_jitter]

  v  <- rep(ell, n)
  vx <- cx[v] + rx[v] * cos(theta)
  vy <- cy[v] + ry[v] * sin(theta)

  if (any(rough_stroke)) {
    u   <- draws[!is_jitter]
    hit <- rep(rough_stroke, n)
    ang <- 2 * pi * u[c(TRUE, FALSE)]
    r   <- pt_rough[v[hit]] * u[c(FALSE, TRUE)]
    vx[hit] <- vx[hit] + r * cos(ang)
    vy[hit] <- vy[hit] + r * sin(ang)
  }

  # Close each stroke onto its second vertex ("ends don't meet").
  idx <- sequence(n + 1L)
  idx[cumsum(n + 1L)] <- ifelse(n >= 3L, 2L, 1L)
  idx <- idx + rep(cumsum(c(0L, n))[seq_along(n)], n + 1L)
  list(x = vx[idx], y = vy[idx], id = rep(seq_along(n), n + 1L))
}
