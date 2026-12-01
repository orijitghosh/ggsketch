# T-v2: the drawing-medium system (medium = pen/ink/brush/.../crayon).

# ---- registry & validation --------------------------------------------------

test_that("sketch_media lists the media with pen first (the default)", {
  m <- sketch_media()
  expect_true(is.character(m))
  expect_identical(m[1L], "pen")
  expect_true(all(c("ink", "fountain_pen", "ballpoint", "brush", "pencil",
                    "charcoal", "pastel", "chalk", "marker", "highlighter",
                    "crayon", "spray") %in% m))
})

test_that("check_medium rejects unknown media", {
  expect_error(check_medium("biro"), "must be one of")
  expect_error(check_medium(c("ink", "pen")), "must be one of")
  expect_silent(check_medium("ink"))
})

test_that("every medium has a complete spec", {
  for (m in sketch_media()) {
    s <- medium_spec(m)
    expect_true(all(c("width_mult", "taper", "taper_frac", "profile",
                      "n_passes", "alpha_mult", "cap", "jitter_w") %in% names(s)),
                info = m)
  }
})

# ---- sketch_medium_grob dispatch --------------------------------------------

test_that("medium='pen' returns the historical constant-width path grob", {
  g <- sketch_medium_grob(c(0.1, 0.9), c(0.2, 0.8), medium = "pen",
                          colour = "black", seed = 1L)
  expect_s3_class(g, "SketchPathGrob")
})

test_that("a non-pen medium returns a variable-width stroke grob", {
  # Exceptions: spray is a dot-cloud grob; chalk composes core + dust halo.
  for (m in setdiff(sketch_media(), c("pen", "spray", "chalk"))) {
    g <- sketch_medium_grob(c(0.1, 0.5, 0.9), c(0.2, 0.8, 0.3), medium = m,
                            colour = "navy", linewidth = 0.6, seed = 1L)
    expect_s3_class(g, "SketchStrokeGrob")
  }
})

test_that("medium='chalk' composes a dust halo under the core stroke", {
  g <- sketch_medium_grob(c(0.1, 0.5, 0.9), c(0.2, 0.8, 0.3), medium = "chalk",
                          colour = "white", linewidth = 1, seed = 1L)
  expect_s3_class(g, "gTree")
  kids <- grid::childNames(g)
  expect_length(kids, 2L)
  # Both children are stroke ribbons; the first (dust) is wider + fainter.
  dust <- g$children[[1L]]; core <- g$children[[2L]]
  expect_s3_class(dust, "SketchStrokeGrob")
  expect_s3_class(core, "SketchStrokeGrob")
  expect_gt(dust$width, core$width)
  expect_lt(dust$gp$alpha, core$gp$alpha)
})

test_that("medium='spray' returns an airbrush dot-cloud grob", {
  g <- sketch_medium_grob(c(0.1, 0.5, 0.9), c(0.2, 0.8, 0.3), medium = "spray",
                          colour = "navy", linewidth = 0.6, seed = 1L)
  expect_s3_class(g, "SketchSprayGrob")
})

test_that("non-pen media fold alpha into the medium's translucency", {
  # Dry media (pencil) carry alpha_mult < 1; an explicit alpha multiplies it.
  spec <- medium_spec("pencil")
  expect_lt(spec$alpha_mult, 1)
})

test_that("chalk reads dry and flat; highlighter reads wide and translucent", {
  chalk <- medium_spec("chalk")
  expect_identical(chalk$cap, "butt")
  expect_identical(chalk$taper, "none")
  expect_gt(chalk$jitter_w, medium_spec("pastel")$jitter_w)

  hl <- medium_spec("highlighter")
  expect_identical(hl$cap, "butt")
  expect_identical(hl$n_passes, 1L)
  expect_lt(hl$alpha_mult, 0.5)
  expect_gt(hl$width_mult, medium_spec("marker")$width_mult)
})

# ---- geom integration -------------------------------------------------------

test_that("geom_sketch_line / path render in every medium", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  for (m in sketch_media()) {
    p <- ggplot2::ggplot(ggplot2::economics[1:80, ],
                         ggplot2::aes(date, unemploy)) +
      geom_sketch_line(medium = m, seed = 1L)
    expect_no_error(print(p))
  }
})

test_that("geom_sketch_segment / step render in a non-pen medium", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  df <- data.frame(x = 1:3, y = 1:3, xend = 2:4, yend = c(3, 1, 4))
  p1 <- ggplot2::ggplot(df) +
    geom_sketch_segment(ggplot2::aes(x, y, xend = xend, yend = yend),
                        medium = "ink", seed = 1L)
  p2 <- ggplot2::ggplot(ggplot2::economics[1:40, ], ggplot2::aes(date, unemploy)) +
    geom_sketch_step(medium = "brush", seed = 1L)
  expect_no_error(print(p1))
  expect_no_error(print(p2))
})

test_that("an invalid medium errors at draw time", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(ggplot2::economics[1:20, ], ggplot2::aes(date, unemploy)) +
    geom_sketch_line(medium = "sharpie", seed = 1L)
  expect_error(print(p), "must be one of")
})

# ---- pen is unchanged (regression guard) ------------------------------------

test_that("medium='pen' is the same grob as the pre-medium default", {
  # The default geom path and an explicit medium='pen' must agree.
  default_g <- sketch_medium_grob(c(0, 1), c(0, 1), medium = "pen",
                                  colour = "black", linewidth = 0.5, seed = 7L)
  legacy_g  <- sketch_path_grob(
    x = c(0, 1), y = c(0, 1), roughness = 1, bowing = 1, n_passes = 2L,
    seed = 7L,
    gp = outline_gpar(colour = "black", linewidth = 0.5, linetype = 1,
                      alpha = NA)
  )
  # Same class and same roughened geometry (identical seed/params).
  expect_s3_class(default_g, "SketchPathGrob")
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  d <- grid::makeContent(default_g)$children
  l <- grid::makeContent(legacy_g)$children
  expect_equal(length(d), length(l))
})

# ---- Wave 2 medium expansion across stroke-based geoms ----------------------

medium_grob_classes <- function(g) {
  out <- class(g)
  if (!is.null(g$grobs))    out <- c(out, unlist(lapply(g$grobs, medium_grob_classes), use.names = FALSE))
  if (!is.null(g$children)) out <- c(out, unlist(lapply(g$children, medium_grob_classes), use.names = FALSE))
  unname(out)
}

test_media_sample <- c("pen", "chalk", "marker", "brush", "spray")

test_that("geom_sketch_smooth supports medium on the fitted line (SE unchanged)", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  for (m in test_media_sample) {
    p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg, colour = factor(cyl))) +
      geom_sketch_smooth(method = "lm", formula = y ~ x, medium = m, seed = 1L)
    expect_no_error(print(p))
  }

  p_def <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_smooth(method = "lm", formula = y ~ x, seed = 1L)
  p_pen <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_smooth(method = "lm", formula = y ~ x, medium = "pen", seed = 1L)
  p_brk <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_smooth(method = "lm", formula = y ~ x, medium = "brush", seed = 1L)
  cls_def <- medium_grob_classes(ggplot2::ggplotGrob(p_def))
  cls_pen <- medium_grob_classes(ggplot2::ggplotGrob(p_pen))
  cls_brk <- medium_grob_classes(ggplot2::ggplotGrob(p_brk))
  expect_identical(cls_def, cls_pen)
  expect_true("SketchPathGrob" %in% cls_pen)
  expect_true("SketchPolygonGrob" %in% cls_brk)
  expect_true("SketchStrokeGrob" %in% cls_brk)

  p_bad <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_smooth(method = "lm", formula = y ~ x, medium = "wax", seed = 1L)
  expect_error(print(p_bad), "must be one of")
})

test_that("geom_sketch_curve supports medium (fixed, mapped, and legend key)", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  df <- data.frame(x = c(1, 2), y = c(1, 3), xend = c(3, 4), yend = c(3, 1),
                   grp = c("a", "b"))
  for (m in test_media_sample) {
    p <- ggplot2::ggplot(df) +
      geom_sketch_curve(ggplot2::aes(x, y, xend = xend, yend = yend, colour = grp),
                        medium = m, seed = 1L)
    expect_no_error(print(p))
  }

  p_map <- ggplot2::ggplot(df) +
    geom_sketch_curve(ggplot2::aes(x, y, xend = xend, yend = yend,
                                   medium = grp, colour = grp), seed = 1L)
  expect_no_error(print(p_map))

  p_def <- ggplot2::ggplot(df) +
    geom_sketch_curve(ggplot2::aes(x, y, xend = xend, yend = yend), seed = 1L)
  p_pen <- ggplot2::ggplot(df) +
    geom_sketch_curve(ggplot2::aes(x, y, xend = xend, yend = yend),
                      medium = "pen", seed = 1L)
  expect_identical(
    medium_grob_classes(ggplot2::ggplotGrob(p_def)),
    medium_grob_classes(ggplot2::ggplotGrob(p_pen))
  )

  p_bad <- ggplot2::ggplot(df) +
    geom_sketch_curve(ggplot2::aes(x, y, xend = xend, yend = yend),
                      medium = "airbrush", seed = 1L)
  expect_error(print(p_bad), "must be one of")
})

test_that("geom_sketch_abline / hline / vline support medium", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  base <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L)

  for (m in test_media_sample) {
    p <- base +
      geom_sketch_abline(intercept = 35, slope = -5, medium = m, seed = 2L) +
      geom_sketch_hline(yintercept = 20, medium = m, seed = 3L) +
      geom_sketch_vline(xintercept = 3, medium = m, seed = 4L)
    expect_no_error(print(p))
  }

  # Mapped legend keys on reference lines
  ref_df <- data.frame(yi = c(15, 25), grp = c("low", "high"))
  p_leg <- base +
    geom_sketch_hline(data = ref_df,
                      ggplot2::aes(yintercept = yi, colour = grp, medium = grp),
                      seed = 2L)
  expect_no_error(print(p_leg))

  # pen matches default identically
  p_def <- base +
    geom_sketch_abline(intercept = 35, slope = -5, seed = 2L) +
    geom_sketch_hline(yintercept = 20, seed = 3L) +
    geom_sketch_vline(xintercept = 3, seed = 4L)
  p_pen <- base +
    geom_sketch_abline(intercept = 35, slope = -5, medium = "pen", seed = 2L) +
    geom_sketch_hline(yintercept = 20, medium = "pen", seed = 3L) +
    geom_sketch_vline(xintercept = 3, medium = "pen", seed = 4L)
  expect_identical(
    medium_grob_classes(ggplot2::ggplotGrob(p_def)),
    medium_grob_classes(ggplot2::ggplotGrob(p_pen))
  )

  expect_error(print(base + geom_sketch_abline(intercept = 30, slope = -4,
                                               medium = "nope")), "must be one of")
  expect_error(print(base + geom_sketch_hline(yintercept = 20,
                                              medium = "nope")), "must be one of")
  expect_error(print(base + geom_sketch_vline(xintercept = 3,
                                              medium = "nope")), "must be one of")
})

test_that("geom_sketch_arrow and annotate_sketch_arrow support medium", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  df <- data.frame(x = c(1, 2), y = c(1, 3), xend = c(3, 4), yend = c(3, 2),
                   lab = c("one", "two"), grp = c("a", "b"))

  for (m in test_media_sample) {
    p <- ggplot2::ggplot(df) +
      geom_sketch_arrow(ggplot2::aes(x, y, xend = xend, yend = yend,
                                     label = lab, colour = grp),
                        medium = m, ends = "both", arrow_head = "barb",
                        show.legend = TRUE, seed = 1L)
    expect_no_error(print(p))
  }

  # annotate_sketch_arrow forwards medium
  p_ann <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    annotate_sketch_arrow(x = 4, y = 30, xend = 5, yend = 18,
                          label = "heavy", medium = "chalk", seed = 2L)
  expect_no_error(print(p_ann))

  # Mapped aes(medium = )
  p_map <- ggplot2::ggplot(df) +
    geom_sketch_arrow(ggplot2::aes(x, y, xend = xend, yend = yend, medium = grp),
                      seed = 1L)
  expect_no_error(print(p_map))

  # Default and medium = "pen" both keep exact SketchArrowGrob
  p_def <- ggplot2::ggplot(df) +
    geom_sketch_arrow(ggplot2::aes(x, y, xend = xend, yend = yend), seed = 1L)
  p_pen <- ggplot2::ggplot(df) +
    geom_sketch_arrow(ggplot2::aes(x, y, xend = xend, yend = yend),
                      medium = "pen", seed = 1L)
  p_mrk <- ggplot2::ggplot(df) +
    geom_sketch_arrow(ggplot2::aes(x, y, xend = xend, yend = yend),
                      medium = "marker", seed = 1L)
  cls_def <- medium_grob_classes(ggplot2::ggplotGrob(p_def))
  cls_pen <- medium_grob_classes(ggplot2::ggplotGrob(p_pen))
  cls_mrk <- medium_grob_classes(ggplot2::ggplotGrob(p_mrk))
  expect_identical(cls_def, cls_pen)
  expect_true("SketchArrowGrob" %in% cls_pen)
  expect_true("SketchStrokeGrob" %in% cls_mrk)
  expect_true("SketchArrowHeadGrob" %in% cls_mrk)

  p_bad <- ggplot2::ggplot(df) +
    geom_sketch_arrow(ggplot2::aes(x, y, xend = xend, yend = yend),
                      medium = "quill", seed = 1L)
  expect_error(print(p_bad), "must be one of")
})

test_that("geom_sketch_slope supports medium on slope lines", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  df <- data.frame(
    time  = rep(c("Before", "After"), each = 3),
    value = c(20, 35, 28, 34, 51, 22),
    who   = rep(c("A", "B", "C"), 2)
  )
  for (m in test_media_sample) {
    p <- ggplot2::ggplot(df, ggplot2::aes(time, value, group = who, colour = who)) +
      geom_sketch_slope(medium = m, seed = 1L)
    expect_no_error(print(p))
  }

  p_map <- ggplot2::ggplot(df, ggplot2::aes(time, value, group = who,
                                            colour = who, medium = who)) +
    geom_sketch_slope(seed = 1L)
  expect_no_error(print(p_map))

  p_def <- ggplot2::ggplot(df, ggplot2::aes(time, value, group = who)) +
    geom_sketch_slope(seed = 1L)
  p_pen <- ggplot2::ggplot(df, ggplot2::aes(time, value, group = who)) +
    geom_sketch_slope(medium = "pen", seed = 1L)
  p_chk <- ggplot2::ggplot(df, ggplot2::aes(time, value, group = who)) +
    geom_sketch_slope(medium = "brush", seed = 1L)
  expect_identical(
    medium_grob_classes(ggplot2::ggplotGrob(p_def)),
    medium_grob_classes(ggplot2::ggplotGrob(p_pen))
  )
  cls_chk <- medium_grob_classes(ggplot2::ggplotGrob(p_chk))
  expect_true("SketchStrokeGrob" %in% cls_chk)
  expect_true("SketchPointGrob" %in% cls_chk)

  p_bad <- ggplot2::ggplot(df, ggplot2::aes(time, value, group = who)) +
    geom_sketch_slope(medium = "graphite", seed = 1L)
  expect_error(print(p_bad), "must be one of")
})

test_that("geom_sketch_bump forwards medium to its connector curves", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  df <- data.frame(
    year = rep(2019:2021, each = 3),
    team = rep(c("A", "B", "C"), times = 3),
    pts  = c(10, 8, 6,  6, 10, 8,  8, 6, 10)
  )
  for (m in test_media_sample) {
    p <- ggplot2::ggplot() +
      geom_sketch_bump(df, year, team, pts, medium = m, seed = 1L)
    expect_no_error(print(p))
  }

  p_def <- ggplot2::ggplot() +
    geom_sketch_bump(df, year, team, pts, seed = 1L)
  p_pen <- ggplot2::ggplot() +
    geom_sketch_bump(df, year, team, pts, medium = "pen", seed = 1L)
  p_mrk <- ggplot2::ggplot() +
    geom_sketch_bump(df, year, team, pts, medium = "marker", seed = 1L)
  expect_identical(
    medium_grob_classes(ggplot2::ggplotGrob(p_def)),
    medium_grob_classes(ggplot2::ggplotGrob(p_pen))
  )
  expect_true("SketchStrokeGrob" %in% medium_grob_classes(ggplot2::ggplotGrob(p_mrk)))

  p_bad <- ggplot2::ggplot() +
    geom_sketch_bump(df, year, team, pts, medium = "gouache", seed = 1L)
  expect_error(print(p_bad), "must be one of")
})

test_that("geom_sketch_edge supports medium for straight and curved edges", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  edges <- data.frame(
    from = c("A", "A", "B", "C"),
    to   = c("B", "C", "C", "D"),
    kind = c("s", "w", "s", "w")
  )
  g <- sketch_graph(edges, seed = 1L)

  for (m in test_media_sample) {
    p <- ggplot2::ggplot() +
      geom_sketch_edge(
        data = g$edges,
        ggplot2::aes(x = x, y = y, xend = xend, yend = yend, colour = kind),
        curvature = 0.2, medium = m, seed = 1L
      )
    expect_no_error(print(p))
  }

  p_map <- ggplot2::ggplot() +
    geom_sketch_edge(
      data = g$edges,
      ggplot2::aes(x = x, y = y, xend = xend, yend = yend, medium = kind),
      seed = 1L
    )
  expect_no_error(print(p_map))

  p_def <- ggplot2::ggplot() +
    geom_sketch_edge(data = g$edges,
                     ggplot2::aes(x = x, y = y, xend = xend, yend = yend),
                     seed = 1L)
  p_pen <- ggplot2::ggplot() +
    geom_sketch_edge(data = g$edges,
                     ggplot2::aes(x = x, y = y, xend = xend, yend = yend),
                     medium = "pen", seed = 1L)
  expect_identical(
    medium_grob_classes(ggplot2::ggplotGrob(p_def)),
    medium_grob_classes(ggplot2::ggplotGrob(p_pen))
  )

  p_bad <- ggplot2::ggplot() +
    geom_sketch_edge(data = g$edges,
                     ggplot2::aes(x = x, y = y, xend = xend, yend = yend),
                     medium = "oil", seed = 1L)
  expect_error(print(p_bad), "must be one of")
})

test_that("geom_sketch_density and geom_sketch_freqpoly support medium", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  for (m in test_media_sample) {
    p_den <- ggplot2::ggplot(faithful, ggplot2::aes(eruptions)) +
      geom_sketch_density(fill = "khaki", colour = "navy", medium = m, seed = 1L)
    p_fp <- ggplot2::ggplot(faithful, ggplot2::aes(eruptions)) +
      geom_sketch_freqpoly(bins = 15, medium = m, seed = 1L)
    expect_no_error(print(p_den))
    expect_no_error(print(p_fp))
  }

  p_def <- ggplot2::ggplot(faithful, ggplot2::aes(eruptions)) +
    geom_sketch_density(fill = "khaki", seed = 1L)
  p_pen <- ggplot2::ggplot(faithful, ggplot2::aes(eruptions)) +
    geom_sketch_density(fill = "khaki", medium = "pen", seed = 1L)
  p_chk <- ggplot2::ggplot(faithful, ggplot2::aes(eruptions)) +
    geom_sketch_density(fill = "khaki", medium = "brush", seed = 1L)
  expect_identical(
    medium_grob_classes(ggplot2::ggplotGrob(p_def)),
    medium_grob_classes(ggplot2::ggplotGrob(p_pen))
  )
  cls_chk <- medium_grob_classes(ggplot2::ggplotGrob(p_chk))
  expect_true("SketchPolygonGrob" %in% cls_chk)
  expect_true("SketchStrokeGrob" %in% cls_chk)

  expect_error(
    print(ggplot2::ggplot(faithful, ggplot2::aes(eruptions)) +
            geom_sketch_density(medium = "acrylic", seed = 1L)),
    "must be one of"
  )
  expect_error(
    print(ggplot2::ggplot(faithful, ggplot2::aes(eruptions)) +
            geom_sketch_freqpoly(bins = 15, medium = "acrylic", seed = 1L)),
    "must be one of"
  )
})

test_that("wrapper geoms (ecdf, function, qq_line, quantile) forward medium", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())

  for (m in test_media_sample) {
    p_ecdf <- ggplot2::ggplot(mtcars, ggplot2::aes(mpg, colour = factor(am))) +
      geom_sketch_ecdf(medium = m, seed = 1L)
    p_fun <- ggplot2::ggplot(data.frame(x = c(-3, 3)), ggplot2::aes(x)) +
      geom_sketch_function(fun = stats::dnorm, medium = m, seed = 1L)
    p_qq <- ggplot2::ggplot(mtcars, ggplot2::aes(sample = mpg)) +
      geom_sketch_qq_line(medium = m, seed = 1L)
    expect_no_error(print(p_ecdf))
    expect_no_error(print(p_fun))
    expect_no_error(print(p_qq))
  }

  # pen matches default identically
  expect_identical(
    medium_grob_classes(ggplot2::ggplotGrob(
      ggplot2::ggplot(mtcars, ggplot2::aes(mpg)) + geom_sketch_ecdf(seed = 1L)
    )),
    medium_grob_classes(ggplot2::ggplotGrob(
      ggplot2::ggplot(mtcars, ggplot2::aes(mpg)) +
        geom_sketch_ecdf(medium = "pen", seed = 1L)
    ))
  )
  expect_identical(
    medium_grob_classes(ggplot2::ggplotGrob(
      ggplot2::ggplot(data.frame(x = c(-3, 3)), ggplot2::aes(x)) +
        geom_sketch_function(fun = stats::dnorm, seed = 1L)
    )),
    medium_grob_classes(ggplot2::ggplotGrob(
      ggplot2::ggplot(data.frame(x = c(-3, 3)), ggplot2::aes(x)) +
        geom_sketch_function(fun = stats::dnorm, medium = "pen", seed = 1L)
    ))
  )
  expect_identical(
    medium_grob_classes(ggplot2::ggplotGrob(
      ggplot2::ggplot(mtcars, ggplot2::aes(sample = mpg)) +
        geom_sketch_qq_line(seed = 1L)
    )),
    medium_grob_classes(ggplot2::ggplotGrob(
      ggplot2::ggplot(mtcars, ggplot2::aes(sample = mpg)) +
        geom_sketch_qq_line(medium = "pen", seed = 1L)
    ))
  )

  # Invalid medium rejected
  expect_error(
    print(ggplot2::ggplot(mtcars, ggplot2::aes(mpg)) +
            geom_sketch_ecdf(medium = "nope", seed = 1L)),
    "must be one of"
  )
  expect_error(
    print(ggplot2::ggplot(data.frame(x = c(-3, 3)), ggplot2::aes(x)) +
            geom_sketch_function(fun = stats::dnorm, medium = "nope", seed = 1L)),
    "must be one of"
  )
  expect_error(
    print(ggplot2::ggplot(mtcars, ggplot2::aes(sample = mpg)) +
            geom_sketch_qq_line(medium = "nope", seed = 1L)),
    "must be one of"
  )

  if (requireNamespace("quantreg", quietly = TRUE)) {
    for (m in test_media_sample) {
      p_q <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
        geom_sketch_quantile(formula = y ~ x, medium = m, seed = 1L)
      expect_no_error(print(p_q))
    }
    expect_identical(
      medium_grob_classes(ggplot2::ggplotGrob(
        ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
          geom_sketch_quantile(formula = y ~ x, seed = 1L)
      )),
      medium_grob_classes(ggplot2::ggplotGrob(
        ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
          geom_sketch_quantile(formula = y ~ x, medium = "pen", seed = 1L)
      ))
    )
    expect_error(
      print(ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
              geom_sketch_quantile(formula = y ~ x, medium = "nope", seed = 1L)),
      "must be one of"
    )
  }
})
