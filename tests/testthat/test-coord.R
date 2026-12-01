# T-v2: coord_sketch() - a roughened frame under any theme.

# Recursively collect grob/gtable class names.
grob_classes <- function(g) {
  out <- class(g)
  if (!is.null(g$grobs))    out <- c(out, unlist(lapply(g$grobs, grob_classes)))
  if (!is.null(g$children)) out <- c(out, unlist(lapply(g$children, grob_classes)))
  out
}

test_that("coord_sketch builds a CoordCartesian-derived coord", {
  co <- coord_sketch(seed = 1L)
  expect_s3_class(co, "CoordSketch")
  expect_s3_class(co, "CoordCartesian")
  expect_true(co$sketch$grid)
  expect_true(co$sketch$ticks)
})

test_that("coord_sketch limits behave like coord_cartesian", {
  co <- coord_sketch(xlim = c(0, 5), ylim = c(1, 9))
  expect_equal(co$limits$x, c(0, 5))
  expect_equal(co$limits$y, c(1, 9))
})

test_that("coord_sketch roughens gridlines under a plain theme", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    coord_sketch(seed = 1L) +
    ggplot2::theme_grey()
  gt <- ggplot2::ggplotGrob(p)
  expect_true("SketchPathGrob" %in% grob_classes(gt))
  expect_no_error(grid::grid.draw(gt))
})

test_that("rough_grid = FALSE leaves the gridlines crisp", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    coord_sketch(rough_grid = FALSE, rough_ticks = FALSE, seed = 1L)
  gt <- ggplot2::ggplotGrob(p)
  expect_false("SketchPathGrob" %in% grob_classes(gt))
})

test_that("coord_sketch renders under theme_sketch too", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    coord_sketch(seed = 1L) +
    theme_sketch()
  expect_no_error(print(p))
})

# ---- coord_sketch_polar -----------------------------------------------------

polar_df <- function() data.frame(g = c("a", "b", "c", "d"), v = c(3, 5, 2, 4))

test_that("coord_sketch_polar builds a CoordPolar-derived coord", {
  co <- coord_sketch_polar(seed = 1L)
  expect_s3_class(co, "CoordSketchPolar")
  expect_s3_class(co, "CoordPolar")
  expect_true(co$sketch$grid)
  expect_identical(co$theta, "x")
  expect_identical(co$r, "y")
})

test_that("coord_sketch_polar roughens the polar grid under a plain theme", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(polar_df(), ggplot2::aes(g, v, fill = g)) +
    geom_sketch_col(seed = 1L) +
    coord_sketch_polar(seed = 1L) +
    ggplot2::theme_grey()
  gt <- ggplot2::ggplotGrob(p)
  expect_true("SketchPathGrob" %in% grob_classes(gt))
  expect_no_error(grid::grid.draw(gt))
})

test_that("rough_grid = FALSE leaves the polar grid crisp", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(polar_df(), ggplot2::aes(g, v, fill = g)) +
    geom_sketch_col(seed = 1L) +
    coord_sketch_polar(rough_grid = FALSE, seed = 1L) +
    ggplot2::theme_grey()
  gt <- ggplot2::ggplotGrob(p)
  expect_false("SketchPathGrob" %in% grob_classes(gt))
})

test_that("coord_sketch_polar honours theta = 'y' and renders under theme_sketch", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  co <- coord_sketch_polar(theta = "y")
  expect_identical(co$theta, "y")
  expect_identical(co$r, "x")
  p <- ggplot2::ggplot(polar_df(), ggplot2::aes(g, v, fill = g)) +
    geom_sketch_col(seed = 1L) +
    coord_sketch_polar(seed = 1L) +
    theme_sketch()
  expect_no_error(print(p))
})

# ---- coord_sketch_sf --------------------------------------------------------

nc_map <- function() {
  sf::st_read(system.file("shape/nc.shp", package = "sf"), quiet = TRUE)[1:6, ]
}

# The panel background a plot's coord draws under a complete theme.
background <- function(p, theme) {
  built <- ggplot2::ggplot_build(p)
  built$layout$coord$render_bg(built$layout$panel_params[[1L]], theme)
}

test_that("coord_sketch_sf builds a CoordSf-derived coord with coord_sf()'s settings", {
  co <- coord_sketch_sf(crs = 32119, xlim = c(0, 1), default = TRUE, seed = 3L)
  expect_s3_class(co, "CoordSketchSf")
  expect_s3_class(co, "CoordSf")
  ref <- ggplot2::coord_sf(crs = 32119, xlim = c(0, 1), default = TRUE)
  for (field in setdiff(ls(ref, all.names = TRUE), "super")) {
    expect_identical(co[[field]], ref[[field]], info = field)
  }
  expect_identical(co$crs, 32119)
  expect_true(co$default)
  expect_identical(co$sketch$seed, 3L)
  expect_true(co$sketch$grid)
  expect_true(co$sketch$ticks)
  expect_false(coord_sketch_sf(rough_grid = FALSE)$sketch$grid)
})

test_that("coord_sketch_sf roughens the graticule under a plain theme", {
  skip_if_not_installed("sf")
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(nc_map()) + geom_sketch_sf(seed = 1L) +
    coord_sketch_sf(crs = 32119, seed = 1L)
  expect_true("SketchPathGrob" %in% grob_classes(background(p, ggplot2::theme_grey())))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p)))

  # With nothing to draw, only the background is left.
  bg <- background(p, ggplot2::theme_grey() +
                     ggplot2::theme(panel.grid.major = ggplot2::element_blank()))
  expect_false("SketchPathGrob" %in% grob_classes(bg))
})

test_that("coord_sketch_sf can roughen the ticks alone", {
  skip_if_not_installed("sf")
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(nc_map()) + geom_sketch_sf(seed = 1L) +
    coord_sketch_sf(rough_grid = FALSE, seed = 1L)
  built <- ggplot2::ggplot_build(p)
  theme <- ggplot2::theme_grey()
  coord <- built$layout$coord
  params <- built$layout$panel_params[[1L]]
  expect_false("SketchPathGrob" %in% grob_classes(coord$render_bg(params, theme)))
  axes <- c(coord$render_axis_h(params, theme), coord$render_axis_v(params, theme))
  expect_true("SketchPathGrob" %in% unlist(lapply(axes, grob_classes)))
})

test_that("geom_sketch_sf's coord draws the graticule as the theme draws its grid", {
  skip_if_not_installed("sf")
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(nc_map()) + geom_sketch_sf(seed = 1L)
  expect_s3_class(p$coordinates, "CoordSketchSf")
  expect_false(p$coordinates$sketch$grid)
  expect_false(p$coordinates$sketch$ticks)
  expect_true("SketchPathGrob" %in%
                grob_classes(background(p, theme_sketch(rough_frame = TRUE))))
  expect_false("SketchPathGrob" %in% grob_classes(background(p, theme_sketch())))
  expect_false("SketchPathGrob" %in%
                 grob_classes(background(p, ggplot2::theme_grey())))

  # A coord_sf() added later replaces it, as it replaces geom_sf()'s.
  expect_silent(q <- p + ggplot2::coord_sf(crs = 32119))
  expect_false(inherits(q$coordinates, "CoordSketchSf"))
})

test_that("under a plain theme geom_sketch_sf's coord draws as coord_sf()", {
  skip_if_not_installed("sf")
  skip_if_not_installed("svglite")
  svg_text <- function(p) {
    file <- withr::local_tempfile(fileext = ".svg")
    svglite::svglite(file, width = 6, height = 3)
    print(p)
    grDevices::dev.off()
    readLines(file, warn = FALSE)
  }
  p <- ggplot2::ggplot(nc_map()) + geom_sketch_sf(seed = 1L)
  for (theme in list(ggplot2::theme_grey(), theme_sketch())) {
    expect_identical(svg_text(p + theme),
                     svg_text(p + ggplot2::coord_sf() + theme))
  }
})

test_that("graticule_lines() keeps one run per line", {
  skip_if_not_installed("sf")
  graticule <- sf::st_sf(type = c("E", "N", "E"), geometry = sf::st_sfc(
    sf::st_linestring(rbind(c(0.1, 0), c(0.1, 0.5), c(0.1, 1))),
    sf::st_multilinestring(list(rbind(c(0, 0.2), c(0.4, 0.2)),
                                rbind(c(0.6, 0.2), c(1, 0.2)))),
    sf::st_linestring()
  ))
  lines <- graticule_lines(graticule)
  expect_identical(lines$lengths, c(3L, 2L, 2L))
  expect_equal(lines$x, c(0.1, 0.1, 0.1, 0, 0.4, 0.6, 1))
  expect_equal(lines$y, c(0, 0.5, 1, 0.2, 0.2, 0.2, 0.2))
  expect_null(graticule_lines(graticule[3L, ]))
  expect_null(graticule_lines(NULL))
})

# ---- P1-13: child theme elements in CoordSketch / Polar / Sf ----------------

test_that("coord_sketch roughens explicit child grid and tick elements", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())

  # theme_classic() blanks panel.grid.major; explicit panel.grid.major.y should
  # still be roughened while panel.grid.major.x remains blank.
  p_grid <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    coord_sketch(rough_ticks = FALSE, seed = 1L) +
    ggplot2::theme_classic() +
    ggplot2::theme(panel.grid.major.y = ggplot2::element_line(colour = "grey80"))
  gt_grid <- ggplot2::ggplotGrob(p_grid)
  expect_true("SketchPathGrob" %in% grob_classes(gt_grid))
  expect_no_error(grid::grid.draw(gt_grid))

  # theme_minimal() blanks axis.ticks; explicit axis.ticks.x should be roughened.
  p_ticks <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    coord_sketch(rough_grid = FALSE, seed = 1L) +
    ggplot2::theme_minimal() +
    ggplot2::theme(axis.ticks.x = ggplot2::element_line(colour = "black"))
  gt_ticks <- ggplot2::ggplotGrob(p_ticks)
  expect_true("SketchPathGrob" %in% grob_classes(gt_ticks))
  expect_no_error(grid::grid.draw(gt_ticks))

  # Explicitly blanked child elements stay blank.
  th_blank_x <- ggplot2::theme_grey() +
    ggplot2::theme(panel.grid.major.x = ggplot2::element_blank())
  sk_th <- sketchify_line_element(
    th_blank_x, "panel.grid.major",
    list(roughness = 0.5, bowing = 0.5, n_passes = 2L), seed = 1L
  )
  expect_s3_class(sk_th$panel.grid.major, "element_sketch_line")
  expect_s3_class(sk_th$panel.grid.major.x, "element_blank")
})

test_that("coord_sketch_polar roughens explicit child grid elements", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(polar_df(), ggplot2::aes(g, v, fill = g)) +
    geom_sketch_col(seed = 1L) +
    coord_sketch_polar(seed = 1L) +
    ggplot2::theme_classic() +
    ggplot2::theme(panel.grid.major.y = ggplot2::element_line(colour = "grey80"))
  gt <- ggplot2::ggplotGrob(p)
  expect_true("SketchPathGrob" %in% grob_classes(gt))
  expect_no_error(grid::grid.draw(gt))
})

test_that("coord_sketch_sf roughens explicit child tick elements", {
  skip_if_not_installed("sf")
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(nc_map()) + geom_sketch_sf(seed = 1L) +
    coord_sketch_sf(rough_grid = FALSE, seed = 1L)
  built  <- ggplot2::ggplot_build(p)
  coord  <- built$layout$coord
  params <- built$layout$panel_params[[1L]]
  th <- ggplot2::theme_minimal() +
    ggplot2::theme(axis.ticks.x.bottom = ggplot2::element_line(colour = "black"))
  axes <- coord$render_axis_h(params, th)
  expect_true("SketchPathGrob" %in% unlist(lapply(axes, grob_classes)))
})
