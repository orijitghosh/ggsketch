# The hand's tremor (v2.1): sketch_tremor(), drift and fatigue

# ---- sketch_tremor ----------------------------------------------------------

test_that("sketch_tremor validates and prints", {
  t <- sketch_tremor(drift = 1, fatigue = 0.5)
  expect_s3_class(t, "ggsketch_tremor")
  expect_identical(t$drift, 1)
  expect_identical(t$fatigue, 0.5)
  expect_identical(sketch_tremor(), sketch_tremor(0, 0))
  expect_output(print(t), "<sketch_tremor> drift 1, fatigue 0.5")

  expect_error(sketch_tremor(drift = -1), "drift")
  expect_error(sketch_tremor(fatigue = c(1, 2)), "fatigue")
  expect_error(sketch_tremor(drift = NA), "drift")
  expect_error(sketch_tremor(fatigue = "a"), "fatigue")
})

test_that("resolve_tremor reads the option and drops a zero tremor", {
  withr::local_options(ggsketch.tremor = NULL)
  expect_null(resolve_tremor())
  withr::local_options(ggsketch.tremor = sketch_tremor())
  expect_null(resolve_tremor())
  withr::local_options(ggsketch.tremor = sketch_tremor(fatigue = 1))
  expect_identical(resolve_tremor(), sketch_tremor(fatigue = 1))
  withr::local_options(ggsketch.tremor = list(drift = 1))
  expect_error(resolve_tremor(), "sketch_tremor")
})

# ---- roughen_polyline -------------------------------------------------------

long_line <- function(...) {
  roughen_polyline(c(0, 6), c(0, 0), roughness = 1, bowing = 1,
                   n_passes = 2L, seed = 3L, ...)
}

test_that("without a tremor roughen_polyline is unchanged", {
  withr::local_options(ggsketch.tremor = NULL)
  plain <- long_line()
  expect_identical(long_line(tremor = NULL), plain)
  expect_identical(long_line(tremor = sketch_tremor()), plain)
  withr::local_options(ggsketch.tremor = sketch_tremor())
  expect_identical(long_line(), plain)
})

test_that("drift wanders between pinned ends", {
  withr::local_options(ggsketch.tremor = NULL)
  plain <- long_line()
  drift <- long_line(tremor = sketch_tremor(drift = 1))
  for (p in 1:2) {
    a <- plain[[p]]
    b <- drift[[p]]
    expect_identical(dim(a), dim(b))
    expect_equal(b[1L, ], a[1L, ])
    expect_equal(b[nrow(b), ], a[nrow(a), ])
    off <- sqrt(rowSums((b - a)^2))
    expect_gt(max(off), 0.01)
    expect_lt(max(off), 0.12)
  }
  # The passes share one wander, so they stay together.
  shift <- function(k) drift[[k]][, "y"] - plain[[k]][, "y"]
  expect_gt(stats::cor(shift(1), shift(2)), 0.95)

  # Reproducible, seeded, and read from the option.
  expect_identical(drift, long_line(tremor = sketch_tremor(drift = 1)))
  withr::local_options(ggsketch.tremor = sketch_tremor(drift = 1))
  expect_identical(long_line(), drift)
})

test_that("drift barely moves short strokes", {
  short <- function(tr) {
    roughen_polyline(c(0, 0.3), c(0, 0), seed = 3L, tremor = tr)[[1L]]
  }
  plain <- short(NULL)
  drift <- short(sketch_tremor(drift = 1))
  expect_lt(max(abs(drift - plain)), 0.01)
})

test_that("fatigue grows along the stroke and keeps every vertex", {
  plain <- long_line(tremor = NULL)
  tired <- long_line(tremor = sketch_tremor(fatigue = 1))
  for (p in 1:2) {
    a <- plain[[p]]
    b <- tired[[p]]
    expect_gt(nrow(b), nrow(a))
    steps <- sqrt(rowSums(diff(b)^2))
    expect_lt(max(steps), 0.1)
    expect_equal(b[1L, ], a[1L, ])
    # The tremor ramps up from zero at the start of the stroke...
    early <- b[b[, "x"] < 0.5, "y"]
    late  <- b[b[, "x"] > 4.5, "y"]
    trend <- function(x) stats::approx(a[, "x"], a[, "y"], x, rule = 2)$y
    dev_early <- abs(early - trend(b[b[, "x"] < 0.5, "x"]))
    dev_late  <- abs(late - trend(b[b[, "x"] > 4.5, "x"]))
    expect_lt(max(dev_early), max(dev_late))
    # ...to at most about a thirtieth of an inch at fatigue 1 (two noise
    # axes, spline overshoot).
    expect_lt(max(dev_late), 0.06)
  }
  # Each pass shakes on its own: their late tremors are unrelated.
  shake <- function(k) {
    at <- seq(4.5, 5.5, by = 0.01)
    stats::approx(tired[[k]][, "x"], tired[[k]][, "y"], at)$y -
      stats::approx(plain[[k]][, "x"], plain[[k]][, "y"], at)$y
  }
  expect_lt(abs(stats::cor(shake(1L), shake(2L))), 0.9)
})

test_that("roughness scales the tremor and roughness 0 stays clean", {
  clean <- roughen_polyline(c(0, 6), c(0, 0), roughness = 0, seed = 3L,
                            tremor = sketch_tremor(drift = 2, fatigue = 2))
  expect_equal(clean[[1L]][, "y"], rep(0, nrow(clean[[1L]])))

  move <- function(r) {
    a <- roughen_polyline(c(0, 6), c(0, 0), roughness = r, seed = 3L,
                          tremor = NULL)[[1L]]
    b <- roughen_polyline(c(0, 6), c(0, 0), roughness = r, seed = 3L,
                          tremor = sketch_tremor(drift = 1))[[1L]]
    max(abs(b - a))
  }
  expect_gt(move(2), move(0.5))
})

test_that("tremor_path leaves degenerate strokes alone", {
  m <- cbind(x = c(1, 1), y = c(2, 2))
  expect_identical(tremor_path(m, sketch_tremor(1, 1), 1, 1L), m)
  one <- cbind(x = 1, y = 2)
  expect_identical(tremor_path(one, sketch_tremor(1, 1), 1, 1L), one)
})

# ---- grobs ------------------------------------------------------------------

grob_x <- function(g) {
  grDevices::pdf(NULL, width = 5, height = 5)
  on.exit(grDevices::dev.off())
  lapply(unname(grid::makeContent(g)$children), function(z) as.numeric(z$x))
}

test_that("the tremor reaches lines, outlines and circles", {
  draw_all <- function() {
    path <- sketch_path_grob(c(0.1, 0.9), c(0.5, 0.5), seed = 1L,
                             gp = grid::gpar(col = "black"))
    poly <- sketch_polygon_grob(c(0.1, 0.9, 0.9, 0.1), c(0.1, 0.1, 0.9, 0.9),
                                fill_style = NULL, seed = 1L,
                                outline_gp = grid::gpar(col = "black"))
    circ <- sketch_ellipse_grob(0.5, 0.5, 0.4, 0.4, fill_style = NULL,
                                seed = 1L,
                                outline_gp = grid::gpar(col = "black"))
    lapply(list(path, poly, circ), grob_x)
  }
  withr::local_options(ggsketch.tremor = NULL)
  before <- draw_all()
  withr::local_options(ggsketch.tremor = sketch_tremor(drift = 1, fatigue = 1))
  after <- draw_all()
  for (k in seq_along(before)) {
    expect_false(identical(before[[k]], after[[k]]))
  }
})

test_that("a grob keeps the tremor it was built with", {
  mk <- function() {
    sketch_path_grob(c(0.1, 0.9), c(0.5, 0.5), seed = 1L,
                     gp = grid::gpar(col = "black"))
  }
  withr::local_options(ggsketch.tremor = NULL)
  plain <- mk()
  plain_x <- grob_x(plain)
  withr::local_options(ggsketch.tremor = sketch_tremor(drift = 1))
  shaky <- mk()
  expect_identical(shaky$tremor, sketch_tremor(drift = 1))
  shaky_x <- grob_x(shaky)
  expect_false(identical(shaky_x, plain_x))
  # Drawn again under another setting (a resize, a knitr replay), each grob
  # keeps its own.
  expect_identical(grob_x(plain), plain_x)
  withr::local_options(ggsketch.tremor = NULL)
  expect_identical(grob_x(shaky), shaky_x)
  # ...and the option is restored after drawing.
  expect_null(getOption("ggsketch.tremor"))

  withr::local_options(ggsketch.tremor = "shaky")
  expect_error(mk(), "sketch_tremor")
})

test_that("fills keep their strokes under a tremor", {
  fills <- c("hachure", "cross_hatch", "zigzag", "zigzag_line", "scribble",
             "dashed", "pencil_shade")
  xs <- function() {
    lapply(fills, function(f) {
      g <- sketch_polygon_grob(c(0.1, 0.9, 0.9, 0.1), c(0.1, 0.1, 0.9, 0.9),
                               fill_style = f, seed = 1L,
                               outline_gp = grid::gpar(col = "black"),
                               fill_gp = grid::gpar(col = "grey50"))
      grDevices::pdf(NULL, width = 5, height = 5)
      on.exit(grDevices::dev.off())
      kids <- grid::makeContent(g)$children
      # The fill's strokes, not the outline (which does take the tremor).
      kids <- Filter(function(z) identical(z$gp$col, "grey50"), kids)
      expect_gt(length(kids), 0L)
      lapply(unname(kids), function(z) as.numeric(z$x))
    })
  }
  withr::local_options(ggsketch.tremor = NULL)
  before <- xs()
  withr::local_options(ggsketch.tremor = sketch_tremor(drift = 1, fatigue = 1))
  expect_identical(xs(), before)
})

test_that("the default draws exactly as before", {
  skip_if_not_installed("svglite")
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl))) +
    geom_sketch_bar(seed = 1L) +
    theme_sketch(rough_frame = TRUE)
  svg <- function() {
    f <- tempfile(fileext = ".svg")
    on.exit(unlink(f))
    svglite::svglite(f, 4, 3)
    print(p)
    grDevices::dev.off()
    readLines(f, warn = FALSE)
  }
  withr::local_options(ggsketch.tremor = NULL)
  plain <- svg()
  withr::local_options(ggsketch.tremor = sketch_tremor())
  expect_identical(svg(), plain)
  withr::local_options(ggsketch.tremor = sketch_tremor(drift = 1))
  expect_false(identical(svg(), plain))
})

test_that("tremor_strokes recycles scalar roughness and seed across shapes (P2-4)", {
  strokes <- rough_ellipses(c(1, 2, 3), c(1, 1, 1), 0.4, 0.4,
                            roughness = 1, n_passes = 2L, seed = 1L)
  tr  <- sketch_tremor(drift = 1, fatigue = 0.5)
  out <- expect_no_error(
    tremor_strokes(strokes, tr, roughness = 1, seed = 7L, n_passes = 2L)
  )
  expect_true(all(is.finite(out$x)) && all(is.finite(out$y)))
  expect_equal(length(unique(out$id)), 6L)
})
