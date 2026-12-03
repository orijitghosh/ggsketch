# T-v2: watercolour wash fill (watercolor_wash + fill_style = "watercolor").

square <- function(s = 2) list(x = c(0, s, s, 0), y = c(0, 0, s, s))

# ---- watercolor_wash --------------------------------------------------------

test_that("watercolor_wash returns n_layers boundary copies", {
  sq <- square()
  w  <- watercolor_wash(sq$x, sq$y, n_layers = 6L, seed = 1L)
  expect_length(w$washes, 6L)
  expect_true(all(vapply(w$washes, is.matrix, logical(1L))))
  expect_equal(colnames(w$washes[[1L]]), c("x", "y"))
  # Each copy keeps the vertex count of the boundary.
  expect_equal(nrow(w$washes[[1L]]), length(sq$x))
})

test_that("a degenerate polygon yields no wash", {
  w <- watercolor_wash(c(0, 1), c(0, 1), seed = 1L)
  expect_length(w$washes, 0L)
})

test_that("granulation scatters specks inside the polygon, off by default", {
  sq <- square(4)
  none <- watercolor_wash(sq$x, sq$y, seed = 1L)
  expect_null(none$granules)
  some <- watercolor_wash(sq$x, sq$y, granulation = 0.6, seed = 1L)
  expect_true(!is.null(some$granules))
  inside <- point_in_polygon(some$granules$x, some$granules$y, sq$x, sq$y)
  expect_true(all(inside))
})

test_that("watercolor_wash is reproducible and leaves .Random.seed alone", {
  sq <- square()
  set.seed(5L); before <- .Random.seed
  a <- watercolor_wash(sq$x, sq$y, granulation = 0.5, seed = 8L)
  b <- watercolor_wash(sq$x, sq$y, granulation = 0.5, seed = 8L)
  expect_identical(a, b)
  expect_identical(.Random.seed, before)
})

# ---- grain (C3: ink-into-paper) ---------------------------------------------

test_that("grain = 0 is a no-op that leaves the RNG stream untouched", {
  sq <- square()
  expect_identical(
    watercolor_wash(sq$x, sq$y, grain = 0, seed = 1L),
    watercolor_wash(sq$x, sq$y, seed = 1L)
  )
})

test_that("grain > 0 perturbs the wash edges but keeps the vertex count", {
  sq <- square()
  flat <- watercolor_wash(sq$x, sq$y, grain = 0, seed = 1L)
  toot <- watercolor_wash(sq$x, sq$y, grain = 1, seed = 1L)
  expect_false(identical(flat$washes[[1L]], toot$washes[[1L]]))
  expect_equal(nrow(toot$washes[[1L]]), length(sq$x))
})

test_that("watercolor_wash_multi honours grain and stays seed-safe", {
  rings <- list(list(x = c(0, 4, 4, 0), y = c(0, 0, 4, 4)))
  set.seed(3L); before <- .Random.seed
  flat <- watercolor_wash_multi(rings, grain = 0, seed = 9L)
  toot <- watercolor_wash_multi(rings, grain = 1, seed = 9L)
  expect_false(identical(flat$washes[[1L]][[1L]], toot$washes[[1L]][[1L]]))
  expect_identical(.Random.seed, before)
})

test_that("paper_grain rises from smooth to toothy grounds", {
  expect_identical(paper_grain("none"), 0)
  expect_lt(paper_grain("notebook"), paper_grain("kraft"))
  expect_true(all(vapply(sketch_papers(), function(k)
    paper_grain(k) >= 0 && paper_grain(k) <= 1, logical(1L))))
  expect_error(paper_grain("nope"))
})

# ---- wash_bleed (C2: wet-on-wet) --------------------------------------------

test_that("wash_bleed mixes colour where two washes overlap", {
  a <- square(2)
  b <- list(x = c(1, 3, 3, 1), y = c(1, 1, 3, 3))   # overlaps a in [1,2]^2
  bl <- wash_bleed(a$x, a$y, b$x, b$y, "red", "blue", seed = 1L)
  expect_false(is.null(bl))
  expect_true(length(bl$x) > 0L)
  # every speck lies inside both polygons
  expect_true(all(point_in_polygon(bl$x, bl$y, a$x, a$y)))
  expect_true(all(point_in_polygon(bl$x, bl$y, b$x, b$y)))
  # red + blue mid-mix is a purple
  expect_identical(bl$fill, "#7F007F")
})

test_that("wash_bleed returns NULL for disjoint or degenerate regions", {
  a <- square(1)
  far <- list(x = c(5, 6, 6, 5), y = c(5, 5, 6, 6))
  expect_null(wash_bleed(a$x, a$y, far$x, far$y, "red", "blue", seed = 1L))
  expect_null(wash_bleed(c(0, 1), c(0, 1), a$x, a$y, "red", "blue", seed = 1L))
})

test_that("wash_bleed is reproducible and leaves .Random.seed alone", {
  a <- square(2); b <- list(x = c(1, 3, 3, 1), y = c(1, 1, 3, 3))
  set.seed(7L); before <- .Random.seed
  x1 <- wash_bleed(a$x, a$y, b$x, b$y, "red", "blue", seed = 4L)
  x2 <- wash_bleed(a$x, a$y, b$x, b$y, "red", "blue", seed = 4L)
  expect_identical(x1, x2)
  expect_identical(.Random.seed, before)
})

test_that("overlapping watercolor groups emit a bleed layer", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  withr::local_options(ggsketch.wash_bleed = TRUE)
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))
  g <- sketch_polygon_grob(
    x  = c(0.2, 0.6, 0.6, 0.2,  0.4, 0.8, 0.8, 0.4),
    y  = c(0.2, 0.2, 0.6, 0.6,  0.4, 0.4, 0.8, 0.8),
    id = rep(1:2, each = 4L),
    fill_style = "watercolor",
    fill_gp = grid::gpar(col = c("red", "blue")),
    outline_gp = grid::gpar(col = c("red", "blue")), seed = 1L
  )
  cls <- vapply(grid::makeContent(g)$children, function(z) class(z)[1L], "")
  expect_true(any(grepl("circle", cls)))   # bleed specks are circleGrobs
  grid::popViewport()
})

# ---- fill_style registration ------------------------------------------------

test_that("'watercolor' is an accepted fill style", {
  expect_silent(check_fill_style("watercolor"))
})

# ---- grob integration -------------------------------------------------------

test_that("sketch_polygon_grob paints stacked wash polygons for watercolor", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))
  g <- sketch_polygon_grob(
    x = c(0.2, 0.8, 0.8, 0.2), y = c(0.2, 0.2, 0.8, 0.8),
    fill_style = "watercolor",
    fill_gp = grid::gpar(col = "steelblue"),
    outline_gp = grid::gpar(col = "steelblue"),
    seed = 1L
  )
  kids <- grid::makeContent(g)$children
  cls  <- vapply(kids, function(z) class(z)[1L], "")
  expect_true(sum(grepl("polygon", cls)) >= 6L)   # >=6 wash layers + outline
  grid::popViewport()
})

# ---- geom integration -------------------------------------------------------

test_that("polygon-fill geoms render with fill_style = 'watercolor'", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  poly <- data.frame(
    x = c(1, 4, 5, 3, 1), y = c(1, 1, 3, 4, 3), g = 1
  )
  p1 <- ggplot2::ggplot(poly, ggplot2::aes(x, y, group = g)) +
    geom_sketch_polygon(fill = "tomato", fill_style = "watercolor", seed = 1L)
  p2 <- ggplot2::ggplot(ggplot2::economics[1:60, ],
                        ggplot2::aes(date, unemploy)) +
    geom_sketch_area(fill = "steelblue", fill_style = "watercolor", seed = 1L)
  expect_no_error(print(p1))
  expect_no_error(print(p2))
})

# ---- watercolor_wash_multi (hole-aware) -------------------------------------

test_that("watercolor_wash_multi returns n_layers, each a list of rings", {
  outer <- list(x = c(0, 4, 4, 0), y = c(0, 0, 4, 4))
  hole  <- list(x = c(1, 3, 3, 1), y = c(1, 1, 3, 3))
  w <- watercolor_wash_multi(list(outer, hole), n_layers = 5L, seed = 1L)
  expect_length(w$washes, 5L)
  # each layer carries one matrix per input ring
  expect_true(all(vapply(w$washes, length, integer(1L)) == 2L))
  expect_equal(colnames(w$washes[[1L]][[1L]]), c("x", "y"))
})

test_that("multi granulation specks avoid holes (even-odd membership)", {
  outer <- list(x = c(0, 6, 6, 0), y = c(0, 0, 6, 6))
  hole  <- list(x = c(2, 4, 4, 2), y = c(2, 2, 4, 4))
  w <- watercolor_wash_multi(list(outer, hole), granulation = 0.8, seed = 2L)
  expect_false(is.null(w$granules))
  in_hole <- point_in_polygon(w$granules$x, w$granules$y, hole$x, hole$y)
  expect_false(any(in_hole))
})

test_that("watercolor_wash_multi is reproducible and seed-safe", {
  rings <- list(list(x = c(0, 4, 4, 0), y = c(0, 0, 4, 4)))
  set.seed(3L); before <- .Random.seed
  a <- watercolor_wash_multi(rings, granulation = 0.5, seed = 9L)
  b <- watercolor_wash_multi(rings, granulation = 0.5, seed = 9L)
  expect_identical(a, b)
  expect_identical(.Random.seed, before)
})

test_that("degenerate / empty ring set yields no wash", {
  expect_length(watercolor_wash_multi(list(), seed = 1L)$washes, 0L)
  thin <- list(list(x = c(0, 1), y = c(0, 1)))
  expect_length(watercolor_wash_multi(thin, seed = 1L)$washes, 0L)
})

# ---- ellipse + band grob integration ----------------------------------------

test_that("sketch_ellipse_grob paints washes for watercolor", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))
  g <- sketch_ellipse_grob(
    x = 0.5, y = 0.5, rx = 0.3, ry = 0.3,
    fill_style = "watercolor",
    fill_gp = grid::gpar(col = "darkorange"),
    outline_gp = grid::gpar(col = "darkorange"), seed = 1L
  )
  cls <- vapply(grid::makeContent(g)$children, function(z) class(z)[1L], "")
  expect_true(sum(grepl("polygon", cls)) >= 6L)
  grid::popViewport()
})

test_that("sketch_band_grob paints hole-aware washes for watercolor", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))
  rings <- list(list(x = c(0.1, 0.9, 0.9, 0.1), y = c(0.1, 0.1, 0.9, 0.9)),
                list(x = c(0.4, 0.6, 0.6, 0.4), y = c(0.4, 0.4, 0.6, 0.6)))
  g <- sketch_band_grob(rings, fill_col = "seagreen", fill_style = "watercolor",
                        outline_gp = grid::gpar(col = "seagreen"), seed = 1L)
  cls <- vapply(grid::makeContent(g)$children, function(z) class(z)[1L], "")
  expect_true(sum(grepl("pathgrob|path", cls)) >= 6L)  # one even-odd path/layer
  grid::popViewport()
})

test_that("ellipse-backed geom renders with watercolor fill", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  df <- data.frame(x = 1, y = 1, r = 0.4)
  p <- ggplot2::ggplot(df, ggplot2::aes(x = x, y = y, r = r)) +
    geom_sketch_circle(fill = "tomato", fill_style = "watercolor", seed = 1L)
  expect_no_error(print(p))
})

test_that("band-backed geom (contour_filled) renders with watercolor fill", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(ggplot2::faithfuld,
                       ggplot2::aes(waiting, eruptions, z = density)) +
    geom_sketch_contour_filled(fill_style = "watercolor", seed = 1L)
  expect_no_error(ggplot2::ggplot_build(p))
})

# ---- P0-9 & P2-5: non-finite guard + closed-ring seam fix -------------------

test_that("watercolor core functions guard NA/Inf coordinates cleanly (P0-9)", {
  w1 <- watercolor_wash(c(0, 2, NA, 2, 0), c(0, 0, Inf, 2, 2), seed = 1L)
  expect_length(w1$washes, 6L)
  for (m in w1$washes) expect_true(all(is.finite(m)))

  expect_length(watercolor_wash(c(NA_real_, Inf, NaN), c(0, 1, 2))$washes, 0L)

  wm <- watercolor_wash_multi(
    list(list(x = c(0, 4, Inf, 4, 0), y = c(0, 0, NaN, 4, 4))),
    seed = 1L
  )
  expect_length(wm$washes, 6L)
  for (m in wm$washes[[1L]]) expect_true(all(is.finite(m)))

  bl <- wash_bleed(c(0, 2, NA, 2, 0), c(0, 0, 1, 2, 2),
                   c(1, 3, 3, 1), c(1, 1, 3, 3), "red", "blue", seed = 1L)
  expect_false(is.null(bl))
  expect_true(all(is.finite(bl$x)) && all(is.finite(bl$y)))
})

test_that("closed rings drop duplicate closing vertex so no seam forms (P2-5)", {
  open_x   <- c(0, 2, 2, 0);    open_y   <- c(0, 0, 2, 2)
  closed_x <- c(0, 2, 2, 0, 0); closed_y <- c(0, 0, 2, 2, 0)

  w_open   <- watercolor_wash(open_x, open_y, grain = 0.5, seed = 3L)
  w_closed <- watercolor_wash(closed_x, closed_y, grain = 0.5, seed = 3L)
  expect_identical(w_closed, w_open)

  wm_open   <- watercolor_wash_multi(list(list(x = open_x, y = open_y)),
                                     grain = 0.5, seed = 3L)
  wm_closed <- watercolor_wash_multi(list(list(x = closed_x, y = closed_y)),
                                     grain = 0.5, seed = 3L)
  expect_identical(wm_closed, wm_open)
})

# ---- P0-4: watercolor support in SketchWedgeGrob (pie + donut) --------------

test_that("sketch_wedge_grob paints washes for watercolor pies and donuts (P0-4)", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))
  # Pie (r0 = 0)
  pie_g <- sketch_wedge_grob(
    0.5, 0.5, r = 0.4, r0 = 0,
    start = c(pi / 2, -pi / 2), end = c(-pi / 2, -3 * pi / 2),
    fill_style = "watercolor",
    fill_gp = grid::gpar(col = c("tomato", "steelblue")),
    outline_gp = grid::gpar(col = "black"), seed = 1L
  )
  pie_cls <- vapply(grid::makeContent(pie_g)$children, function(z) class(z)[1L], "")
  expect_gte(sum(grepl("polygon", pie_cls)), 12L)

  # Donut (r0 > 0) - both partial slices and a full-circle donut
  donut_g <- sketch_wedge_grob(
    0.5, 0.5, r = 0.4, r0 = 0.2,
    start = c(pi / 2, -pi / 2), end = c(-pi / 2, -3 * pi / 2),
    fill_style = "watercolor",
    fill_gp = grid::gpar(col = c("tomato", "steelblue")),
    outline_gp = grid::gpar(col = "black"), seed = 1L
  )
  donut_cls <- vapply(grid::makeContent(donut_g)$children, function(z) class(z)[1L], "")
  expect_gte(sum(grepl("pathgrob|path", donut_cls)), 12L)

  full_donut <- sketch_wedge_grob(
    0.5, 0.5, r = 0.4, r0 = 0.2,
    start = pi / 2, end = pi / 2 - 2 * pi,
    fill_style = "watercolor",
    fill_gp = grid::gpar(col = "seagreen"),
    outline_gp = grid::gpar(col = "black"), seed = 1L
  )
  full_kids <- grid::makeContent(full_donut)$children
  full_paths <- Filter(function(z) inherits(z, "pathgrob"), full_kids)
  expect_length(full_paths, 6L)
  expect_equal(length(unique(full_paths[[1L]]$id)), 2L)  # outer + inner hole ring

  grid::popViewport()
})

test_that("geom_sketch_pie and geom_sketch_donut render with watercolor fill (P0-4)", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  df <- data.frame(group = c("a", "b", "c"), amount = c(40, 35, 25))
  p1 <- ggplot2::ggplot(df, ggplot2::aes(amount = amount, fill = group)) +
    geom_sketch_pie(fill_style = "watercolor", seed = 1L)
  p2 <- ggplot2::ggplot(df, ggplot2::aes(amount = amount, fill = group)) +
    geom_sketch_donut(fill_style = "watercolor", seed = 1L)
  expect_no_error(print(p1))
  expect_no_error(print(p2))
})

# ---- P1-5: watercolor fills multiply user alpha -----------------------------

test_that("watercolor fills respect user alpha across polygon, ellipse, band, wedge (P1-5)", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))

  wash_alpha <- function(g, cls_pat = "polygon|path") {
    kids <- Filter(function(z) grepl(cls_pat, class(z)[1L]),
                   grid::makeContent(g)$children)
    if (!length(kids)) return(numeric(0))
    vapply(kids, function(k) {
      grDevices::col2rgb(k$gp$fill, alpha = TRUE)[4L, 1L] / 255
    }, numeric(1L))
  }

  col_full <- "tomato"
  col_half <- scales::alpha("tomato", 0.4)
  col_zero <- scales::alpha("tomato", 0)

  # Polygon
  p_full <- sketch_polygon_grob(c(0.2, 0.8, 0.8, 0.2), c(0.2, 0.2, 0.8, 0.8),
                                fill_style = "watercolor",
                                fill_gp = grid::gpar(col = col_full), seed = 1L)
  p_half <- sketch_polygon_grob(c(0.2, 0.8, 0.8, 0.2), c(0.2, 0.2, 0.8, 0.8),
                                fill_style = "watercolor",
                                fill_gp = grid::gpar(col = col_half), seed = 1L)
  p_zero <- sketch_polygon_grob(c(0.2, 0.8, 0.8, 0.2), c(0.2, 0.2, 0.8, 0.8),
                                fill_style = "watercolor",
                                fill_gp = grid::gpar(col = col_zero), seed = 1L)
  expect_lt(mean(wash_alpha(p_half)), mean(wash_alpha(p_full)) * 0.6)
  expect_length(wash_alpha(p_zero), 0L)

  # Ellipse
  e_full <- sketch_ellipse_grob(0.5, 0.5, 0.3, 0.3, fill_style = "watercolor",
                                fill_gp = grid::gpar(col = col_full), seed = 1L)
  e_half <- sketch_ellipse_grob(0.5, 0.5, 0.3, 0.3, fill_style = "watercolor",
                                fill_gp = grid::gpar(col = col_half), seed = 1L)
  e_zero <- sketch_ellipse_grob(0.5, 0.5, 0.3, 0.3, fill_style = "watercolor",
                                fill_gp = grid::gpar(col = col_zero), seed = 1L)
  expect_lt(mean(wash_alpha(e_half)), mean(wash_alpha(e_full)) * 0.6)
  expect_length(wash_alpha(e_zero), 0L)

  # Band
  rings <- list(list(x = c(0.1, 0.9, 0.9, 0.1), y = c(0.1, 0.1, 0.9, 0.9)))
  b_full <- sketch_band_grob(rings, fill_style = "watercolor",
                             fill_col = col_full, seed = 1L)
  b_half <- sketch_band_grob(rings, fill_style = "watercolor",
                             fill_col = col_half, seed = 1L)
  b_zero <- sketch_band_grob(rings, fill_style = "watercolor",
                             fill_col = col_zero, seed = 1L)
  expect_lt(mean(wash_alpha(b_half)), mean(wash_alpha(b_full)) * 0.6)
  expect_length(wash_alpha(b_zero), 0L)

  # Wedge
  w_full <- sketch_wedge_grob(0.5, 0.5, r = 0.4, start = 0, end = pi,
                              fill_style = "watercolor",
                              fill_gp = grid::gpar(col = col_full), seed = 1L)
  w_half <- sketch_wedge_grob(0.5, 0.5, r = 0.4, start = 0, end = pi,
                              fill_style = "watercolor",
                              fill_gp = grid::gpar(col = col_half), seed = 1L)
  w_zero <- sketch_wedge_grob(0.5, 0.5, r = 0.4, start = 0, end = pi,
                              fill_style = "watercolor",
                              fill_gp = grid::gpar(col = col_zero), seed = 1L)
  expect_lt(mean(wash_alpha(w_half)), mean(wash_alpha(w_full)) * 0.6)
  expect_length(wash_alpha(w_zero), 0L)

  grid::popViewport()
})

# ---- v2.2: Panel-level watercolour wash_bleed() across geoms ----------------

test_that("SketchEllipseGrob emits wet-on-wet bleed for overlapping watercolor ellipses", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))

  g <- sketch_ellipse_grob(
    x = c(0.4, 0.6), y = c(0.5, 0.5), rx = c(0.25, 0.25), ry = c(0.25, 0.25),
    fill_style = "watercolor",
    fill_gp = grid::gpar(col = c("red", "blue")),
    outline_gp = grid::gpar(col = c("red", "blue")),
    seed = 1L
  )

  n_circles <- function(opt_val) {
    withr::with_options(list(ggsketch.wash_bleed = opt_val), {
      kids <- grid::makeContent(g)$children
      sum(vapply(kids, function(z) inherits(z, "circle"), logical(1L)))
    })
  }

  expect_gt(n_circles(TRUE), n_circles(FALSE))
  grid::popViewport()
})

test_that("panel-level wash_bleed triggers across all overlapping watercolor geoms", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())

  count_bleed_circles <- function(p, wash_bleed) {
    withr::with_options(list(ggsketch.wash_bleed = wash_bleed), {
      gt <- ggplot2::ggplotGrob(p)
      panel_idx <- which(gt$layout$name == "panel")[1L]
      panel <- gt$grobs[[panel_idx]]
      grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                        height = grid::unit(4, "in")))
      on.exit(grid::popViewport(), add = TRUE)
      walk <- function(g) {
        if (inherits(g, c("SketchPolygonGrob", "SketchEllipseGrob"))) {
          g <- grid::makeContent(g)
        }
        cnt <- if (inherits(g, "circle")) 1L else 0L
        if (!is.null(g$children)) {
          for (ch in g$children) cnt <- cnt + walk(ch)
        }
        if (!is.null(g$grobs)) {
          for (ch in g$grobs) cnt <- cnt + walk(ch)
        }
        cnt
      }
      walk(panel)
    })
  }

  # 1. geom_sketch_polygon
  df_poly <- data.frame(
    x = c(0, 2, 2, 0,  1, 3, 3, 1),
    y = c(0, 0, 2, 2,  1, 1, 3, 3),
    g = rep(c("a", "b"), each = 4L)
  )
  p_poly <- ggplot2::ggplot(df_poly, ggplot2::aes(x, y, fill = g, group = g)) +
    geom_sketch_polygon(fill_style = "watercolor", seed = 1L)
  expect_gt(count_bleed_circles(p_poly, TRUE), count_bleed_circles(p_poly, FALSE))

  # 2. geom_sketch_area
  df_area <- data.frame(
    x = rep(1:10, 2L),
    y = c(seq(1, 5, length.out = 10L), seq(5, 1, length.out = 10L)),
    g = rep(c("a", "b"), each = 10L)
  )
  p_area <- ggplot2::ggplot(df_area, ggplot2::aes(x, y, fill = g)) +
    geom_sketch_area(position = "identity", fill_style = "watercolor", seed = 1L)
  expect_gt(count_bleed_circles(p_area, TRUE), count_bleed_circles(p_area, FALSE))

  # 3. geom_sketch_density
  df_dens <- data.frame(
    x = c(seq(-2, 2, length.out = 40L), seq(-1, 3, length.out = 40L)),
    g = rep(c("a", "b"), each = 40L)
  )
  p_dens <- ggplot2::ggplot(df_dens, ggplot2::aes(x, fill = g)) +
    geom_sketch_density(fill_style = "watercolor", seed = 1L)
  expect_gt(count_bleed_circles(p_dens, TRUE), count_bleed_circles(p_dens, FALSE))

  # 4. geom_sketch_violin
  df_viol <- data.frame(
    x = factor("same"),
    y = c(seq(-2, 2, length.out = 40L), seq(-1, 3, length.out = 40L)),
    g = rep(c("a", "b"), each = 40L)
  )
  p_viol <- ggplot2::ggplot(df_viol, ggplot2::aes(x, y, fill = g)) +
    geom_sketch_violin(position = "identity", fill_style = "watercolor", seed = 1L)
  expect_gt(count_bleed_circles(p_viol, TRUE), count_bleed_circles(p_viol, FALSE))

  # 5. geom_sketch_col
  df_col <- data.frame(x = c(1, 1.3), y = c(4, 3), g = c("a", "b"))
  p_col <- ggplot2::ggplot(df_col, ggplot2::aes(x, y, fill = g)) +
    geom_sketch_col(position = "identity", width = 0.8,
                    fill_style = "watercolor", seed = 1L)
  expect_gt(count_bleed_circles(p_col, TRUE), count_bleed_circles(p_col, FALSE))

  # 6. geom_sketch_rect (including rounded corners)
  df_rect <- data.frame(
    xmin = c(0, 1), xmax = c(2, 3),
    ymin = c(0, 1), ymax = c(2, 3),
    g = c("a", "b")
  )
  p_rect <- ggplot2::ggplot(df_rect, ggplot2::aes(
    xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax, fill = g
  )) +
    geom_sketch_rect(fill_style = "watercolor", corner_radius = 0.2, seed = 1L)
  expect_gt(count_bleed_circles(p_rect, TRUE), count_bleed_circles(p_rect, FALSE))

  # 7. geom_sketch_ridgeline
  df_ridge <- data.frame(
    x = c(seq(0, 4, length.out = 40L), seq(1, 5, length.out = 40L)),
    g = rep(c("a", "b"), each = 40L)
  )
  p_ridge <- ggplot2::ggplot(df_ridge, ggplot2::aes(x, g, fill = g)) +
    geom_sketch_ridgeline(scale = 2.2, fill_style = "watercolor", seed = 1L)
  expect_gt(count_bleed_circles(p_ridge, TRUE), count_bleed_circles(p_ridge, FALSE))

  # 8. geom_sketch_circle
  df_circ <- data.frame(x = c(1, 1.5), y = c(1, 1), r = c(0.8, 0.8), g = c("a", "b"))
  p_circ <- ggplot2::ggplot(df_circ, ggplot2::aes(x, y, r = r, fill = g)) +
    geom_sketch_circle(fill_style = "watercolor", seed = 1L) +
    ggplot2::coord_equal()
  expect_gt(count_bleed_circles(p_circ, TRUE), count_bleed_circles(p_circ, FALSE))
})

# ---- v2.2: Mappable aes(fill_style = ) on core filled geoms -----------------

test_that("core filled geoms support mapped aes(fill_style = ) cleanly", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())

  df_col <- data.frame(x = c("A", "B", "C"), y = c(3, 5, 4))
  p_col <- ggplot2::ggplot(df_col, ggplot2::aes(x, y, fill = x, fill_style = x)) +
    geom_sketch_col(seed = 1L) +
    scale_fill_style_manual(values = c(A = "hachure", B = "dots", C = "solid"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p_col)))

  df_rect <- data.frame(
    xmin = c(0, 2), xmax = c(1, 3), ymin = c(0, 0), ymax = c(2, 2),
    g = c("A", "B")
  )
  p_rect <- ggplot2::ggplot(df_rect, ggplot2::aes(
    xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax, fill = g, fill_style = g
  )) +
    geom_sketch_rect(seed = 1L) +
    scale_fill_style_manual(values = c(A = "hachure", B = "cross_hatch"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p_rect)))

  df_circ <- data.frame(x = c(1, 3), y = c(1, 1), r = c(0.6, 0.6), g = c("A", "B"))
  p_circ <- ggplot2::ggplot(df_circ, ggplot2::aes(
    x, y, r = r, fill = g, fill_style = g
  )) +
    geom_sketch_circle(seed = 1L) +
    scale_fill_style_manual(values = c(A = "hachure", B = "watercolor"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p_circ)))

  # Invalid constant fill_style fails fast at construction
  expect_error(geom_sketch_col(fill_style = "bogus"), "fill_style")
  expect_error(geom_sketch_polygon(fill_style = "bogus"), "fill_style")
  expect_error(geom_sketch_circle(fill_style = "bogus"), "fill_style")
})

# ---- v2.2: Layer-2 stroke-by-stroke reveal (ggsketch.reveal) ----------------

test_that("ggsketch.reveal = 0.5 shortens strokes and NULL matches 1 bit-for-bit", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))

  grob_coords <- function(g, rev_val) {
    withr::with_options(list(ggsketch.reveal = rev_val), {
      kids <- grid::makeContent(g)$children
      unname(lapply(kids, function(ch) {
        list(
          cls = class(ch)[1L],
          x   = if (!is.null(ch$x)) as.numeric(ch$x) else NULL,
          y   = if (!is.null(ch$y)) as.numeric(ch$y) else NULL
        )
      }))
    })
  }

  total_verts <- function(coords) {
    sum(vapply(coords, function(c) {
      if (identical(c$cls, "null")) 0L else length(c$x)
    }, integer(1L)))
  }

  total_arc <- function(coords) {
    sum(vapply(coords, function(c) {
      if (length(c$x) < 2L) return(0)
      sum(sqrt(diff(c$x)^2 + diff(c$y)^2))
    }, numeric(1L)))
  }

  # SketchPathGrob
  g_path <- sketch_path_grob(
    c(0.1, 0.4, 0.7, 0.9), c(0.2, 0.8, 0.3, 0.7),
    n_passes = 2L, seed = 1L
  )
  c_null <- grob_coords(g_path, NULL)
  c_one  <- grob_coords(g_path, 1)
  c_half <- grob_coords(g_path, 0.5)
  expect_identical(c_null, c_one)
  expect_lt(total_arc(c_half), total_arc(c_one))
  expect_lte(total_verts(c_half), total_verts(c_one))
  expect_equal(total_verts(grob_coords(g_path, 0)), 0L)

  # SketchStrokeGrob
  g_stroke <- sketch_stroke_grob(
    c(0.1, 0.5, 0.9), c(0.2, 0.8, 0.4),
    width = 0.04, taper = "both", n_passes = 2L, seed = 1L
  )
  s_null <- grob_coords(g_stroke, NULL)
  s_one  <- grob_coords(g_stroke, 1)
  s_half <- grob_coords(g_stroke, 0.5)
  expect_identical(s_null, s_one)
  expect_lt(total_verts(s_half), total_verts(s_one))
  expect_equal(total_verts(grob_coords(g_stroke, 0)), 0L)

  # SketchSprayGrob
  g_spray <- sketch_spray_grob(
    c(0.1, 0.9), c(0.5, 0.5), density = 120, seed = 1L
  )
  sp_null <- grob_coords(g_spray, NULL)
  sp_one  <- grob_coords(g_spray, 1)
  sp_half <- grob_coords(g_spray, 0.5)
  expect_identical(sp_null, sp_one)
  expect_lt(total_verts(sp_half), total_verts(sp_one))

  # SketchPolygonGrob (hachure + watercolor + solid)
  g_poly <- sketch_polygon_grob(
    c(0.1, 0.9, 0.9, 0.1), c(0.1, 0.1, 0.9, 0.9),
    fill_style = "hachure", hachure_gap = 0.15,
    fill_gp = grid::gpar(col = "steelblue"),
    outline_gp = grid::gpar(col = "black"),
    seed = 1L
  )
  p_null <- grob_coords(g_poly, NULL)
  p_one  <- grob_coords(g_poly, 1)
  p_half <- grob_coords(g_poly, 0.5)
  expect_identical(p_null, p_one)
  expect_lt(total_arc(p_half), total_arc(p_one))
  expect_lt(total_verts(p_half), total_verts(p_one))

  g_poly_wc <- sketch_polygon_grob(
    c(0.1, 0.9, 0.9, 0.1), c(0.1, 0.1, 0.9, 0.9),
    fill_style = "watercolor",
    fill_gp = grid::gpar(col = "tomato"),
    outline_gp = grid::gpar(col = "black"),
    seed = 1L
  )
  expect_identical(grob_coords(g_poly_wc, NULL), grob_coords(g_poly_wc, 1))
  wc_early <- grob_coords(g_poly_wc, 0.3)  # ph$fill == 0 -> no wash polygons
  wc_full  <- grob_coords(g_poly_wc, 1)
  expect_equal(sum(vapply(wc_early, function(c) c$cls == "polygon", logical(1L))), 0L)
  expect_gte(sum(vapply(wc_full, function(c) c$cls == "polygon", logical(1L))), 6L)

  # SketchEllipseGrob
  g_ell <- sketch_ellipse_grob(
    0.5, 0.5, 0.3, 0.3,
    fill_style = "hachure",
    fill_gp = grid::gpar(col = "darkorange"),
    outline_gp = grid::gpar(col = "black"),
    seed = 1L
  )
  e_null <- grob_coords(g_ell, NULL)
  e_one  <- grob_coords(g_ell, 1)
  e_half <- grob_coords(g_ell, 0.5)
  expect_identical(e_null, e_one)
  expect_lt(total_verts(e_half), total_verts(e_one))

  # Additional Layer-2 grobs: NULL == 1 and 0.5 renders with fewer/shorter marks
  g_arr <- sketch_arrow_grob(0.1, 0.2, 0.5, 0.6, 0.9, 0.8, seed = 1L)
  expect_identical(grob_coords(g_arr, NULL), grob_coords(g_arr, 1))
  expect_lt(total_arc(grob_coords(g_arr, 0.5)), total_arc(grob_coords(g_arr, 1)))

  g_tape <- sketch_tape_grob(0.1, 0.5, 0.9, 0.5, seed = 1L)
  expect_identical(grob_coords(g_tape, NULL), grob_coords(g_tape, 1))
  expect_lt(diff(range(grob_coords(g_tape, 0.5)[[1L]]$x)),
            diff(range(grob_coords(g_tape, 1)[[1L]]$x)))

  g_eng <- sketch_engrave_grob(
    list(list(x = c(0.1, 0.9, 0.9, 0.1), y = c(0.1, 0.1, 0.9, 0.9))),
    field = function(x, y) rep(0.7, length(x)),
    seed = 1L
  )
  expect_identical(grob_coords(g_eng, NULL), grob_coords(g_eng, 1))
  expect_lt(total_arc(grob_coords(g_eng, 0.5)), total_arc(grob_coords(g_eng, 1)))

  g_wedge <- sketch_wedge_grob(0.5, 0.5, r = 0.4, start = 0, end = pi,
                               fill_style = "hachure",
                               fill_gp = grid::gpar(col = "navy"), seed = 1L)
  expect_identical(grob_coords(g_wedge, NULL), grob_coords(g_wedge, 1))
  expect_lt(total_verts(grob_coords(g_wedge, 0.5)), total_verts(grob_coords(g_wedge, 1)))

  grid::popViewport()
})

# ---- Audit regressions: tile default, parameters(), mixed order, bleed cap --

test_that("geom_sketch_tile() defaults to fill_style == 'hachure'", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  expect_identical(GeomSketchTile$default_aes$fill_style, "hachure")

  df <- data.frame(x = c(1, 2), y = c(1, 2), z = c("a", "b"))
  p  <- ggplot2::ggplot(df, ggplot2::aes(x, y, fill = z)) +
    geom_sketch_tile(seed = 1L)
  gt <- ggplot2::ggplotGrob(p)
  panel <- gt$grobs[[which(gt$layout$name == "panel")[1L]]]

  collect_poly_grobs <- function(g) {
    out <- list()
    if (inherits(g, "SketchPolygonGrob")) return(list(g))
    if (!is.null(g$children)) {
      for (ch in g$children) out <- c(out, collect_poly_grobs(ch))
    }
    if (!is.null(g$grobs)) {
      for (ch in g$grobs) out <- c(out, collect_poly_grobs(ch))
    }
    out
  }
  pgs <- collect_poly_grobs(panel)
  expect_length(pgs, 2L)
  expect_identical(vapply(pgs, function(g) g$fill_style, character(1L)),
                   c("hachure", "hachure"))
})

test_that("core filled geoms omit fill_style from parameters() and keep it mappable", {
  protos <- list(
    GeomSketchRect, GeomSketchTile, GeomSketchCol, GeomSketchChicklet,
    GeomSketchPolygon, GeomSketchRibbon, GeomSketchArea, GeomSketchDensity,
    GeomSketchViolin, GeomSketchRidgeline, GeomSketchEllipse, GeomSketchCircle
  )
  for (pr in protos) {
    expect_false("fill_style" %in% pr$parameters())
    expect_true("fill_style" %in% pr$aesthetics())
  }
  # Static fill_style routes into aes_params rather than geom_params
  lyr <- geom_sketch_col(fill_style = "watercolor")
  expect_identical(lyr$aes_params$fill_style, "watercolor")
  expect_null(lyr$geom_params$fill_style)
})

test_that("mixed fill_style preserves drawing order on col, rect, ridgeline, and circle", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())

  collect_fill_styles <- function(p, cls = "SketchPolygonGrob") {
    gt <- ggplot2::ggplotGrob(p)
    panel <- gt$grobs[[which(gt$layout$name == "panel")[1L]]]
    walk <- function(g) {
      if (inherits(g, cls)) return(g$fill_style)
      out <- character(0)
      if (!is.null(g$children)) {
        for (ch in g$children) out <- c(out, walk(ch))
      }
      if (!is.null(g$grobs)) {
        for (ch in g$grobs) out <- c(out, walk(ch))
      }
      out
    }
    walk(panel)
  }

  # Overlapping geom_sketch_col: hachure first, then two overlapping watercolors
  df_col <- data.frame(
    x = c(1, 1.2, 1.4),
    y = c(4, 3, 2),
    g = factor(c("A", "B", "C"), levels = c("A", "B", "C"))
  )
  p_col <- ggplot2::ggplot(df_col, ggplot2::aes(x, y, fill = g, fill_style = g)) +
    geom_sketch_col(position = "identity", width = 0.8, seed = 1L) +
    scale_fill_style_manual(values = c(A = "hachure", B = "watercolor", C = "watercolor"))
  expect_identical(collect_fill_styles(p_col),
                   c("hachure", "watercolor", "watercolor"))

  # Overlapping geom_sketch_rect: hachure first, then two overlapping watercolors
  df_rect <- data.frame(
    xmin = c(0, 0.5, 1.0), xmax = c(2, 2.5, 3.0),
    ymin = c(0, 0.5, 1.0), ymax = c(2, 2.5, 3.0),
    g = factor(c("A", "B", "C"), levels = c("A", "B", "C"))
  )
  p_rect <- ggplot2::ggplot(df_rect, ggplot2::aes(
    xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax, fill = g, fill_style = g
  )) +
    geom_sketch_rect(seed = 1L) +
    scale_fill_style_manual(values = c(A = "hachure", B = "watercolor", C = "watercolor"))
  expect_identical(collect_fill_styles(p_rect),
                   c("hachure", "watercolor", "watercolor"))

  # Overlapping geom_sketch_ridgeline: backmost ridge (highest y = "high") is
  # hachure, nearer two ridges are watercolor -> must stay back-to-front!
  df_ridge <- data.frame(
    x = c(seq(0, 4, length.out = 30L),
          seq(0.5, 4.5, length.out = 30L),
          seq(1, 5, length.out = 30L)),
    g = factor(rep(c("low", "mid", "high"), each = 30L),
               levels = c("low", "mid", "high"))
  )
  p_ridge <- ggplot2::ggplot(df_ridge, ggplot2::aes(x, g, fill = g, fill_style = g)) +
    geom_sketch_ridgeline(scale = 2.0, seed = 1L) +
    scale_fill_style_manual(values = c(high = "hachure", mid = "watercolor", low = "watercolor"))
  expect_identical(collect_fill_styles(p_ridge),
                   c("hachure", "watercolor", "watercolor"))

  # Overlapping geom_sketch_circle: interleaved styles keep data order
  df_circ <- data.frame(
    x = c(1, 1.4, 1.8), y = c(1, 1, 1), r = c(0.6, 0.6, 0.6),
    g = factor(c("A", "B", "C"), levels = c("A", "B", "C"))
  )
  p_circ <- ggplot2::ggplot(df_circ, ggplot2::aes(x, y, r = r, fill = g, fill_style = g)) +
    geom_sketch_circle(seed = 1L) +
    scale_fill_style_manual(values = c(A = "hachure", B = "watercolor", C = "hachure"))
  expect_identical(collect_fill_styles(p_circ, cls = "SketchEllipseGrob"),
                   c("hachure", "watercolor", "hachure"))
})

test_that("wash_bleed sweep-line cap stays fast on 200 overlapping watercolor rects", {
  skip_on_cran()
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())

  n <- 200L
  df <- data.frame(
    xmin = seq(0, 1, length.out = n),
    xmax = seq(0.8, 1.8, length.out = n),
    ymin = seq(0, 1, length.out = n),
    ymax = seq(0.8, 1.8, length.out = n),
    col  = rep(c("#E57373", "#64B5F6", "#81C784", "#FFD54F"), length.out = n)
  )
  p <- ggplot2::ggplot(df, ggplot2::aes(
    xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax, fill = col
  )) +
    ggplot2::scale_fill_identity() +
    geom_sketch_rect(fill_style = "watercolor", seed = 1L)

  t_elap <- system.time({
    gt <- ggplot2::ggplotGrob(p)
    grid::grid.newpage()
    grid::grid.draw(gt)
  })[["elapsed"]]
  # Guard against catastrophic O(n^2) blowup while tolerating shared CI VM jitter
  expect_lt(t_elap, 15)

  # Confirm ggsketch.max_bleed_pairs option is honoured on polygon and ellipse grobs
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))
  on.exit(grid::popViewport(), add = TRUE, after = FALSE)

  # 6 mutually overlapping squares -> 15 overlapping pairs
  k <- 6L
  xs <- unlist(lapply(seq_len(k), function(i) c(0.1, 0.7, 0.7, 0.1) + i * 0.02))
  ys <- unlist(lapply(seq_len(k), function(i) c(0.1, 0.1, 0.7, 0.7) + i * 0.02))
  g_poly <- sketch_polygon_grob(
    x = xs, y = ys, id = rep(seq_len(k), each = 4L),
    fill_style = "watercolor",
    fill_gp = grid::gpar(col = rep(c("red", "blue"), length.out = k)),
    outline_gp = grid::gpar(col = NA), seed = 1L
  )
  count_circles <- function(g, cap) {
    withr::with_options(list(ggsketch.wash_bleed = TRUE,
                             ggsketch.max_bleed_pairs = cap), {
      kids <- grid::makeContent(g)$children
      sum(vapply(kids, function(z) inherits(z, "circle"), logical(1L)))
    })
  }
  c_zero <- count_circles(g_poly, 0L)
  c_two  <- count_circles(g_poly, 2L)
  c_all  <- count_circles(g_poly, 200L)
  expect_equal(c_two - c_zero, 2L)
  expect_gt(c_all, c_two)

  g_ell <- sketch_ellipse_grob(
    x = 0.4 + seq_len(k) * 0.02, y = rep(0.5, k),
    rx = rep(0.25, k), ry = rep(0.25, k),
    fill_style = "watercolor",
    fill_gp = grid::gpar(col = rep(c("red", "blue"), length.out = k)),
    outline_gp = grid::gpar(col = NA), seed = 1L
  )
  e_zero <- count_circles(g_ell, 0L)
  e_two  <- count_circles(g_ell, 2L)
  e_all  <- count_circles(g_ell, 200L)
  expect_equal(e_two - e_zero, 2L)
  expect_gt(e_all, e_two)
})

test_that("arrowhead_grobs defers rendering during early reveal phases", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))
  on.exit(grid::popViewport(), add = TRUE, after = FALSE)

  g_ah <- sketch_arrowhead_grob(
    0.1, 0.2, 0.5, 0.6, 0.9, 0.8,
    gp = grid::gpar(col = "black"), seed = 1L
  )
  # Early reveal (ph$outline = 0.2 / 0.55 = 0.36 < 0.85) -> suppressed to nullGrob
  kids_early <- withr::with_options(list(ggsketch.reveal = 0.2), {
    grid::makeContent(g_ah)$children
  })
  expect_true(all(vapply(kids_early, function(z) inherits(z, "null"), logical(1L))))

  # Late reveal (ph$outline = 0.5 / 0.55 = 0.91 >= 0.85) -> arrowhead drawn
  kids_late <- withr::with_options(list(ggsketch.reveal = 0.5), {
    grid::makeContent(g_ah)$children
  })
  expect_true(any(vapply(kids_late, function(z) inherits(z, "polyline"), logical(1L))))

  # Unset reveal (NULL) -> arrowhead drawn
  kids_full <- withr::with_options(list(ggsketch.reveal = NULL), {
    grid::makeContent(g_ah)$children
  })
  expect_true(any(vapply(kids_full, function(z) inherits(z, "polyline"), logical(1L))))
})

test_that("ggsketch.max_bleed_pairs samples across the full x-span rather than left-only", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(6, "in"),
                                    height = grid::unit(4, "in")))
  on.exit(grid::popViewport(), add = TRUE, after = FALSE)

  # 12 overlapping ellipses spanning x from 0.1 to 0.9
  k <- 12L
  cx <- seq(0.1, 0.9, length.out = k)
  g <- sketch_ellipse_grob(
    x = cx, y = rep(0.5, k), rx = rep(0.09, k), ry = rep(0.12, k),
    fill_style = "watercolor",
    fill_gp = grid::gpar(col = rep(c("#E74C3C", "#2E86C1"), length.out = k)),
    outline_gp = grid::gpar(col = NA), seed = 1L
  )

  # Baseline circle grobs without bleed (granulation specks only)
  no_bleed <- withr::with_options(list(ggsketch.max_bleed_pairs = 0L), {
    grid::makeContent(g)$children
  })
  with_cap <- withr::with_options(list(ggsketch.max_bleed_pairs = 4L), {
    grid::makeContent(g)$children
  })
  # Added bleed circleGrobs are appended at the tail
  extra <- with_cap[seq.int(length(no_bleed) + 1L, length(with_cap))]
  expect_gte(length(extra), 2L)
  mean_xs <- vapply(extra, function(ch) mean(as.numeric(ch$x)), numeric(1L))
  # Spans both left (< 2.5 in) and right (> 3.5 in) halves of the 6-in viewport
  expect_true(any(mean_xs < 2.5))
  expect_true(any(mean_xs > 3.5))
})
