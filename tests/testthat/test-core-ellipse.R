# T-CORE-02: rough_ellipse

test_that("rough_ellipse returns list of n_passes matrices", {
  result <- rough_ellipse(0, 0, 1, 1, roughness = 0.5, n_passes = 2L, seed = 1L)
  expect_type(result, "list")
  expect_length(result, 2L)
  expect_true(is.matrix(result[[1L]]))
  expect_equal(colnames(result[[1L]]), c("x", "y"))
})

test_that("point count n grows with ellipse size (scale-invariance, T-CORE-02)", {
  # We can't directly test n, but larger ellipses should produce more points
  small <- rough_ellipse(0, 0, 0.5, 0.5, roughness = 0.1, n_passes = 1L, seed = 1L)
  large <- rough_ellipse(0, 0, 5,   5,   roughness = 0.1, n_passes = 1L, seed = 1L)
  expect_gt(nrow(large[[1L]]), nrow(small[[1L]]))
})

test_that("roughness=0 ellipse points lie on the ellipse (T-CORE-10)", {
  cx <- 1; cy <- 2; rx <- 3; ry <- 2
  result <- rough_ellipse(cx, cy, rx, ry,
                           roughness = 0, n_passes = 1L, seed = 1L)
  pts <- result[[1L]]
  # Distance from centre should equal the parametric ellipse distance
  # For an ellipse (x-cx)²/rx² + (y-cy)²/ry² = 1
  # Allow small tolerance from angle jitter
  ellipse_dist <- (pts[, "x"] - cx)^2 / rx^2 + (pts[, "y"] - cy)^2 / ry^2
  # With roughness=0, roughen_point is identity, so points are on ellipse
  expect_true(all(abs(ellipse_dist - 1) < 1e-6),
              info = "All points should lie on the ellipse when roughness=0")
})

test_that("open-loop: first and last point differ (T-CORE-02)", {
  result <- rough_ellipse(0, 0, 2, 1, roughness = 0.5, n_passes = 1L, seed = 1L)
  pts <- result[[1L]]
  first <- pts[1L, ]
  last  <- pts[nrow(pts), ]
  d <- sqrt((first["x"] - last["x"])^2 + (first["y"] - last["y"])^2)
  expect_gt(d, 0, label = "open-loop gap between first and last point")
})

test_that("two passes differ (overlay effect)", {
  result <- rough_ellipse(0, 0, 1, 1, roughness = 0.5, n_passes = 2L, seed = 1L)
  expect_false(identical(result[[1L]], result[[2L]]))
})

test_that(".Random.seed unchanged after rough_ellipse (T-CORE-06)", {
  set.seed(5L)
  before <- .Random.seed
  rough_ellipse(0, 0, 1, 1, roughness = 0.5, n_passes = 2L, seed = 42L)
  expect_identical(.Random.seed, before)
})

test_that("geometry snapshot — unit circle (T-CORE-02)", {
  result <- rough_ellipse(0, 0, 1, 1, roughness = 0.5, n_passes = 1L, seed = 42L)
  expect_snapshot_geometry(result)
})

# The per-vertex algorithm rough_ellipse() used up to 2.0.0, kept here as the
# reference the batched engine must reproduce bit for bit.
rough_ellipse_reference <- function(cx, cy, rx, ry, roughness = 1,
                                    n_passes = 2L, seed = NULL) {
  seed <- resolve_seed(seed)
  mean_radius <- sqrt((rx^2 + ry^2) / 2)
  arc_len     <- pi * mean_radius
  n <- as.integer(min(max(10L, ceiling(arc_len / 0.1)), 200L))
  lapply(seq_len(n_passes), function(pass) {
    s <- seed_offset(seed, (pass - 1L) * 1000L)
    within_seed(s, {
      angle_shift <- if (pass == 1L) 0 else pi / n
      base_angles <- seq(0, 2 * pi, length.out = n + 1L)[-1L] + angle_shift
      angles      <- base_angles + stats::runif(n, -pi / n, pi / n)
      bx <- cx + rx * cos(angles)
      by <- cy + ry * sin(angles)
      rx_pts <- numeric(n)
      ry_pts <- numeric(n)
      for (i in seq_len(n)) {
        rp        <- roughen_point(bx[i], by[i], roughness * 0.1)
        rx_pts[i] <- rp[["x"]]
        ry_pts[i] <- rp[["y"]]
      }
      close_target <- if (n >= 3L) 2L else 1L
      matrix(c(rx_pts, rx_pts[close_target], ry_pts, ry_pts[close_target]),
             ncol = 2L, dimnames = list(NULL, c("x", "y")))
    })
  })
}

test_that("rough_ellipse() reproduces the 2.0 geometry exactly", {
  cases <- expand.grid(r = c(0.002, 0.03, 0.4, 3, 12), rough = c(0, 0.5, 2.5, -1),
                       passes = 1:3)
  for (k in seq_len(nrow(cases))) {
    cs <- cases[k, ]
    args <- list(0.7, -1.3, cs$r, cs$r * 0.6, roughness = cs$rough,
                 n_passes = cs$passes, seed = 100L + k)
    expect_identical(do.call(rough_ellipse, args),
                     do.call(rough_ellipse_reference, args))
  }
  withr::with_options(list(ggsketch.seed_jitter = 9L), {
    expect_identical(rough_ellipse(0, 0, 1, 1, 0.5, 2L, seed = NULL),
                     rough_ellipse_reference(0, 0, 1, 1, 0.5, 2L, seed = NULL))
  })
})

test_that("rough_ellipses() batches the per-ellipse strokes in order", {
  cx <- c(0, 1, 2); r <- c(0.05, 0.5, 2); rough <- c(0, 1, 0.3)
  seeds <- c(5L, 900L, 77L)
  batch <- rough_ellipses(cx, 0, r, r, roughness = rough, n_passes = 2L,
                          seed = seeds)
  one_by_one <- unlist(lapply(1:3, function(i) {
    rough_ellipse_reference(cx[i], 0, r[i], r[i], rough[i], 2L, seeds[i])
  }), recursive = FALSE)
  expect_identical(batch$x, unlist(lapply(one_by_one, function(p) p[, "x"]),
                                   use.names = FALSE))
  expect_identical(batch$y, unlist(lapply(one_by_one, function(p) p[, "y"]),
                                   use.names = FALSE))
  expect_identical(batch$id, rep(1:6, vapply(one_by_one, nrow, integer(1L))))
})

test_that("rough_ellipses() handles empty input and leaves the seed alone", {
  expect_length(rough_ellipses(numeric(0), numeric(0), 1, 1)$x, 0L)
  expect_length(rough_ellipses(0, 0, 1, 1, n_passes = 0L)$id, 0L)
  set.seed(5L)
  before <- .Random.seed
  rough_ellipses(1:50, 0, 0.1, 0.1, seed = 1:50)
  expect_identical(.Random.seed, before)
})
