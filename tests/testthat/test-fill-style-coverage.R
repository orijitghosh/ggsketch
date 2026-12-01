# P3-T3: Fill-style coverage snapshots (AC-1 / T-LOOK-01)
# Tests each fill style on a fixed unit square polygon at Layer 1.

test_that("hachure fill produces non-empty output on a unit square", {
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  result <- sketch_fill(px, py,
    fill_style = "hachure", hachure_gap = 0.1,
    hachure_angle = 45, seed = 1L
  )
  expect_true(is.list(result))
  expect_gt(length(result), 0)
  for (seg in result) {
    expect_true(is.matrix(seg))
    expect_equal(ncol(seg), 2L)
    expect_true(all(c("x", "y") %in% colnames(seg)))
  }
})

test_that("cross_hatch fill produces output with two angle sets", {
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  hach <- sketch_fill(px, py,
    fill_style = "hachure", hachure_gap = 0.1,
    hachure_angle = 45, seed = 1L
  )
  cross <- sketch_fill(px, py,
    fill_style = "cross_hatch", hachure_gap = 0.1,
    hachure_angle = 45, seed = 1L
  )
  expect_gt(length(cross), length(hach))
})

test_that("stipple scatters interior dots, all inside the polygon", {
  px <- c(0, 1, 1, 0); py <- c(0, 0, 1, 1)
  res <- sketch_fill(px, py, fill_style = "stipple", hachure_gap = 0.08,
                     seed = 1L)
  expect_gt(length(res), 20L)
  # each dot is a small closed ring; its centroid lies inside the square
  # (allow a few edge dots whose roughened ring drifts a hair past the border)
  cents <- t(vapply(res, function(m) colMeans(m[, c("x", "y")]), numeric(2L)))
  expect_gt(mean(point_in_polygon(cents[, 1L], cents[, 2L], px, py)), 0.95)
  # denser gap => more dots
  dense <- sketch_fill(px, py, fill_style = "stipple", hachure_gap = 0.04,
                       seed = 1L)
  expect_gt(length(dense), length(res))
})

test_that("pencil_shade lays trimmed strokes plus a cross set", {
  px <- c(0, 1, 1, 0); py <- c(0, 0, 1, 1)
  base <- sketch_fill(px, py, fill_style = "hachure", hachure_gap = 0.1,
                      hachure_angle = 45, seed = 1L)
  pen  <- sketch_fill(px, py, fill_style = "pencil_shade", hachure_gap = 0.1,
                      hachure_angle = 45, seed = 1L)
  expect_true(is.list(pen))
  expect_gt(length(pen), length(base))           # base + cross strokes
  for (seg in pen) expect_true(all(is.finite(seg)))
})

test_that("stipple and pencil_shade work on multi-ring regions", {
  outer <- list(x = c(0, 6, 6, 0), y = c(0, 0, 6, 6))
  hole  <- list(x = c(2, 4, 4, 2), y = c(2, 2, 4, 4))
  st <- sketch_fill_multi(list(outer, hole), fill_style = "stipple",
                          hachure_gap = 0.3, seed = 1L)
  cents <- t(vapply(st, function(m) colMeans(m[, c("x", "y")]), numeric(2L)))
  in_hole <- point_in_polygon(cents[, 1L], cents[, 2L], hole$x, hole$y)
  expect_lt(mean(in_hole), 0.02)                 # dots (centres) avoid the hole
  pen <- sketch_fill_multi(list(outer, hole), fill_style = "pencil_shade",
                           hachure_gap = 0.5, seed = 1L)
  expect_gt(length(pen), 0L)
})

test_that("the new styles are accepted by check_fill_style", {
  expect_silent(check_fill_style("stipple"))
  expect_silent(check_fill_style("pencil_shade"))
})

test_that("check_fill_style rejects anything but one known style", {
  style <- "crosshatch"
  expect_error(check_fill_style(style), "style.*must be one of")
  expect_error(check_fill_style(c("hachure", "dots")), "must be one of")
  expect_error(check_fill_style(NA), "must be one of")
  expect_error(check_fill_style(1), "must be one of")
})

test_that("zigzag fill produces output with connectors", {
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  result <- sketch_fill(px, py,
    fill_style = "zigzag", hachure_gap = 0.1,
    hachure_angle = 45, seed = 1L
  )
  expect_true(is.list(result))
  expect_gt(length(result), 0)
})

test_that("zigzag_line fill produces a continuous zigzag path", {
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  result <- sketch_fill(px, py,
    fill_style = "zigzag_line", hachure_gap = 0.1,
    hachure_angle = 45, seed = 1L
  )
  expect_true(is.list(result))
  expect_gt(length(result), 0)
})

test_that("scribble fill produces a continuous winding stroke", {
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  result <- sketch_fill(px, py,
    fill_style = "scribble", hachure_gap = 0.1,
    hachure_angle = 45, roughness = 0.6, seed = 1L
  )
  expect_true(is.list(result))
  expect_gt(length(result), 0)
  for (seg in result) {
    expect_true(is.matrix(seg))
    expect_equal(ncol(seg), 2L)
  }
})

test_that("scribble fill is deterministic", {
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  r1 <- sketch_fill(px, py, fill_style = "scribble", seed = 7L)
  r2 <- sketch_fill(px, py, fill_style = "scribble", seed = 7L)
  expect_identical(r1, r2)
})

test_that("dots fill produces small ellipse segments", {
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  result <- sketch_fill(px, py,
    fill_style = "dots", hachure_gap = 0.1,
    hachure_angle = 45, seed = 1L
  )
  expect_true(is.list(result))
  expect_gt(length(result), 0)
  # Each dot is a rough ellipse matrix
  for (seg in result) {
    expect_true(is.matrix(seg))
    expect_equal(ncol(seg), 2L)
  }
})

test_that("dashed fill produces alternating dash segments", {
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  result <- sketch_fill(px, py,
    fill_style = "dashed", hachure_gap = 0.1,
    hachure_angle = 45, seed = 1L
  )
  expect_true(is.list(result))
  expect_gt(length(result), 0)
})

test_that("solid fill returns NULL (handled by polygon fill colour)", {
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  result <- sketch_fill(px, py,
    fill_style = "solid", hachure_gap = 0.1,
    hachure_angle = 45, seed = 1L
  )
  expect_null(result)
})

test_that("invalid fill_style raises an error", {
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  expect_error(
    sketch_fill(px, py, fill_style = "not_a_style", seed = 1L),
    "fill_style"
  )
})

test_that("hachure fill is deterministic (AC-4)", {
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  r1 <- sketch_fill(px, py,
    fill_style = "hachure", hachure_gap = 0.1,
    hachure_angle = 45, seed = 42L
  )
  r2 <- sketch_fill(px, py,
    fill_style = "hachure", hachure_gap = 0.1,
    hachure_angle = 45, seed = 42L
  )
  expect_identical(r1, r2)
})

test_that("different seeds produce different fill output", {
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  r1 <- sketch_fill(px, py,
    fill_style = "hachure", hachure_gap = 0.1,
    hachure_angle = 45, roughness = 1, seed = 1L
  )
  r2 <- sketch_fill(px, py,
    fill_style = "hachure", hachure_gap = 0.1,
    hachure_angle = 45, roughness = 1, seed = 999L
  )
  # At least one segment should differ
  differ <- !identical(r1, r2)
  expect_true(differ)
})

test_that("hachure geometry snapshot (T-CORE-04)", {
  skip_on_cran()
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  result <- sketch_fill(px, py,
    fill_style = "hachure", hachure_gap = 0.1,
    hachure_angle = 45, roughness = 0.5, bowing = 0, seed = 1L
  )
  expect_snapshot_geometry(result)
})

test_that("cross_hatch geometry snapshot (P3-T3)", {
  skip_on_cran()
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  result <- sketch_fill(px, py,
    fill_style = "cross_hatch", hachure_gap = 0.1,
    hachure_angle = 45, roughness = 0.5, bowing = 0, seed = 1L
  )
  expect_snapshot_geometry(result)
})

test_that("zigzag geometry snapshot (P3-T3)", {
  skip_on_cran()
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  result <- sketch_fill(px, py,
    fill_style = "zigzag", hachure_gap = 0.1,
    hachure_angle = 45, roughness = 0.5, bowing = 0, seed = 1L
  )
  expect_snapshot_geometry(result)
})

test_that("zigzag_line geometry snapshot (P3-T3)", {
  skip_on_cran()
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  result <- sketch_fill(px, py,
    fill_style = "zigzag_line", hachure_gap = 0.1,
    hachure_angle = 45, roughness = 0.5, bowing = 0, seed = 1L
  )
  expect_snapshot_geometry(result)
})

test_that("dots geometry snapshot (P3-T3)", {
  skip_on_cran()
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  result <- sketch_fill(px, py,
    fill_style = "dots", hachure_gap = 0.1,
    hachure_angle = 45, roughness = 0.5, seed = 1L
  )
  expect_snapshot_geometry(result)
})

test_that("dashed geometry snapshot (P3-T3)", {
  skip_on_cran()
  px <- c(0, 1, 1, 0)
  py <- c(0, 0, 1, 1)
  result <- sketch_fill(px, py,
    fill_style = "dashed", hachure_gap = 0.1,
    hachure_angle = 45, roughness = 0.5, bowing = 0, seed = 1L
  )
  expect_snapshot_geometry(result)
})

test_that("all fill styles render via sketch_polygon_grob (T-LOOK-01)", {
  skip_if_not_installed("grid")
  styles <- c("hachure", "cross_hatch", "zigzag", "zigzag_line",
               "scribble", "dots", "dashed", "solid")
  for (style in styles) {
    g <- sketch_polygon_grob(
      x = c(0.1, 0.9, 0.9, 0.1),
      y = c(0.1, 0.1, 0.9, 0.9),
      fill_style = style, seed = 1L
    )
    tmp <- tempfile(fileext = ".png")
    png(tmp, width = 4, height = 4, units = "in", res = 72)
    grid::grid.draw(g)
    dev.off()
    expect_gt(file.size(tmp), 0, label = paste("fill_style:", style))
    unlink(tmp)
  }
})

# ---- T1-1: sketch_fill_multi() full parity across all stroked styles --------

test_that("sketch_fill_multi supports all 9 stroked styles without degrading to hachure", {
  outer <- list(x = c(0, 6, 6, 0), y = c(0, 0, 6, 6))
  hole  <- list(x = c(2, 4, 4, 2), y = c(2, 2, 4, 4))
  rings <- list(outer, hole)

  hach <- sketch_fill_multi(rings, fill_style = "hachure",
                            hachure_gap = 0.4, hachure_angle = 0, seed = 1L)
  expect_gt(length(hach), 0L)

  styles <- c("cross_hatch", "zigzag", "zigzag_line", "scribble",
              "dots", "dashed", "stipple", "pencil_shade")
  for (st in styles) {
    res <- sketch_fill_multi(rings, fill_style = st,
                             hachure_gap = 0.4, hachure_angle = 0, seed = 1L)
    expect_type(res, "list")
    expect_gt(length(res), 0L, label = st)
    expect_false(identical(res, hach), label = paste(st, "distinct from hachure"))
    for (m in res) {
      expect_true(is.matrix(m) && ncol(m) == 2L && all(is.finite(m)), label = st)
    }
  }

  # solid returns NULL; watercolor returns empty list (no silent fallback)
  expect_null(sketch_fill_multi(rings, fill_style = "solid", seed = 1L))
  expect_identical(sketch_fill_multi(rings, fill_style = "watercolor", seed = 1L),
                   list())
  expect_identical(sketch_fill(outer$x, outer$y, fill_style = "watercolor", seed = 1L),
                   list())
})

test_that("sketch_fill_multi keeps holes empty for zigzag, zigzag_line, scribble, dots, dashed", {
  outer <- list(x = c(0, 6, 6, 0), y = c(0, 0, 6, 6))
  hole  <- list(x = c(2, 4, 4, 2), y = c(2, 2, 4, 4))
  # Inner core of the hole (away from boundary jitter/overshoot)
  core_hole <- list(x = c(2.4, 3.6, 3.6, 2.4), y = c(2.4, 2.4, 3.6, 3.6))
  rings <- list(outer, hole)

  # zigzag: more segments than hachure (includes hole-safe connectors)
  hach <- sketch_fill_multi(rings, "hachure", hachure_gap = 0.5,
                            hachure_angle = 0, roughness = 0, seed = 1L)
  zz   <- sketch_fill_multi(rings, "zigzag", hachure_gap = 0.5,
                            hachure_angle = 0, roughness = 0, seed = 1L)
  expect_gt(length(zz), length(hach))
  for (s in zz) {
    ts <- seq(0.1, 0.9, length.out = 5L)
    mx <- s[1L, "x"] + ts * (s[nrow(s), "x"] - s[1L, "x"])
    my <- s[1L, "y"] + ts * (s[nrow(s), "y"] - s[1L, "y"])
    expect_false(any(point_in_polygon(mx, my, hole$x, hole$y)))
  }

  # zigzag_line: multiple chains split around the hole, no segment enters hole interior
  inner_hole <- list(x = c(2.01, 3.99, 3.99, 2.01), y = c(2.01, 2.01, 3.99, 3.99))
  zzl <- sketch_fill_multi(rings, "zigzag_line", hachure_gap = 0.5,
                           hachure_angle = 0, roughness = 0, seed = 1L)
  expect_gt(length(zzl), 1L)
  for (m in zzl) {
    if (nrow(m) >= 2L) {
      mx <- (m[-nrow(m), "x"] + m[-1L, "x"]) / 2
      my <- (m[-nrow(m), "y"] + m[-1L, "y"]) / 2
      expect_false(any(point_in_polygon(mx, my, inner_hole$x, inner_hole$y)))
    }
  }

  # scribble: chains do not cross the core of the hole, and are deterministic
  sc1 <- sketch_fill_multi(rings, "scribble", hachure_gap = 0.5,
                           hachure_angle = 0, roughness = 0.6, seed = 7L)
  sc2 <- sketch_fill_multi(rings, "scribble", hachure_gap = 0.5,
                           hachure_angle = 0, roughness = 0.6, seed = 7L)
  expect_identical(sc1, sc2)
  expect_gt(length(sc1), 1L)
  for (m in sc1) {
    expect_false(any(point_in_polygon(m[, "x"], m[, "y"],
                                      core_hole$x, core_hole$y)))
  }

  # dots: centroids avoid the hole
  dt <- sketch_fill_multi(rings, "dots", hachure_gap = 0.5,
                          hachure_angle = 0, roughness = 0.5, seed = 1L)
  cents <- t(vapply(dt, function(m) colMeans(m[, c("x", "y")]), numeric(2L)))
  expect_false(any(point_in_polygon(cents[, 1L], cents[, 2L],
                                    core_hole$x, core_hole$y)))

  # dashed: dash midpoints avoid the hole
  ds <- sketch_fill_multi(rings, "dashed", hachure_gap = 0.5,
                          hachure_angle = 0, roughness = 0, seed = 1L)
  expect_gt(length(ds), length(hach))
  for (s in ds) {
    mx <- (s[1L, "x"] + s[nrow(s), "x"]) / 2
    my <- (s[1L, "y"] + s[nrow(s), "y"]) / 2
    expect_false(point_in_polygon(mx, my, hole$x, hole$y))
  }
})

test_that("sketch_band_grob renders all newly supported multi-ring fill styles", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))
  rings <- list(list(x = c(0.1, 0.9, 0.9, 0.1), y = c(0.1, 0.1, 0.9, 0.9)),
                list(x = c(0.4, 0.6, 0.6, 0.4), y = c(0.4, 0.4, 0.6, 0.6)))
  for (st in c("zigzag", "zigzag_line", "scribble", "dots", "dashed")) {
    g <- sketch_band_grob(rings, fill_style = st, fill_col = "steelblue",
                          hachure_gap = 0.25, seed = 1L)
    expect_gt(length(grid::makeContent(g)$children), 0L, label = st)
  }
  grid::popViewport()
})
