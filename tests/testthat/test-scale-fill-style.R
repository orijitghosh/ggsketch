# Mappable `fill_style` scales, legend keys, filled geoms, and point/icon reveal (v2.2)

collect_grobs_by_class <- function(g, cls) {
  out <- list()
  if (inherits(g, cls)) out <- list(g)
  if (inherits(g, "gtable")) {
    for (k in g$grobs) out <- c(out, collect_grobs_by_class(k, cls))
  }
  if (inherits(g, "gTree")) {
    for (k in g$children) out <- c(out, collect_grobs_by_class(k, cls))
  } else if (inherits(g, "gList")) {
    for (k in g) out <- c(out, collect_grobs_by_class(k, cls))
  }
  out
}

# ---- sketch_fill_styles() & scales ------------------------------------------

test_that("sketch_fill_styles() lists all 11 supported styles in palette order", {
  expect_identical(
    sketch_fill_styles(),
    c(
      "hachure", "cross_hatch", "dots", "dashed", "zigzag",
      "stipple", "pencil_shade", "scribble", "zigzag_line",
      "solid", "watercolor"
    )
  )
})

test_that("scale_fill_style_discrete() auto-uses style names or hands out defaults", {
  # Auto-named: values already in sketch_fill_styles() draw as themselves
  df_named <- data.frame(
    x = 1:3, y = c(3, 5, 4),
    st = c("dots", "watercolor", "cross_hatch")
  )
  p_named <- ggplot2::ggplot(df_named, ggplot2::aes(x, y, fill_style = st)) +
    geom_sketch_icon(size = 8, seed = 1L)
  expect_identical(ggplot2::layer_data(p_named)$fill_style, df_named$st)

  # General discrete variable gets distinct styles in palette order
  df_gen <- data.frame(x = 1:3, y = 1:3, g = c("b", "a", "c"))
  p_gen <- ggplot2::ggplot(df_gen, ggplot2::aes(x, y, fill_style = g)) +
    geom_sketch_icon(size = 8, seed = 1L)
  expect_identical(
    ggplot2::layer_data(p_gen)$fill_style,
    c("cross_hatch", "hachure", "dots")
  )

  # Explicit `styles` remaps even when values are style names
  p_custom <- p_named +
    scale_fill_style_discrete(styles = c("solid", "dashed", "stipple"))
  expect_identical(
    ggplot2::layer_data(p_custom)$fill_style,
    c("dashed", "stipple", "solid")
  )

  # Validation on bad `styles`
  expect_error(scale_fill_style_discrete(styles = "crayon"), "styles")
  expect_error(scale_fill_style_discrete(styles = character(0)), "styles")
  expect_error(scale_fill_style_discrete(styles = c("hachure", NA)), "styles")

  # Recycling warning when n > length(styles)
  df_many <- data.frame(x = 1:4, y = 1:4, g = letters[1:4])
  p_rec <- ggplot2::ggplot(df_many, ggplot2::aes(x, y, fill_style = g)) +
    geom_sketch_icon(size = 8, seed = 1L) +
    scale_fill_style_discrete(styles = c("hachure", "dots"))
  expect_warning(d_rec <- ggplot2::layer_data(p_rec), "recycled")
  expect_identical(d_rec$fill_style, c("hachure", "dots", "hachure", "dots"))
})

test_that("scale_fill_style_manual() validates values and na.value", {
  df <- data.frame(x = 1:3, y = 1:3, g = c("b", "a", "c"))
  p <- ggplot2::ggplot(df, ggplot2::aes(x, y, fill_style = g)) +
    geom_sketch_icon(size = 8, seed = 1L) +
    scale_fill_style_manual(
      values = c(a = "dots", b = "cross_hatch", c = "solid")
    )
  expect_identical(
    ggplot2::layer_data(p)$fill_style,
    c("cross_hatch", "dots", "solid")
  )

  expect_no_error(scale_fill_style_manual(values = c(a = "dots"), na.value = "solid"))
  expect_no_error(scale_fill_style_manual(values = c(a = "dots"), na.value = NA))
  expect_error(scale_fill_style_manual(values = c("dots", "nope")), "values")
  expect_error(scale_fill_style_manual(values = character(0)), "values")
  expect_error(scale_fill_style_manual(values = c(a = "dots"), na.value = "nope"),
               "na.value")
  expect_error(
    scale_fill_style_manual(values = c(a = "dots"), na.value = c("dots", "solid")),
    "na.value"
  )
  expect_error(scale_fill_style_manual(values = c(a = "dots"), na.value = 1),
               "na.value")
})

test_that("scale_fill_style_identity() and scale_fill_style_continuous() behave properly", {
  df <- data.frame(
    x = 1:3, y = 1:3,
    st = c("solid", "dots", "cross_hatch")
  )
  p_id <- ggplot2::ggplot(df, ggplot2::aes(x, y, fill_style = st)) +
    geom_sketch_icon(size = 8, seed = 1L) +
    scale_fill_style_identity()
  expect_identical(ggplot2::layer_data(p_id)$fill_style, df$st)

  p_cont <- ggplot2::ggplot(df, ggplot2::aes(x, y, fill_style = x)) +
    geom_sketch_icon(size = 8, seed = 1L)
  expect_error(ggplot2::layer_data(p_cont), "continuous.*date/time")

  df_dt <- data.frame(
    x  = 1:3, y = 1:3,
    d  = as.Date("2026-01-01") + 0:2,
    dt = as.POSIXct("2026-01-01 00:00:00", tz = "UTC") + (0:2) * 3600
  )
  p_date <- ggplot2::ggplot(df_dt, ggplot2::aes(x, y, fill_style = d)) +
    geom_sketch_point(shape = 21, size = 6, seed = 1L)
  expect_error(ggplot2::layer_data(p_date), "date/time")

  p_posix <- ggplot2::ggplot(df_dt, ggplot2::aes(x, y, fill_style = dt)) +
    geom_sketch_point(shape = 21, size = 6, seed = 1L)
  expect_error(ggplot2::layer_data(p_posix), "date/time")
})

test_that("scale_fill_style_discrete() excludes watercolor from auto-palette for 11+ levels", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  df11 <- data.frame(
    x   = seq_len(11L),
    y   = seq_len(11L),
    grp = sprintf("g%02d", seq_len(11L))
  )

  p_pt <- ggplot2::ggplot(df11, ggplot2::aes(x, y, fill = grp, fill_style = grp)) +
    geom_sketch_point(shape = 21, size = 6, seed = 1L)
  expect_warning(d_pt <- ggplot2::layer_data(p_pt), "recycled")
  expect_false("watercolor" %in% d_pt$fill_style)
  expect_no_error(suppressWarnings(grid::grid.draw(ggplot2::ggplotGrob(p_pt))))

  p_ic <- ggplot2::ggplot(df11, ggplot2::aes(x, y, fill = grp, fill_style = grp)) +
    geom_sketch_icon(icon = "star", size = 8, seed = 1L)
  expect_warning(d_ic <- ggplot2::layer_data(p_ic), "recycled")
  expect_false("watercolor" %in% d_ic$fill_style)
  expect_no_error(suppressWarnings(grid::grid.draw(ggplot2::ggplotGrob(p_ic))))
})

# ---- Legend keys ------------------------------------------------------------

test_that("draw_key_sketch_polygon/point/icon read data$fill_style", {
  k_poly <- draw_key_sketch_polygon(
    data.frame(colour = "black", fill = "steelblue", linewidth = 0.5,
               linetype = 1, alpha = NA, fill_style = "dots"),
    list(seed = 1L), c(1, 1)
  )
  expect_s3_class(k_poly, "SketchPolygonGrob")
  expect_identical(k_poly$fill_style, "dots")
  expect_equal(k_poly$hachure_gap, 0.09)

  # Default hachure preserves 0.22 gap
  k_hach <- draw_key_sketch_polygon(
    data.frame(colour = "black", fill = "steelblue", linewidth = 0.5,
               linetype = 1, alpha = NA, fill_style = "hachure"),
    list(seed = 1L), c(1, 1)
  )
  expect_identical(k_hach$fill_style, "hachure")
  expect_equal(k_hach$hachure_gap, 0.22)

  # NA data$fill_style falls back to params$fill_style then "hachure"
  k_fb <- draw_key_sketch_polygon(
    data.frame(colour = "black", fill = "steelblue", linewidth = 0.5,
               linetype = 1, alpha = NA, fill_style = NA),
    list(seed = 1L, fill_style = "zigzag"), c(1, 1)
  )
  expect_identical(k_fb$fill_style, "zigzag")

  k_pt <- draw_key_sketch_point(
    data.frame(colour = "black", fill = "gold", shape = 21, size = 3,
               alpha = NA, stroke = 0.5, fill_style = "cross_hatch"),
    list(seed = 1L), c(1, 1)
  )
  expect_s3_class(k_pt, "SketchPointGrob")
  expect_identical(k_pt$fill_style, "cross_hatch")

  k_ic <- draw_key_sketch_icon(
    data.frame(icon = "star", colour = "black", fill = "gold", size = 8,
               fill_style = "dashed"),
    list(seed = 1L), c(1, 1)
  )
  expect_s3_class(k_ic, "SketchIconGrob")
  expect_identical(k_ic$fill_style, "dashed")

  # End-to-end ggplot legend carries distinct fill_style keys
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  df <- data.frame(x = c("A", "B", "C"), y = c(3, 5, 4))
  p_leg <- ggplot2::ggplot(df, ggplot2::aes(x, y, fill_style = x)) +
    geom_sketch_treemap(ggplot2::aes(area = y), seed = 1L) +
    scale_fill_style_manual(values = c(A = "hachure", B = "dots", C = "solid"))
  gt <- ggplot2::ggplotGrob(p_leg)
  guide_idx <- which(grepl("guide-box", gt$layout$name))
  key_polys <- unlist(
    lapply(guide_idx, function(i) collect_grobs_by_class(gt$grobs[[i]], "SketchPolygonGrob")),
    recursive = FALSE
  )
  expect_setequal(vapply(key_polys, `[[`, character(1L), "fill_style"),
                  c("hachure", "dots", "solid"))
})

test_that("draw_key_sketch_boxplot draws whiskers, IQR box with fill_style, and median line", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  withr::local_options(warnPartialMatchDollar = TRUE)

  k <- draw_key_sketch_boxplot(
    data.frame(colour = "black", fill = "steelblue", linewidth = 0.5,
               linetype = 1, alpha = NA, fill_style = "dots"),
    list(seed = 1L), c(1, 1)
  )
  expect_s3_class(k, "gTree")
  polys <- collect_grobs_by_class(k, "SketchPolygonGrob")
  paths <- collect_grobs_by_class(k, "SketchPathGrob")
  expect_length(polys, 1L)
  expect_length(paths, 3L) # lower whisker, upper whisker, median line
  expect_identical(polys[[1L]]$fill_style, "dots")
  expect_equal(polys[[1L]]$hachure_gap, 0.09)
  expect_identical(polys[[1L]]$fill_gp$col, scales::alpha("steelblue", NA))
  expect_no_error(grid::grid.draw(k))

  # Missing fill column with fill_style present triggers zero partial-match warnings
  k_nofill <- expect_no_warning(draw_key_sketch_boxplot(
    data.frame(colour = "grey20", linewidth = 0.5, linetype = 1,
               alpha = NA, fill_style = "hachure"),
    list(seed = 1L), c(1, 1)
  ))
  expect_s3_class(k_nofill, "gTree")
  polys_nf <- collect_grobs_by_class(k_nofill, "SketchPolygonGrob")
  expect_identical(polys_nf[[1L]]$fill_style, "hachure")
  expect_true(is.na(polys_nf[[1L]]$fill_gp$col))
  expect_no_error(grid::grid.draw(k_nofill))

  # NA fill_style falls back to params$fill_style then "solid"
  k_fb <- draw_key_sketch_boxplot(
    data.frame(colour = "black", fill = "gold", linewidth = 0.5,
               linetype = 1, alpha = NA, fill_style = NA),
    list(seed = 1L, fill_style = "cross_hatch"), c(1, 1)
  )
  expect_identical(
    collect_grobs_by_class(k_fb, "SketchPolygonGrob")[[1L]]$fill_style,
    "cross_hatch"
  )

  # End-to-end boxplot legend uses draw_key_sketch_boxplot and preserves fill_style
  p_bp <- ggplot2::ggplot(
    ggplot2::mpg[ggplot2::mpg$drv %in% c("4", "f", "r"), ],
    ggplot2::aes(drv, hwy, fill = drv, fill_style = drv)
  ) +
    geom_sketch_boxplot(seed = 1L) +
    scale_fill_style_manual(values = c("4" = "hachure", "f" = "dots", "r" = "solid"))
  gt <- ggplot2::ggplotGrob(p_bp)
  guide_idx <- which(grepl("guide-box", gt$layout$name))
  bp_polys <- unlist(
    lapply(guide_idx, function(i) collect_grobs_by_class(gt$grobs[[i]], "SketchPolygonGrob")),
    recursive = FALSE
  )
  bp_paths <- unlist(
    lapply(guide_idx, function(i) collect_grobs_by_class(gt$grobs[[i]], "SketchPathGrob")),
    recursive = FALSE
  )
  expect_setequal(vapply(bp_polys, `[[`, character(1L), "fill_style"),
                  c("hachure", "dots", "solid"))
  expect_gte(length(bp_paths), 9L) # 3 keys * 3 lines (2 whiskers + median)
  expect_no_error(grid::grid.draw(gt))
})

test_that("filled geoms keep fill_style out of parameters() so aes_params works uniformly", {
  geoms <- list(
    GeomSketchBoxplot, GeomSketchHex, GeomSketchPie, GeomSketchWaffle,
    GeomSketchSfPolygon, GeomSketchSf, GeomSketchContourFilled,
    GeomSketchIcon, GeomSketchPoint, GeomSketchPointrange,
    GeomSketchCrossbar, GeomSketchTreemap, GeomSketchWaterfall,
    GeomSketchFunnel, GeomSketchPyramid, GeomSketchGantt, GeomSketchRadar
  )
  for (g in geoms) {
    expect_false("fill_style" %in% g$parameters(),
                 info = paste(class(g)[1L], "should not list fill_style in parameters()"))
  }
})

# ---- Mappable fill_style across assigned geoms ------------------------------

test_that("geom_sketch_boxplot supports aes(fill_style = ) and constant fill_style", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(
    ggplot2::mpg[ggplot2::mpg$drv %in% c("4", "f", "r"), ],
    ggplot2::aes(drv, hwy, fill = drv, fill_style = drv)
  ) +
    geom_sketch_boxplot(seed = 1L) +
    scale_fill_style_manual(values = c("4" = "hachure", "f" = "dots", "r" = "solid"))
  polys <- collect_grobs_by_class(ggplot2::layer_grob(p)[[1L]], "SketchPolygonGrob")
  expect_setequal(vapply(polys, `[[`, character(1L), "fill_style"),
                  c("hachure", "dots", "solid"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p)))

  # Constant fill_style backwards compatibility + validation
  p_const <- ggplot2::ggplot(ggplot2::mpg, ggplot2::aes(drv, hwy)) +
    geom_sketch_boxplot(fill = "skyblue", fill_style = "cross_hatch", seed = 1L)
  polys_c <- collect_grobs_by_class(ggplot2::layer_grob(p_const)[[1L]], "SketchPolygonGrob")
  expect_true(all(vapply(polys_c, `[[`, character(1L), "fill_style") == "cross_hatch"))
  expect_error(geom_sketch_boxplot(fill_style = "crayon"), "fill_style")
})

test_that("geom_sketch_pie and geom_sketch_donut support aes(fill_style = )", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  df <- data.frame(group = c("A", "B", "C"), amount = c(40, 35, 25))
  p <- ggplot2::ggplot(df, ggplot2::aes(amount = amount, fill = group, fill_style = group)) +
    geom_sketch_pie(seed = 1L) +
    scale_fill_style_manual(values = c(A = "hachure", B = "dots", C = "solid"))
  wedges <- collect_grobs_by_class(ggplot2::layer_grob(p)[[1L]], "SketchWedgeGrob")
  expect_length(wedges, 3L)
  expect_identical(vapply(wedges, `[[`, character(1L), "fill_style"),
                   c("hachure", "dots", "solid"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p)))

  # Constant fill_style still produces a single batched SketchWedgeGrob
  p_const <- ggplot2::ggplot(df, ggplot2::aes(amount = amount, fill = group)) +
    geom_sketch_donut(fill_style = "cross_hatch", seed = 1L)
  g_c <- ggplot2::layer_grob(p_const)[[1L]]
  expect_s3_class(g_c, "SketchWedgeGrob")
  expect_identical(g_c$fill_style, "cross_hatch")
  expect_error(geom_sketch_pie(fill_style = "nope"), "fill_style")
})

test_that("geom_sketch_waffle supports aes(fill_style = ) for squares and icons", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  df <- data.frame(grp = c("A", "B", "C"), val = c(50, 30, 20))

  p_sq <- ggplot2::ggplot(df, ggplot2::aes(fill = grp, weight = val, fill_style = grp)) +
    geom_sketch_waffle(cells = 10L, n_rows = 2L, seed = 1L) +
    scale_fill_style_manual(values = c(A = "hachure", B = "dots", C = "solid"))
  polys <- collect_grobs_by_class(ggplot2::layer_grob(p_sq)[[1L]], "SketchPolygonGrob")
  expect_length(polys, 10L)
  expect_setequal(vapply(polys, `[[`, character(1L), "fill_style"),
                  c("hachure", "dots", "solid"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p_sq)))

  p_ic <- ggplot2::ggplot(df, ggplot2::aes(fill = grp, weight = val, fill_style = grp)) +
    geom_sketch_waffle(icon = "star", cells = 10L, n_rows = 2L, seed = 1L) +
    scale_fill_style_manual(values = c(A = "solid", B = "hachure", C = "watercolor"))
  ic_grob <- ggplot2::layer_grob(p_ic)[[1L]]
  expect_s3_class(ic_grob, "SketchIconGrob")
  expect_setequal(unique(ic_grob$fill_style), c("solid", "hachure", "watercolor"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p_ic)))
})

test_that("geom_sketch_sf supports aes(fill_style = ) per polygon feature", {
  skip_if_not_installed("sf")
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  sq <- function(dx) {
    sf::st_polygon(list(rbind(
      c(dx, 0), c(dx + 1, 0), c(dx + 1, 1), c(dx, 1), c(dx, 0)
    )))
  }
  sf_df <- sf::st_sf(
    kind = c("A", "B", "C"),
    geometry = sf::st_sfc(sq(0), sq(2), sq(4))
  )
  p <- ggplot2::ggplot(sf_df) +
    geom_sketch_sf(ggplot2::aes(fill = kind, fill_style = kind), seed = 1L) +
    scale_fill_style_manual(values = c(A = "hachure", B = "dots", C = "watercolor"))
  bands <- collect_grobs_by_class(ggplot2::layer_grob(p)[[1L]], "SketchBandGrob")
  expect_length(bands, 3L)
  expect_identical(vapply(bands, `[[`, character(1L), "fill_style"),
                   c("hachure", "dots", "watercolor"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p)))
})

test_that("geom_sketch_icon supports aes(fill_style = ) with mixed styles", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  df <- data.frame(x = 1:3, y = 1:3, g = c("A", "B", "C"))
  p <- ggplot2::ggplot(df, ggplot2::aes(x, y, fill = g, fill_style = g)) +
    geom_sketch_icon(icon = "house", size = 10, seed = 1L) +
    scale_fill_style_manual(values = c(A = "solid", B = "hachure", C = "watercolor"))
  g <- ggplot2::layer_grob(p)[[1L]]
  expect_s3_class(g, "SketchIconGrob")
  expect_identical(g$fill_style, c("solid", "hachure", "watercolor"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p)))
  mc <- grid::makeContent(g)
  expect_s3_class(mc$children[[1L]], "pathgrob")
})

test_that("geom_sketch_point supports aes(fill_style = ) on shape 21 and refuses watercolor", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  df <- data.frame(x = 1:3, y = 1:3, g = c("A", "B", "C"))
  p <- ggplot2::ggplot(df, ggplot2::aes(x, y, fill = g, fill_style = g)) +
    geom_sketch_point(shape = 21, size = 8, seed = 1L) +
    scale_fill_style_manual(values = c(A = "solid", B = "hachure", C = "dots"))
  g <- ggplot2::layer_grob(p)[[1L]]
  expect_s3_class(g, "SketchPointGrob")
  expect_identical(g$fill_style, c("solid", "hachure", "dots"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p)))
  mc <- grid::makeContent(g)
  expect_s3_class(mc$children[[1L]], "polygon")

  # Mapping watercolor to points aborts clearly
  p_wc <- ggplot2::ggplot(df, ggplot2::aes(x, y, fill = g, fill_style = g)) +
    geom_sketch_point(shape = 21, size = 8, seed = 1L) +
    scale_fill_style_manual(values = c(A = "solid", B = "hachure", C = "watercolor"))
  expect_error(ggplot2::ggplotGrob(p_wc), "watercolor")
})

test_that("geom_sketch_crossbar and geom_sketch_pointrange support aes(fill_style = )", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  df <- data.frame(x = 1:3, y = c(2, 4, 3), lo = c(1, 3, 2), hi = c(3, 5, 4),
                   g = c("A", "B", "C"))
  p_cb <- ggplot2::ggplot(df, ggplot2::aes(x, y, ymin = lo, ymax = hi,
                                           fill = g, fill_style = g)) +
    geom_sketch_crossbar(seed = 1L) +
    scale_fill_style_manual(values = c(A = "hachure", B = "dots", C = "solid"))
  polys <- collect_grobs_by_class(ggplot2::layer_grob(p_cb)[[1L]], "SketchPolygonGrob")
  expect_identical(vapply(polys, `[[`, character(1L), "fill_style"),
                   c("hachure", "dots", "solid"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p_cb)))

  p_pr <- ggplot2::ggplot(df, ggplot2::aes(x, y, ymin = lo, ymax = hi,
                                           fill = g, fill_style = g)) +
    geom_sketch_pointrange(shape = 21, size = 2, seed = 1L) +
    scale_fill_style_manual(values = c(A = "solid", B = "hachure", C = "cross_hatch"))
  pts <- collect_grobs_by_class(ggplot2::layer_grob(p_pr)[[1L]], "SketchPointGrob")
  expect_identical(vapply(pts, `[[`, character(1L), "fill_style"),
                   c("solid", "hachure", "cross_hatch"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p_pr)))
})

test_that("geom_sketch_treemap, waterfall, funnel, pyramid, gantt, radar support aes(fill_style = )", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())

  # Treemap
  tm <- data.frame(grp = c("A", "B", "C"), val = c(50, 30, 20))
  p_tm <- ggplot2::ggplot(tm, ggplot2::aes(area = val, fill = grp, fill_style = grp)) +
    geom_sketch_treemap(seed = 1L) +
    scale_fill_style_manual(values = c(A = "hachure", B = "dots", C = "solid"))
  polys_tm <- collect_grobs_by_class(ggplot2::layer_grob(p_tm)[[1L]], "SketchPolygonGrob")
  expect_setequal(vapply(polys_tm, `[[`, character(1L), "fill_style"),
                  c("hachure", "dots", "solid"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p_tm)))

  # Waterfall
  wf <- data.frame(
    step = factor(c("Start", "Up", "Down", "End"),
                  levels = c("Start", "Up", "Down", "End")),
    delta = c(100, 40, -25, 0),
    kind  = c("relative", "relative", "relative", "total")
  )
  p_wf <- ggplot2::ggplot(wf, ggplot2::aes(step, delta, measure = kind,
                                           fill_style = ggplot2::after_stat(change))) +
    geom_sketch_waterfall(seed = 1L) +
    scale_fill_style_manual(values = c(increase = "hachure", decrease = "cross_hatch",
                                       total = "solid"))
  polys_wf <- collect_grobs_by_class(ggplot2::layer_grob(p_wf)[[1L]], "SketchPolygonGrob")
  expect_setequal(vapply(polys_wf, `[[`, character(1L), "fill_style"),
                  c("hachure", "cross_hatch", "solid"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p_wf)))

  # Funnel
  fn <- data.frame(stage = factor(c("A", "B", "C"), levels = c("C", "B", "A")),
                   n = c(100, 60, 25))
  p_fn <- ggplot2::ggplot(fn, ggplot2::aes(n, stage, fill = stage, fill_style = stage)) +
    geom_sketch_funnel(seed = 1L) +
    scale_fill_style_manual(values = c(A = "hachure", B = "dots", C = "solid"))
  polys_fn <- collect_grobs_by_class(ggplot2::layer_grob(p_fn)[[1L]], "SketchPolygonGrob")
  expect_setequal(vapply(polys_fn, `[[`, character(1L), "fill_style"),
                  c("hachure", "dots", "solid"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p_fn)))

  # Pyramid
  pyr <- data.frame(
    age = factor(rep(c("Young", "Old"), 2), levels = c("Young", "Old")),
    sex = rep(c("F", "M"), each = 2),
    n   = c(40, 25, 45, 20)
  )
  p_pyr <- ggplot2::ggplot(pyr, ggplot2::aes(n, age, side = sex, fill = sex,
                                             fill_style = sex)) +
    geom_sketch_pyramid(seed = 1L) +
    scale_fill_style_manual(values = c(F = "hachure", M = "cross_hatch"))
  polys_pyr <- collect_grobs_by_class(ggplot2::layer_grob(p_pyr)[[1L]], "SketchPolygonGrob")
  expect_setequal(vapply(polys_pyr, `[[`, character(1L), "fill_style"),
                  c("hachure", "cross_hatch"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p_pyr)))

  # Gantt (with progress overlay remaining solid)
  gn <- data.frame(
    task = factor(c("Plan", "Build", "Test"), levels = c("Test", "Build", "Plan")),
    start = c(1, 3, 6), end = c(4, 7, 9), done = c(1, 0.5, 0)
  )
  p_gn <- ggplot2::ggplot(gn, ggplot2::aes(x = start, xend = end, y = task,
                                           fill = task, fill_style = task,
                                           progress = done)) +
    geom_sketch_gantt(seed = 1L) +
    scale_fill_style_manual(values = c(Plan = "hachure", Build = "dots", Test = "dashed"))
  gn_polys  <- collect_grobs_by_class(ggplot2::layer_grob(p_gn)[[1L]], "SketchPolygonGrob")
  expect_length(gn_polys, 5L)
  bar_polys <- gn_polys[1:3]
  ov_polys  <- gn_polys[4:5]
  expect_setequal(vapply(bar_polys, `[[`, character(1L), "fill_style"),
                  c("hachure", "dots", "dashed"))
  expect_true(all(vapply(ov_polys, `[[`, character(1L), "fill_style") == "solid"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p_gn)))

  # Radar
  rad <- data.frame(
    axis  = rep(c("Speed", "Power", "Range", "Control"), 2),
    value = c(8, 6, 9, 5, 5, 9, 4, 8),
    who   = rep(c("A", "B"), each = 4)
  )
  p_rad <- ggplot2::ggplot(rad, ggplot2::aes(axis = axis, value = value,
                                             group = who, colour = who,
                                             fill = who, fill_style = who)) +
    geom_sketch_radar(seed = 1L) +
    scale_fill_style_manual(values = c(A = "hachure", B = "dots"))
  polys_rad <- collect_grobs_by_class(ggplot2::layer_grob(p_rad)[[1L]], "SketchPolygonGrob")
  expect_setequal(vapply(polys_rad, `[[`, character(1L), "fill_style"),
                  c("hachure", "dots"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p_rad)))
})

test_that("geom_sketch_contour_filled and geom_sketch_hex support aes(fill_style = )", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p_cf <- ggplot2::ggplot(ggplot2::faithfuld,
                          ggplot2::aes(waiting, eruptions, z = density)) +
    geom_sketch_contour_filled(
      ggplot2::aes(fill_style = ggplot2::after_stat(level)),
      bins = 3L, seed = 1L
    ) +
    scale_fill_style_discrete(styles = c("solid", "hachure", "dots"))
  bands <- collect_grobs_by_class(ggplot2::layer_grob(p_cf)[[1L]], "SketchBandGrob")
  expect_gt(length(unique(vapply(bands, `[[`, character(1L), "fill_style"))), 1L)
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p_cf)))

  skip_if_not_installed("hexbin")
  p_hx <- ggplot2::ggplot(datasets::faithful, ggplot2::aes(eruptions, waiting)) +
    geom_sketch_hex(bins = 6L, fill_style = "cross_hatch", seed = 1L)
  polys_hx <- collect_grobs_by_class(ggplot2::layer_grob(p_hx)[[1L]], "SketchPolygonGrob")
  expect_true(all(vapply(polys_hx, `[[`, character(1L), "fill_style") == "cross_hatch"))
  expect_no_error(grid::grid.draw(ggplot2::ggplotGrob(p_hx)))
})

# ---- Stroke-by-stroke reveal in SketchPointGrob & SketchIconGrob ------------

test_that("makeContent.SketchPointGrob reveals progressively and is bit-identical when unset", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())

  # Unfilled points
  g_open <- sketch_point_grob(
    x = c(0.2, 0.5, 0.8), y = c(0.5, 0.5, 0.5),
    size = 4, shape = 1, seed = 1L
  )
  full_open <- grid::makeContent(g_open)$children[[1L]]
  withr::with_options(list(ggsketch.reveal = 1), {
    rev1 <- grid::makeContent(g_open)$children[[1L]]
    expect_identical(as.numeric(rev1$x), as.numeric(full_open$x))
    expect_identical(as.numeric(rev1$y), as.numeric(full_open$y))
    expect_identical(rev1$id, full_open$id)
    expect_identical(rev1$gp, full_open$gp)
  })
  withr::with_options(list(ggsketch.reveal = 0), {
    expect_s3_class(grid::makeContent(g_open)$children[[1L]], "null")
  })
  withr::with_options(list(ggsketch.reveal = 0.4), {
    mid <- grid::makeContent(g_open)$children[[1L]]
    expect_s3_class(mid, "polyline")
    expect_lt(length(mid$x), length(full_open$x))
  })

  # Filled points (mixed solid + hatched)
  g_fill <- sketch_point_grob(
    x = c(0.2, 0.5, 0.8), y = c(0.5, 0.5, 0.5),
    size = 8, shape = 21,
    fill = c("tomato", "steelblue", "gold"),
    fill_style = c("solid", "hachure", "dots"),
    gp = grid::gpar(col = "black"), seed = 1L
  )
  full_fill <- grid::makeContent(g_fill)
  withr::with_options(list(ggsketch.reveal = 0), {
    expect_s3_class(grid::makeContent(g_fill)$children[[1L]], "null")
  })
  withr::with_options(list(ggsketch.reveal = 0.25), {
    early <- grid::makeContent(g_fill)$children[[1L]]
    expect_s3_class(early, "polygon")
    # Early phase (t = 0.25 -> fill = 0): outlines only, no solid fills yet
    expect_true(all(is.na(early$gp$fill)))
    expect_lt(length(early$x), length(full_fill$children[[1L]]$x))
  })
  withr::with_options(list(ggsketch.reveal = 0.75), {
    late <- grid::makeContent(g_fill)$children[[1L]]
    expect_s3_class(late, "polygon")
    expect_gt(length(late$x), 0L)
    expect_lte(length(late$x), length(full_fill$children[[1L]]$x))
  })
})

test_that("makeContent.SketchIconGrob reveals progressively across solid, hatched, and watercolor", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())

  g_ic <- sketch_icon_grob(
    x = c(0.2, 0.5, 0.8), y = c(0.5, 0.5, 0.5),
    icon = c("house", "star", "heart"), size = 0.6,
    paint = c("tomato", "steelblue", "gold"),
    fill_style = c("solid", "hachure", "watercolor"),
    gp = grid::gpar(col = "black"), seed = 1L
  )
  full_ic <- grid::makeContent(g_ic)$children[[1L]]
  withr::with_options(list(ggsketch.reveal = 1), {
    rev1 <- grid::makeContent(g_ic)$children[[1L]]
    expect_identical(as.numeric(rev1$x), as.numeric(full_ic$x))
    expect_identical(as.numeric(rev1$y), as.numeric(full_ic$y))
    expect_identical(rev1$id, full_ic$id)
    expect_identical(rev1$pathId, full_ic$pathId)
    expect_identical(rev1$gp, full_ic$gp)
  })
  withr::with_options(list(ggsketch.reveal = 0), {
    expect_s3_class(grid::makeContent(g_ic)$children[[1L]], "null")
  })
  withr::with_options(list(ggsketch.reveal = 0.25), {
    early <- grid::makeContent(g_ic)$children[[1L]]
    expect_s3_class(early, "pathgrob")
    expect_true(all(is.na(early$gp$fill)))
    expect_lt(length(early$x), length(full_ic$x))
  })
  withr::with_options(list(ggsketch.reveal = 0.7), {
    late <- grid::makeContent(g_ic)$children[[1L]]
    expect_s3_class(late, "pathgrob")
    expect_lt(length(late$x), length(full_ic$x))
  })
})

test_that("draw_key_sketch_* tolerate partial or empty data frames without gpar length-0 errors", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(1, "in"),
                                    height = grid::unit(1, "in")))
  on.exit(grid::popViewport(), add = TRUE, after = FALSE)

  partial_cases <- list(
    data.frame(fill = "tomato"),
    data.frame(colour = "navy"),
    data.frame(x = 1)
  )
  key_fns <- list(
    draw_key_sketch_path,
    draw_key_sketch_medium,
    draw_key_sketch_point,
    draw_key_sketch_icon,
    draw_key_sketch_polygon,
    draw_key_sketch_boxplot
  )
  for (d in partial_cases) {
    for (fn in key_fns) {
      g <- expect_no_error(fn(d, list(seed = 1L), c(6, 6)))
      expect_no_error(grid::grid.draw(g))
    }
  }
})
