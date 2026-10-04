# hachure_gap: one unit (device inches) and one draw-time default everywhere.

draw_children <- function(g, size) {
  grDevices::pdf(NULL, width = 8, height = 8)
  on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(size, "in"),
                                    height = grid::unit(size, "in")))
  grid::makeContent(g)$children
}

# The gap a grob hands its filler when drawn in a `size`-inch square viewport.
drawn_gap <- function(g, size) {
  gap  <- NULL
  keep <- function(..., hachure_gap) {
    gap <<- hachure_gap
    list()
  }
  with_mocked_bindings(draw_children(g, size),
                       sketch_fill = keep, sketch_fill_multi = keep)
  gap
}

square_grob <- function(gap) {
  sketch_polygon_grob(c(0.2, 0.8, 0.8, 0.2), c(0.2, 0.2, 0.8, 0.8),
                      hachure_gap = gap, n_passes = 2L, seed = 1L)
}

find_fill_grobs <- function(g) {
  if (inherits(g, c("SketchPolygonGrob", "SketchBandGrob"))) return(list(g))
  kids <- if (inherits(g, "gList")) g else g$children
  if (is.null(kids)) return(list())
  unlist(lapply(kids, find_fill_grobs), recursive = FALSE)
}

test_that("auto gap is 15% of the smaller drawn extent, clamped", {
  expect_equal(auto_hachure_gap(c(0, 0.4), c(0, 2)), 0.06)
  expect_equal(auto_hachure_gap(c(0, 0.1), c(0, 3)), 0.04)
  expect_equal(auto_hachure_gap(c(0, 5), c(0, 4)), 0.15)
  expect_equal(auto_hachure_gap(c(0, 0.4, NA, Inf), c(0, 2, 1, NaN)), 0.06)
})

test_that("an explicit gap is kept in inches and floored above zero", {
  expect_equal(resolve_hachure_gap(0.25, c(0, 0.1), c(0, 0.1)), 0.25)
  expect_equal(resolve_hachure_gap(0, c(0, 1), c(0, 1)), 1e-3)
  expect_equal(resolve_hachure_gap(NULL, c(0, 0.4), c(0, 2)), 0.06)
})

test_that("the polygon default is picked from the drawn size", {
  # A 0.6 npc square drawn in a 4" viewport is 2.4" across: the cap applies.
  expect_equal(drawn_gap(square_grob(NULL), 4), 0.15)
  # In a 0.5" viewport it is 0.3" across: 15% of that.
  expect_equal(drawn_gap(square_grob(NULL), 0.5), 0.045)
  # A tiny shape floors at 0.04" instead of smearing into a solid patch.
  expect_equal(drawn_gap(square_grob(NULL), 0.1), 0.04)
  # An explicit gap is used as given, whatever the drawn size.
  expect_equal(drawn_gap(square_grob(0.25), 0.1), 0.25)
})

test_that("the same shape drawn larger gets more strokes, not wider ones", {
  small <- length(draw_children(square_grob(NULL), 1)) - 2L
  large <- length(draw_children(square_grob(NULL), 6)) - 2L
  expect_gt(large, 3 * small)
})

test_that("an explicit gap means inches regardless of the shape's size", {
  wide   <- length(draw_children(square_grob(0.5), 4)) - 2L
  narrow <- length(draw_children(square_grob(0.1), 4)) - 2L
  expect_gt(narrow, 3 * wide)
})

test_that("the band grob resolves a NULL gap the same way", {
  band <- function(gap) {
    sketch_band_grob(
      list(list(x = c(0.2, 0.8, 0.8, 0.2), y = c(0.2, 0.2, 0.8, 0.8)),
           list(x = c(0.4, 0.6, 0.6, 0.4), y = c(0.4, 0.4, 0.6, 0.6))),
      fill_style = "hachure", hachure_gap = gap, fill_col = "black",
      outline_gp = grid::gpar(col = NA), seed = 1L
    )
  }
  expect_equal(drawn_gap(band(NULL), 4), 0.15)
  expect_equal(drawn_gap(band(NULL), 0.5), 0.045)
  expect_equal(drawn_gap(band(0.25), 0.5), 0.25)
  expect_gt(length(draw_children(band(NULL), 4)), 20L)
})

test_that("filled geoms defer the default gap to draw time", {
  skip_if_not_installed("hexbin")
  mpg <- ggplot2::mpg
  sq  <- data.frame(x = c(0, 1, 1, 0), y = c(0, 0, 1, 1))
  rad <- data.frame(g = rep("a", 3), axis = c("p", "q", "r"), v = c(2, 4, 3))
  layers <- list(
    polygon   = ggplot2::ggplot(sq, ggplot2::aes(x, y)) +
      geom_sketch_polygon(),
    area      = ggplot2::ggplot(sq, ggplot2::aes(x, y)) + geom_sketch_area(),
    density   = ggplot2::ggplot(mpg, ggplot2::aes(hwy)) + geom_sketch_density(),
    violin    = ggplot2::ggplot(mpg, ggplot2::aes(drv, hwy)) +
      geom_sketch_violin(),
    boxplot   = ggplot2::ggplot(mpg, ggplot2::aes(drv, hwy)) +
      geom_sketch_boxplot(),
    smooth    = ggplot2::ggplot(mpg, ggplot2::aes(displ, hwy)) +
      geom_sketch_smooth(method = "lm", formula = y ~ x),
    hex       = ggplot2::ggplot(mpg, ggplot2::aes(displ, hwy)) +
      geom_sketch_hex(),
    crossbar  = ggplot2::ggplot(data.frame(x = 1, y = 2, lo = 1, hi = 3),
                                ggplot2::aes(x, y, ymin = lo, ymax = hi)) +
      geom_sketch_crossbar(),
    ridgeline = ggplot2::ggplot(mpg, ggplot2::aes(hwy, drv)) +
      geom_sketch_ridgeline(),
    radar     = ggplot2::ggplot(rad, ggplot2::aes(axis = axis, value = v,
                                                  group = g, fill = g)) +
      geom_sketch_radar()
  )
  for (nm in names(layers)) {
    grobs <- find_fill_grobs(ggplot2::layer_grob(layers[[nm]])[[1L]])
    expect_gt(length(grobs), 0L, label = nm)
    for (g in grobs) expect_null(g$hachure_gap, label = nm)
  }
})

test_that("an explicit geom gap reaches the grob unchanged", {
  sq <- data.frame(x = c(0, 1, 1, 0), y = c(0, 0, 1, 1))
  p  <- ggplot2::ggplot(sq, ggplot2::aes(x, y)) +
    geom_sketch_polygon(hachure_gap = 0.2)
  grobs <- find_fill_grobs(ggplot2::layer_grob(p)[[1L]])
  expect_equal(grobs[[1L]]$hachure_gap, 0.2)
})

test_that("sf polygons defer the default gap to draw time", {
  skip_if_not_installed("sf")
  nc <- sf::st_read(system.file("shape/nc.shp", package = "sf"), quiet = TRUE)
  p  <- ggplot2::ggplot() + geom_sketch_sf(data = nc[1:3, ])
  grobs <- find_fill_grobs(ggplot2::layer_grob(p)[[1L]])
  expect_gt(length(grobs), 0L)
  for (g in grobs) expect_null(g$hachure_gap)
  p2 <- ggplot2::ggplot() + geom_sketch_sf(data = nc[1:3, ], hachure_gap = 0.2)
  grobs2 <- find_fill_grobs(ggplot2::layer_grob(p2)[[1L]])
  for (g in grobs2) expect_equal(g$hachure_gap, 0.2)
})

# Every gap a grob hands its filler (one per hatched shape or slice).
drawn_gaps <- function(g, size) {
  gaps <- numeric()
  keep <- function(..., hachure_gap) {
    gaps <<- c(gaps, hachure_gap)
    list()
  }
  with_mocked_bindings(draw_children(g, size), sketch_fill = keep)
  gaps
}

test_that("the ellipse default is picked from the drawn diameter", {
  circle <- function(gap) {
    sketch_ellipse_grob(0.5, 0.5, 0.3, 0.3, fill_style = "hachure",
                        hachure_gap = gap, seed = 1L)
  }
  # 2.4" across in a 4" viewport: the cap applies.
  expect_equal(drawn_gaps(circle(NULL), 4), 0.15)
  # 0.3" across in a 0.5" viewport: 15% of the drawn diameter.
  expect_equal(drawn_gaps(circle(NULL), 0.5), 0.045, tolerance = 1e-3)
  # A tiny circle floors at 0.04" instead of smearing into a solid patch.
  expect_equal(drawn_gaps(circle(NULL), 0.1), 0.04)
  # An ellipse is sized by its smaller axis.
  flat <- sketch_ellipse_grob(0.5, 0.5, 0.4, 0.05, fill_style = "hachure",
                              seed = 1L)
  expect_equal(drawn_gaps(flat, 4), 0.06, tolerance = 1e-3)
})

test_that("an explicit ellipse gap stays a fraction of the diameter", {
  # glydraw passes circle gaps this way; keep their meaning.
  circle <- sketch_ellipse_grob(0.5, 0.5, 0.3, 0.3, fill_style = "hachure",
                                hachure_gap = 0.07, seed = 1L)
  expect_equal(drawn_gaps(circle, 4), 0.07 * 2.4)
  expect_equal(drawn_gaps(circle, 0.5), 0.07 * 0.3)
})

test_that("each wedge slice picks its own default gap", {
  wedge <- function(gap) {
    sketch_wedge_grob(0.5, 0.5, r = 0.4,
                      start = c(pi / 2, pi / 2 - 0.1),
                      end   = c(pi / 2 - 0.1, pi / 2 - 2 * pi),
                      fill_style = "hachure", hachure_gap = gap, seed = 1L)
  }
  # The sliver is 0.16" wide: it floors at 0.04"; the rest hits the cap.
  expect_equal(drawn_gaps(wedge(NULL), 4), c(0.04, 0.15))
  # An explicit gap stays a fraction of the smaller panel dimension.
  expect_equal(drawn_gaps(wedge(0.02), 4), c(0.08, 0.08))
})

test_that("circles, ellipses and pies defer the default gap to draw time", {
  find_grob <- function(g, cls) {
    if (inherits(g, cls)) return(list(g))
    kids <- if (inherits(g, "gList")) g else g$children
    if (is.null(kids)) return(list())
    unlist(lapply(kids, find_grob, cls = cls), recursive = FALSE)
  }
  circ <- data.frame(x = 1, y = 1, r = 0.5)
  ell  <- data.frame(x = 1, y = 1, a = 0.5, b = 0.2)
  pie  <- data.frame(g = c("a", "b"), amount = c(2, 1))
  plots <- list(
    circle  = function(...) ggplot2::ggplot(circ, ggplot2::aes(x, y, r = r)) +
      geom_sketch_circle(fill = "gold", ...),
    ellipse = function(...) ggplot2::ggplot(ell, ggplot2::aes(x, y, a = a, b = b)) +
      geom_sketch_ellipse(fill = "gold", ...),
    pie     = function(...) ggplot2::ggplot(pie, ggplot2::aes(amount = amount, fill = g)) +
      geom_sketch_pie(fill_style = "hachure", ...),
    donut   = function(...) ggplot2::ggplot(pie, ggplot2::aes(amount = amount, fill = g)) +
      geom_sketch_donut(fill_style = "hachure", ...)
  )
  cls <- c(circle = "SketchEllipseGrob", ellipse = "SketchEllipseGrob",
           pie = "SketchWedgeGrob", donut = "SketchWedgeGrob")
  for (nm in names(plots)) {
    grobs <- find_grob(ggplot2::layer_grob(plots[[nm]]())[[1L]], cls[[nm]])
    expect_length(grobs, 1L)
    expect_null(grobs[[1L]]$hachure_gap, label = nm)
    grobs <- find_grob(ggplot2::layer_grob(plots[[nm]](hachure_gap = 0.03))[[1L]],
                       cls[[nm]])
    expect_equal(grobs[[1L]]$hachure_gap, 0.03, label = nm)
  }
})
