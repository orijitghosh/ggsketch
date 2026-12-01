# Stroke governor: options(ggsketch.max_strokes) caps the fill strokes per grob

# Set the cap for one test, and let its warning fire every time (it is
# otherwise shown once every 8 hours).
local_cap <- function(cap, env = parent.frame()) {
  withr::local_options(
    list(ggsketch.max_strokes = cap, rlib_warning_verbosity = "verbose"),
    .local_envir = env
  )
}

# A fixed 6in device, so inch gaps mean the same thing in every test.
local_device <- function(env = parent.frame()) {
  grDevices::pdf(NULL, width = 6, height = 6)
  withr::defer(grDevices::dev.off(), envir = env)
}

# Strokes in a resolved grob: each polyline or polygon id is one.
n_strokes <- function(grob) {
  kids <- grid::makeContent(grob)$children
  sum(vapply(kids, function(k) {
    if (!inherits(k, c("polyline", "polygon"))) return(0L)
    if (is.null(k$id)) 1L else length(unique(k$id))
  }, integer(1L)))
}

# Children coordinates, names dropped (grid numbers them from a global counter).
all_xy <- function(grob) {
  unname(lapply(grid::makeContent(grob)$children, function(g) {
    list(x = as.numeric(g$x), y = as.numeric(g$y))
  }))
}

square <- function(...) {
  sketch_polygon_grob(
    x = c(0.1, 0.9, 0.9, 0.1), y = c(0.1, 0.1, 0.9, 0.9), seed = 1L,
    fill_style = "hachure", fill_gp = grid::gpar(col = "grey50"), ...
  )
}

test_that("a fill under the cap draws exactly as before", {
  local_device()
  local_cap(Inf)
  free <- all_xy(square(hachure_gap = 0.05))
  local_cap(NULL)
  expect_no_warning(capped <- all_xy(square(hachure_gap = 0.05)))
  expect_identical(capped, free)
})

test_that("a runaway fill is thinned to about the cap, with a warning", {
  local_device()
  local_cap(200)
  expect_warning(n <- n_strokes(square(hachure_gap = 0.002)),
                 class = "ggsketch_max_strokes")
  fill <- n - 2L  # less the outline's two passes
  expect_lte(fill, 220)
  expect_gte(fill, 160)
})

test_that("Inf turns the cap off", {
  local_device()
  local_cap(Inf)
  expect_no_warning(n <- n_strokes(square(hachure_gap = 0.01)))
  expect_gt(n, 500)
})

test_that("the option must be a number of at least 1", {
  local_device()
  local_cap("lots")
  expect_error(n_strokes(square()), "ggsketch.max_strokes")
  local_cap(0)
  expect_error(n_strokes(square()), "ggsketch.max_strokes")
})

test_that("hatching counts by span and dots by area", {
  sq <- list(list(x = c(0, 2, 2, 0), y = c(0, 0, 1, 1)))
  # Horizontal hatching crosses the 1in height; vertical the 2in width.
  expect_equal(fill_load(sq, 0.1, 0, "hachure"), c(10, 0, Inf))
  expect_equal(fill_load(sq, 0.1, 0, "cross_hatch")[[1L]], 30)
  expect_equal(fill_load(sq, 0.05, 0, "dots")[[2L]],
               4 * fill_load(sq, 0.1, 0, "dots")[[2L]])
  expect_equal(fill_load(sq, 0.1, 0, "stipple")[[3L]], 3000)
  # A hole is crossed too, so its span counts.
  hole <- list(x = c(0.5, 1.5, 1.5, 0.5), y = c(0.25, 0.25, 0.75, 0.75))
  expect_equal(fill_load(c(sq, list(hole)), 0.1, 0, "hachure")[[1L]], 15)
  # The multi filler now supports every stroked style natively (no downgrade).
  expect_equal(fill_load(sq, 0.1, 0, "zigzag", multi = TRUE),
               fill_load(sq, 0.1, 0, "zigzag"))
  expect_equal(fill_load(sq, 0.1, 0, "dots", multi = TRUE),
               fill_load(sq, 0.1, 0, "dots"))
  expect_equal(fill_load(sq, 0.1, 0, "dashed", multi = TRUE),
               fill_load(sq, 0.1, 0, "dashed"))
  expect_equal(fill_load(sq, 0.1, 0, "solid"), c(0, 0, Inf))
})

test_that("gap_factor() finds the smallest widening that fits", {
  loads <- cbind(c(300, 0, Inf), c(100, 0, Inf))   # 400 hatch strokes
  expect_identical(gap_factor(loads, 500), 1)
  k <- gap_factor(loads, 100)
  expect_equal(as.numeric(k), 4, tolerance = 0.002)
  expect_equal(attr(k, "strokes"), 400)
  # Dots thin with the square of the factor.
  k <- gap_factor(cbind(c(0, 400, Inf)), 100)
  expect_equal(as.numeric(k), 2, tolerance = 0.002)
  # A style's own ceiling holds until the widening brings it lower.
  k <- gap_factor(cbind(c(0, 1e6, 3000), c(0, 1e6, 3000)), 3000)
  expect_lte(2 * min(1e6 / as.numeric(k)^2, 3000), 3000)
})

test_that("the cap thins every shape in a grob by one factor", {
  local_device()
  local_cap(Inf)
  two <- function() {
    sketch_polygon_grob(
      x = c(0.1, 0.4, 0.4, 0.1, 0.5, 0.9, 0.9, 0.5),
      y = c(0.1, 0.1, 0.4, 0.4, 0.1, 0.1, 0.9, 0.9),
      id = rep(1:2, each = 4), seed = 1L, fill_style = "hachure",
      hachure_gap = 0.01, fill_gp = grid::gpar(col = "grey50")
    )
  }
  free <- n_strokes(two())
  local_cap(free / 4)
  expect_warning(capped <- n_strokes(two()), class = "ggsketch_max_strokes")
  expect_lt(capped, free / 3)
  expect_gt(capped, free / 6)
})

test_that("every fill grob honours the cap", {
  local_device()
  rings <- list(list(x = c(0.1, 0.9, 0.9, 0.1), y = c(0.1, 0.1, 0.9, 0.9)),
                list(x = c(0.4, 0.6, 0.6, 0.4), y = c(0.4, 0.4, 0.6, 0.6)))
  dark <- function(x, y) rep(1, length(x))
  grobs <- list(
    ellipse = function() {
      sketch_ellipse_grob(c(0.3, 0.7), 0.5, 0.2, 0.3, seed = 1L,
                          fill_style = "hachure", hachure_gap = 0.01,
                          fill_gp = grid::gpar(col = "grey50"))
    },
    wedge = function() {
      sketch_wedge_grob(0.5, 0.5, r = 0.4, start = c(0, 2), end = c(2, 6),
                        seed = 1L, fill_style = "cross_hatch",
                        hachure_gap = 0.003,
                        fill_gp = grid::gpar(col = "grey50"))
    },
    band = function() {
      sketch_band_grob(rings, seed = 1L, fill_style = "hachure",
                       hachure_gap = 0.01, fill_col = "grey50")
    },
    point = function() {
      sketch_point_grob(c(0.3, 0.7), 0.5, size = 60, shape = 21,
                        fill = "grey50", fill_style = "hachure",
                        hachure_gap = 0.01, seed = 1L)
    },
    engrave = function() {
      sketch_engrave_grob(rings, dark, ladder_base_gap = 0.01,
                          ladder_levels = 3L, seed = 1L)
    }
  )
  for (nm in names(grobs)) {
    local_cap(Inf)
    free <- n_strokes(grobs[[nm]]())
    local_cap(free / 4)
    expect_warning(capped <- n_strokes(grobs[[nm]]()),
                   class = "ggsketch_max_strokes", label = nm)
    expect_lt(capped, free / 2, label = nm)
  }
})

test_that("a geom's fill warns when it is thinned", {
  local_device()
  local_cap(300)
  bars <- data.frame(x = c("a", "b"), y = c(3, 5))
  p <- ggplot2::ggplot(bars, ggplot2::aes(x, y)) +
    geom_sketch_col(fill = "grey60", fill_style = "dots", hachure_gap = 0.005,
                    seed = 1L)
  thinned <- 0L
  withCallingHandlers(print(p), ggsketch_max_strokes = function(w) {
    thinned <<- thinned + 1L
    invokeRestart("muffleWarning")
  })
  expect_gt(thinned, 0L)
})

test_that("resolve_hachure_gap and govern_fill_gaps tolerate NA/non-finite gaps (P0-11)", {
  local_device()
  expect_equal(resolve_hachure_gap(NA_real_, c(0, 0.4), c(0, 2)), 0.06)
  expect_equal(resolve_hachure_gap(Inf, c(0, 0.4), c(0, 2)), 0.06)
  expect_equal(resolve_hachure_gap(-Inf, c(0, 0.4), c(0, 2)), 0.06)
  expect_equal(resolve_hachure_gap(NaN, c(0, 0.4), c(0, 2)), 0.06)

  sq <- list(list(x = c(0, 2, 2, 0), y = c(0, 0, 1, 1)))
  expect_equal(fill_load(sq, NA_real_, 0, "hachure"), c(0, 0, Inf))
  expect_equal(fill_load(sq, 0, 0, "hachure"), c(0, 0, Inf))
  expect_no_error(govern_fill_gaps(list(sq), NA_real_, 0, "hachure"))

  g <- square(hachure_gap = NA_real_)
  expect_no_error(grid::makeContent(g))
  expect_gt(n_strokes(g), 2L)
})
