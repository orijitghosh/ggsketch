# Excalidraw / comic diagram annotations (v2.2):
# bubble_outline(), connector_path(), sketch_bubble_grob(),
# sketch_connector_grob(), geom_sketch_bubble(), annotate_sketch_bubble(),
# geom_sketch_connector(), annotate_sketch_connector().

# ---- Helpers ----------------------------------------------------------------

diagram_kids <- function(g, w = 6, h = 4) {
  grDevices::pdf(NULL, width = w, height = h)
  on.exit(grDevices::dev.off(), add = TRUE)
  grid::makeContent(g)$children
}

kid_classes <- function(kids) {
  unname(vapply(kids, function(z) class(z)[1L], character(1L)))
}

layer_grobs_list <- function(p, i = 1L) {
  g <- ggplot2::layer_grob(p, i = i)[[1L]]
  if (inherits(g, "gTree")) g <- g$children
  g
}

render_plot_quiet <- function(p, w = 6, h = 4) {
  grDevices::pdf(NULL, width = w, height = h)
  on.exit(grDevices::dev.off(), add = TRUE)
  gt <- ggplot2::ggplotGrob(p)
  grid::grid.draw(gt)
  invisible(gt)
}

polygon_signed_area <- function(x, y) {
  n <- length(x)
  if (n >= 2L && x[n] == x[1L] && y[n] == y[1L]) {
    x <- x[-n]; y <- y[-n]
    n <- n - 1L
  }
  j <- c(seq.int(2L, n), 1L)
  0.5 * sum(x * y[j] - x[j] * y)
}

# ---- Architecture purity (T-ARCH-01) ----------------------------------------

test_that("R/core-bubble.R obeys Layer-1 purity (no grid:: or ggplot2::)", {
  core_path <- testthat::test_path("..", "..", "R", "core-bubble.R")
  skip_if_not(file.exists(core_path))
  lines <- readLines(core_path, warn = FALSE)
  code_lines <- lines[!grepl("^\\s*#", lines)]
  expect_false(any(grepl("\\bgrid::", code_lines)))
  expect_false(any(grepl("\\bggplot2::", code_lines)))
})

# ---- Layer 1: bubble_outline() ----------------------------------------------

test_that("bubble_outline speech produces closed rounded rect & spliced tail", {
  # Without tail
  b0 <- bubble_outline(0, 0, w = 2, h = 1, kind = "speech")
  expect_named(b0, c("ring", "trail"))
  expect_length(b0$trail, 0L)
  n0 <- length(b0$ring$x)
  expect_equal(b0$ring$x[1L], b0$ring$x[n0])
  expect_equal(b0$ring$y[1L], b0$ring$y[n0])
  expect_equal(range(b0$ring$x), c(-1, 1), tolerance = 1e-9)
  expect_equal(range(b0$ring$y), c(-0.5, 0.5), tolerance = 1e-9)
  expect_gt(polygon_signed_area(b0$ring$x, b0$ring$y), 0)

  # Sharp corners (corner_radius = 0)
  b_sharp <- bubble_outline(1, 2, w = 2, h = 1, kind = "speech",
                            corner_radius = 0)
  expect_length(b_sharp$ring$x, 5L)
  expect_equal(range(b_sharp$ring$x), c(0, 2))
  expect_equal(range(b_sharp$ring$y), c(1.5, 2.5))

  # Tail inside box -> no tail spliced
  b_in <- bubble_outline(0, 0, w = 2, h = 1, tail_x = 0.2, tail_y = 0.1,
                         kind = "speech")
  expect_equal(b_in$ring, b0$ring)

  # External tails in all directions (bottom, top, left, right, diagonal)
  targets <- list(
    c(0, -1.4), c(0.3, 1.3), c(-2.1, 0), c(2.2, 0.1), c(1.6, -1.2)
  )
  for (pt in targets) {
    bt <- bubble_outline(0, 0, w = 2, h = 1, tail_x = pt[1L], tail_y = pt[2L],
                         kind = "speech", tail_width = 0.25)
    nt <- length(bt$ring$x)
    expect_equal(bt$ring$x[1L], bt$ring$x[nt])
    expect_equal(bt$ring$y[1L], bt$ring$y[nt])
    expect_length(bt$trail, 0L)
    # Exact apex present in ring
    d_apex <- min(sqrt((bt$ring$x - pt[1L])^2 + (bt$ring$y - pt[2L])^2))
    expect_equal(d_apex, 0, tolerance = 1e-12)
    # Valid CCW simple polygon with larger area than bare box
    expect_gt(polygon_signed_area(bt$ring$x, bt$ring$y),
              polygon_signed_area(b0$ring$x, b0$ring$y))
  }
})

test_that("bubble_outline thought creates scalloped cloud & 3 shrinking circles", {
  th0 <- bubble_outline(0, 0, w = 2, h = 1, kind = "thought", n_scallops = 12L)
  n0  <- length(th0$ring$x)
  expect_equal(th0$ring$x[1L], th0$ring$x[n0])
  expect_equal(th0$ring$y[1L], th0$ring$y[n0])
  expect_length(th0$trail, 0L)
  # Scallops bulge outward past the nominal box
  expect_gt(max(th0$ring$x), 1)
  expect_lt(min(th0$ring$x), -1)
  expect_gt(max(th0$ring$y), 0.5)
  expect_lt(min(th0$ring$y), -0.5)
  expect_gt(polygon_signed_area(th0$ring$x, th0$ring$y), 0)

  # Tail inside cloud -> empty trail
  th_in <- bubble_outline(0, 0, w = 2, h = 1, tail_x = 0.1, tail_y = 0.1,
                          kind = "thought")
  expect_length(th_in$trail, 0L)

  # Tail outside cloud -> 3 shrinking thought circles moving toward target
  th1 <- bubble_outline(0, 0, w = 2, h = 1, tail_x = 2.5, tail_y = -1.8,
                        kind = "thought", n_scallops = 14L)
  expect_length(th1$trail, 3L)
  radii <- vapply(th1$trail, `[[`, numeric(1L), "r")
  expect_true(all(radii > 0))
  expect_gt(radii[1L], radii[2L])
  expect_gt(radii[2L], radii[3L])

  dists <- vapply(th1$trail, function(c) {
    sqrt((c$cx - 2.5)^2 + (c$cy - (-1.8))^2)
  }, numeric(1L))
  expect_gt(dists[1L], dists[2L])
  expect_gt(dists[2L], dists[3L])
})

test_that("bubble_outline shout creates alternating starburst polygon", {
  sh <- bubble_outline(1, 2, w = 2, h = 2, kind = "shout", n_spikes = 10L)
  expect_length(sh$trail, 0L)
  expect_length(sh$ring$x, 2L * 10L + 1L)
  expect_equal(sh$ring$x[1L], sh$ring$x[21L])
  expect_equal(sh$ring$y[1L], sh$ring$y[21L])

  # Distances from centre alternate outer > inner
  r <- sqrt((sh$ring$x[-21L] - 1)^2 + (sh$ring$y[-21L] - 2)^2)
  outer_r <- r[seq(1L, 20L, by = 2L)]
  inner_r <- r[seq(2L, 20L, by = 2L)]
  expect_true(all(outer_r > 1.1))
  expect_true(all(inner_r < 0.9))
  expect_gt(polygon_signed_area(sh$ring$x, sh$ring$y), 0)
})

test_that("bubble_outline validates inputs and is deterministic/seed-safe", {
  set.seed(123L)
  s_before <- .Random.seed
  b1 <- bubble_outline(0, 0, 2, 1, tail_x = 2, tail_y = -1, kind = "speech")
  b2 <- bubble_outline(0, 0, 2, 1, tail_x = 2, tail_y = -1, kind = "speech")
  expect_identical(b1, b2)
  expect_identical(.Random.seed, s_before)

  expect_error(bubble_outline(0, 0, 2, 1, kind = "whisper"))
  expect_error(bubble_outline(0, 0, 0, 1))
  expect_error(bubble_outline(0, 0, 2, -1))
  expect_error(bubble_outline(NA_real_, 0, 2, 1))
  expect_error(bubble_outline(0, 0, 2, 1, n_scallops = 2L))
  expect_error(bubble_outline(0, 0, 2, 1, n_spikes = 2L))
})

# ---- Layer 1: connector_path() ----------------------------------------------

test_that("connector_path auto-anchors box borders and supports all 4 routes", {
  # Horizontal dominant (|dx| >= |dy|) -> right to left
  cp_s <- connector_path(0, 0, w0 = 1, h0 = 0.5, x1 = 4, y1 = 1, w1 = 1, h1 = 0.5,
                         route = "straight")
  expect_equal(cp_s$from, c(0.5, 0))
  expect_equal(cp_s$to,   c(3.5, 1))
  expect_equal(cp_s$x,    c(0.5, 3.5))
  expect_equal(cp_s$y,    c(0, 1))
  expect_equal(c(cp_s$mid_x, cp_s$mid_y), c(2.0, 0.5))

  # Vertical dominant (|dy| > |dx|) -> top to bottom
  cp_v <- connector_path(0, 0, w0 = 1, h0 = 0.6, x1 = 0.5, y1 = 3, w1 = 1, h1 = 0.6,
                         route = "straight")
  expect_equal(cp_v$from, c(0, 0.3))
  expect_equal(cp_v$to,   c(0.5, 2.7))

  # Curved: 24 points, bowed perpendicular to chord by curvature
  cp_c_pos <- connector_path(0, 0, 0, 0, 4, 0, 0, 0, route = "curved", curvature = 0.5)
  cp_c_neg <- connector_path(0, 0, 0, 0, 4, 0, 0, 0, route = "curved", curvature = -0.5)
  expect_length(cp_c_pos$x, 24L)
  expect_equal(cp_c_pos$from, c(0, 0))
  expect_equal(cp_c_pos$to,   c(4, 0))
  expect_gt(cp_c_pos$mid_y, 0)
  expect_lt(cp_c_neg$mid_y, 0)
  expect_equal(cp_c_pos$mid_x, 2, tolerance = 1e-6)

  # Elbow: 1-bend L-route
  cp_e <- connector_path(0, 0, w0 = 1, h0 = 0.5, x1 = 4, y1 = 2, w1 = 1, h1 = 0.5,
                         route = "elbow", port_from = "right", port_to = "bottom")
  expect_equal(cp_e$x, c(0.5, 4, 4))
  expect_equal(cp_e$y, c(0, 0, 1.75))
  # Arc-length midpoint: total = 3.5 + 1.75 = 5.25 -> half = 2.625 along first leg
  expect_equal(cp_e$mid_x, 0.5 + 2.625, tolerance = 1e-9)
  expect_equal(cp_e$mid_y, 0, tolerance = 1e-9)
})

test_that("connector_path orthogonal routes cleanly across all 5 port modes", {
  ports <- c("auto", "top", "bottom", "left", "right")
  for (pf in ports) {
    for (pt in ports) {
      cp <- connector_path(0, 0, w0 = 0.8, h0 = 0.5,
                           x1 = 3, y1 = 1.5, w1 = 0.8, h1 = 0.5,
                           route = "orthogonal", port_from = pf, port_to = pt)
      expect_true(all(is.finite(cp$x)))
      expect_true(all(is.finite(cp$y)))
      expect_true(is.finite(cp$mid_x) && is.finite(cp$mid_y))
      expect_equal(c(cp$x[1L], cp$y[1L]), cp$from)
      expect_equal(c(cp$x[length(cp$x)], cp$y[length(cp$y)]), cp$to)

      # Every segment in an orthogonal route is axis-aligned
      dx <- abs(diff(cp$x))
      dy <- abs(diff(cp$y))
      expect_true(all(dx < 1e-9 | dy < 1e-9))
    }
  }

  # Z-route midpoint on symmetric horizontal offset
  z <- connector_path(0, 0, w0 = 1, h0 = 0.5, x1 = 4, y1 = 2, w1 = 1, h1 = 0.5,
                      route = "orthogonal", port_from = "right", port_to = "left")
  expect_equal(z$x, c(0.5, 2, 2, 3.5))
  expect_equal(z$y, c(0, 0, 2, 2))
  expect_equal(c(z$mid_x, z$mid_y), c(2, 1))

  # Same-side U-route (top -> top) clears both boxes upward
  u <- connector_path(0, 0, w0 = 1, h0 = 0.5, x1 = 3, y1 = 0, w1 = 1, h1 = 0.5,
                      route = "orthogonal", port_from = "top", port_to = "top")
  expect_length(u$x, 4L)
  expect_gt(u$y[2L], u$from[2L])
  expect_equal(u$y[2L], u$y[3L])
  expect_equal(u$mid_x, 1.5)
  expect_equal(u$mid_y, u$y[2L])

  # Degenerate zero-length case & validation + .Random.seed hygiene
  set.seed(7L)
  s0 <- .Random.seed
  deg <- connector_path(1, 1, 0, 0, 1, 1, 0, 0, route = "orthogonal")
  expect_equal(deg$mid_x, 1)
  expect_equal(deg$mid_y, 1)
  expect_identical(.Random.seed, s0)

  expect_error(connector_path(0, 0, -1, 0, 1, 1))
  expect_error(connector_path(0, 0, 0, 0, 1, 1, route = "zigzag"))
  expect_error(connector_path(0, 0, 0, 0, 1, 1, port_from = "center"))
})

# ---- Layer 2: sketch_bubble_grob() ------------------------------------------

test_that("sketch_bubble_grob draws speech, thought, and shout with fill styles", {
  # Speech bubble with solid fill + tail
  g_sp <- sketch_bubble_grob(
    0.5, 0.6, "Hello!", xend = 0.3, yend = 0.2,
    kind = "speech", fill_style = "solid",
    box_gp = grid::gpar(col = "black", fill = "#FFF9C4"),
    seed = 1L
  )
  k_sp <- diagram_kids(g_sp)
  expect_identical(kid_classes(k_sp), c("polygon", "polyline", "polyline", "text"))
  expect_identical(k_sp[[4L]]$label, "Hello!")

  # Thought bubble with external tail draws 3 extra trail circles (fill + 2 passes each)
  g_th <- sketch_bubble_grob(
    0.5, 0.7, "Hmm", xend = 0.2, yend = 0.15,
    kind = "thought", fill_style = "solid",
    box_gp = grid::gpar(col = "black", fill = "white"),
    seed = 1L
  )
  k_th <- diagram_kids(g_th)
  # 1 main fill + 2 main passes + 3 * (1 circle fill + 2 passes) + 1 text = 13
  expect_equal(sum(kid_classes(k_th) == "polygon"), 4L)
  expect_equal(sum(kid_classes(k_th) == "polyline"), 8L)
  expect_equal(sum(kid_classes(k_th) == "text"), 1L)

  # Shout bubble has wider radial padding than speech for same label
  span_xy <- function(kind) {
    kids <- diagram_kids(sketch_bubble_grob(
      0.5, 0.5, "BOOM", kind = kind, roughness = 0,
      box_gp = grid::gpar(col = "black", fill = "white"), seed = 1L
    ))
    pl <- kids[[which(kid_classes(kids) == "polyline")[1L]]]
    c(diff(range(as.numeric(pl$x))), diff(range(as.numeric(pl$y))))
  }
  sp_dim <- span_xy("speech")
  th_dim <- span_xy("thought")
  sh_dim <- span_xy("shout")
  expect_gt(th_dim[1L], sp_dim[1L])
  expect_gt(sh_dim[1L], sp_dim[1L])

  # Hachure fill produces hatched polylines + outline passes + text
  g_ha <- sketch_bubble_grob(
    0.5, 0.5, "Hatched", kind = "speech", fill_style = "hachure",
    box_gp = grid::gpar(col = "black", fill = "#4682B4"), seed = 1L
  )
  k_ha <- diagram_kids(g_ha)
  expect_gt(sum(kid_classes(k_ha) == "polyline"), 2L)
  expect_equal(sum(kid_classes(k_ha) == "text"), 1L)

  # Watercolor fill produces multiple translucent wash polygons + granules
  g_wc <- sketch_bubble_grob(
    0.5, 0.5, "Wash", kind = "speech", fill_style = "watercolor",
    box_gp = grid::gpar(col = "black", fill = "#E57373"), seed = 1L
  )
  k_wc <- diagram_kids(g_wc)
  expect_gte(sum(kid_classes(k_wc) == "polygon"), 6L)

  # Reveal option honoured safely
  withr::local_options(ggsketch.reveal = 0)
  expect_identical(kid_classes(diagram_kids(g_sp)), "null")
  withr::local_options(ggsketch.reveal = 0.5)
  k_rev <- diagram_kids(g_sp)
  expect_true(length(k_rev) >= 1L)
  withr::local_options(ggsketch.reveal = NULL)

  # Non-finite coordinates return nullGrob safely
  expect_identical(
    kid_classes(diagram_kids(sketch_bubble_grob(NA_real_, 0.5, "x"))),
    "null"
  )
})

test_that("sketch_bubble_grob is seeded and preserves .Random.seed", {
  set.seed(42L)
  s0 <- .Random.seed
  xs <- function(seed) {
    kids <- diagram_kids(sketch_bubble_grob(
      0.5, 0.5, "hi", xend = 0.2, yend = 0.2, kind = "thought",
      box_gp = grid::gpar(col = "black", fill = "white"), seed = seed
    ))
    lapply(unname(kids), function(z) as.numeric(z$x))
  }
  a <- xs(1L)
  b <- xs(1L)
  c <- xs(2L)
  expect_identical(a, b)
  expect_false(identical(a, c))
  expect_identical(.Random.seed, s0)
})

# ---- Layer 2: sketch_connector_grob() ---------------------------------------

test_that("sketch_connector_grob renders routes, ends, heads, media, and label", {
  # Orthogonal pen connector with midpoint label
  g_pen <- sketch_connector_grob(
    0.2, 0.3, 0.8, 0.7,
    label = "yes", from_width = 0.6, from_height = 0.3,
    to_width = 0.6, to_height = 0.3,
    route = "orthogonal", ends = "last", arrow_head = "triangle_open",
    medium = "pen", seed = 1L
  )
  k_pen <- diagram_kids(g_pen)
  # 2 shaft passes + 2 arrowhead passes + 1 pill polygon + 1 label text
  expect_equal(sum(kid_classes(k_pen) == "polyline"), 4L)
  expect_equal(sum(kid_classes(k_pen) == "polygon"), 1L)
  expect_equal(sum(kid_classes(k_pen) == "text"), 1L)

  # ends = "none" omits arrowheads; ends = "both" doubles arrowhead strokes
  k_none <- diagram_kids(sketch_connector_grob(
    0.2, 0.5, 0.8, 0.5, route = "straight", ends = "none", seed = 1L
  ))
  k_first <- diagram_kids(sketch_connector_grob(
    0.2, 0.5, 0.8, 0.5, route = "straight", ends = "first", seed = 1L
  ))
  k_both <- diagram_kids(sketch_connector_grob(
    0.2, 0.5, 0.8, 0.5, route = "straight", ends = "both", seed = 1L
  ))
  expect_equal(sum(kid_classes(k_none) == "polyline"), 2L)
  expect_equal(sum(kid_classes(k_first) == "polyline"), 4L)
  expect_equal(sum(kid_classes(k_both) == "polyline"), 6L)

  # Non-pen media: marker, chalk, spray
  k_marker <- diagram_kids(sketch_connector_grob(
    0.2, 0.5, 0.8, 0.5, route = "curved", medium = "marker", ends = "none", seed = 1L
  ))
  expect_true(all(kid_classes(k_marker) == "polygon"))
  expect_equal(length(k_marker), 2L) # marker has 2 passes

  k_chalk <- diagram_kids(sketch_connector_grob(
    0.2, 0.5, 0.8, 0.5, route = "elbow", medium = "chalk", ends = "none", seed = 1L
  ))
  expect_true(all(kid_classes(k_chalk) == "polygon"))
  expect_equal(length(k_chalk), 3L) # 1 dust halo + 2 chalk core passes

  k_spray <- diagram_kids(sketch_connector_grob(
    0.2, 0.5, 0.8, 0.5, route = "straight", medium = "spray", ends = "none", seed = 1L
  ))
  expect_true(any(kid_classes(k_spray) == "circle"))

  # Auto-measuring from_label / to_label trims shaft endpoints inward
  k_bare <- diagram_kids(sketch_connector_grob(
    0.2, 0.5, 0.8, 0.5, route = "straight", ends = "none", roughness = 0, seed = 1L
  ))
  k_auto <- diagram_kids(sketch_connector_grob(
    0.2, 0.5, 0.8, 0.5, from_label = "Source Box", to_label = "Target Box",
    route = "straight", ends = "none", roughness = 0, seed = 1L
  ))
  span_bare <- diff(range(as.numeric(k_bare[[1L]]$x)))
  span_auto <- diff(range(as.numeric(k_auto[[1L]]$x)))
  expect_lt(span_auto, span_bare)

  # NA / degenerate endpoints return nullGrob cleanly
  expect_identical(
    kid_classes(diagram_kids(sketch_connector_grob(NA_real_, 0.5, 0.8, 0.5))),
    "null"
  )
  expect_identical(
    kid_classes(diagram_kids(sketch_connector_grob(0.5, 0.5, 0.5, 0.5))),
    "null"
  )

  # Seed reproducibility & .Random.seed hygiene
  set.seed(99L)
  s0 <- .Random.seed
  c1 <- diagram_kids(sketch_connector_grob(0.2, 0.2, 0.8, 0.8, medium = "marker", seed = 5L))
  c2 <- diagram_kids(sketch_connector_grob(0.2, 0.2, 0.8, 0.8, medium = "marker", seed = 5L))
  c3 <- diagram_kids(sketch_connector_grob(0.2, 0.2, 0.8, 0.8, medium = "marker", seed = 6L))
  expect_identical(as.numeric(c1[[1L]]$x), as.numeric(c2[[1L]]$x))
  expect_false(identical(as.numeric(c1[[1L]]$x), as.numeric(c3[[1L]]$x)))
  expect_identical(.Random.seed, s0)
})

# ---- Layer 3: geom_sketch_bubble() & annotate_sketch_bubble() ---------------

test_that("geom_sketch_bubble draws bubbles, solid legend key, and family", {
  df <- data.frame(
    x = c(1, 2, 3), y = c(2, 2, 2),
    xend = c(1, 2, NA), yend = c(1, 1, NA),
    label = c("Say", "Think", "Shout!")
  )
  p <- ggplot2::ggplot(df, ggplot2::aes(x, y, label = label, xend = xend, yend = yend)) +
    geom_sketch_bubble(kind = "speech", fill_style = "hachure", seed = 1L)
  gs <- layer_grobs_list(p)
  expect_length(gs, 3L)
  expect_true(all(vapply(gs, inherits, logical(1L), "SketchBubbleGrob")))
  expect_identical(vapply(gs, `[[`, character(1L), "label"), df$label)
  expect_identical(gs[[1L]]$fill_style, "hachure")

  # Solid legend key matching GeomSketchNote
  key <- GeomSketchBubble$draw_key(
    data.frame(colour = "black", fill = "#FFF9C4", linewidth = 0.5, alpha = NA),
    list(seed = 1L, fill_style = "hachure"), c(1, 1)
  )
  expect_s3_class(key, "SketchPolygonGrob")
  expect_identical(key$fill_style, "solid")

  # Label family resolution
  withr::local_options(ggsketch.base_family = "serif")
  expect_identical(layer_grobs_list(p)[[1L]]$text_gp$fontfamily, "serif")
  p_fam <- ggplot2::ggplot(df, ggplot2::aes(x, y, label = label)) +
    geom_sketch_bubble(family = "mono", seed = 1L)
  expect_identical(layer_grobs_list(p_fam)[[1L]]$text_gp$fontfamily, "mono")

  # Full render with all 3 kinds + watercolor / hachure
  p_all <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    annotate_sketch_bubble(x = 2.5, y = 30, label = "Light", xend = 2.0, yend = 33,
                           kind = "speech", fill = "#FFF9C4", seed = 2L) +
    annotate_sketch_bubble(x = 4.0, y = 26, label = "Hmm...", xend = 3.5, yend = 20,
                           kind = "thought", fill = "#E1F5FE", fill_style = "watercolor",
                           seed = 3L) +
    annotate_sketch_bubble(x = 4.8, y = 22, label = "WOW!", kind = "shout",
                           fill = "#FFCDD2", fill_style = "hachure", seed = 4L)
  expect_no_warning(expect_no_error(render_plot_quiet(p_all)))
})

test_that("annotate_sketch_bubble preserves Date, POSIXct, and factor axis classes", {
  # Date axis
  df_date <- data.frame(d = as.Date("2025-01-01") + 0:9, v = 1:10)
  p_date <- ggplot2::ggplot(df_date, ggplot2::aes(d, v)) +
    geom_sketch_line(seed = 1L) +
    annotate_sketch_bubble(
      x = as.Date("2025-01-05"), y = 8, label = "Midpoint",
      xend = as.Date("2025-01-05"), yend = 5, kind = "speech", seed = 2L
    ) +
    annotate_sketch_bubble(
      x = as.Date(c("2025-01-02", "2025-01-08")), y = 9, label = "No tail",
      seed = 3L
    )
  expect_s3_class(p_date$layers[[2L]]$data$x, "Date")
  expect_s3_class(p_date$layers[[2L]]$data$xend, "Date")
  expect_s3_class(p_date$layers[[3L]]$data$x, "Date")
  expect_no_warning(expect_no_error(render_plot_quiet(p_date)))

  # POSIXct axis
  t0 <- as.POSIXct("2025-01-01 00:00:00", tz = "UTC")
  df_ts <- data.frame(t = t0 + seq(0, 3600 * 5, by = 3600), v = 1:6)
  p_ts <- ggplot2::ggplot(df_ts, ggplot2::aes(t, v)) +
    geom_sketch_point(seed = 1L) +
    annotate_sketch_bubble(x = t0 + 7200, y = 5, label = "Peak", seed = 2L)
  expect_s3_class(p_ts$layers[[2L]]$data$x, "POSIXct")
  expect_no_warning(expect_no_error(render_plot_quiet(p_ts)))

  # Factor axis
  df_fac <- data.frame(g = factor(c("A", "B", "C")), v = c(3, 5, 2))
  p_fac <- ggplot2::ggplot(df_fac, ggplot2::aes(g, v)) +
    geom_sketch_col(seed = 1L) +
    annotate_sketch_bubble(x = factor("B", levels = c("A", "B", "C")), y = 6,
                           label = "Top!", kind = "shout", seed = 2L)
  expect_s3_class(p_fac$layers[[2L]]$data$x, "factor")
  expect_no_warning(expect_no_error(render_plot_quiet(p_fac)))

  # Unequal recycling lengths abort cleanly
  expect_error(
    annotate_sketch_bubble(x = 1:2, y = 1:3, label = "bad"),
    "length 1 or 3"
  )
})

# ---- Layer 3: geom_sketch_connector() & annotate_sketch_connector() ---------

test_that("geom_sketch_connector works across routes, media, and flowchart composition", {
  edges <- data.frame(
    x    = c(1, 2, 2),
    y    = c(2, 2, 2),
    xend = c(2, 3, 3),
    yend = c(2, 3, 1),
    label = c("clean", "yes", "no"),
    med   = c("pen", "marker", "chalk")
  )
  p <- ggplot2::ggplot(
    edges,
    ggplot2::aes(x, y, xend = xend, yend = yend, label = label, medium = med)
  ) +
    geom_sketch_connector(
      from_width = 0.7, from_height = 0.35,
      to_width = 0.7, to_height = 0.35,
      route = "orthogonal", ends = "last", seed = 1L
    )
  gs <- layer_grobs_list(p)
  expect_length(gs, 3L)
  expect_true(all(vapply(gs, inherits, logical(1L), "SketchConnectorGrob")))
  # aes(medium = med) flows through scale_medium_discrete() (3 distinct valid media)
  got_med <- vapply(gs, `[[`, character(1L), "medium")
  expect_true(all(got_med %in% sketch_media()))
  expect_equal(length(unique(got_med)), 3L)

  # Explicit static medium overrides default "pen"
  p_static <- ggplot2::ggplot(edges[1L, ], ggplot2::aes(x, y, xend = xend, yend = yend)) +
    geom_sketch_connector(medium = "chalk", seed = 1L)
  expect_identical(layer_grobs_list(p_static)[[1L]]$medium, "chalk")

  # draw_key produces a medium-aware sketch grob
  key_pen <- GeomSketchConnector$draw_key(
    data.frame(colour = "black", linewidth = 0.5, linetype = 1, alpha = NA),
    list(medium = "pen", seed = 1L), c(1, 1)
  )
  key_mk <- GeomSketchConnector$draw_key(
    data.frame(colour = "black", linewidth = 0.5, linetype = 1, alpha = NA),
    list(medium = "marker", seed = 1L), c(1, 1)
  )
  expect_s3_class(key_pen, "SketchPathGrob")
  expect_s3_class(key_mk, "SketchStrokeGrob")
  expect_no_warning(expect_no_error(render_plot_quiet(p)))

  # Excalidraw-style diagram combining connector + callout + note + bubble
  nodes <- data.frame(x = c(1, 3), y = c(2, 2), label = c("Ingest", "Predict"))
  p_flow <- ggplot2::ggplot() +
    annotate_sketch_connector(
      x = 1, y = 2, xend = 3, yend = 2,
      label = "pipeline", from_label = "Ingest", to_label = "Predict",
      route = "orthogonal", medium = "marker", arrow_head = "triangle_filled",
      seed = 1L
    ) +
    annotate_sketch_connector(
      x = 3, y = 2, xend = 2, yend = 0.7,
      label = "feedback", route = "curved", port_from = "bottom",
      port_to = "right", ends = "both", arrow_head = "barb", seed = 2L
    ) +
    geom_sketch_callout(ggplot2::aes(x, y, label = label), data = nodes, seed = 3L) +
    annotate_sketch_note(x = 2, y = 0.7, label = "QA\nreview", seed = 4L) +
    annotate_sketch_bubble(x = 3, y = 3.2, label = "Ship it!",
                           xend = 3, yend = 2.3, kind = "speech", seed = 5L) +
    ggplot2::xlim(0, 4) + ggplot2::ylim(0, 4)
  expect_no_warning(expect_no_error(render_plot_quiet(p_flow)))

  # Date axis preservation on annotate_sketch_connector
  df_d <- data.frame(d = as.Date("2025-01-01") + 0:5, v = c(1, 3, 2, 5, 4, 6))
  p_dc <- ggplot2::ggplot(df_d, ggplot2::aes(d, v)) +
    geom_sketch_point(seed = 1L) +
    annotate_sketch_connector(
      x = as.Date("2025-01-02"), y = 3,
      xend = as.Date("2025-01-05"), yend = 4,
      label = "jump", route = "elbow", seed = 2L
    )
  expect_s3_class(p_dc$layers[[2L]]$data$x, "Date")
  expect_s3_class(p_dc$layers[[2L]]$data$xend, "Date")
  expect_no_warning(expect_no_error(render_plot_quiet(p_dc)))

  # Validation errors
  expect_error(geom_sketch_connector(route = "spiral"))
  expect_error(geom_sketch_connector(port_from = "north"))
  expect_error(geom_sketch_connector(medium = "oil_paint"))
  expect_error(annotate_sketch_connector(x = 1:2, y = 1:3, xend = 4, yend = 4),
               "length 1 or 3")
})

# ---- Regression tests (P1-3, API freeze, P3 reveal & bubbles) ---------------

test_that("connector_path routes x ports arrive perpendicularly on elbow and orthogonal", {
  check_perp_entry <- function(cp, x1, y1, w1, h1) {
    n <- length(cp$x)
    expect_gte(n, 2L)
    dx_last <- cp$x[n] - cp$x[n - 1L]
    dy_last <- cp$y[n] - cp$y[n - 1L]
    on_vert_border  <- abs(abs(cp$to[1L] - x1) - w1 / 2) < 1e-9 &&
                       abs(cp$to[2L] - y1) < 1e-9
    on_horiz_border <- abs(abs(cp$to[2L] - y1) - h1 / 2) < 1e-9 &&
                       abs(cp$to[1L] - x1) < 1e-9
    expect_true(on_vert_border || on_horiz_border)
    if (on_vert_border) {
      # Left/right face: final segment must be horizontal (not collinear with vertical border)
      expect_gt(abs(dx_last), 1e-9)
      expect_lt(abs(dy_last), 1e-9)
    } else {
      # Top/bottom face: final segment must be vertical (not collinear with horizontal border)
      expect_gt(abs(dy_last), 1e-9)
      expect_lt(abs(dx_last), 1e-9)
    }
  }

  ports  <- c("auto", "top", "bottom", "left", "right")
  routes <- c("orthogonal", "elbow", "curved", "straight")
  for (rt in routes) {
    for (pf in ports) {
      for (pt in ports) {
        cp <- connector_path(0, 0, w0 = 0.8, h0 = 0.5,
                             x1 = 3, y1 = 1.5, w1 = 0.8, h1 = 0.5,
                             route = rt, port_from = pf, port_to = pt)
        expect_true(all(is.finite(cp$x)))
        expect_true(all(is.finite(cp$y)))
        expect_true(is.finite(cp$mid_x) && is.finite(cp$mid_y))
        expect_equal(c(cp$x[1L], cp$y[1L]), cp$from)
        expect_equal(c(cp$x[length(cp$x)], cp$y[length(cp$y)]), cp$to)
        if (rt == "orthogonal") {
          check_perp_entry(cp, x1 = 3, y1 = 1.5, w1 = 0.8, h1 = 0.5)
        }
        if (rt == "elbow") {
          # Auto-port and perpendicular explicit pairs enter target face perpendicularly
          same_orient <- (pf %in% c("left", "right") && pt %in% c("left", "right")) ||
                         (pf %in% c("top", "bottom") && pt %in% c("top", "bottom"))
          if (!same_orient) {
            check_perp_entry(cp, x1 = 3, y1 = 1.5, w1 = 0.8, h1 = 0.5)
          }
        }
      }
    }
  }

  # Elbow with port_to = "auto" across all 8 cardinal + diagonal directions
  targets <- list(
    c(4, 2), c(4, -2), c(-4, 2), c(-4, -2),   # horizontal-dominant diagonals
    c(1, 4), c(-1, 4), c(1, -4), c(-1, -4),   # vertical-dominant diagonals
    c(4, 0), c(-4, 0), c(0, 4), c(0, -4)      # axis-aligned (straight degeneration)
  )
  for (tgt in targets) {
    cp <- connector_path(0, 0, w0 = 0.8, h0 = 0.5,
                         x1 = tgt[1L], y1 = tgt[2L], w1 = 0.8, h1 = 0.5,
                         route = "elbow", port_from = "auto", port_to = "auto")
    check_perp_entry(cp, x1 = tgt[1L], y1 = tgt[2L], w1 = 0.8, h1 = 0.5)
  }

  # Specifically verify horizontal-dominant diagonal picks bottom/top face on elbow
  cp_up <- connector_path(0, 0, w0 = 1, h0 = 0.5, x1 = 4, y1 = 2, w1 = 1, h1 = 0.5,
                          route = "elbow")
  expect_equal(cp_up$from, c(0.5, 0))
  expect_equal(cp_up$to,   c(4, 1.75))
  expect_equal(cp_up$x,    c(0.5, 4, 4))
  expect_equal(cp_up$y,    c(0, 0, 1.75))

  cp_dn <- connector_path(0, 0, w0 = 1, h0 = 0.5, x1 = 4, y1 = -2, w1 = 1, h1 = 0.5,
                          route = "elbow")
  expect_equal(cp_dn$to, c(4, -1.75))
  expect_equal(cp_dn$x,  c(0.5, 4, 4))
  expect_equal(cp_dn$y,  c(0, 0, -1.75))

  # Vertical-dominant diagonal picks left/right face on elbow
  cp_vr <- connector_path(0, 0, w0 = 1, h0 = 0.5, x1 = 2, y1 = 4, w1 = 1, h1 = 0.5,
                          route = "elbow")
  expect_equal(cp_vr$from, c(0, 0.25))
  expect_equal(cp_vr$to,   c(1.5, 4))
  expect_equal(cp_vr$x,    c(0, 0, 1.5))
  expect_equal(cp_vr$y,    c(0.25, 4, 4))
})

test_that("connector_path elbow runs straight between nearly aligned boxes", {
  # Does any sampled point of the path fall strictly inside a box?
  enters_box <- function(cp, cx, cy, w, h, eps = 1e-6) {
    for (i in seq_len(length(cp$x) - 1L)) {
      t  <- seq(0.02, 0.98, by = 0.02)
      px <- cp$x[i] + t * (cp$x[i + 1L] - cp$x[i])
      py <- cp$y[i] + t * (cp$y[i + 1L] - cp$y[i])
      if (any(px > cx - w / 2 + eps & px < cx + w / 2 - eps &
              py > cy - h / 2 + eps & py < cy + h / 2 - eps)) {
        return(TRUE)
      }
    }
    FALSE
  }

  # Target nearly above / below: straight vertical at the source centre
  cp_up <- connector_path(1, 1, 0.8, 0.4, 1.2, 3, 0.8, 0.4, route = "elbow")
  expect_equal(cp_up$x, c(1, 1))
  expect_equal(cp_up$y, c(1.2, 2.8))
  expect_equal(cp_up$to, c(1, 2.8))
  cp_dn <- connector_path(1, 1, 0.8, 0.4, 0.8, -1, 0.8, 0.4, route = "elbow")
  expect_equal(cp_dn$x, c(1, 1))
  expect_equal(cp_dn$y, c(0.8, -0.8))

  # Target nearly level: straight horizontal at the source centre
  cp_rt <- connector_path(1, 1, 0.8, 0.4, 3, 1.1, 0.8, 0.4, route = "elbow")
  expect_equal(cp_rt$x, c(1.4, 2.6))
  expect_equal(cp_rt$y, c(1, 1))
  cp_lt <- connector_path(1, 1, 0.8, 0.4, -1, 0.9, 0.8, 0.4, route = "elbow")
  expect_equal(cp_lt$x, c(0.6, -0.6))
  expect_equal(cp_lt$y, c(1, 1))

  # A wide target straddling the source centre
  cp_wide <- connector_path(1, 1, 0.8, 0.4, 2.5, 3, 4, 0.4, route = "elbow")
  expect_equal(cp_wide$x, c(1, 1))
  expect_equal(cp_wide$y, c(1.2, 2.8))

  # A matching explicit port_from keeps the straight route
  cp_top <- connector_path(1, 1, 0.8, 0.4, 1.2, 3, 0.8, 0.4,
                           route = "elbow", port_from = "top")
  expect_equal(cp_top$x, c(1, 1))

  # Outside the target's span the L-route stays, and never enters either box
  cp_l <- connector_path(1, 1, 0.8, 0.4, 1.5, 3, 0.8, 0.4, route = "elbow")
  expect_length(cp_l$x, 3L)
  for (tgt in list(c(1.2, 3), c(0.8, -1), c(3, 1.1), c(-1, 0.9), c(1.5, 3),
                   c(3, 2.5), c(-1, -0.5))) {
    cp <- connector_path(1, 1, 0.8, 0.4, tgt[1L], tgt[2L], 0.8, 0.4,
                         route = "elbow")
    expect_false(enters_box(cp, 1, 1, 0.8, 0.4))
    expect_false(enters_box(cp, tgt[1L], tgt[2L], 0.8, 0.4))
  }
})

test_that("connector_path handles overlapping boxes, touching edges, and zero-size boxes", {
  routes <- c("orthogonal", "elbow", "curved", "straight")
  for (rt in routes) {
    # Overlapping boxes
    cp_ov <- connector_path(0, 0, w0 = 2, h0 = 2, x1 = 0.5, y1 = 0.4, w1 = 2, h1 = 2,
                            route = rt)
    expect_true(all(is.finite(cp_ov$x)))
    expect_true(all(is.finite(cp_ov$y)))
    expect_true(is.finite(cp_ov$mid_x) && is.finite(cp_ov$mid_y))
    expect_equal(c(cp_ov$x[1L], cp_ov$y[1L]), cp_ov$from)
    expect_equal(c(cp_ov$x[length(cp_ov$x)], cp_ov$y[length(cp_ov$y)]), cp_ov$to)

    # Identical centres with non-zero boxes
    cp_same <- connector_path(1, 1, w0 = 1, h0 = 1, x1 = 1, y1 = 1, w1 = 1, h1 = 1,
                              route = rt)
    expect_true(all(is.finite(cp_same$x)))
    expect_true(all(is.finite(cp_same$y)))

    # Zero-size boxes (w = 0, h = 0)
    cp_z <- connector_path(0, 0, w0 = 0, h0 = 0, x1 = 3, y1 = 2, w1 = 0, h1 = 0,
                           route = rt)
    expect_equal(cp_z$from, c(0, 0))
    expect_equal(cp_z$to,   c(3, 2))
    expect_true(all(is.finite(cp_z$x)) && all(is.finite(cp_z$y)))
    expect_true(is.finite(cp_z$mid_x) && is.finite(cp_z$mid_y))
  }

  # Edge-touching boxes on orthogonal still enter target port perpendicularly
  cp_touch <- connector_path(0, 0, w0 = 2, h0 = 1, x1 = 2, y1 = 2, w1 = 2, h1 = 1,
                             route = "orthogonal", port_from = "right", port_to = "left")
  n <- length(cp_touch$x)
  expect_gt(abs(cp_touch$x[n] - cp_touch$x[n - 1L]), 1e-9)
  expect_lt(abs(cp_touch$y[n] - cp_touch$y[n - 1L]), 1e-9)

  # Flush-touching boxes (zero shaft distance) keep length-2 coords, unit port
  # directions, and still render a directed arrowhead via SketchConnectorGrob
  cp_flush <- connector_path(1, 1, w0 = 0.8, h0 = 0.4, x1 = 1.8, y1 = 1, w1 = 0.8, h1 = 0.4,
                             route = "elbow")
  expect_length(cp_flush$x, 2L)
  expect_equal(cp_flush$to_dir, c(1, 0))
  expect_equal(cp_flush$from_dir, c(-1, 0))
  g_flush <- sketch_connector_grob(
    0.3, 0.5, 0.3 + 0.8 / 4, 0.5,
    from_width = 0.8, from_height = 0.4,
    to_width = 0.8, to_height = 0.4,
    route = "elbow", ends = "last", arrow_head = "triangle_open", seed = 1L
  )
  kids_flush <- diagram_kids(g_flush)
  expect_true("polyline" %in% kid_classes(kids_flush))
})

test_that("annotate_sketch_bubble and geom_sketch_bubble accept vector kind", {
  p <- ggplot2::ggplot() +
    annotate_sketch_bubble(
      x = 1:2, y = 1:2,
      label = c("Hi", "BOOM"),
      xend = c(1, 2), yend = c(0.5, 0.5),
      kind = c("speech", "shout"),
      seed = 1L
    ) +
    ggplot2::xlim(0, 3) + ggplot2::ylim(0, 3)
  gs <- layer_grobs_list(p)
  expect_length(gs, 2L)
  expect_identical(vapply(gs, `[[`, character(1L), "kind"), c("speech", "shout"))
  expect_no_warning(expect_no_error(render_plot_quiet(p)))

  df <- data.frame(x = 1:3, y = c(1, 2, 1), label = c("A", "B", "C"))
  p2 <- ggplot2::ggplot(df, ggplot2::aes(x, y, label = label)) +
    geom_sketch_bubble(kind = c("speech", "thought", "shout"), seed = 1L)
  gs2 <- layer_grobs_list(p2)
  expect_identical(vapply(gs2, `[[`, character(1L), "kind"),
                   c("speech", "thought", "shout"))

  # Invalid kind or incompatible vector length aborts cleanly
  expect_error(geom_sketch_bubble(kind = c("speech", "whisper")), "speech")
  expect_error(annotate_sketch_bubble(x = 1:2, y = 1:2, label = c("a", "b"),
                                      kind = c("speech", "thought", "shout")),
               "length 1 or 2")
})

test_that("connector arrow_head and callout-aligned from_label/to_label sizing work", {
  edges <- data.frame(x = 1, y = 1, xend = 3, yend = 2, label = "step")
  p <- ggplot2::ggplot(edges, ggplot2::aes(x, y, xend = xend, yend = yend, label = label)) +
    geom_sketch_connector(
      from_label = "Source", to_label = "Target",
      arrow_head = "barb", seed = 1L
    )
  g <- layer_grobs_list(p)[[1L]]
  expect_identical(g$arrow_head, "barb")
  expect_equal(g$padding, 0.06)
  expect_equal(g$label_gp$fontsize, 3.2 * ggplot2::.pt)
  expect_equal(g$box_label_gp$fontsize, 3.88 * ggplot2::.pt)

  p_ann <- ggplot2::ggplot() +
    annotate_sketch_connector(
      x = 1, y = 1, xend = 3, yend = 2,
      arrow_head = "fishtail", seed = 1L
    ) +
    ggplot2::xlim(0, 4) + ggplot2::ylim(0, 3)
  expect_identical(layer_grobs_list(p_ann)[[1L]]$arrow_head, "fishtail")
  expect_no_warning(expect_no_error(render_plot_quiet(p_ann)))
})

test_that("diagram grobs unify reveal with core grobs (-Inf, NaN, Inf) and reveal thought trail progressively", {
  g_bub <- sketch_bubble_grob(
    0.5, 0.65, "Idea", xend = 0.2, yend = 0.15,
    kind = "thought", fill_style = "hachure",
    box_gp = grid::gpar(col = "black", fill = "#4682B4"),
    seed = 1L
  )
  g_con <- sketch_connector_grob(
    0.2, 0.3, 0.8, 0.7, label = "go",
    route = "orthogonal", arrow_head = "triangle_open", seed = 1L
  )
  g_core <- sketch_polygon_grob(
    c(0.2, 0.8, 0.8, 0.2), c(0.2, 0.2, 0.8, 0.8),
    fill_style = "solid",
    fill_gp = grid::gpar(col = "#4682B4"),
    outline_gp = grid::gpar(col = "black"),
    seed = 1L
  )

  # Static references
  ref_bub  <- diagram_kids(g_bub)
  ref_con  <- diagram_kids(g_con)
  ref_core <- diagram_kids(g_core)

  # -Inf -> empty (nullGrob), matching core grobs
  withr::with_options(list(ggsketch.reveal = -Inf), {
    expect_identical(kid_classes(diagram_kids(g_core)), "null")
    expect_identical(kid_classes(diagram_kids(g_bub)),  "null")
    expect_identical(kid_classes(diagram_kids(g_con)),  "null")
  })

  # NaN and Inf -> full static drawing, matching core grobs
  for (val in list(NaN, Inf)) {
    withr::with_options(list(ggsketch.reveal = val), {
      expect_identical(kid_classes(diagram_kids(g_core)), kid_classes(ref_core))
      expect_identical(kid_classes(diagram_kids(g_bub)),  kid_classes(ref_bub))
      expect_identical(kid_classes(diagram_kids(g_con)),  kid_classes(ref_con))
    })
  }

  # Thought-trail circles reveal progressively across the outline phase (0 -> 0.55)
  g_th <- sketch_bubble_grob(
    0.5, 0.72, "Hmm", xend = 0.2, yend = 0.12,
    kind = "thought", fill_style = "solid",
    box_gp = grid::gpar(col = "black", fill = "white"),
    seed = 1L
  )
  trail_arc_len <- function(rv) {
    kids <- withr::with_options(list(ggsketch.reveal = rv), diagram_kids(g_th))
    # Main bubble outline is drawn near y ~ 0.72 * 4 = 2.88 in; trail circles are below y < 2.2 in
    pls <- kids[kid_classes(kids) == "polyline"]
    sum(vapply(pls, function(pl) {
      xs <- as.numeric(pl$x)
      ys <- as.numeric(pl$y)
      if (length(xs) < 2L || mean(ys) >= 2.2) return(0)
      sum(sqrt(diff(xs)^2 + diff(ys)^2))
    }, numeric(1L)))
  }
  l_full <- trail_arc_len(NULL)
  expect_gt(l_full, 0)
  l_10 <- trail_arc_len(0.10)
  l_25 <- trail_arc_len(0.25)
  l_40 <- trail_arc_len(0.40)
  l_55 <- trail_arc_len(0.55)
  expect_gt(l_10, 0)
  expect_lt(l_10, l_25)
  expect_lt(l_25, l_40)
  expect_lt(l_40, l_55)
  expect_equal(l_55, l_full, tolerance = 1e-8)

  # Connector shaft arc length grows progressively across outline phase
  g_c_plain <- sketch_connector_grob(
    0.15, 0.5, 0.85, 0.5, route = "straight", ends = "none", seed = 1L
  )
  con_arc_len <- function(rv) {
    kids <- withr::with_options(list(ggsketch.reveal = rv), diagram_kids(g_c_plain))
    pls <- kids[kid_classes(kids) == "polyline"]
    sum(vapply(pls, function(pl) {
      xs <- as.numeric(pl$x); ys <- as.numeric(pl$y)
      if (length(xs) < 2L) return(0)
      sum(sqrt(diff(xs)^2 + diff(ys)^2))
    }, numeric(1L)))
  }
  expect_gt(con_arc_len(0.15), 0)
  expect_lt(con_arc_len(0.15), con_arc_len(0.35))
  expect_equal(con_arc_len(0.55), con_arc_len(NULL), tolerance = 1e-8)
})
