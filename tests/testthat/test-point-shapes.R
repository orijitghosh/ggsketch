# M5: point shapes 0-25 and fills for geom_sketch_point() and friends.

# ---- Layer 1: glyphs ---------------------------------------------------------

test_that("a circle glyph is exactly the rough ellipse points always drew", {
  set.seed(3)
  cx <- runif(40); cy <- runif(40); r <- runif(40, 0.01, 0.2)
  ro <- runif(40, 0, 1.5)
  seeds <- seed_offset(7L, seq_len(40) * 53L)
  old <- rough_ellipses(cx, cy, r, r, roughness = ro, n_passes = 2L, seed = seeds)
  new <- rough_glyphs(cx, cy, r, 1L, roughness = ro, n_passes = 2L, seed = seeds)
  expect_identical(new$x, old$x)
  expect_identical(new$y, old$y)
  expect_identical(new$id, old$id)
})

test_that("every shape draws its strokes, glyph by glyph, pass by pass", {
  strokes <- c(1, 1, 1, 2, 2, 1, 1, 3, 4, 3, 3, 2, 3, 3, 2, rep(1, 11))
  g <- rough_glyphs(seq(0, 5, length.out = 26), 0, 0.1, 0:25, n_passes = 2L,
                    seed = 1L)
  expect_identical(as.vector(table(g$glyph)), as.integer(strokes * 2))
  expect_identical(g$glyph, sort(g$glyph))
  expect_identical(unique(g$id), seq_along(g$glyph))
  expect_true(all(g$pass == rep_len(1:2, length(g$pass))))
  expect_setequal(unique(g$kind), c("circle", "ring", "line"))
})

test_that("glyphs are sized like R's symbols", {
  span <- function(shape) {
    g <- rough_glyphs(0, 0, 1, shape, roughness = 0, n_passes = 1L, seed = 1L)
    c(diff(range(g$x)), diff(range(g$y)))
  }
  expect_equal(span(0), rep(2 * sqrt(pi / 4), 2))     # open square
  expect_equal(span(15), c(2, 2))                     # filled square
  expect_equal(span(23), rep(2 * sqrt(pi / 2), 2))    # filled diamond
  expect_equal(span(3), rep(2 * sqrt(2), 2))          # plus
  tri <- span(2)
  expect_equal(tri[2], 1.5 * GLYPH_TRC0)              # apex to base
})

test_that("roughness 0 draws straight sides through the exact corners", {
  g <- rough_glyphs(0, 0, 1, 15L, roughness = 0, n_passes = 1L, seed = 1L)
  on_side <- abs(abs(g$x) - 1) < 1e-12 | abs(abs(g$y) - 1) < 1e-12
  expect_true(all(on_side))
  corners <- paste(g$x, g$y) %in% c("-1 -1", "1 -1", "1 1", "-1 1")
  expect_equal(sum(corners), 5L)  # four corners, the first one closed onto
})

test_that("rings run on past their start; lines don't", {
  g <- rough_glyphs(0, 0, 1, c(15L, 4L), roughness = 0.5, n_passes = 1L,
                    seed = 1L)
  x <- g$x[g$id == 1L]
  y <- g$y[g$id == 1L]
  # back through the start corner, then on along the first (bottom) side
  expect_equal(sum(abs(x - x[1L]) < 1e-9 & abs(y - y[1L]) < 1e-9), 2L)
  expect_gt(x[length(x)] - x[1L], 0.2)
  expect_lt(abs(y[length(y)] + 1), 0.3)
  expect_true(all(g$kind[g$glyph == 2L] == "line"))
})

test_that("glyphs are reproducible and leave the global RNG alone", {
  set.seed(99)
  before <- .Random.seed
  a <- rough_glyphs(1:3, 1, 0.1, c(2L, 8L, 22L), seed = 5L)
  b <- rough_glyphs(1:3, 1, 0.1, c(2L, 8L, 22L), seed = 5L)
  expect_identical(a, b)
  expect_identical(.Random.seed, before)
  c <- rough_glyphs(1:3, 1, 0.1, c(2L, 8L, 22L), seed = 6L)
  expect_false(identical(a$x, c$x))
})

test_that("roughness moves corners in proportion to the glyph", {
  wobble <- function(rough, r) {
    g <- rough_glyphs(0, 0, r, 15L, roughness = rough, n_passes = 1L, seed = 2L)
    max(abs(c(g$x, g$y))) / r - 1
  }
  expect_equal(wobble(0, 0.1), 0)
  expect_gt(wobble(1, 0.1), 0)
  expect_equal(wobble(1, 0.1), wobble(1, 1), tolerance = 0.1)
})

test_that("empty input and zero passes return no strokes", {
  expect_length(rough_glyphs(numeric(0), numeric(0), 1, 1L)$x, 0L)
  expect_length(rough_glyphs(0, 0, 1, 1L, n_passes = 0L)$x, 0L)
})

test_that("glyph_code keeps 0-25 and nothing else", {
  expect_identical(glyph_code(c(0, 19, 25, 25.5, 26, -1, NA)),
                   c(0L, 19L, 25L, NA, NA, NA, NA))
  expect_identical(glyph_code(c("21", "a", "+")), c(21L, NA, NA))
  expect_identical(glyph_fill_with(c(0L, 14L, 15L, 20L, 21L, 25L)),
                   c("none", "none", "colour", "colour", "fill", "fill"))
})

test_that("filled boundaries are the shape's clean outline", {
  b <- glyph_boundary(22L, 1, 2, 0.5)
  expect_equal(range(b$x), 1 + c(-1, 1) * 0.5 * GLYPH_SQRC)
  circle <- glyph_boundary(21L, 0, 0, 2)
  expect_equal(sqrt(circle$x^2 + circle$y^2), rep(2, length(circle$x)))
})

# ---- Layer 2: the point grob -------------------------------------------------

point_grobs <- function(p) {
  g <- ggplot2::layer_grob(p)[[1L]]
  if (inherits(g, "SketchPointGrob")) list(g) else g$children
}
shapes_drawn <- function(p) unique(unlist(lapply(point_grobs(p), `[[`, "shape")))

content <- function(...) {
  grid::makeContent(sketch_point_grob(..., seed = 1L))$children
}

test_that("unfilled shapes keep the single polyline", {
  kids <- content(c(0.2, 0.5, 0.8), 0.5, size = 3, shape = c(0, 3, 8),
                  gp = grid::gpar(col = c("red", "green", "blue")))
  expect_length(kids, 1L)
  expect_s3_class(kids[[1L]], "polyline")
  # 1 + 2 + 4 strokes, two passes each, in each point's colour
  expect_identical(kids[[1L]]$gp$col,
                   rep(c("red", "green", "blue"), c(2, 4, 8)))
})

test_that("filled points stack fill then outline, point by point", {
  kids <- content(c(0.2, 0.5, 0.8), 0.5, size = 3, shape = 21,
                  fill = c("red", "green", "blue"),
                  gp = grid::gpar(col = "black", lwd = 2))
  expect_length(kids, 1L)
  pg <- kids[[1L]]
  expect_s3_class(pg, "polygon")
  expect_identical(pg$gp$fill, c("red", NA, NA, "green", NA, NA, "blue", NA, NA))
  expect_identical(pg$gp$col,
                   c(NA, "black", "black", NA, "black", "black", NA, "black", "black"))
  expect_identical(unique(pg$id), 1:9)
})

test_that("solid shapes 15-20 are filled with the point's colour", {
  pg <- content(c(0.3, 0.7), 0.5, size = 3, shape = c(17, 2),
                gp = grid::gpar(col = c("tomato", "navy")))[[1L]]
  expect_identical(pg$gp$fill, c("tomato", NA, NA, NA, NA))
  expect_identical(pg$gp$col, c(NA, "tomato", "tomato", "navy", "navy"))
})

test_that("a missing fill leaves shapes 21-25 hollow", {
  kids <- content(0.5, 0.5, size = 3, shape = 22, fill = NA)
  expect_s3_class(kids[[1L]], "polyline")
})

test_that("open strokes among filled points are walked out and back", {
  pg <- content(c(0.3, 0.7), 0.5, size = 4, shape = c(16, 4))[[1L]]
  x <- as.numeric(pg$x)
  for (i in unique(pg$id)[4:7]) {    # the cross's strokes
    xi <- x[pg$id == i]
    expect_equal(xi, rev(xi))
  }
  expect_identical(pg$gp$linejoin, "round")  # no mitre spike at the turn
})

test_that("hatching stays inside the shape", {
  pg <- content(c(0.31, 0.62), c(0.47, 0.71), size = 10, shape = c(22, 24),
                roughness = 0, fill = "steelblue", fill_style = "hachure",
                gp = grid::gpar(col = "black"))[[1L]]
  x <- as.numeric(pg$x); y <- as.numeric(pg$y)
  # Point by point, hatch strokes then outline strokes: a point starts at
  # its first hatch stroke.
  is_h  <- pg$gp$col == "steelblue"
  owner <- cumsum(is_h & !c(FALSE, is_h[-length(is_h)]))
  expect_identical(max(owner), 2L)
  for (k in 1:2) {
    h <- pg$id %in% which(owner == k & is_h)
    o <- pg$id %in% which(owner == k & !is_h)
    expect_true(all(x[h] >= min(x[o]) - 1e-9 & x[h] <= max(x[o]) + 1e-9))
    expect_true(all(y[h] >= min(y[o]) - 1e-9 & y[h] <= max(y[o]) + 1e-9))
  }
})

test_that("hatched fills draw strokes in the fill colour, under the outline", {
  pg <- content(0.5, 0.5, size = 10, shape = 22, fill = "steelblue",
                fill_style = "hachure", fill_weight = 0.8,
                gp = grid::gpar(col = "black", lwd = 1))[[1L]]
  hatch <- which(pg$gp$col == "steelblue")
  expect_gt(length(hatch), 2L)
  expect_identical(hatch, seq_along(hatch))   # all before the outline
  expect_true(all(is.na(pg$gp$fill)))
  expect_equal(unique(pg$gp$lwd[hatch]), 0.8 * ggplot2::.pt)
})

test_that("other pch values are drawn as ordinary points", {
  kids <- content(c(0.3, 0.7), 0.5, size = 3, shape = c("a", "16"))
  expect_length(kids, 2L)
  expect_s3_class(kids[[2L]], "points")
  expect_identical(kids[[2L]]$pch, "a")
})

# ---- Layer 3: the geoms ------------------------------------------------------

test_that("the default point is shape 1 and draws as before", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) + geom_sketch_point()
  expect_identical(ggplot2::layer_data(p)$shape[1], 1)
})

test_that("mapped and named shapes reach the grob", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg, shape = factor(cyl))) +
    geom_sketch_point(seed = 1L)
  expect_setequal(unique(ggplot2::layer_data(p)$shape), c(16, 17, 15))
  expect_setequal(shapes_drawn(p), c(16, 17, 15))

  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(shape = "diamond filled", fill = "gold", seed = 1L)
  expect_identical(shapes_drawn(p), 23)
})

test_that("a missing shape drops the point with ggplot2's warning", {
  df <- data.frame(x = 1:3, y = 1:3, s = c(1, NA, 2))
  p <- ggplot2::ggplot(df, ggplot2::aes(x, y, shape = I(s))) +
    geom_sketch_point(seed = 1L)
  expect_warning(ggplot2::ggplotGrob(p), "missing values")
})

test_that("fill settings reach the grob; watercolor is refused", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(shape = 21, fill = "red", fill_style = "cross_hatch",
                      hachure_gap = 0.05, seed = 1L)
  grob <- point_grobs(p)[[1L]]
  expect_identical(grob$fill_style, "cross_hatch")
  expect_identical(grob$hachure_gap, 0.05)
  expect_error(geom_sketch_point(fill_style = "watercolor"), "points")
  expect_error(geom_sketch_point(fill_style = "nope"), "fill_style")
})

test_that("legend keys draw the shape and fill", {
  key <- draw_key_sketch_point(
    data.frame(shape = 24, fill = "gold", colour = "black", size = 3,
               alpha = NA, stroke = 0.5),
    list(), grid::unit(1, "cm"))
  expect_identical(key$shape, 24)
  expect_s3_class(grid::makeContent(key)$children[[1L]], "polygon")
})

test_that("pointrange, nodes, outliers and sf points take shapes", {
  df <- data.frame(x = 1:3, y = 2:4)
  pr <- ggplot2::ggplot(df, ggplot2::aes(x, y, ymin = y - 1, ymax = y + 1)) +
    geom_sketch_pointrange(shape = 22, fill = "red", seed = 1L)
  kids <- ggplot2::layer_grob(pr)[[1L]]   # segment, point, segment, ...
  expect_identical(kids[[2L]]$shape, 22)

  nd <- ggplot2::ggplot(df, ggplot2::aes(x, y)) +
    geom_sketch_node(shape = 17, seed = 1L)
  expect_identical(shapes_drawn(nd), 17)

  bx <- ggplot2::ggplot(ggplot2::mpg, ggplot2::aes(class, hwy)) +
    geom_sketch_boxplot(shape = 21, fill = "gold", seed = 1L)
  find_points <- function(g) {
    if (inherits(g, "SketchPointGrob")) return(list(g))
    kids <- if (inherits(g, "gTree")) g$children else if (inherits(g, "gList")) g
    unlist(lapply(kids, find_points), recursive = FALSE)
  }
  outl <- find_points(ggplot2::layer_grob(bx)[[1L]])
  expect_gt(length(outl), 0L)
  expect_identical(unique(unlist(lapply(outl, `[[`, "shape"))), 21)
  expect_identical(substr(unique(unlist(lapply(outl, `[[`, "fill"))), 1L, 7L),
                   "#FFD700")

  skip_if_not_installed("sf")
  pts <- sf::st_sf(geometry = sf::st_sfc(sf::st_point(c(0, 0)),
                                         sf::st_point(c(1, 1))))
  p <- ggplot2::ggplot(pts) + geom_sketch_sf(shape = 24, fill = "red", size = 4)
  expect_no_warning(g <- ggplot2::layer_grob(p)[[1L]])
  drawn <- Filter(function(k) inherits(k, "SketchPointGrob"), g$children)
  expect_identical(drawn[[1L]]$shape, c(24, 24))
  expect_identical(substr(drawn[[1L]]$fill, 1L, 7L), rep("#FF0000", 2L))
})

test_that("shapes 0-25 look right", {
  skip_if_not_installed("vdiffr")
  d <- data.frame(s = 0:25, x = 0:25 %% 9, y = -(0:25 %/% 9))
  p <- ggplot2::ggplot(d, ggplot2::aes(x, y)) +
    geom_sketch_point(ggplot2::aes(shape = I(s)), size = 5, fill = "tomato",
                      seed = 1L) +
    ggplot2::theme_void() +
    ggplot2::theme(plot.background = ggplot2::element_blank())
  expect_doppelganger_sketch("point-shapes", p)
})

test_that("filled_point_grob walks ring and circle outlines out and back", {
  pg <- content(c(0.3, 0.7), 0.5, size = 4, shape = c(21, 22),
                fill = c("tomato", "gold"),
                gp = grid::gpar(col = "black"))[[1L]]
  x <- as.numeric(pg$x)
  y <- as.numeric(pg$y)
  ids <- unique(pg$id)
  # Each point has 1 solid fill + 2 outline passes = 6 items total
  expect_length(ids, 6L)
  for (idx in c(2L, 3L, 5L, 6L)) {  # outline passes for circle (21) and ring (22)
    xi <- x[pg$id == ids[idx]]
    yi <- y[pg$id == ids[idx]]
    expect_equal(xi, rev(xi))
    expect_equal(yi, rev(yi))
  }
  # Solid fills remain single-pass (not walked back)
  for (idx in c(1L, 4L)) {
    xi <- x[pg$id == ids[idx]]
    expect_false(isTRUE(all.equal(xi, rev(xi))))
  }
})

test_that("point_shape handles NA entries in character shape vectors", {
  expect_identical(point_shape(c(NA, "circle filled")), c(NA, 21))
  expect_identical(point_shape(c(NA, "a")), c(NA, "a"))
  expect_identical(point_shape(c(NA_character_, NA_character_)),
                   c(NA_integer_, NA_integer_))
})
