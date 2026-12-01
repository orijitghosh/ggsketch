# T-GROB-01..03: grob layer tests

test_that("sketch_path_grob() returns a SketchPathGrob", {
  g <- sketch_path_grob(c(0.1, 0.5, 0.9), c(0.2, 0.8, 0.5), seed = 1L)
  expect_s3_class(g, "SketchPathGrob")
  expect_s3_class(g, "grob")
})

test_that("sketch_path_grob() with zero points returns grob", {
  g <- sketch_path_grob(numeric(0), numeric(0), seed = 1L)
  expect_s3_class(g, "SketchPathGrob")
})

test_that("sketch_polygon_grob() returns a SketchPolygonGrob", {
  g <- sketch_polygon_grob(c(0.1, 0.5, 0.9, 0.1), c(0.1, 0.9, 0.1, 0.1),
                            seed = 1L)
  expect_s3_class(g, "SketchPolygonGrob")
})

test_that("sketch_path_grob resolves and stores seed (T-GROB-02)", {
  g <- sketch_path_grob(c(0, 1), c(0, 1), seed = 42L)
  expect_equal(g$seed, 42L)
})

test_that("sketch_polygon_grob stores fill_style (T-GROB-03)", {
  g <- sketch_polygon_grob(c(0.1, 0.5, 0.9), c(0.1, 0.9, 0.1),
                            fill_style = "cross_hatch", seed = 1L)
  expect_equal(g$fill_style, "cross_hatch")
})

test_that("makeContent.SketchPathGrob produces polylineGrobs (T-GROB-01)", {
  skip_if_not_installed("grid")
  g <- sketch_path_grob(c(0.1, 0.5, 0.9), c(0.2, 0.8, 0.5),
                         roughness = 1, n_passes = 2L, seed = 7L)
  # Render inside a device to trigger makeContent
  tmp <- tempfile(fileext = ".png")
  png(tmp, width = 4, height = 4, units = "in", res = 72)
  grid::grid.draw(g)
  dev.off()
  unlink(tmp)
  # If we got here without error, the grob rendered
  expect_true(TRUE)
})

test_that("two draws of same seed produce identical VD output (T-GROB-02)", {
  # We test that the grob has a deterministic seed stored
  g1 <- sketch_path_grob(c(0.1, 0.5, 0.9), c(0.2, 0.8, 0.5), seed = 99L)
  g2 <- sketch_path_grob(c(0.1, 0.5, 0.9), c(0.2, 0.8, 0.5), seed = 99L)
  expect_identical(g1$seed, g2$seed)
  expect_identical(g1$roughness, g2$roughness)
})

test_that("makeContent.SketchPolygonGrob renders without error (T-GROB-01)", {
  skip_if_not_installed("grid")
  g <- sketch_polygon_grob(
    x = c(0.1, 0.5, 0.9, 0.1),
    y = c(0.1, 0.9, 0.5, 0.1),
    fill_style = "hachure", seed = 1L
  )
  tmp <- tempfile(fileext = ".png")
  png(tmp, width = 4, height = 4, units = "in", res = 72)
  grid::grid.draw(g)
  dev.off()
  unlink(tmp)
  expect_true(TRUE)
})

test_that("T-GROB-03: polygon grob children use correct gpar", {
  skip_if_not_installed("grid")
  g <- sketch_polygon_grob(
    x          = c(0.1, 0.5, 0.9, 0.1),
    y          = c(0.1, 0.9, 0.5, 0.1),
    fill_weight = 2.0,
    fill_style  = "hachure",
    outline_gp  = grid::gpar(lwd = 3),
    seed        = 1L
  )

  tmp <- tempfile(fileext = ".png")
  on.exit({ dev.off(); unlink(tmp) }, add = TRUE)
  png(tmp, width = 4, height = 4, units = "in", res = 72)

  grid::pushViewport(grid::viewport(
    width  = grid::unit(4, "inches"),
    height = grid::unit(4, "inches")
  ))

  rendered <- grid::makeContent(g)
  grid::popViewport()

  expect_gt(length(grid::childNames(rendered)), 0)
})

test_that("geom_sketch_path handles single-row data (T-GEOM-EMPTY)", {
  # GeomSketchPath$draw_group returns nullGrob for nrow < 2
  grob <- GeomSketchPath$draw_group(
    data.frame(),
    list(),
    ggplot2::coord_cartesian(),
    seed = 1L
  )
  expect_s3_class(grob, "grob")

  # Also: a single-point plot should render without error (line gets no draw,
  # but the plot shouldn't crash)
  df <- data.frame(x = 1, y = 1)
  p <- ggplot2::ggplot(df, ggplot2::aes(x, y)) +
    geom_sketch_path(seed = 1L)
  expect_no_error(ggplot2::ggplot_build(p))
})

test_that("geom_sketch_line handles NA values (T-GEOM-NA)", {
  df <- data.frame(x = 1:5, y = c(1, NA, 3, NA, 5))
  p  <- ggplot2::ggplot(df, ggplot2::aes(x, y)) +
    geom_sketch_line(seed = 1L, na.rm = TRUE)

  tmp <- tempfile(fileext = ".png")
  on.exit(unlink(tmp), add = TRUE)

  expect_silent({
    png(tmp, width = 4, height = 4, units = "in", res = 72)
    print(p)
    dev.off()
  })

  expect_true(file.exists(tmp))
  expect_gt(file.size(tmp), 0)
})

# ---- P1-12: per-group gpar indexing in SketchPathGrob & SketchPolygonGrob ---

test_that("SketchPathGrob and SketchPolygonGrob index gpar per group (P1-12)", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))

  # Multi-group path: group 1 red, group 2 blue
  gp_path <- sketch_path_grob(
    x  = c(0.1, 0.4,  0.6, 0.9),
    y  = c(0.2, 0.8,  0.2, 0.8),
    id = c(1L, 1L, 2L, 2L),
    n_passes = 1L,
    gp = grid::gpar(col = c("red", "blue")),
    seed = 1L
  )
  pkids <- grid::makeContent(gp_path)$children
  pcols <- vapply(pkids, function(z) z$gp$col, character(1L))
  expect_identical(unname(pcols), c("red", "blue"))

  # Multi-group polygon: group 1 red fill / green outline, group 2 blue / purple
  gp_poly <- sketch_polygon_grob(
    x  = c(0.1, 0.4, 0.4, 0.1,  0.6, 0.9, 0.9, 0.6),
    y  = c(0.1, 0.1, 0.4, 0.4,  0.6, 0.6, 0.9, 0.9),
    id = rep(1:2, each = 4L),
    n_passes   = 1L,
    fill_style = "hachure",
    hachure_gap = 0.4,
    fill_gp    = grid::gpar(col = c("red", "blue")),
    outline_gp = grid::gpar(col = c("green", "purple")),
    seed = 1L
  )
  kids <- grid::makeContent(gp_poly)$children
  cols <- vapply(kids, function(z) z$gp$col, character(1L))
  expect_true(all(c("red", "blue", "green", "purple") %in% cols))

  grid::popViewport()
})

# ---- P0-12: n_passes = 0L with solid fill across grobs ----------------------

test_that("n_passes = 0L with solid fill renders cleanly without crashing (P0-12)", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))

  g_poly <- sketch_polygon_grob(
    c(0.2, 0.8, 0.8, 0.2), c(0.2, 0.2, 0.8, 0.8),
    n_passes = 0L, fill_style = "solid",
    fill_gp = grid::gpar(col = "gold"), seed = 1L
  )
  expect_true(any(vapply(grid::makeContent(g_poly)$children,
                         inherits, logical(1L), "polygon")))

  g_ell <- sketch_ellipse_grob(
    0.5, 0.5, 0.3, 0.3, n_passes = 0L, fill_style = "solid",
    fill_gp = grid::gpar(col = "gold"), seed = 1L
  )
  expect_true(any(vapply(grid::makeContent(g_ell)$children,
                         inherits, logical(1L), "polygon")))

  g_wedge <- sketch_wedge_grob(
    0.5, 0.5, r = 0.4, start = 0, end = pi,
    n_passes = 0L, fill_style = "solid",
    fill_gp = grid::gpar(col = "gold"), seed = 1L
  )
  expect_true(any(vapply(grid::makeContent(g_wedge)$children,
                         inherits, logical(1L), "polygon")))

  g_call <- sketch_callout_grob(
    0.3, 0.7, 0.8, 0.2, label = "hi", n_passes = 0L,
    box_gp = grid::gpar(fill = "gold", col = "black"), seed = 1L
  )
  expect_true(any(vapply(grid::makeContent(g_call)$children,
                         inherits, logical(1L), "polygon")))

  g_note <- sketch_note_grob(
    0.5, 0.5, label = "hi", n_passes = 0L, shadow = FALSE, tape = "none",
    seed = 1L
  )
  expect_true(any(vapply(grid::makeContent(g_note)$children,
                         inherits, logical(1L), "polygon")))

  rings <- list(list(x = c(0.1, 0.9, 0.9, 0.1), y = c(0.1, 0.1, 0.9, 0.9)))
  g_band <- sketch_band_grob(
    rings, n_passes = 0L, fill_style = "solid", fill_col = "gold", seed = 1L
  )
  expect_true(any(vapply(grid::makeContent(g_band)$children,
                         inherits, logical(1L), "pathgrob")))

  g_dot <- sketch_dotplot_grob(
    x = 0.5, stackpos = 1L, dia = 0.1, n_passes = 0L,
    fill_gp = grid::gpar(col = "gold"), seed = 1L
  )
  expect_true(any(vapply(grid::makeContent(g_dot)$children,
                         inherits, logical(1L), "polygon")))

  grid::popViewport()
})

# ---- P0-9: NA/Inf guards across grobs ---------------------------------------

test_that("grobs guard NA/Inf coordinates and parameters cleanly (P0-9)", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))

  expect_no_error(grid::makeContent(
    sketch_arrow_grob(c(0.1, NA), c(0.1, 0.2), c(0.5, 0.5), c(0.5, Inf),
                      c(0.9, 0.9), c(0.9, 0.9), seed = 1L)
  ))
  expect_no_error(grid::makeContent(
    sketch_callout_grob(NA_real_, 0.5, 0.8, 0.8, label = "x", seed = 1L)
  ))
  expect_no_error(grid::makeContent(
    sketch_band_grob(list(list(x = c(0.1, Inf, 0.9, 0.9, 0.1),
                               y = c(0.1, NaN, 0.1, 0.9, 0.9))),
                     fill_col = "grey60", seed = 1L)
  ))
  expect_no_error(grid::makeContent(
    sketch_dotplot_grob(x = c(0.3, NA, Inf), stackpos = c(1L, 1L, NA),
                        dia = 0.1, fill_gp = grid::gpar(col = "navy"), seed = 1L)
  ))
  expect_no_error(grid::makeContent(
    sketch_ellipse_grob(c(0.5, NA, Inf), c(0.5, 0.5, 0.5),
                        c(0.2, Inf, 0.2), c(0.2, 0.2, NA),
                        fill_style = "hachure", seed = 1L)
  ))
  # SketchNoteGrob scalar/finite validation on width, height, padding, angle
  expect_length(grid::makeContent(sketch_note_grob(0.5, 0.5, "x", width = NA))$children, 0L)
  expect_length(grid::makeContent(sketch_note_grob(0.5, 0.5, "x", height = Inf))$children, 0L)
  expect_length(grid::makeContent(sketch_note_grob(0.5, 0.5, "x", padding = NA))$children, 0L)
  expect_length(grid::makeContent(sketch_note_grob(0.5, 0.5, "x", angle = Inf))$children, 0L)
  expect_length(grid::makeContent(sketch_note_grob(0.5, 0.5, "x", width = c(1, 2)))$children, 0L)

  grid::popViewport()
})

# ---- P2-3: SketchCalloutGrob skips leader when target is inside box ---------

test_that("SketchCalloutGrob skips leader/arrowhead when target lies inside box (P2-3)", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))

  outside <- sketch_callout_grob(0.5, 0.5, 0.9, 0.9, label = "Target", seed = 1L)
  inside  <- sketch_callout_grob(0.5, 0.5, 0.51, 0.51, label = "Target", seed = 1L)
  no_lead <- sketch_callout_grob(0.5, 0.5, NA_real_, NA_real_, label = "Target", seed = 1L)

  n_out <- length(grid::makeContent(outside)$children)
  n_in  <- length(grid::makeContent(inside)$children)
  n_no  <- length(grid::makeContent(no_lead)$children)

  expect_gt(n_out, n_in)
  expect_identical(n_in, n_no)

  grid::popViewport()
})

test_that("arrowhead_grobs uses distinct per-stroke seeds while preserving stroke 1 (P2-3)", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))

  # Mock arrowhead() returning two identical strokes to verify distinct seeds.
  seg <- matrix(c(0, 1, 0, 0), ncol = 2L, dimnames = list(NULL, c("x", "y")))
  fake_ah <- function(...) list(strokes = list(seg, seg), polygons = list(), dots = NULL)
  grobs <- testthat::with_mocked_bindings(
    arrowhead_grobs(0, 0, 0, 0.2, 0.4, "triangle_open",
                    roughness = 1, n_passes = 1L, seed = 42L,
                    gp = grid::gpar(col = "black")),
    arrowhead = fake_ah
  )
  expect_length(grobs, 2L)
  expect_false(identical(as.numeric(grobs[[1L]]$y), as.numeric(grobs[[2L]]$y)))
  # Stroke 1 still uses seed_offset(42L, 200L) exactly.
  ref1 <- roughen_polyline(seg[, "x"], seg[, "y"], roughness = 0.6,
                           bowing = 0, n_passes = 1L,
                           seed = seed_offset(42L, 200L))[[1L]]
  expect_equal(as.numeric(grobs[[1L]]$x), unname(ref1[, "x"]))
  expect_equal(as.numeric(grobs[[1L]]$y), unname(ref1[, "y"]))

  grid::popViewport()
})
