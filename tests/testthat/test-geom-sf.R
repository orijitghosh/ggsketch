# geom_sketch_sf() - hand-drawn simple-features maps. sf is a guarded Suggests,
# so every test that needs geometry is skipped when sf is absent. The geometry
# walk helpers (sfg_*) are pure and exercised through small hand-built sfg
# objects.

nc_data <- function() {
  sf::st_read(system.file("shape/nc.shp", package = "sf"), quiet = TRUE)
}

# One feature of each kind, in this order: polygon with a hole, line, point,
# multipoint, polygon.
mixed_sf <- function() {
  ext  <- rbind(c(0, 0), c(4, 0), c(4, 4), c(0, 4), c(0, 0))
  hole <- rbind(c(1, 1), c(1, 3), c(3, 3), c(3, 1), c(1, 1))
  sf::st_sf(id = 1:5, geometry = sf::st_sfc(
    sf::st_polygon(list(ext, hole)),
    sf::st_linestring(rbind(c(0, 5), c(4, 9))),
    sf::st_point(c(2, 7)),
    sf::st_multipoint(rbind(c(5, 5), c(6, 6))),
    sf::st_polygon(list(ext + 5))
  ))
}

child_classes <- function(g) {
  vapply(g$children, function(k) class(k)[[1L]], character(1L),
         USE.NAMES = FALSE)
}

test_that("geom_sketch_sf rejects data without geometry", {
  skip_if_not_installed("sf")
  expect_error(geom_sketch_sf(data = mtcars), class = "rlang_error")
})

test_that("sfg geometry walkers pull the right pieces", {
  skip_if_not_installed("sf")
  poly <- sf::st_polygon(list(
    rbind(c(0, 0), c(4, 0), c(4, 4), c(0, 4), c(0, 0)),
    rbind(c(1, 1), c(1, 3), c(3, 3), c(3, 1), c(1, 1))
  ))
  expect_equal(ggsketch:::sfg_type(poly), "POLYGON")
  expect_length(ggsketch:::sfg_rings(poly), 2L)        # exterior + hole
  expect_length(ggsketch:::sfg_lines(poly), 0L)
  expect_equal(nrow(ggsketch:::sfg_points(poly)), 0L)

  mp <- sf::st_multipolygon(list(
    list(rbind(c(0, 0), c(1, 0), c(1, 1), c(0, 0))),
    list(rbind(c(2, 2), c(3, 2), c(3, 3), c(2, 2)))
  ))
  expect_length(ggsketch:::sfg_rings(mp), 2L)          # one ring per part, flattened

  ls <- sf::st_linestring(rbind(c(0, 0), c(1, 1), c(2, 0)))
  expect_length(ggsketch:::sfg_lines(ls), 1L)
  expect_length(ggsketch:::sfg_rings(ls), 0L)

  mls <- sf::st_multilinestring(list(
    rbind(c(0, 0), c(1, 1)), rbind(c(2, 2), c(3, 3))
  ))
  expect_length(ggsketch:::sfg_lines(mls), 2L)

  pt <- sf::st_point(c(1, 2))
  expect_equal(nrow(ggsketch:::sfg_points(pt)), 1L)
  mpt <- sf::st_multipoint(rbind(c(0, 0), c(1, 1), c(2, 2)))
  expect_equal(nrow(ggsketch:::sfg_points(mpt)), 3L)
})

test_that("sf_vertices flattens features into tagged pieces", {
  skip_if_not_installed("sf")
  gc <- sf::st_geometrycollection(list(
    sf::st_point(c(9, 9)),
    sf::st_linestring(rbind(c(0, 0), c(1, 1)))
  ))
  geometry <- sf::st_sfc(
    sf::st_polygon(list(rbind(c(0, 0), c(1, 0), c(1, 1), c(0, 0)))),
    sf::st_multipoint(rbind(c(5, 5, 1), c(6, 6, 1))),   # Z is dropped
    gc
  )
  v <- ggsketch:::sf_vertices(geometry)
  expect_equal(v$feature, c(1, 1, 1, 1, 2, 2, 3, 3, 3))
  expect_equal(v$kind, c(rep("ring", 4), "point", "point", "line", "line",
                         "point"))
  expect_equal(v$x, c(0, 1, 1, 0, 5, 6, 0, 1, 9))
  # each feature's ring/line/point set is its own piece
  expect_equal(lengths(split(v$x, v$piece)), c(4, 2, 2, 1), ignore_attr = TRUE)
  expect_identical(ggsketch:::sf_kind(geometry),
                   c("other", "point", "collection"))
})

test_that("geom_sketch_sf returns a layer and a default coord_sf", {
  skip_if_not_installed("sf")
  out <- geom_sketch_sf(data = nc_data(), ggplot2::aes(fill = AREA), seed = 1L)
  expect_length(out, 2L)
  expect_s3_class(out[[1L]], "LayerInstance")
  expect_s3_class(out[[2L]], "CoordSf")
  expect_s3_class(out[[2L]], "CoordSketchSf")
  p <- ggplot2::ggplot() + out + ggplot2::scale_fill_viridis_c()
  expect_silent(ggplot2::ggplot_build(p))
})

test_that("geom_sketch_sf uses the plot's sf data and inherits its mapping", {
  skip_if_not_installed("sf")
  nc <- nc_data()[1:4, ]
  p  <- ggplot2::ggplot(nc, ggplot2::aes(fill = AREA)) + geom_sketch_sf(seed = 1L)
  built <- ggplot2::ggplot_build(p)
  expect_s3_class(built$layout$coord, "CoordSf")
  expect_s3_class(built$data[[1L]]$geometry, "sfc")
  expect_length(unique(built$data[[1L]]$fill), 4L)
  kids <- ggplot2::layer_grob(p)[[1L]]$children
  expect_identical(unique(vapply(kids, function(k) class(k)[[1L]], "")),
                   "SketchBandGrob")
})

test_that("coord_sf() projects the sketched map", {
  skip_if_not_installed("sf")
  nc <- nc_data()[1:4, ]
  lonlat <- ggplot2::ggplot(nc) + geom_sketch_sf(seed = 1L)
  metres <- lonlat + ggplot2::coord_sf(crs = 32119)   # NC State Plane
  range_of <- function(p) {
    ggplot2::ggplot_build(p)$layout$panel_params[[1L]]$x_range
  }
  expect_lt(abs(range_of(lonlat)[1L]), 180)
  expect_gt(range_of(metres)[1L], 1e5)
  expect_no_error(ggplot2::ggplotGrob(metres))
})

test_that("each geometry kind takes its own sketch geom's defaults", {
  skip_if_not_installed("sf")
  d <- ggplot2::layer_data(ggplot2::ggplot(mixed_sf()) + geom_sketch_sf())
  expect_equal(d$linewidth, c(0.4, 0.5, NA, NA, 0.4))
  expect_equal(d$size, c(NA, NA, 1.5, 1.5, NA))
  expect_equal(grDevices::col2rgb(d$colour),
               grDevices::col2rgb(c("grey30", "black", "black", "black",
                                    "grey30")))
  expect_equal(grDevices::col2rgb(d$fill[c(1L, 5L)]),
               grDevices::col2rgb(c("grey80", "grey80")))
  expect_false("roughness" %in% names(d))
})

test_that("fixed aesthetics reach only the kinds that use them", {
  skip_if_not_installed("sf")
  d <- ggplot2::layer_data(ggplot2::ggplot(mixed_sf()) +
                             geom_sketch_sf(colour = "red", size = 4))
  expect_true(all(d$colour == "red"))
  expect_equal(d$size, c(NA, NA, 4, 4, NA))
})

test_that("features draw in data order; runs of points share one grob", {
  skip_if_not_installed("sf")
  p <- ggplot2::ggplot(mixed_sf()) + geom_sketch_sf(seed = 1L)
  g <- ggplot2::layer_grob(p)[[1L]]
  expect_identical(child_classes(g),
                   c("SketchBandGrob", "SketchPathGrob", "SketchPointGrob",
                     "SketchBandGrob"))
  pts <- g$children[[3L]]
  expect_length(pts$x, 3L)                    # the point and the multipoint
  expect_length(g$children[[1L]]$rings, 2L)   # exterior + hole
  expect_true(all(pts$x >= 0 & pts$x <= 1))   # npc
})

test_that("a geometry collection draws its rings, lines and points", {
  skip_if_not_installed("sf")
  ext <- rbind(c(0, 0), c(4, 0), c(4, 4), c(0, 4), c(0, 0))
  gc  <- sf::st_sf(geometry = sf::st_sfc(sf::st_geometrycollection(list(
    sf::st_polygon(list(ext)), sf::st_linestring(rbind(c(0, 0), c(4, 4))),
    sf::st_point(c(2, 1))
  ))))
  g <- ggplot2::layer_grob(ggplot2::ggplot(gc) + geom_sketch_sf(seed = 1L))[[1L]]
  expect_identical(child_classes(g),
                   c("SketchBandGrob", "SketchPathGrob", "SketchPointGrob"))
})

test_that("empty and Z geometries are drawn without error", {
  skip_if_not_installed("sf")
  z <- sf::st_sf(geometry = sf::st_sfc(
    sf::st_polygon(list(cbind(c(0, 1, 1, 0, 0), c(0, 0, 1, 1, 0), 5))),
    sf::st_point(), sf::st_polygon(), sf::st_point(c(2, 2, 3))
  ))
  p <- ggplot2::ggplot(z) + geom_sketch_sf(seed = 1L)
  expect_no_error(ggplot2::ggplotGrob(p))
  expect_identical(child_classes(ggplot2::layer_grob(p)[[1L]]),
                   c("SketchBandGrob", "SketchPointGrob"))
})

test_that("geom_sketch_sf draws unprojected under a non-sf coord", {
  skip_if_not_installed("sf")
  p <- ggplot2::ggplot(nc_data()[1:3, ]) + geom_sketch_sf(seed = 1L) +
    ggplot2::coord_fixed()
  expect_false(inherits(ggplot2::ggplot_build(p)$layout$coord, "CoordSf"))
  bands <- ggplot2::layer_grob(p)[[1L]]$children
  xs <- unlist(lapply(bands, function(b) lapply(b$rings, `[[`, "x")))
  expect_true(all(xs >= 0 & xs <= 1))
  expect_no_error(ggplot2::ggplotGrob(p))
})

test_that("legend keys follow the layer's geometry kind", {
  skip_if_not_installed("sf")
  key <- function(legend, data = data.frame(colour = "red")) {
    GeomSketchSf$draw_key(data, list(legend = legend, roughness = 1), 5)
  }
  expect_s3_class(key("point"), "SketchPointGrob")
  expect_equal(key("point")$roughness, 0.5)
  expect_s3_class(key("line"), "SketchPathGrob")
  expect_s3_class(key("other"), "SketchPolygonGrob")
  expect_s3_class(key("polygon"), "SketchPolygonGrob")
  # keys built without a geometry column get the kind's literal defaults
  filled <- ggsketch:::sf_key_defaults(data.frame(fill = "red"),
                                       GeomSketchSfPolygon)
  expect_equal(filled$linewidth, 0.4)
  # a theme-driven colour (ggplot2 >= 4.0) is left for use_defaults() to fill
  expect_true(is.null(filled$colour) || identical(filled$colour, "grey30"))

  pts <- sf::st_sf(k = c("a", "b"), geometry = sf::st_sfc(
    sf::st_point(c(0, 0)), sf::st_point(c(1, 1))
  ))
  p <- ggplot2::ggplot(pts) + geom_sketch_sf(ggplot2::aes(colour = k), seed = 1L)
  expect_no_warning(ggplot2::ggplotGrob(p))
})

test_that("geom_sketch_sf handles mixed line and point geometry", {
  skip_if_not_installed("sf")
  ls <- sf::st_sf(g = c("a", "b"), geometry = sf::st_sfc(
    sf::st_linestring(rbind(c(0, 0), c(1, 1), c(2, 0))),
    sf::st_linestring(rbind(c(0, 1), c(2, 1)))
  ))
  pt <- sf::st_sf(geometry = sf::st_sfc(
    sf::st_point(c(0, 0)), sf::st_multipoint(rbind(c(1, 1), c(2, 2)))
  ))
  p <- ggplot2::ggplot() +
    geom_sketch_sf(data = ls, ggplot2::aes(colour = g), seed = 3L) +
    geom_sketch_sf(data = pt, seed = 4L)
  expect_silent(ggplot2::ggplot_build(p))
  expect_no_error(ggplot2::ggplotGrob(p))
})

test_that("geom_sketch_sf accepts a bare sfc object", {
  skip_if_not_installed("sf")
  sfc <- sf::st_sfc(sf::st_linestring(rbind(c(0, 0), c(1, 1))))
  p <- ggplot2::ggplot() + geom_sketch_sf(data = sfc, seed = 5L)
  expect_silent(ggplot2::ggplot_build(p))
  expect_identical(child_classes(ggplot2::layer_grob(p)[[1L]]),
                   "SketchPathGrob")
})

test_that("geom_sketch_sf validates fill_style at construction time", {
  skip_if_not_installed("sf")
  expect_error(geom_sketch_sf(fill_style = "crayon"), "fill_style")
})

test_that("mixed-geometry sf with character shape does not crash", {
  skip_if_not_installed("sf")
  p <- ggplot2::ggplot(mixed_sf()) +
    geom_sketch_sf(shape = "circle filled", fill = "gold", seed = 1L)
  expect_no_error(g <- ggplot2::layer_grob(p)[[1L]])
  pts <- Filter(function(k) inherits(k, "SketchPointGrob"), g$children)
  expect_length(pts, 1L)
  expect_identical(pts[[1L]]$shape, rep(21, 3L))
  expect_no_error(ggplot2::ggplotGrob(p))
})

test_that("GeomSketchSf$use_defaults forwards default_aes and evaluates collection once", {
  skip_if_not_installed("sf")
  # NULL geometry forwards default_aes cleanly on ggplot2 >= 4.0
  if ("default_aes" %in% names(formals(ggplot2::Geom$use_defaults))) {
    d_null <- GeomSketchSf$use_defaults(
      data.frame(x = 1),
      default_aes = ggplot2::aes(colour = "navy", fill = "gold")
    )
    expect_identical(d_null$colour, "navy")
    expect_identical(d_null$fill, "gold")
  }

  # GEOMETRYCOLLECTION evaluates modifiers once (not twice)
  ext <- rbind(c(0, 0), c(4, 0), c(4, 4), c(0, 4), c(0, 0))
  gc <- sf::st_sf(geometry = sf::st_sfc(sf::st_geometrycollection(list(
    sf::st_polygon(list(ext)),
    sf::st_point(c(2, 1))
  ))))
  calls <- 0L
  bump <- function(x) { calls <<- calls + 1L; x }
  res <- GeomSketchSf$use_defaults(
    gc,
    modifiers = ggplot2::aes(size = ggplot2::after_scale(bump(size)))
  )
  expect_identical(calls, 1L)
  expect_equal(res$size, 1.5)
  expect_equal(res$linewidth, 0.4)
})

test_that("sf point legend key always uses solid fill_style and scales roughness", {
  skip_if_not_installed("sf")
  for (fs in c("hachure", "watercolor")) {
    k <- GeomSketchSf$draw_key(
      data.frame(colour = "red", fill = "gold", shape = 21),
      list(legend = "point", roughness = 2, fill_style = fs),
      5
    )
    expect_s3_class(k, "SketchPointGrob")
    expect_identical(k$fill_style, "solid")
    expect_equal(k$roughness, 1)
    expect_no_error(grid::makeContent(k))
  }
})
