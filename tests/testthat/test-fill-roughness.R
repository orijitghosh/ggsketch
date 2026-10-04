# T-FILL-roughness: independent stroke vs fill roughness/seed

# Children coordinates of a resolved grob, flattened. Names are dropped because
# grid auto-numbers grob names from a global counter (so they differ between two
# otherwise-identical grobs built at different times).
all_xy <- function(grob) {
  ch <- grid::makeContent(grob)$children
  unname(lapply(ch, function(g) {
    list(x = if (is.null(g$x)) numeric(0) else as.numeric(g$x),
         y = if (is.null(g$y)) numeric(0) else as.numeric(g$y))
  }))
}
nverts <- function(grob) sum(vapply(all_xy(grob), function(p) length(p$x), integer(1)))

base_poly <- function(...) {
  sketch_polygon_grob(
    x = c(0.1, 0.9, 0.9, 0.1), y = c(0.1, 0.1, 0.9, 0.9),
    roughness = 1, seed = 1L, fill_style = "hachure", hachure_gap = 0.08,
    fill_gp = grid::gpar(col = "grey50"), outline_gp = grid::gpar(col = "black"),
    ...
  )
}

test_that("fill_roughness = NULL keeps the historical coupling (roughness * 0.5)", {
  a <- base_poly()                       # NULL -> roughness * 0.5 = 0.5
  b <- base_poly(fill_roughness = 0.5)   # explicit, same value
  expect_identical(all_xy(a), all_xy(b))
})

test_that("fill_roughness controls fill texture independently", {
  clean  <- base_poly(fill_roughness = 0)
  wobbly <- base_poly(fill_roughness = 3)
  # Rougher fill lines carry more vertices than dead-straight ones.
  expect_gt(nverts(wobbly), nverts(clean))
})

test_that("fill_seed moves the fill pattern but not the outline", {
  a <- base_poly()
  c <- base_poly(fill_seed = 99L)
  xa <- all_xy(a); xc <- all_xy(c)
  # Overall they differ (fill repositioned)...
  expect_false(isTRUE(all.equal(xa, xc)))
  # ...but the outline (last n_passes = 2 children) is unchanged.
  expect_identical(tail(xa, 2L), tail(xc, 2L))
})

test_that("ellipse grob honours fill_roughness / fill_seed", {
  e0 <- sketch_ellipse_grob(0.5, 0.5, 0.4, 0.4, roughness = 1, seed = 1L,
                            fill_style = "hachure",
                            fill_gp = grid::gpar(col = "grey50"),
                            outline_gp = grid::gpar(col = "black"),
                            fill_roughness = 0)
  e3 <- sketch_ellipse_grob(0.5, 0.5, 0.4, 0.4, roughness = 1, seed = 1L,
                            fill_style = "hachure",
                            fill_gp = grid::gpar(col = "grey50"),
                            outline_gp = grid::gpar(col = "black"),
                            fill_roughness = 3)
  expect_gt(nverts(e3), nverts(e0))
})

test_that("fill_roughness threads through a geom layer (col)", {
  df <- data.frame(g = c("a", "b", "c"), y = c(3, 5, 2))
  p <- ggplot2::ggplot(df, ggplot2::aes(g, y)) +
    geom_sketch_col(fill = "steelblue", fill_roughness = 0, fill_seed = 7L,
                    seed = 1L)
  tmp <- tempfile(fileext = ".png")
  expect_no_error({
    png(tmp, width = 4, height = 3, units = "in", res = 72); print(p); dev.off()
  })
  unlink(tmp)
})

# Coordinates of the children stroked in colour `col` (fill vs outline).
stroke_xy <- function(grob, col) {
  ch   <- grid::makeContent(grob)$children
  keep <- vapply(ch, function(g) identical(g$gp$col, col), logical(1))
  unname(lapply(ch[keep], function(g) {
    list(x = as.numeric(g$x), y = as.numeric(g$y))
  }))
}

test_that("wedge grob honours fill_roughness / fill_seed", {
  wedge <- function(...) {
    sketch_wedge_grob(
      x0 = 0.5, y0 = 0.5, r = 0.4,
      start = c(pi / 2, -pi / 2), end = c(-pi / 2, -3 * pi / 2),
      roughness = 1, seed = 1L, fill_style = "hachure", hachure_gap = 0.05,
      fill_gp = grid::gpar(col = "grey50"),
      outline_gp = grid::gpar(col = "black"), ...
    )
  }
  expect_identical(all_xy(wedge()), all_xy(wedge(fill_roughness = 0.5)))
  expect_gt(nverts(wedge(fill_roughness = 3)), nverts(wedge(fill_roughness = 0)))
  # A new fill_seed moves the hatching but not the slice outlines.
  a <- wedge()
  b <- wedge(fill_seed = 99L)
  expect_false(isTRUE(all.equal(stroke_xy(a, "grey50"), stroke_xy(b, "grey50"))))
  expect_identical(stroke_xy(a, "black"), stroke_xy(b, "black"))
})

test_that("band grob honours fill_roughness / fill_seed", {
  rings <- list(list(x = c(0.1, 0.9, 0.9, 0.1), y = c(0.1, 0.1, 0.9, 0.9)),
                list(x = c(0.4, 0.6, 0.6, 0.4), y = c(0.4, 0.4, 0.6, 0.6)))
  band <- function(...) {
    sketch_band_grob(rings, roughness = 1, seed = 1L, fill_style = "hachure",
                     hachure_gap = 0.05, fill_col = "grey50",
                     outline_gp = grid::gpar(col = "black"), ...)
  }
  expect_identical(all_xy(band()), all_xy(band(fill_roughness = 0.5)))
  expect_gt(nverts(band(fill_roughness = 3)), nverts(band(fill_roughness = 0)))
  a <- band()
  b <- band(fill_seed = 99L)
  expect_false(isTRUE(all.equal(stroke_xy(a, "grey50"), stroke_xy(b, "grey50"))))
  expect_identical(stroke_xy(a, "black"), stroke_xy(b, "black"))
})

# Every vertex a layer draws, gathered from its resolved grobs.
layer_xy <- function(p) {
  walk <- function(g) {
    if (inherits(g, "gList")) return(unlist(lapply(g, walk), recursive = FALSE))
    g <- grid::makeContent(g)
    if (inherits(g, "gTree")) return(walk(g$children))
    list(c(as.numeric(g$x), as.numeric(g$y)))
  }
  walk(ggplot2::layer_grob(p)[[1L]])
}

slices <- data.frame(group = c("a", "b", "c"), amount = c(5, 3, 2))
skills <- data.frame(axis  = rep(c("Speed", "Power", "Range"), 2),
                     value = c(8, 6, 9, 5, 9, 4),
                     who   = rep(c("A", "B"), each = 3))
pts   <- data.frame(x = c(1, 2, 3, 2), y = c(1, 3, 2, 1.5))
marks <- ggplot2::ggplot(iris, ggplot2::aes(Sepal.Length, Sepal.Width,
                                            fill = Species))

# One hatched plot per fill-bearing layer, taking extra layer arguments.
fill_layers <- list(
  pie = function(...) {
    ggplot2::ggplot(slices, ggplot2::aes(amount = amount, fill = group)) +
      geom_sketch_pie(fill_style = "hachure", seed = 1L, ...)
  },
  donut = function(...) {
    ggplot2::ggplot(slices, ggplot2::aes(amount = amount, fill = group)) +
      geom_sketch_donut(fill_style = "hachure", seed = 1L, ...)
  },
  contour_filled = function(...) {
    ggplot2::ggplot(ggplot2::faithfuld,
                    ggplot2::aes(waiting, eruptions, z = density)) +
      geom_sketch_contour_filled(bins = 3, fill_style = "hachure",
                                 seed = 1L, ...)
  },
  mark_hull    = function(...) marks + geom_sketch_mark_hull(seed = 1L, ...),
  mark_circle  = function(...) marks + geom_sketch_mark_circle(seed = 1L, ...),
  mark_ellipse = function(...) marks + geom_sketch_mark_ellipse(seed = 1L, ...),
  mark_rect    = function(...) marks + geom_sketch_mark_rect(seed = 1L, ...),
  radar = function(...) {
    ggplot2::ggplot(skills, ggplot2::aes(axis = axis, value = value,
                                         group = who, fill = who)) +
      geom_sketch_radar(seed = 1L, ...)
  },
  node = function(...) {
    ggplot2::ggplot(pts, ggplot2::aes(x, y)) +
      geom_sketch_node(shape = 21, fill = "red", size = 8,
                       fill_style = "hachure", seed = 1L, ...)
  },
  pointrange = function(...) {
    ggplot2::ggplot(pts, ggplot2::aes(x, y, ymin = y - 1, ymax = y + 1)) +
      geom_sketch_pointrange(shape = 21, fill = "red", size = 2,
                             fill_style = "hachure", seed = 1L, ...)
  }
)

for (nm in names(fill_layers)) {
  test_that(paste0("geom_sketch_", nm, "() takes fill_roughness and fill_seed"), {
    make <- fill_layers[[nm]]
    base <- layer_xy(make())
    expect_no_warning(rough <- layer_xy(make(fill_roughness = 3)))
    expect_no_warning(moved <- layer_xy(make(fill_seed = 99L)))
    expect_false(identical(rough, base))
    expect_false(identical(moved, base))
  })
}

test_that("geom_sketch_sf() takes fill_roughness and fill_seed", {
  skip_if_not_installed("sf")
  sq <- function(o) {
    sf::st_polygon(list(rbind(c(0, 0), c(1, 0), c(1, 1), c(0, 1), c(0, 0)) + o))
  }
  shapes <- sf::st_sf(id = 1:2, geometry = sf::st_sfc(sq(0), sq(1.5)))
  make <- function(...) {
    ggplot2::ggplot(shapes) +
      geom_sketch_sf(fill = "grey50", hachure_gap = 0.05, seed = 1L, ...)
  }
  base <- layer_xy(make())
  expect_no_warning(rough <- layer_xy(make(fill_roughness = 3)))
  expect_no_warning(moved <- layer_xy(make(fill_seed = 99L)))
  expect_false(identical(rough, base))
  expect_false(identical(moved, base))
})

test_that("points under a range or node refuse a watercolor fill", {
  p <- ggplot2::ggplot(data.frame(x = 1:2, y = 1:2),
                       ggplot2::aes(x, y, ymin = y - 1, ymax = y + 1))
  expect_error(
    ggplot2::ggplotGrob(p + geom_sketch_node(shape = 21, fill = "red",
                                             fill_style = "watercolor")),
    "watercolor"
  )
  expect_error(
    ggplot2::ggplotGrob(p + geom_sketch_pointrange(shape = 21, fill = "red",
                                                   fill_style = "watercolor")),
    "watercolor"
  )
})
