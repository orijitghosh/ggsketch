# Layer 1 - hachure scan-line fill via Active Edge Table (P1-T7)
# Handles convex AND concave polygons (AC-5, T-FILL-01).
# No grid:: or ggplot2:: (T-ARCH-01).

# ---- rotation helpers -------------------------------------------------------

#' Rotate 2-D points by angle (radians) around the origin
#' @noRd
rotate_pts <- function(x, y, angle) {
  ca <- cos(angle); sa <- sin(angle)
  list(x = ca * x - sa * y,
       y = sa * x + ca * y)
}

# ---- edge-table construction ------------------------------------------------

#' Build the Global Edge Table from a polygon
#'
#' @param px,py Polygon vertex coordinates (vectors, closed or open).
#' @return Data frame with columns: y_min, y_max, x_at_ymin, inv_slope.
#'   Horizontal edges are excluded.
#' @noRd
build_edge_table <- function(px, py) {
  n <- length(px)
  # Ensure open polygon (last point != first point for edge construction)
  if (px[n] == px[1L] && py[n] == py[1L]) n <- n - 1L

  rows <- vector("list", n)
  kept <- 0L
  for (i in seq_len(n)) {
    j  <- if (i == n) 1L else i + 1L
    x0 <- px[i]; y0 <- py[i]
    x1 <- px[j]; y1 <- py[j]

    dy <- y1 - y0
    if (abs(dy) < 1e-12) next  # skip horizontal edges

    kept <- kept + 1L
    x_min <- min(x0, x1)
    x_max <- max(x0, x1)
    if (y0 < y1) {
      rows[[kept]] <- list(y_min = y0, y_max = y1, x_at_ymin = x0,
                           inv_slope = (x1 - x0) / dy,
                           x_min = x_min, x_max = x_max)
    } else {
      rows[[kept]] <- list(y_min = y1, y_max = y0, x_at_ymin = x1,
                           inv_slope = (x0 - x1) / (-dy),
                           x_min = x_min, x_max = x_max)
    }
  }

  if (kept == 0L) return(NULL)
  rows <- rows[seq_len(kept)]

  # Sort by y_min then x_at_ymin
  get <- do.call(rbind.data.frame, rows)
  ord <- order(get$y_min, get$x_at_ymin)
  get[ord, , drop = FALSE]
}

# ---- validation -------------------------------------------------------------

#' Validate hachure_gap is a single finite positive number
#' @noRd
check_hachure_gap <- function(hachure_gap, call = rlang::caller_env()) {
  if (!is.numeric(hachure_gap) || length(hachure_gap) != 1L ||
      !is.finite(hachure_gap) || hachure_gap <= 0) {
    cli::cli_abort(
      "{.arg hachure_gap} must be a single finite positive number.",
      call = call
    )
  }
  invisible(as.double(hachure_gap))
}

# ---- scan-line fill ---------------------------------------------------------

#' Fill a polygon with hachure lines using the AET scan-line algorithm
#'
#' @param px,py Polygon vertex coordinates in inch space. May be open or closed.
#' @param hachure_gap Spacing between fill lines (inches). Default 0.1.
#' @param hachure_angle Fill angle (degrees). Default 45.
#' @param roughness Roughness applied to each fill line. Default 0 (straight).
#' @param bowing Bowing applied to each fill line. Default 0.
#' @param seed Integer seed.
#' @return A list of 2-column (x, y) matrices, one per fill line (roughened
#'   if roughness > 0, otherwise two-point straight segments).
#' @family sketch-core
#' @export
hachure_fill <- function(px, py,
                          hachure_gap   = 0.1,
                          hachure_angle = 45,
                          roughness     = 0,
                          bowing        = 0,
                          seed          = NULL) {
  check_hachure_gap(hachure_gap)
  hachure_fill_multi(list(list(x = px, y = py)),
                     hachure_gap = hachure_gap, hachure_angle = hachure_angle,
                     roughness = roughness, bowing = bowing, seed = seed)
}

#' Fill a multi-ring region with hachure lines (hole-aware)
#'
#' Like [hachure_fill()] but takes a list of rings sharing one Active Edge
#' Table, so the even-odd scan-line parity excludes holes and skips the gaps
#' between disjoint pieces automatically. This is what powers the filled
#' contour / 2-D density band geoms, whose regions have holes.
#'
#' @param rings A list of rings, each a list with numeric `x` and `y` vertex
#'   vectors (inch space). The first ring is typically the outer boundary and
#'   the rest holes, but any even-odd arrangement of outer pieces and holes is
#'   handled.
#' @inheritParams hachure_fill
#' @return A list of 2-column (x, y) fill-line matrices (same structure as
#'   [hachure_fill()]).
#' @family sketch-core
#' @export
hachure_fill_multi <- function(rings,
                                hachure_gap   = 0.1,
                                hachure_angle = 45,
                                roughness     = 0,
                                bowing        = 0,
                                seed          = NULL) {
  check_hachure_gap(hachure_gap)
  seed <- resolve_seed(seed)
  th   <- hachure_angle * pi / 180

  # Rotate every ring so hachure runs horizontal, then build ONE edge table
  # over all rings: the scan-line parity below then excludes holes and the gaps
  # between disjoint pieces.
  ets <- lapply(rings, function(r) {
    # Drop non-finite vertices up front: an Inf/NaN vertex would otherwise turn
    # an edge slope into NA and blow up the scan-line comparisons below.
    fin <- is.finite(r$x) & is.finite(r$y)
    if (!all(fin)) { r$x <- r$x[fin]; r$y <- r$y[fin] }
    if (length(r$x) < 2L) return(NULL)
    rot <- rotate_pts(r$x, r$y, -th)
    build_edge_table(rot$x, rot$y)
  })
  ets <- ets[!vapply(ets, is.null, logical(1L))]
  if (length(ets) == 0L) return(list())

  et  <- do.call(rbind, ets)
  ord <- order(et$y_min, et$x_at_ymin)
  et  <- et[ord, , drop = FALSE]

  y_global_min <- min(et$y_min)
  y_global_max <- max(et$y_max)
  if (y_global_max - y_global_min < 1e-12) return(list())

  # Snap starting y to a multiple of hachure_gap for cleaner spacing
  y_start <- ceiling(y_global_min / hachure_gap) * hachure_gap

  # Active edge table state: use mutable vectors for speed
  aet_ymax      <- numeric(0)
  aet_x         <- numeric(0)
  aet_inv_slope <- numeric(0)
  aet_xmin      <- numeric(0)
  aet_xmax      <- numeric(0)

  get_ptr <- 1L  # next unprocessed row in edge table
  n_get   <- nrow(et)

  segments <- list()
  seg_i    <- 0L

  y <- y_start
  while (y <= y_global_max + hachure_gap * 0.5) {
    # Move GET edges starting at or before y into AET, each at its x on this
    # scan line (it may have started up to a gap below it)
    while (get_ptr <= n_get && et$y_min[get_ptr] <= y + 1e-9) {
      aet_ymax      <- c(aet_ymax,      et$y_max[get_ptr])
      aet_x         <- c(aet_x,         et$x_at_ymin[get_ptr] +
                         (y - et$y_min[get_ptr]) * et$inv_slope[get_ptr])
      aet_inv_slope <- c(aet_inv_slope, et$inv_slope[get_ptr])
      aet_xmin      <- c(aet_xmin,      et$x_min[get_ptr])
      aet_xmax      <- c(aet_xmax,      et$x_max[get_ptr])
      get_ptr       <- get_ptr + 1L
    }

    # Remove expired edges
    keep <- aet_ymax > y + 1e-9
    aet_ymax      <- aet_ymax[keep]
    aet_x         <- aet_x[keep]
    aet_inv_slope <- aet_inv_slope[keep]
    aet_xmin      <- aet_xmin[keep]
    aet_xmax      <- aet_xmax[keep]

    if (length(aet_x) >= 2L) {
      # Clamp each edge's interpolated x to its [x_min, x_max] span so a
      # nearly-horizontal edge entered slightly early never overshoots outside
      # the polygon.
      x_scan <- pmin(pmax(aet_x, aet_xmin), aet_xmax)
      # Sort by current x
      ord           <- order(x_scan)
      x_scan        <- x_scan[ord]
      aet_x         <- aet_x[ord]
      aet_ymax      <- aet_ymax[ord]
      aet_inv_slope <- aet_inv_slope[ord]
      aet_xmin      <- aet_xmin[ord]
      aet_xmax      <- aet_xmax[ord]

      # Fill between consecutive x-pairs
      j <- 1L
      while (j + 1L <= length(x_scan)) {
        xl <- x_scan[j]
        xr <- x_scan[j + 1L]
        if (xr > xl + 1e-9) {
          # Rotate fill-line endpoints back by +th
          rback_l <- rotate_pts(xl, y, th)
          rback_r <- rotate_pts(xr, y, th)

          if (roughness > 0) {
            seg_i <- seg_i + 1L
            s     <- seed_offset(seed, seg_i * 7L)
            segments[[seg_i]] <- within_seed(s, {
              roughen_segment(rback_l$x, rback_l$y,
                              rback_r$x, rback_r$y,
                              roughness, bowing)
            })
          } else {
            seg_i <- seg_i + 1L
            segments[[seg_i]] <- matrix(
              c(rback_l$x, rback_r$x, rback_l$y, rback_r$y),
              nrow = 2L, ncol = 2L,
              dimnames = list(NULL, c("x", "y"))
            )
          }
        }
        j <- j + 2L
      }
    }

    # Advance AET x values by inv_slope * hachure_gap
    aet_x <- aet_x + aet_inv_slope * hachure_gap
    y     <- y + hachure_gap
  }

  segments
}

# ---- point-in-polygon (for test containment assertions) ---------------------

#' Test if points lie inside a polygon (ray-casting, for tests)
#' @noRd
point_in_polygon <- function(px_test, py_test, poly_x, poly_y) {
  n <- length(poly_x)
  inside <- logical(length(px_test))
  for (k in seq_along(px_test)) {
    x_t <- px_test[k]; y_t <- py_test[k]
    cnt <- 0L
    for (i in seq_len(n)) {
      j <- if (i == n) 1L else i + 1L
      xi <- poly_x[i]; yi <- poly_y[i]
      xj <- poly_x[j]; yj <- poly_y[j]
      if (((yi > y_t) != (yj > y_t)) &&
          (x_t < (xj - xi) * (y_t - yi) / (yj - yi) + xi)) {
        cnt <- cnt + 1L
      }
    }
    inside[k] <- (cnt %% 2L) == 1L
  }
  inside
}
