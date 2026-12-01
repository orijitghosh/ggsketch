# geom_sketch_mark_circle() / _ellipse() / _rect(): the ring around a group,
# the bounds setup_data() gives the scales, and the grob draw_group() builds.

# Bounding box x 1..5, y 1..4: centre (3, 2.5), half-extents 2 and 1.5.
pts <- data.frame(x = c(1, 3, 2, 5), y = c(2, 4, 1, 3))

draw_plot <- function(p) {
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  grid::grid.draw(ggplot2::ggplot_gtable(ggplot2::ggplot_build(p)))
  invisible(TRUE)
}

# The first layer's built data and the first panel's coord, as draw_group()
# receives them.
mark_panel <- function(p) {
  b <- ggplot2::ggplot_build(p)
  list(data = b$data[[1L]], panel_params = b$layout$panel_params[[1L]],
       coord = b$layout$coord)
}

# ---- mark_shape_ring --------------------------------------------------------

test_that("a rect mark is the bounding box inflated by expand", {
  r <- mark_shape_ring(pts$x, pts$y, "rect", expand = 0.1)
  expect_equal(r$x, c(0.8, 5.2, 5.2, 0.8))
  expect_equal(r$y, c(0.85, 0.85, 4.15, 4.15))
})

test_that("an ellipse mark runs through the bounding box corners", {
  r  <- mark_shape_ring(pts$x, pts$y, "ellipse", expand = 0)
  rx <- 2 * sqrt(2)
  ry <- 1.5 * sqrt(2)
  expect_length(r$x, 63L)
  expect_equal(((r$x - 3) / rx)^2 + ((r$y - 2.5) / ry)^2, rep(1, 63L))
  # So every point is inside it, and the corners are on it.
  expect_true(all(((pts$x - 3) / rx)^2 + ((pts$y - 2.5) / ry)^2 <= 1))
  expect_equal(((5 - 3) / rx)^2 + ((4 - 2.5) / ry)^2, 1)

  wide <- mark_shape_ring(pts$x, pts$y, "ellipse", expand = 0.5)
  expect_equal(((wide$x - 3) / (1.5 * rx))^2 + ((wide$y - 2.5) / (1.5 * ry))^2,
               rep(1, 63L))
})

test_that("a circle mark uses the larger half-extent for both radii", {
  r <- mark_shape_ring(pts$x, pts$y, "circle", expand = 0.05)
  expect_equal(sqrt((r$x - 3)^2 + (r$y - 2.5)^2),
               rep(2 * sqrt(2) * 1.05, 63L))
})

test_that("flat and coincident groups still get a mark with area", {
  # On a vertical line, the width becomes half the height...
  v <- mark_shape_ring(c(2, 2, 2), c(1, 2, 5), "rect", expand = 0)
  expect_equal(range(v$x), c(1, 3))
  expect_equal(range(v$y), c(1, 5))
  # ...and on a horizontal line, the height half the width.
  h <- mark_shape_ring(c(0, 4), c(7, 7), "rect", expand = 0)
  expect_equal(range(h$x), c(0, 4))
  expect_equal(range(h$y), c(6, 8))
  # Points all in one spot get a small mark around it.
  for (shape in c("circle", "ellipse", "rect")) {
    s <- mark_shape_ring(c(1, 1, 1), c(1, 1, 1), shape)
    expect_gt(diff(range(s$x)), 0)
    expect_gt(diff(range(s$y)), 0)
    expect_equal(mean(s$x), 1)
    expect_equal(mean(s$y), 1)
  }
})

test_that("a group of fewer than two points has no ring", {
  expect_null(mark_shape_ring(1, 1, "circle"))
  expect_null(mark_shape_ring(numeric(), numeric(), "rect"))
})

# ---- setup_data -------------------------------------------------------------

test_that("setup_data gives each group the bounds of its own mark", {
  d <- data.frame(x = c(pts$x, 10, 12), y = c(pts$y, 0, 0),
                  group = c(1, 1, 1, 1, 2, 2))
  out <- mark_shape_setup("rect")(d, list(expand = 0.1))
  expect_identical(nrow(out), nrow(d))
  expect_identical(rownames(out), as.character(seq_len(nrow(d))))
  bounds <- function(g) {
    o <- out[out$group == g, c("xmin", "xmax", "ymin", "ymax")]
    vapply(o, unique, numeric(1L))
  }
  expect_equal(unname(bounds(1)), c(0.8, 5.2, 0.85, 4.15))
  expect_equal(unname(bounds(2)), c(9.9, 12.1, -0.55, 0.55))

  # expand defaults to 0.05.
  dflt <- mark_shape_setup("rect")(d, list())
  expect_equal(unique(dflt$xmax[dflt$group == 1]), 3 + 2 * 1.05)
})

test_that("setup_data without a group column marks all the points", {
  out  <- mark_shape_setup("circle")(pts, list())
  ring <- mark_shape_ring(pts$x, pts$y, "circle", 0.05)
  expect_equal(unique(out$xmin), min(ring$x))
  expect_equal(unique(out$ymax), max(ring$y))
})

test_that("the panel expands to hold each mark", {
  p <- ggplot2::ggplot(pts, ggplot2::aes(x, y)) +
    geom_sketch_mark_ellipse(seed = 1L)
  ring <- mark_shape_ring(pts$x, pts$y, "ellipse", 0.05)
  xr <- mark_panel(p)$panel_params$x.range
  yr <- mark_panel(p)$panel_params$y.range
  expect_lte(xr[1L], min(ring$x))
  expect_gte(xr[2L], max(ring$x))
  expect_lte(yr[1L], min(ring$y))
  expect_gte(yr[2L], max(ring$y))
})

test_that("a lone point beside bigger groups gets no mark and no error", {
  d <- data.frame(x = c(1, 2, 3, 10), y = c(1, 3, 2, 5),
                  g = c("a", "a", "a", "b"))
  geoms <- list(geom_sketch_mark_circle, geom_sketch_mark_ellipse,
                geom_sketch_mark_rect)
  for (geom in geoms) {
    p  <- ggplot2::ggplot(d, ggplot2::aes(x, y, group = g)) + geom(seed = 1L)
    ld <- ggplot2::layer_data(p)
    lone <- ld[ld$x == 10, ]
    expect_equal(c(lone$xmin, lone$xmax, lone$ymin, lone$ymax),
                 c(10, 10, 5, 5))
    expect_true(all(ld$xmin[ld$x < 10] < 1))
    expect_no_error(draw_plot(p))
  }
})

# ---- draw_group -------------------------------------------------------------

test_that("draw_group draws the ring as a sketch polygon in panel space", {
  p <- ggplot2::ggplot(pts, ggplot2::aes(x, y)) +
    geom_sketch_mark_rect(colour = "#123456", alpha = 0.5, linewidth = 1)
  pp <- mark_panel(p)
  g  <- mark_shape_draw("rect")(pp$data, pp$panel_params, pp$coord,
                                expand = 0.1, roughness = 2, n_passes = 3L,
                                seed = 4L, hachure_gap = 0.05,
                                fill_roughness = 0.3, fill_seed = 9L)
  expect_s3_class(g, "SketchPolygonGrob")
  ring <- mark_shape_ring(pts$x, pts$y, "rect", 0.1)
  expect_equal(g$x, scales::rescale(ring$x, from = pp$panel_params$x.range))
  expect_equal(g$y, scales::rescale(ring$y, from = pp$panel_params$y.range))
  expect_identical(g$roughness, 2)
  expect_identical(g$n_passes, 3L)
  expect_identical(g$seed, 4L)
  expect_identical(g$hachure_gap, 0.05)
  expect_identical(g$fill_roughness, 0.3)
  expect_identical(g$fill_seed, 9L)
  expect_identical(g$outline_gp$col, scales::alpha("#123456", 0.5))
  expect_equal(g$outline_gp$lwd, ggplot2::.pt)
  # No fill mapped: an outline only, never hatched.
  expect_identical(g$fill_style, "solid")
})

test_that("draw_group hatches a mark when it has a fill", {
  p <- ggplot2::ggplot(pts, ggplot2::aes(x, y)) +
    geom_sketch_mark_ellipse(fill = "#E8A87C")
  pp <- mark_panel(p)
  g  <- mark_shape_draw("ellipse")(pp$data, pp$panel_params, pp$coord,
                                   fill_style = "cross_hatch")
  expect_identical(g$fill_style, "cross_hatch")
  expect_identical(g$fill_gp$col, scales::alpha("#E8A87C", NA))
  expect_length(g$x, 63L)
})

test_that("draw_group draws nothing for a lone point", {
  p  <- ggplot2::ggplot(data.frame(x = 1, y = 1), ggplot2::aes(x, y)) +
    geom_sketch_mark_circle()
  pp <- mark_panel(p)
  g  <- mark_shape_draw("circle")(pp$data, pp$panel_params, pp$coord)
  expect_s3_class(g, "null")
  expect_no_error(draw_plot(p))
})

test_that("every mark draws, outlined and filled", {
  geoms <- list(geom_sketch_mark_circle, geom_sketch_mark_ellipse,
                geom_sketch_mark_rect)
  for (geom in geoms) {
    outline <- ggplot2::ggplot(iris, ggplot2::aes(Sepal.Length, Sepal.Width,
                                                  group = Species)) +
      geom(seed = 1L)
    filled <- ggplot2::ggplot(iris, ggplot2::aes(Sepal.Length, Sepal.Width,
                                                 fill = Species)) +
      geom(seed = 1L, fill_style = "dots")
    expect_no_error(draw_plot(outline))
    expect_no_error(draw_plot(filled))
  }
})

test_that("mark geoms default hachure_gap to NULL (draw-time auto gap)", {
  geoms <- list(
    hull    = geom_sketch_mark_hull,
    circle  = geom_sketch_mark_circle,
    ellipse = geom_sketch_mark_ellipse,
    rect    = geom_sketch_mark_rect
  )
  for (nm in names(geoms)) {
    p <- ggplot2::ggplot(pts, ggplot2::aes(x, y)) +
      geoms[[nm]](fill = "#E8A87C", seed = 1L)
    g <- ggplot2::layer_grob(p)[[1L]]
    if (inherits(g, "gList")) {
      g <- g[[1L]]
    } else if (inherits(g, "gTree") && !inherits(g, "SketchPolygonGrob")) {
      g <- g$children[[1L]]
    }
    expect_s3_class(g, "SketchPolygonGrob")
    expect_null(g$hachure_gap, label = nm)
  }
})
