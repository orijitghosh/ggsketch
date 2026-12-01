# T-GEOM-point: geom_sketch_point tests

test_that("geom_sketch_point() produces a valid layer", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L)
  expect_s3_class(p, "ggplot")
  expect_no_error(ggplot2::ggplot_build(p))
})

test_that("geom_sketch_point renders to PNG (T-GEOM-point)", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(roughness = 0.5, seed = 42L)
  tmp <- tempfile(fileext = ".png")
  expect_no_error({
    png(tmp, width = 4, height = 3, units = "in", res = 72)
    print(p)
    dev.off()
  })
  expect_gt(file.size(tmp), 0)
  unlink(tmp)
})

test_that("geom_sketch_point respects colour aesthetic (T-GEOM-point)", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg, colour = factor(cyl))) +
    geom_sketch_point(seed = 1L)
  expect_no_error(ggplot2::ggplot_build(p))
})

test_that("per-point colours reach the grob (continuous scale, one group)", {
  # Regression: a continuous colour scale puts every point in one group, so the
  # grob receives a vector of per-point colours. It must draw each point in its
  # own colour, not collapse them all to the first one.
  df <- data.frame(x = 1:10, y = 1:10, z = 1:10)
  p <- ggplot2::ggplot(df, ggplot2::aes(x, y, colour = z)) +
    geom_sketch_point(size = 3, seed = 1L) +
    scale_colour_sketch_c()
  built <- ggplot2::ggplot_build(p)$data[[1]]
  expect_gt(length(unique(built$colour)), 1L)

  pg <- sketch_point_grob(
    x = seq(0.1, 0.9, length.out = nrow(built)),
    y = seq(0.1, 0.9, length.out = nrow(built)),
    size = 3, seed = 1L,
    gp = grid::gpar(col = built$colour)
  )
  resolved <- grid::makeContent(pg)
  expect_length(resolved$children, 1L)
  cols <- resolved$children[[1L]]$gp$col
  expect_gt(length(unique(cols)), 1L)
  # one colour per stroke: each point's two passes in that point's colour
  expect_identical(cols, rep(built$colour, each = 2L))
})

test_that("roughness is a mappable aesthetic on points", {
  df <- data.frame(x = 1:6, y = 1:6, z = c(0, 0, 0, 3, 3, 3))
  # constant via param, mapped via aes, and default all build
  expect_no_error(ggplot2::ggplot_build(
    ggplot2::ggplot(df, ggplot2::aes(x, y)) + geom_sketch_point(roughness = 2, seed = 1L)))
  p <- ggplot2::ggplot(df, ggplot2::aes(x, y, roughness = z)) +
    geom_sketch_point(size = 4, seed = 1L)
  built <- ggplot2::ggplot_build(p)$data[[1]]
  expect_true("roughness" %in% names(built))
  expect_gt(length(unique(built$roughness)), 1L)

  # per-point roughness reaches the grob: smooth (z=0) points have far fewer
  # distinct vertices than wobbly (z=3) ones. Compare two single-point grobs.
  smooth <- grid::makeContent(sketch_point_grob(0.5, 0.5, size = 6, roughness = 0, seed = 1L))
  wobbly <- grid::makeContent(sketch_point_grob(0.5, 0.5, size = 6, roughness = 3, seed = 1L))
  span <- function(g) diff(range(as.numeric(g$children[[1L]]$x)))
  expect_gt(span(wobbly), span(smooth))
})

test_that("index_gpar picks element i and recycles scalars", {
  gp <- grid::gpar(col = c("a", "b", "c"), lwd = 2, lineend = "round")
  expect_identical(index_gpar(gp, 2L)$col, "b")
  expect_identical(index_gpar(gp, 2L)$lwd, 2)
  expect_identical(index_gpar(gp, 5L)$col, "b")  # (5-1) %% 3 + 1 = 2
})

test_that("geom_sketch_point with empty data returns zeroGrob", {
  grob <- GeomSketchPoint$draw_panel(
    data.frame(),
    list(),
    ggplot2::coord_cartesian(),
    seed = 1L
  )
  expect_true(inherits(grob, "grob"))
})

test_that("geom_sketch_point and geom_sketch_line compose together", {
  p <- ggplot2::ggplot(data.frame(x = 1:5, y = c(2,1,4,3,5)),
                        ggplot2::aes(x, y)) +
    geom_sketch_line(seed = 1L) +
    geom_sketch_point(seed = 2L) +
    theme_sketch()
  tmp <- tempfile(fileext = ".png")
  expect_no_error({
    png(tmp, width = 4, height = 3, units = "in", res = 72)
    print(p)
    dev.off()
  })
  unlink(tmp)
})

test_that("facet_grid composition works with geom_sketch_point (AC-2)", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    ggplot2::facet_grid(. ~ am)
  expect_no_error({
    tmp <- tempfile(fileext = ".png")
    png(tmp, width = 6, height = 3, units = "in", res = 72)
    print(p)
    dev.off()
    unlink(tmp)
  })
})

test_that("points draw as one polyline, point by point, pass by pass", {
  pg <- sketch_point_grob(c(0.2, 0.5, 0.8), c(0.5, 0.5, 0.5), size = 3,
                          n_passes = 2L, seed = 1L,
                          gp = grid::gpar(col = c("red", "green", "blue"),
                                          lwd = 1.5))
  kids <- grid::makeContent(pg)$children
  expect_length(kids, 1L)
  expect_s3_class(kids[[1L]], "polyline")
  ids <- kids[[1L]]$id
  expect_identical(unique(ids), 1:6)
  # data order is draw order: stroke ids rise with x
  centre <- tapply(as.numeric(kids[[1L]]$x), ids, mean)
  expect_true(all(diff(centre[c(1, 3, 5)]) > 0))
  expect_identical(kids[[1L]]$gp$col, rep(c("red", "green", "blue"), each = 2L))
  expect_identical(kids[[1L]]$gp$lwd, 1.5)
})

test_that("stroke_gpar repeats per-shape values for each stroke", {
  gp <- stroke_gpar(grid::gpar(col = c("a", "b"), lwd = 2), 3L, each = 2L)
  expect_identical(gp$col, c("a", "a", "b", "b", "a", "a"))
  expect_identical(gp$lwd, 2)
})

test_that("multi-group points batch into one SketchPointGrob in data order", {
  df <- data.frame(
    x = c(1, 2, 3, 4),
    y = c(1, 2, 1, 2),
    g = c("a", "b", "a", "b")
  )
  p <- ggplot2::ggplot(df, ggplot2::aes(x, y, colour = g)) +
    geom_sketch_point(size = 3, seed = 1L)
  g <- ggplot2::layer_grob(p)[[1L]]
  expect_s3_class(g, "SketchPointGrob")
  expect_length(g$x, 4L)
  # Verify data order (not grouped a, a, b, b)
  expect_true(all(diff(g$x) > 0))
})

test_that("missing size drops points and SketchPointGrob guards non-finite inputs", {
  df <- data.frame(x = 1:3, y = 1:3, sz = c(2, NA, 4))
  p <- ggplot2::ggplot(df, ggplot2::aes(x, y, size = sz)) +
    geom_sketch_point(seed = 1L)
  expect_warning(g <- ggplot2::layer_grob(p)[[1L]], "missing values")
  expect_length(g$x, 2L)

  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  # Non-finite x/y/size/roughness and NA n_passes never crash makeContent
  g1 <- sketch_point_grob(
    x = c(0.2, NA, 0.8), y = c(0.5, 0.5, Inf),
    size = c(3, 3, 3), roughness = c(NA, 0.5, 0.5), seed = 1L
  )
  expect_no_error(res1 <- grid::makeContent(g1))
  expect_s3_class(res1$children[[1L]], "polyline")

  g2 <- sketch_point_grob(0.5, 0.5, size = NA, seed = 1L)
  expect_no_error(res2 <- grid::makeContent(g2))
  expect_s3_class(res2$children[[1L]], "null")

  g3 <- sketch_point_grob(0.5, 0.5, n_passes = NA_integer_, seed = 1L)
  expect_no_error(res3 <- grid::makeContent(g3))
  expect_s3_class(res3$children[[1L]], "null")
})
