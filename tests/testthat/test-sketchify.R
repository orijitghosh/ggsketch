# Tests for sketchify(): one-call converter for existing ggplot objects.

render_silent <- function(p) {
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  print(p)
  invisible(TRUE)
}

render_ragg_or_pdf <- function(p) {
  if (requireNamespace("ragg", quietly = TRUE)) {
    tmp <- tempfile(fileext = ".png")
    on.exit(unlink(tmp), add = TRUE)
    ragg::agg_png(tmp, width = 5, height = 4, units = "in", res = 72)
    on.exit(grDevices::dev.off(), add = TRUE)
    print(p)
    return(invisible(TRUE))
  }
  render_silent(p)
}

collect_grobs <- function(x, cls) {
  out <- list()
  if (inherits(x, cls)) {
    out <- c(out, list(x))
  }
  if (inherits(x, "gtable")) {
    for (g in x$grobs) {
      out <- c(out, collect_grobs(g, cls))
    }
  } else if (inherits(x, "gTree") && length(x$children) > 0L) {
    for (ch in x$children) {
      out <- c(out, collect_grobs(ch, cls))
    }
  } else if (inherits(x, "gList")) {
    for (ch in x) {
      out <- c(out, collect_grobs(ch, cls))
    }
  }
  out
}

# ---- Input validation -------------------------------------------------------

test_that("sketchify() validates its arguments cleanly", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) + ggplot2::geom_point()

  expect_error(sketchify("not a plot"), "ggplot")
  expect_error(sketchify(list()), "ggplot")
  expect_error(sketchify(p, roughness = -1), "roughness")
  expect_error(sketchify(p, roughness = NA_real_), "roughness")
  expect_error(sketchify(p, bowing = -0.5), "bowing")
  expect_error(sketchify(p, n_passes = 0L), "n_passes")
  expect_error(sketchify(p, seed = "abc"), "seed")
  expect_error(sketchify(p, fill_style = "invalid_fill"), "fill_style")
  expect_error(sketchify(p, hachure_angle = Inf), "hachure_angle")
  expect_error(sketchify(p, hachure_gap = -0.1), "hachure_gap")
  expect_error(sketchify(p, fill_weight = 0), "fill_weight")
  expect_error(sketchify(p, medium = "not_a_medium"), "medium")
  expect_error(sketchify(p, paper = "not_a_paper"), "paper")
  expect_error(sketchify(p, style = "not_a_style"), "style")
  expect_error(sketchify(p, theme = "yes"), "theme")
  expect_error(sketchify(p, rough_frame = NA), "rough_frame")
  expect_error(sketchify(p, coord = 1), "coord")
  expect_error(sketchify(p, warn_unsupported = "no"), "warn_unsupported")
})

# ---- Immutability -----------------------------------------------------------

test_that("sketchify() never mutates the caller's original plot", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    ggplot2::geom_point(size = 2) +
    ggplot2::geom_smooth(method = "lm", formula = y ~ x)

  orig_layer1_env   <- p$layers[[1L]]
  orig_layer1_geom  <- p$layers[[1L]]$geom
  orig_layer1_gp    <- p$layers[[1L]]$geom_params
  orig_layer1_ap    <- p$layers[[1L]]$aes_params
  orig_coord        <- p$coordinates
  orig_scales       <- p$scales
  orig_theme        <- p$theme

  p2 <- sketchify(p, roughness = 2, medium = "pencil", seed = 7L,
                  theme = FALSE, coord = FALSE)
  p3 <- sketchify(p, style = "chalkboard", rough_frame = TRUE, seed = 7L)

  # Original layers untouched
  expect_identical(p$layers[[1L]], orig_layer1_env)
  expect_identical(p$layers[[1L]]$geom, orig_layer1_geom)
  expect_identical(p$layers[[1L]]$geom_params, orig_layer1_gp)
  expect_identical(p$layers[[1L]]$aes_params, orig_layer1_ap)
  expect_false(identical(p2$layers[[1L]], orig_layer1_env))

  # Original coord, scales, theme untouched
  expect_identical(p$coordinates, orig_coord)
  expect_identical(p$scales, orig_scales)
  expect_identical(p$theme, orig_theme)
  expect_false(identical(p2$scales, orig_scales))

  # Adding a scale to p2 must not mutate p$scales
  p2_scaled <- p2 + ggplot2::scale_x_continuous(limits = c(0, 10))
  expect_equal(p$scales$n(), 0L)
  expect_equal(p2_scaled$scales$n(), 1L)

  # Original plot still has standard geoms while sketchified plots have sketch geoms
  expect_true(inherits(p$layers[[1L]]$geom, "GeomPoint"))
  expect_true(inherits(p2$layers[[1L]]$geom, "GeomSketchPoint"))
  expect_true(inherits(p3$layers[[2L]]$geom, "GeomSketchSmooth"))
})

# ---- Standard ggplot2 geoms (0 warnings on print()) -------------------------

test_that("sketchify() converts all standard ggplot2 geoms with zero warnings", {
  df <- data.frame(
    x    = 1:5,
    y    = c(2, 4, 3, 5, 1),
    ymin = c(1, 3, 2, 4, 0),
    ymax = c(3, 5, 4, 6, 2)
  )
  df_rect <- data.frame(xmin = c(1, 3), xmax = c(2, 4),
                        ymin = c(1, 2), ymax = c(3, 4))
  df_tile <- expand.grid(x = 1:3, y = 1:3)
  df_tile$z <- seq_len(nrow(df_tile))
  df_poly  <- data.frame(x = c(0, 1, 1, 0), y = c(0, 0, 1, 1))
  df_seg   <- data.frame(x = 1:3, y = 1:3, xend = 2:4, yend = 3:5)
  df_spoke <- data.frame(x = 1:3, y = 1:3, angle = c(0, 1, 2), radius = 0.5)

  cases <- list(
    col = list(
      plot = ggplot2::ggplot(df, ggplot2::aes(x, y)) + ggplot2::geom_col(),
      cls  = "GeomSketchCol"
    ),
    bar = list(
      plot = ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl))) +
        ggplot2::geom_bar(),
      cls  = "GeomSketchCol"
    ),
    histogram = list(
      plot = ggplot2::ggplot(mtcars, ggplot2::aes(mpg)) +
        ggplot2::geom_histogram(bins = 8),
      cls  = "GeomSketchCol"
    ),
    tile = list(
      plot = ggplot2::ggplot(df_tile, ggplot2::aes(x, y, fill = z)) +
        ggplot2::geom_tile(),
      cls  = "GeomSketchTile"
    ),
    rect = list(
      plot = ggplot2::ggplot(df_rect,
        ggplot2::aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax)) +
        ggplot2::geom_rect(),
      cls  = "GeomSketchRect"
    ),
    point = list(
      plot = ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
        ggplot2::geom_point(),
      cls  = "GeomSketchPoint"
    ),
    line = list(
      plot = ggplot2::ggplot(df, ggplot2::aes(x, y)) + ggplot2::geom_line(),
      cls  = "GeomSketchLine"
    ),
    step = list(
      plot = ggplot2::ggplot(df, ggplot2::aes(x, y)) + ggplot2::geom_step(),
      cls  = "GeomSketchStep"
    ),
    path = list(
      plot = ggplot2::ggplot(df, ggplot2::aes(x, y)) + ggplot2::geom_path(),
      cls  = "GeomSketchPath"
    ),
    segment = list(
      plot = ggplot2::ggplot(df_seg,
        ggplot2::aes(x, y, xend = xend, yend = yend)) + ggplot2::geom_segment(),
      cls  = "GeomSketchSegment"
    ),
    curve = list(
      plot = ggplot2::ggplot(df_seg,
        ggplot2::aes(x, y, xend = xend, yend = yend)) + ggplot2::geom_curve(),
      cls  = "GeomSketchCurve"
    ),
    spoke = list(
      plot = ggplot2::ggplot(df_spoke,
        ggplot2::aes(x, y, angle = angle, radius = radius)) +
        ggplot2::geom_spoke(),
      cls  = "GeomSketchSpoke"
    ),
    rug = list(
      plot = ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) + ggplot2::geom_rug(),
      cls  = "GeomSketchRug"
    ),
    density = list(
      plot = ggplot2::ggplot(mtcars, ggplot2::aes(mpg)) + ggplot2::geom_density(),
      cls  = "GeomSketchDensity"
    ),
    area = list(
      plot = ggplot2::ggplot(df, ggplot2::aes(x, y)) + ggplot2::geom_area(),
      cls  = "GeomSketchArea"
    ),
    ribbon = list(
      plot = ggplot2::ggplot(df, ggplot2::aes(x, ymin = ymin, ymax = ymax)) +
        ggplot2::geom_ribbon(),
      cls  = "GeomSketchRibbon"
    ),
    polygon = list(
      plot = ggplot2::ggplot(df_poly, ggplot2::aes(x, y)) +
        ggplot2::geom_polygon(),
      cls  = "GeomSketchPolygon"
    ),
    contour_filled = list(
      plot = ggplot2::ggplot(ggplot2::faithfuld,
        ggplot2::aes(waiting, eruptions, z = density)) +
        ggplot2::geom_contour_filled(),
      cls  = "GeomSketchContourFilled"
    ),
    boxplot = list(
      plot = ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl), mpg)) +
        ggplot2::geom_boxplot(),
      cls  = "GeomSketchBoxplot"
    ),
    violin = list(
      plot = ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl), mpg)) +
        ggplot2::geom_violin(),
      cls  = "GeomSketchViolin"
    ),
    dotplot = list(
      plot = ggplot2::ggplot(mtcars, ggplot2::aes(mpg)) +
        ggplot2::geom_dotplot(binwidth = 2),
      cls  = "GeomSketchDotplot"
    ),
    smooth = list(
      plot = ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
        ggplot2::geom_smooth(method = "lm", formula = y ~ x),
      cls  = "GeomSketchSmooth"
    ),
    errorbar = list(
      plot = ggplot2::ggplot(df, ggplot2::aes(x, ymin = ymin, ymax = ymax)) +
        ggplot2::geom_errorbar(width = 0.2),
      cls  = "GeomSketchErrorbar"
    ),
    crossbar = list(
      plot = ggplot2::ggplot(df, ggplot2::aes(x, y, ymin = ymin, ymax = ymax)) +
        ggplot2::geom_crossbar(),
      cls  = "GeomSketchCrossbar"
    ),
    linerange = list(
      plot = ggplot2::ggplot(df, ggplot2::aes(x, ymin = ymin, ymax = ymax)) +
        ggplot2::geom_linerange(),
      cls  = "GeomSketchLinerange"
    ),
    pointrange = list(
      plot = ggplot2::ggplot(df, ggplot2::aes(x, y, ymin = ymin, ymax = ymax)) +
        ggplot2::geom_pointrange(),
      cls  = "GeomSketchPointrange"
    ),
    abline = list(
      plot = ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
        ggplot2::geom_abline(slope = 1, intercept = 10),
      cls  = "GeomSketchAbline"
    ),
    hline = list(
      plot = ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
        ggplot2::geom_hline(yintercept = 20),
      cls  = "GeomSketchHline"
    ),
    vline = list(
      plot = ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
        ggplot2::geom_vline(xintercept = 3),
      cls  = "GeomSketchVline"
    )
  )

  for (nm in names(cases)) {
    sk <- expect_no_warning(sketchify(cases[[nm]]$plot, seed = 1L))
    expect_true(
      inherits(sk$layers[[1L]]$geom, cases[[nm]]$cls),
      info = paste("geom mapping for", nm)
    )
    expect_no_warning(
      render_silent(sk),
      message = NULL
    )
  }
})

test_that("sketchify() converts geom_hex() when hexbin is installed", {
  skip_if_not_installed("hexbin")
  p <- ggplot2::ggplot(faithful, ggplot2::aes(eruptions, waiting)) +
    ggplot2::geom_hex(bins = 8)
  sk <- expect_no_warning(sketchify(p, seed = 1L))
  expect_true(inherits(sk$layers[[1L]]$geom, "GeomSketchHex"))
  expect_no_error(suppressWarnings(render_silent(sk)))
})

test_that("sketchify() handles geom_text() and geom_label() font families", {
  df <- data.frame(x = 1:3, y = c(2, 3, 1), lab = c("a", "b", "c"))
  p_auto <- ggplot2::ggplot(df, ggplot2::aes(x, y, label = lab)) +
    ggplot2::geom_text() +
    ggplot2::geom_label()
  sk_auto <- expect_no_warning(sketchify(p_auto, seed = 1L))

  expect_true(inherits(sk_auto$layers[[1L]]$geom, "GeomText"))
  expect_true(inherits(sk_auto$layers[[2L]]$geom, "GeomLabel"))

  fam <- resolve_label_family(NULL)
  if (nzchar(fam)) {
    expect_identical(sk_auto$layers[[1L]]$aes_params$family, fam)
    expect_identical(sk_auto$layers[[2L]]$aes_params$family, fam)
  } else {
    expect_null(sk_auto$layers[[1L]]$aes_params$family)
    expect_null(sk_auto$layers[[2L]]$aes_params$family)
  }
  expect_no_warning(render_silent(sk_auto))

  # Configured ggsketch.base_family is applied via resolve_label_family(NULL)
  old_opt <- options(ggsketch.base_family = "sans")
  on.exit(options(old_opt), add = TRUE)
  sk_opt <- expect_no_warning(sketchify(p_auto, seed = 1L))
  expect_identical(sk_opt$layers[[1L]]$aes_params$family, "sans")
  expect_identical(sk_opt$layers[[2L]]$aes_params$family, "sans")
  expect_no_warning(render_silent(sk_opt))

  # Explicit family is preserved and not overwritten
  p_explicit <- ggplot2::ggplot(df, ggplot2::aes(x, y, label = lab)) +
    ggplot2::geom_text(family = "") +
    ggplot2::geom_label(family = "")
  sk_explicit <- expect_no_warning(sketchify(p_explicit, seed = 1L))
  expect_identical(sk_explicit$layers[[1L]]$aes_params$family, "")
  expect_identical(sk_explicit$layers[[2L]]$aes_params$family, "")
  expect_no_warning(render_silent(sk_explicit))
})

# ---- Parameter injection, staggered seeds, medium, style, facets ------------

test_that("sketchify() staggers seeds, routes roughness & medium cleanly", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    ggplot2::geom_point() +
    ggplot2::geom_line() +
    ggplot2::geom_smooth(method = "lm", formula = y ~ x, se = FALSE)

  sk <- expect_no_warning(sketchify(
    p,
    roughness     = 1.8,
    bowing        = 1.4,
    n_passes      = 3L,
    seed          = 10L,
    fill_style    = "cross_hatch",
    hachure_angle = 30,
    hachure_gap   = 0.08,
    fill_weight   = 0.8,
    medium        = "pencil"
  ))

  # Staggered seeds across layers
  expect_identical(sk$layers[[1L]]$geom_params$seed, seed_offset(10L, 0L))
  expect_identical(sk$layers[[2L]]$geom_params$seed, seed_offset(10L, 101L))
  expect_identical(sk$layers[[3L]]$geom_params$seed, seed_offset(10L, 202L))

  # GeomSketchPoint takes roughness as an aesthetic (scaled by 0.5 to match
  # geom_sketch_point()'s default); GeomSketchLine takes it as a param
  expect_identical(sk$layers[[1L]]$aes_params$roughness, 0.9)
  expect_null(sk$layers[[1L]]$geom_params$roughness)
  expect_identical(sk$layers[[2L]]$geom_params$roughness, 1.8)
  expect_identical(sk$layers[[3L]]$geom_params$roughness, 1.8)

  # Medium applied as aes_params on geoms accepting it as an aesthetic; untouched on point
  expect_null(sk$layers[[1L]]$geom_params$medium)
  expect_null(sk$layers[[1L]]$aes_params$medium)
  expect_identical(sk$layers[[2L]]$aes_params$medium, "pencil")
  expect_null(sk$layers[[2L]]$geom_params$medium)
  expect_identical(sk$layers[[3L]]$aes_params$medium, "pencil")
  expect_null(sk$layers[[3L]]$geom_params$medium)

  # Preserved se = FALSE from original geom_smooth()
  expect_false(sk$layers[[3L]]$geom_params$se)

  expect_no_warning(render_silent(sk))
})

test_that("sketchify() works with facet_wrap() and facet_grid()", {
  p_wrap <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    ggplot2::geom_point() +
    ggplot2::facet_wrap(~ cyl)
  p_grid <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    ggplot2::geom_point() +
    ggplot2::facet_grid(am ~ cyl)

  expect_no_warning(render_silent(sketchify(p_wrap, rough_frame = TRUE, seed = 1L)))
  expect_no_warning(render_silent(sketchify(p_grid, rough_frame = TRUE, seed = 1L)))
})

test_that("sketchify() applies style = 'chalkboard' + rough_frame = TRUE preserving scales", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg, colour = hp)) +
    ggplot2::geom_point(size = 2.5) +
    ggplot2::scale_colour_viridis_c()

  # palette = FALSE inside sketchify() means continuous colour scale does not error
  sk <- expect_no_warning(sketchify(
    p,
    style       = "chalkboard",
    rough_frame = TRUE,
    medium      = "chalk",
    seed        = 42L
  ))
  expect_no_warning(render_silent(sk))
  expect_s3_class(sk$theme$panel.background, "element_sketch_paper")
  expect_s3_class(sk$theme$panel.border, "element_sketch_rect")
})

test_that("sketchify() respects theme = FALSE and paper = 'notebook'", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    ggplot2::geom_point() +
    ggplot2::theme_minimal()

  sk_no_theme <- sketchify(p, theme = FALSE, seed = 1L)
  expect_identical(sk_no_theme$theme, p$theme)
  expect_no_warning(render_silent(sk_no_theme))

  sk_paper <- sketchify(p, paper = "notebook", rough_frame = TRUE, seed = 1L)
  expect_s3_class(sk_paper$theme$panel.background, "element_sketch_paper")
  expect_no_warning(render_silent(sk_paper))
})

# ---- Coordinate system conversion ------------------------------------------

test_that("sketchify() converts Cartesian and polar coords and preserves others", {
  df <- data.frame(g = c("a", "b", "c"), v = c(3, 5, 2))

  # Default CoordCartesian -> CoordSketch
  p_cart <- ggplot2::ggplot(df, ggplot2::aes(g, v)) +
    ggplot2::geom_col() +
    ggplot2::coord_cartesian(ylim = c(0, 6), expand = FALSE, clip = "off")
  sk_cart <- expect_no_message(expect_no_warning(sketchify(p_cart, seed = 2L)))
  expect_true(inherits(sk_cart$coordinates, "CoordSketch"))
  expect_identical(sk_cart$coordinates$limits$y, c(0, 6))
  expect_false(sk_cart$coordinates$expand)
  expect_identical(sk_cart$coordinates$clip, "off")
  expect_no_warning(render_silent(sk_cart))

  # coord = FALSE leaves CoordCartesian untouched
  sk_noc <- sketchify(p_cart, coord = FALSE, seed = 2L)
  expect_false(inherits(sk_noc$coordinates, "CoordSketch"))
  expect_true(inherits(sk_noc$coordinates, "CoordCartesian"))

  # coord_polar() -> CoordSketchPolar
  p_polar <- ggplot2::ggplot(df, ggplot2::aes(g, v, fill = g)) +
    ggplot2::geom_col() +
    ggplot2::coord_polar(theta = "y", start = 0.5, direction = -1)
  sk_polar <- expect_no_message(expect_no_warning(sketchify(p_polar, seed = 3L)))
  expect_true(inherits(sk_polar$coordinates, "CoordSketchPolar"))
  expect_identical(sk_polar$coordinates$theta, "y")
  expect_identical(sk_polar$coordinates$start, 0.5)
  expect_identical(sk_polar$coordinates$direction, -1)
  expect_no_warning(render_silent(sk_polar))

  # coord_flip() untouched
  p_flip <- ggplot2::ggplot(df, ggplot2::aes(g, v)) +
    ggplot2::geom_col() +
    ggplot2::coord_flip()
  sk_flip <- expect_no_warning(sketchify(p_flip, seed = 4L))
  expect_true(inherits(sk_flip$coordinates, "CoordFlip"))
  expect_false(inherits(sk_flip$coordinates, "CoordSketch"))
  expect_no_warning(render_silent(sk_flip))

  # coord_fixed() untouched (both ggplot2 3.5 CoordFixed and 4.0 ratio != NULL)
  p_fixed <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    ggplot2::geom_point() +
    ggplot2::coord_fixed(ratio = 0.2)
  sk_fixed <- expect_no_warning(sketchify(p_fixed, seed = 5L))
  expect_false(inherits(sk_fixed$coordinates, "CoordSketch"))
  expect_identical(sk_fixed$coordinates$ratio, 0.2)
  expect_no_warning(render_silent(sk_fixed))
})

test_that("sketchify() converts geom_sf() and coord_sf() when sf is installed", {
  skip_if_not_installed("sf")
  nc <- sf::st_read(system.file("shape/nc.shp", package = "sf"),
                    quiet = TRUE)[1:5, ]
  p_sf <- ggplot2::ggplot(nc) +
    ggplot2::geom_sf(ggplot2::aes(fill = AREA)) +
    ggplot2::coord_sf(crs = 32119)

  sk_sf <- expect_no_message(expect_no_warning(sketchify(p_sf, seed = 1L)))
  expect_true(inherits(sk_sf$layers[[1L]]$geom, "GeomSketchSf"))
  expect_true(inherits(sk_sf$coordinates, "CoordSketchSf"))
  expect_identical(sk_sf$coordinates$crs, 32119)
  expect_no_warning(render_silent(sk_sf))
})

# ---- Idempotency ------------------------------------------------------------

test_that("sketchify() is idempotent and preserves existing GeomSketch* layers", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    ggplot2::geom_point() +
    ggplot2::geom_line()

  sk1 <- sketchify(p, roughness = 1.5, seed = 11L)
  sk2 <- expect_no_warning(sketchify(sk1, roughness = 3.0, seed = 99L))

  # Existing GeomSketch* layers are untouched on second pass
  expect_identical(sk2$layers[[1L]]$geom, sk1$layers[[1L]]$geom)
  expect_identical(sk2$layers[[1L]]$geom_params, sk1$layers[[1L]]$geom_params)
  expect_identical(sk2$layers[[1L]]$aes_params, sk1$layers[[1L]]$aes_params)
  expect_identical(sk2$layers[[2L]]$geom, sk1$layers[[2L]]$geom)
  expect_identical(sk2$layers[[2L]]$geom_params, sk1$layers[[2L]]$geom_params)
  expect_identical(sk2$coordinates, sk1$coordinates)

  # Mixed plot: existing geom_sketch_point() kept intact while geom_line() converted
  p_mix <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 777L) +
    ggplot2::geom_line()
  sk_mix <- sketchify(p_mix, seed = 5L)
  expect_identical(sk_mix$layers[[1L]]$geom_params$seed, 777L)
  expect_true(inherits(sk_mix$layers[[2L]]$geom, "GeomSketchLine"))
  expect_no_warning(render_silent(sk_mix))
})

# ---- Unknown / custom third-party geoms -------------------------------------

test_that("sketchify() leaves unknown custom geoms untouched and informs when requested", {
  GeomCustomDummy <- ggplot2::ggproto(
    "GeomCustomDummy", ggplot2::Geom,
    required_aes = c("x", "y"),
    draw_panel = function(data, panel_params, coord) grid::nullGrob()
  )
  custom_layer <- ggplot2::layer(
    geom = GeomCustomDummy, stat = "identity", position = "identity",
    data = NULL, mapping = NULL, inherit.aes = TRUE, params = list()
  )

  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    ggplot2::geom_point() +
    custom_layer

  sk_quiet <- expect_no_message(sketchify(p, seed = 1L, warn_unsupported = FALSE))
  expect_true(inherits(sk_quiet$layers[[1L]]$geom, "GeomSketchPoint"))
  expect_identical(sk_quiet$layers[[2L]]$geom, GeomCustomDummy)
  expect_no_warning(render_silent(sk_quiet))

  expect_message(
    sk_info <- sketchify(p, seed = 1L, warn_unsupported = TRUE),
    "GeomCustomDummy"
  )
  expect_identical(sk_info$layers[[2L]]$geom, GeomCustomDummy)
})

# ---- Interactive ggiraph geoms ----------------------------------------------

test_that("sketchify() converts ggiraph interactive geoms cleanly", {
  skip_if_not_installed("ggiraph")

  df <- data.frame(
    x    = 1:4,
    y    = c(3, 5, 2, 4),
    ymin = c(2, 4, 1, 3),
    ymax = c(4, 6, 3, 5),
    g    = c("a", "b", "c", "d")
  )
  df_rect <- data.frame(xmin = 1:2, xmax = 2:3, ymin = 1:2, ymax = 3:4,
                        id = c("r1", "r2"))
  df_tile <- expand.grid(x = 1:2, y = 1:2)
  df_tile$z <- 1:4
  df_poly <- data.frame(x = c(0, 1, 1, 0), y = c(0, 0, 1, 1), id = "p1")
  df_seg  <- data.frame(x = 1:2, y = 1:2, xend = 2:3, yend = 3:4,
                        id = c("s1", "s2"))

  icases <- list(
    point = list(
      plot = ggplot2::ggplot(df, ggplot2::aes(x, y, tooltip = g, data_id = g)) +
        ggiraph::geom_point_interactive(),
      cls  = "GeomSketchPointInteractive"
    ),
    col = list(
      plot = ggplot2::ggplot(df, ggplot2::aes(g, y, tooltip = g, data_id = g)) +
        ggiraph::geom_col_interactive(),
      cls  = "GeomSketchColInteractive"
    ),
    bar = list(
      plot = ggplot2::ggplot(mtcars,
        ggplot2::aes(factor(cyl), tooltip = factor(cyl), data_id = factor(cyl))) +
        ggiraph::geom_bar_interactive(),
      cls  = "GeomSketchColInteractive"
    ),
    tile = list(
      plot = ggplot2::ggplot(df_tile,
        ggplot2::aes(x, y, fill = z, tooltip = z, data_id = z)) +
        ggiraph::geom_tile_interactive(),
      cls  = "GeomSketchTileInteractive"
    ),
    rect = list(
      plot = ggplot2::ggplot(df_rect,
        ggplot2::aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax,
                     tooltip = id, data_id = id)) +
        ggiraph::geom_rect_interactive(),
      cls  = "GeomSketchRectInteractive"
    ),
    polygon = list(
      plot = ggplot2::ggplot(df_poly,
        ggplot2::aes(x, y, tooltip = id, data_id = id)) +
        ggiraph::geom_polygon_interactive(),
      cls  = "GeomSketchPolygonInteractive"
    ),
    density = list(
      plot = ggplot2::ggplot(mtcars,
        ggplot2::aes(mpg, tooltip = "d", data_id = "d")) +
        ggiraph::geom_density_interactive(),
      cls  = "GeomSketchDensityInteractive"
    ),
    area = list(
      plot = ggplot2::ggplot(df,
        ggplot2::aes(x, y, tooltip = "a", data_id = "a")) +
        ggiraph::geom_area_interactive(),
      cls  = "GeomSketchAreaInteractive"
    ),
    ribbon = list(
      plot = ggplot2::ggplot(df,
        ggplot2::aes(x, ymin = ymin, ymax = ymax, tooltip = "r", data_id = "r")) +
        ggiraph::geom_ribbon_interactive(),
      cls  = "GeomSketchRibbonInteractive"
    ),
    line = list(
      plot = ggplot2::ggplot(df,
        ggplot2::aes(x, y, tooltip = "l", data_id = "l")) +
        ggiraph::geom_line_interactive(),
      cls  = "GeomSketchLineInteractive"
    ),
    step = list(
      plot = ggplot2::ggplot(df,
        ggplot2::aes(x, y, tooltip = "st", data_id = "st")) +
        ggiraph::geom_step_interactive(),
      cls  = "GeomSketchStepInteractive"
    ),
    path = list(
      plot = ggplot2::ggplot(df,
        ggplot2::aes(x, y, tooltip = "pa", data_id = "pa")) +
        ggiraph::geom_path_interactive(),
      cls  = "GeomSketchPathInteractive"
    ),
    segment = list(
      plot = ggplot2::ggplot(df_seg,
        ggplot2::aes(x, y, xend = xend, yend = yend,
                     tooltip = id, data_id = id)) +
        ggiraph::geom_segment_interactive(),
      cls  = "GeomSketchSegmentInteractive"
    ),
    boxplot = list(
      plot = ggplot2::ggplot(mtcars,
        ggplot2::aes(factor(cyl), mpg, tooltip = factor(cyl),
                     data_id = factor(cyl))) +
        ggiraph::geom_boxplot_interactive(),
      cls  = "GeomSketchBoxplotInteractive"
    ),
    violin = list(
      plot = ggplot2::ggplot(mtcars,
        ggplot2::aes(factor(cyl), mpg, tooltip = factor(cyl),
                     data_id = factor(cyl))) +
        ggiraph::geom_violin_interactive(),
      cls  = "GeomSketchViolinInteractive"
    ),
    smooth = list(
      plot = ggplot2::ggplot(mtcars,
        ggplot2::aes(wt, mpg, tooltip = "s", data_id = "s")) +
        ggiraph::geom_smooth_interactive(method = "lm", formula = y ~ x),
      cls  = "GeomSketchSmoothInteractive"
    ),
    text = list(
      plot = ggplot2::ggplot(df,
        ggplot2::aes(x, y, label = g, tooltip = g, data_id = g)) +
        ggiraph::geom_text_interactive(family = ""),
      cls  = "GeomSketchTextInteractive"
    ),
    label = list(
      plot = ggplot2::ggplot(df,
        ggplot2::aes(x, y, label = g, tooltip = g, data_id = g)) +
        ggiraph::geom_label_interactive(family = ""),
      cls  = "GeomSketchLabelInteractive"
    )
  )

  for (nm in names(icases)) {
    sk <- expect_no_warning(sketchify(icases[[nm]]$plot, seed = 1L))
    expect_true(
      inherits(sk$layers[[1L]]$geom, icases[[nm]]$cls),
      info = paste("interactive geom mapping for", nm)
    )
    expect_no_warning(render_silent(sk))
  }

  # Unsupported interactive geom is left untouched (not downgraded)
  p_eb <- ggplot2::ggplot(df,
    ggplot2::aes(x, ymin = ymin, ymax = ymax, tooltip = g, data_id = g)) +
    ggiraph::geom_errorbar_interactive()
  expect_message(
    sk_eb <- sketchify(p_eb, seed = 1L, warn_unsupported = TRUE),
    "GeomInteractiveErrorbar"
  )
  expect_true(inherits(sk_eb$layers[[1L]]$geom, "GeomInteractiveErrorbar"))
})

test_that("sketchify() converts geom_sf_interactive() when sf and ggiraph are installed", {
  skip_if_not_installed("sf")
  skip_if_not_installed("ggiraph")

  nc <- sf::st_read(system.file("shape/nc.shp", package = "sf"),
                    quiet = TRUE)[1:5, ]
  p <- ggplot2::ggplot(nc) +
    ggiraph::geom_sf_interactive(ggplot2::aes(fill = AREA,
                                              tooltip = NAME,
                                              data_id = NAME))
  sk <- expect_no_warning(sketchify(p, seed = 1L))
  expect_true(inherits(sk$layers[[1L]]$geom, "GeomSketchSfInteractive"))
  expect_true(inherits(sk$coordinates, "CoordSketchSf"))
  expect_no_warning(render_silent(sk))
})

test_that("sketchify() interactive output renders valid ggiraph SVG with tooltips", {
  skip_if_not_installed("ggiraph")

  df <- data.frame(x = 1:3, y = c(2, 4, 3), id = c("alpha", "beta", "gamma"))
  p <- ggplot2::ggplot(df, ggplot2::aes(x, y, tooltip = id, data_id = id)) +
    ggiraph::geom_point_interactive(size = 3)
  sk <- expect_no_warning(sketchify(p, seed = 1L))
  g <- expect_no_warning(ggiraph::girafe(ggobj = sk))
  svg <- g$x$html
  expect_true(grepl("data-id=", svg, fixed = TRUE))
  expect_true(grepl("title=", svg, fixed = TRUE))
})

test_that("sketchify() handles zero-layer plots, annotate(), and plot-level mapped aes", {
  # Zero-layer plot
  p0 <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg))
  sk0 <- expect_no_warning(sketchify(p0, seed = 1L))
  expect_length(sk0$layers, 0L)
  expect_true(inherits(sk0$coordinates, "CoordSketch"))
  expect_no_warning(render_silent(sk0))

  # annotate("rect", ...) converts to GeomSketchRect
  p_ann <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    ggplot2::geom_point() +
    ggplot2::annotate("rect", xmin = 2, xmax = 4, ymin = 15, ymax = 25, alpha = 0.2)
  sk_ann <- expect_no_warning(sketchify(p_ann, seed = 1L))
  expect_true(inherits(sk_ann$layers[[2L]]$geom, "GeomSketchRect"))
  expect_no_warning(render_silent(sk_ann))

  # Plot-level mapped roughness/family is not overwritten by aes_params
  df <- data.frame(x = 1:3, y = c(2, 3, 1), lab = c("a", "b", "c"),
                   fam = c("", "", ""))
  p_fam <- ggplot2::ggplot(df, ggplot2::aes(x, y, label = lab, family = fam)) +
    ggplot2::geom_text()
  sk_fam <- expect_no_warning(sketchify(p_fam, seed = 1L))
  expect_null(sk_fam$layers[[1L]]$aes_params$family)
  expect_no_warning(render_silent(sk_fam))
})

# ---- Regression tests for audit fixes ---------------------------------------

test_that("sketchify() drawn grobs apply explicit fill_style across all filled geoms", {
  df <- data.frame(
    x    = 1:5,
    y    = c(2, 4, 3, 5, 1),
    ymin = c(1, 3, 2, 4, 0),
    ymax = c(3, 5, 4, 6, 2)
  )
  df_rect <- data.frame(xmin = c(1, 3), xmax = c(2, 4),
                        ymin = c(1, 2), ymax = c(3, 4))
  df_tile <- expand.grid(x = 1:3, y = 1:3)
  df_tile$z <- seq_len(nrow(df_tile))
  df_poly <- data.frame(x = c(0, 1, 1, 0), y = c(0, 0, 1, 1))

  filled_cases <- list(
    col = list(
      plot    = ggplot2::ggplot(df, ggplot2::aes(x, y)) + ggplot2::geom_col(),
      default = "hachure"
    ),
    bar = list(
      plot    = ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl))) + ggplot2::geom_bar(),
      default = "hachure"
    ),
    histogram = list(
      plot    = ggplot2::ggplot(mtcars, ggplot2::aes(mpg)) + ggplot2::geom_histogram(bins = 6),
      default = "hachure"
    ),
    tile = list(
      plot    = ggplot2::ggplot(df_tile, ggplot2::aes(x, y, fill = z)) + ggplot2::geom_tile(),
      default = "hachure"
    ),
    rect = list(
      plot    = ggplot2::ggplot(df_rect,
                  ggplot2::aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax)) +
                  ggplot2::geom_rect(),
      default = "hachure"
    ),
    area = list(
      plot    = ggplot2::ggplot(df, ggplot2::aes(x, y)) + ggplot2::geom_area(),
      default = "hachure"
    ),
    ribbon = list(
      plot    = ggplot2::ggplot(df, ggplot2::aes(x, ymin = ymin, ymax = ymax)) +
                  ggplot2::geom_ribbon(),
      default = "hachure"
    ),
    density = list(
      plot    = ggplot2::ggplot(mtcars, ggplot2::aes(mpg)) + ggplot2::geom_density(),
      default = "hachure"
    ),
    polygon = list(
      plot    = ggplot2::ggplot(df_poly, ggplot2::aes(x, y)) + ggplot2::geom_polygon(),
      default = "hachure"
    ),
    violin = list(
      plot    = ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl), mpg)) +
                  ggplot2::geom_violin(),
      default = "hachure"
    ),
    boxplot = list(
      plot    = ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl), mpg)) +
                  ggplot2::geom_boxplot(),
      default = "solid"
    )
  )

  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)

  for (nm in names(filled_cases)) {
    # Explicit fill_style = "cross_hatch" reaches drawn SketchPolygonGrob children
    sk_ch <- expect_no_warning(
      sketchify(filled_cases[[nm]]$plot, fill_style = "cross_hatch", seed = 1L)
    )
    expect_null(sk_ch$layers[[1L]]$geom_params[["fill_style"]],
                info = paste("no stale geom_params$fill_style for", nm))
    expect_identical(sk_ch$layers[[1L]]$aes_params[["fill_style"]], "cross_hatch",
                     info = paste("aes_params$fill_style for", nm))

    gt_ch <- expect_no_warning(ggplot2::ggplotGrob(sk_ch))
    pg_ch <- collect_grobs(gt_ch, "SketchPolygonGrob")
    expect_true(length(pg_ch) >= 1L,
                info = paste("expected SketchPolygonGrob for", nm))
    fs_ch <- vapply(pg_ch, function(g) as.character(g$fill_style), character(1L))
    expect_true(all(fs_ch == "cross_hatch"),
                info = paste("drawn fill_style == cross_hatch for", nm))

    # Default fill_style = NULL preserves each geom's own default fill style
    sk_def <- expect_no_warning(sketchify(filled_cases[[nm]]$plot, seed = 1L))
    expect_null(sk_def$layers[[1L]]$aes_params[["fill_style"]],
                info = paste("default aes_params$fill_style NULL for", nm))
    gt_def <- expect_no_warning(ggplot2::ggplotGrob(sk_def))
    pg_def <- collect_grobs(gt_def, "SketchPolygonGrob")
    expect_true(length(pg_def) >= 1L,
                info = paste("expected default SketchPolygonGrob for", nm))
    fs_def <- vapply(pg_def, function(g) as.character(g$fill_style), character(1L))
    expect_true(all(fs_def == filled_cases[[nm]]$default),
                info = paste("default drawn fill_style for", nm))
  }

  # Mixed plot with fill_style = "watercolor" does not crash GeomSketchPoint
  p_mix <- ggplot2::ggplot(df, ggplot2::aes(x, y)) +
    ggplot2::geom_col() +
    ggplot2::geom_point(size = 2)
  sk_wc <- expect_no_warning(sketchify(p_mix, fill_style = "watercolor", seed = 1L))
  gt_wc <- expect_no_warning(ggplot2::ggplotGrob(sk_wc))
  pg_wc <- collect_grobs(gt_wc, "SketchPolygonGrob")
  expect_true(length(pg_wc) >= 1L)
  expect_true(all(vapply(pg_wc, function(g) identical(g$fill_style, "watercolor"), logical(1L))))
  expect_null(sk_wc$layers[[2L]]$aes_params[["fill_style"]])
})

test_that("sketchify() leaves horizontal bar/col/boxplot layers unchanged and renders cleanly", {
  # Horizontal geom_bar(aes(y = class))
  p_hbar <- ggplot2::ggplot(ggplot2::mpg, ggplot2::aes(y = class)) +
    ggplot2::geom_bar()
  sk_hbar <- expect_no_warning(sketchify(p_hbar, seed = 1L))
  expect_true(inherits(sk_hbar$layers[[1L]]$geom, "GeomBar"))
  expect_false(inherits(sk_hbar$layers[[1L]]$geom, "GeomSketchCol"))
  expect_no_warning(render_silent(sk_hbar))
  b_hbar <- ggplot2::ggplot_build(sk_hbar)
  expect_true(isTRUE(any(b_hbar$data[[1L]][["flipped_aes"]])))
  expect_message(
    sketchify(p_hbar, seed = 1L, warn_unsupported = TRUE),
    "horizontally oriented"
  )

  # Horizontal geom_boxplot(aes(hwy, class))
  p_hbox <- ggplot2::ggplot(ggplot2::mpg, ggplot2::aes(hwy, class)) +
    ggplot2::geom_boxplot()
  sk_hbox <- expect_no_warning(sketchify(p_hbox, seed = 1L))
  expect_true(inherits(sk_hbox$layers[[1L]]$geom, "GeomBoxplot"))
  expect_false(inherits(sk_hbox$layers[[1L]]$geom, "GeomSketchBoxplot"))
  expect_no_warning(render_silent(sk_hbox))
  b_hbox <- ggplot2::ggplot_build(sk_hbox)
  expect_true(isTRUE(any(b_hbox$data[[1L]][["flipped_aes"]])))
  expect_message(
    sketchify(p_hbox, seed = 1L, warn_unsupported = TRUE),
    "horizontally oriented"
  )

  # Horizontal geom_col(aes(x = v, y = g))
  df_hcol <- data.frame(g = c("a", "b", "c"), v = c(3, 5, 2))
  p_hcol <- ggplot2::ggplot(df_hcol, ggplot2::aes(v, g)) +
    ggplot2::geom_col()
  sk_hcol <- expect_no_warning(sketchify(p_hcol, seed = 1L))
  expect_true(inherits(sk_hcol$layers[[1L]]$geom, "GeomCol"))
  expect_false(inherits(sk_hcol$layers[[1L]]$geom, "GeomSketchCol"))
  expect_no_warning(render_silent(sk_hcol))
  b_hcol <- ggplot2::ggplot_build(sk_hcol)
  expect_true(isTRUE(any(b_hcol$data[[1L]][["flipped_aes"]])))

  # Mixed plot: point converts while horizontal boxplot stays unconverted
  p_mix <- ggplot2::ggplot(ggplot2::mpg, ggplot2::aes(hwy, class)) +
    ggplot2::geom_point() +
    ggplot2::geom_boxplot()
  sk_mix <- expect_no_warning(sketchify(p_mix, seed = 1L))
  expect_true(inherits(sk_mix$layers[[1L]]$geom, "GeomSketchPoint"))
  expect_true(inherits(sk_mix$layers[[2L]]$geom, "GeomBoxplot"))
  expect_no_warning(render_silent(sk_mix))
})

test_that("sketchify() maps boxplot outlier.shape = NA to outliers = FALSE and informs on dropped params", {
  df <- data.frame(
    g = rep(c("a", "b"), each = 10L),
    y = c(1:9, 50, 1:9, 60)
  )
  p_out <- ggplot2::ggplot(df, ggplot2::aes(g, y)) +
    ggplot2::geom_boxplot()
  p_no_out <- ggplot2::ggplot(df, ggplot2::aes(g, y)) +
    ggplot2::geom_boxplot(outlier.shape = NA)

  sk_out <- expect_no_warning(sketchify(p_out, seed = 1L))
  sk_no_out <- expect_no_warning(sketchify(p_no_out, seed = 1L))

  expect_false(sk_no_out$layers[[1L]]$geom_params[["outliers"]])

  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  gt_out <- expect_no_warning(ggplot2::ggplotGrob(sk_out))
  gt_no_out <- expect_no_warning(ggplot2::ggplotGrob(sk_no_out))
  expect_true(length(collect_grobs(gt_out, "SketchPointGrob")) >= 1L)
  expect_equal(length(collect_grobs(gt_no_out, "SketchPointGrob")), 0L)

  # warn_unsupported = TRUE informs when source-only params are dropped
  df_bar <- data.frame(g = c("a", "b"), v = c(2, 4))
  p_just <- ggplot2::ggplot(df_bar, ggplot2::aes(g, v)) +
    ggplot2::geom_col(just = 0.25)
  expect_message(
    sketchify(p_just, seed = 1L, warn_unsupported = TRUE),
    "dropped unsupported parameter.*just"
  )
})

test_that("sketchify() leaves geom_map() and annotation_map() untouched without error", {
  ids <- factor(c("a", "b"))
  vals <- data.frame(id = ids, value = c(3, 5))
  poly <- data.frame(
    id = rep(ids, each = 4L),
    x  = c(0, 1, 1, 0, 1, 2, 2, 1),
    y  = c(0, 0, 1, 1, 0, 0, 1, 1)
  )

  p_map <- ggplot2::ggplot(vals, ggplot2::aes(map_id = id)) +
    ggplot2::geom_map(ggplot2::aes(fill = value), map = poly) +
    ggplot2::expand_limits(x = poly$x, y = poly$y)
  sk_map <- expect_no_warning(sketchify(p_map, seed = 1L))
  expect_true(inherits(sk_map$layers[[1L]]$geom, "GeomMap"))
  expect_false(inherits(sk_map$layers[[1L]]$geom, "GeomSketchPolygon"))
  expect_no_warning(render_silent(sk_map))
  expect_message(
    expect_message(
      sketchify(p_map, seed = 1L, warn_unsupported = TRUE),
      "GeomMap"
    ),
    "GeomBlank"
  )

  p_amap <- ggplot2::ggplot(data.frame(x = c(0.5, 1.5), y = c(0.5, 0.5)),
                            ggplot2::aes(x, y)) +
    ggplot2::annotation_map(poly) +
    ggplot2::geom_point()
  sk_amap <- expect_no_warning(sketchify(p_amap, seed = 1L))
  expect_true(inherits(sk_amap$layers[[1L]]$geom, "GeomAnnotationMap"))
  expect_true(inherits(sk_amap$layers[[2L]]$geom, "GeomSketchPoint"))
  expect_no_warning(render_silent(sk_amap))
})

test_that("sketchify() preserves non-complete theme() tweaks but replaces complete themes", {
  p_tweaked <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg, colour = factor(cyl))) +
    ggplot2::geom_point() +
    ggplot2::theme(
      legend.position = "none",
      axis.text.x = ggplot2::element_text(angle = 45)
    )

  sk_tweaked <- expect_no_warning(sketchify(p_tweaked, seed = 1L))
  expect_identical(sk_tweaked$theme$legend.position, "none")
  expect_identical(sk_tweaked$theme$axis.text.x$angle, 45)
  expect_no_warning(render_silent(sk_tweaked))

  sk_styled <- expect_no_warning(sketchify(p_tweaked, style = "notebook", seed = 1L))
  expect_identical(sk_styled$theme$legend.position, "none")
  expect_identical(sk_styled$theme$axis.text.x$angle, 45)
  expect_s3_class(sk_styled$theme$panel.background, "element_sketch_paper")
  expect_no_warning(render_silent(sk_styled))

  # Complete theme (theme_bw()) is replaced by theme_sketch(), not re-applied on top
  p_bw <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    ggplot2::geom_point() +
    ggplot2::theme_bw()
  sk_bw <- expect_no_warning(sketchify(p_bw, paper = "notebook", seed = 1L))
  expect_s3_class(sk_bw$theme$panel.background, "element_sketch_paper")
  expect_no_warning(render_silent(sk_bw))

  # ggplot2 3.5 compatibility: unclassed list `plot$theme` coerces to a valid theme
  raw_list <- list(
    legend.position = "none",
    axis.text.x = ggplot2::element_text(angle = 45)
  )
  coerced <- as_ggplot_theme(raw_list)
  expect_true(inherits(coerced, "theme"))
  merged <- (ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg, colour = factor(cyl))) +
               geom_sketch_point(seed = 1L) +
               theme_sketch()) + coerced
  expect_identical(merged$theme$legend.position, "none")
  expect_identical(merged$theme$axis.text.x$angle, 45)
})

test_that("clone_layer() copies only own bindings and does not flatten inherited Layer methods", {
  l <- ggplot2::geom_point(size = 2)
  cl <- clone_layer(l)

  expect_false(identical(cl, l))
  expect_identical(parent.env(cl), parent.env(l))
  expect_identical(class(cl), class(l))
  expect_equal(
    length(ls(cl, all.names = TRUE)),
    length(ls(l, all.names = TRUE))
  )
  expect_identical(
    sort(ls(cl, all.names = TRUE)),
    sort(ls(l, all.names = TRUE))
  )

  # Mutating the clone does not affect the original layer
  cl$geom <- GeomSketchPoint
  expect_true(inherits(l$geom, "GeomPoint"))
  expect_true(inherits(cl$geom, "GeomSketchPoint"))
})

test_that("sketchify() leaves every horizontal layer unchanged", {
  d_k <- data.frame(k = c("a", "b"), m = 1:2)
  d_y <- data.frame(x = c(1, 3, 2), y = 1:3)
  horizontal <- list(
    GeomViolin = ggplot2::ggplot(ggplot2::mpg, ggplot2::aes(hwy, class)) +
      ggplot2::geom_violin(),
    GeomDensity = ggplot2::ggplot(mtcars, ggplot2::aes(y = mpg)) +
      ggplot2::geom_density(),
    GeomArea = ggplot2::ggplot(d_y, ggplot2::aes(x, y)) +
      ggplot2::geom_area(orientation = "y"),
    GeomRibbon = ggplot2::ggplot(
      data.frame(y = 1:3, lo = 0, hi = c(1, 3, 2)),
      ggplot2::aes(y = y, xmin = lo, xmax = hi)
    ) + ggplot2::geom_ribbon(),
    GeomCrossbar = ggplot2::ggplot(
      d_k, ggplot2::aes(y = k, x = m, xmin = m - 0.5, xmax = m + 0.5)
    ) + ggplot2::geom_crossbar(),
    GeomErrorbar = ggplot2::ggplot(
      d_k, ggplot2::aes(y = k, xmin = m - 0.5, xmax = m + 0.5)
    ) + ggplot2::geom_errorbar(),
    GeomLinerange = ggplot2::ggplot(
      d_k, ggplot2::aes(y = k, xmin = m - 0.5, xmax = m + 0.5)
    ) + ggplot2::geom_linerange(),
    GeomPointrange = ggplot2::ggplot(
      d_k, ggplot2::aes(y = k, x = m, xmin = m - 0.5, xmax = m + 0.5)
    ) + ggplot2::geom_pointrange(),
    GeomSmooth = ggplot2::ggplot(mtcars, ggplot2::aes(mpg, wt)) +
      ggplot2::geom_smooth(method = "lm", formula = y ~ x, orientation = "y"),
    GeomLine = ggplot2::ggplot(d_y, ggplot2::aes(x, y)) +
      ggplot2::geom_line(orientation = "y")
  )
  # geom_step() gained `orientation` in ggplot2 4.0.0
  if (utils::packageVersion("ggplot2") >= "4.0.0") {
    horizontal$GeomStep <- ggplot2::ggplot(d_y, ggplot2::aes(x, y)) +
      ggplot2::geom_step(orientation = "y")
  }
  for (cls in names(horizontal)) {
    sk <- expect_no_warning(sketchify(horizontal[[cls]], seed = 1L))
    expect_identical(class(sk$layers[[1L]]$geom)[1L], cls)
    expect_no_warning(render_silent(sk))
  }
  expect_message(
    sketchify(horizontal$GeomPointrange, seed = 1L, warn_unsupported = TRUE),
    "horizontally oriented"
  )

  # The vertical forms still convert
  vertical <- list(
    GeomSketchViolin = ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl), mpg)) +
      ggplot2::geom_violin(),
    GeomSketchDensity = ggplot2::ggplot(mtcars, ggplot2::aes(mpg)) +
      ggplot2::geom_density(),
    GeomSketchErrorbar = ggplot2::ggplot(
      d_k, ggplot2::aes(k, ymin = m - 0.5, ymax = m + 0.5)
    ) + ggplot2::geom_errorbar(),
    GeomSketchPointrange = ggplot2::ggplot(
      d_k, ggplot2::aes(k, m, ymin = m - 0.5, ymax = m + 0.5)
    ) + ggplot2::geom_pointrange(),
    GeomSketchLine = ggplot2::ggplot(d_y, ggplot2::aes(x, y)) +
      ggplot2::geom_line()
  )
  for (cls in names(vertical)) {
    sk <- sketchify(vertical[[cls]], seed = 1L)
    expect_identical(class(sk$layers[[1L]]$geom)[1L], cls)
  }
})

test_that("sketchify() leaves the input plot and the random seed untouched", {
  # Layers whose orientation needs a build: col, boxplot, violin
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl), mpg)) +
    ggplot2::geom_col() +
    ggplot2::geom_boxplot() +
    ggplot2::geom_violin() +
    ggplot2::geom_jitter()
  layer_bindings <- function(plot) {
    lapply(plot$layers, function(l) sort(ls(l, all.names = TRUE)))
  }
  before <- layer_bindings(p)

  set.seed(42)
  expected <- stats::runif(1L)
  set.seed(42)
  sk <- sketchify(p, seed = 1L)
  expect_identical(stats::runif(1L), expected)

  # ggplot_build() would add computed_mapping etc. to the caller's layers
  expect_identical(layer_bindings(p), before)
  expect_false(any(grepl("^computed_", unlist(layer_bindings(p)))))
  expect_true(inherits(p$layers[[2L]]$geom, "GeomBoxplot"))
  expect_true(inherits(sk$layers[[2L]]$geom, "GeomSketchBoxplot"))
})

test_that("sketchify() keeps layout tweaks and base size from a complete theme", {
  base <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg, colour = factor(cyl))) +
    ggplot2::geom_point()

  p_min <- base + ggplot2::theme_minimal() +
    ggplot2::theme(legend.position = "none")
  sk_min <- expect_no_warning(sketchify(p_min, seed = 1L))
  expect_identical(sk_min$theme$legend.position, "none")
  expect_no_warning(render_silent(sk_min))

  p_bw <- base + ggplot2::theme_bw(base_size = 20) +
    ggplot2::theme(
      legend.position = "bottom",
      legend.title = ggplot2::element_blank(),
      axis.text.x = ggplot2::element_text(angle = 90, hjust = 1)
    )
  sk_styled <- sketchify(p_bw, style = "notebook", seed = 1L)
  for (sk in list(sketchify(p_bw, seed = 1L), sk_styled)) {
    expect_identical(sk$theme$legend.position, "bottom")
    expect_identical(sk$theme$text$size, 20)
    expect_identical(sk$theme$axis.text.x$angle, 90)
    expect_identical(sk$theme$axis.text.x$hjust, 1)
    expect_true(inherits(sk$theme$legend.title, "element_blank"))
    expect_no_warning(render_silent(sk))
  }
  expect_s3_class(sk_styled$theme$panel.background, "element_sketch_paper")

  # A built-in complete theme on its own carries nothing over
  for (th in list(ggplot2::theme_grey(), ggplot2::theme_bw(),
                  ggplot2::theme_minimal(), ggplot2::theme_classic(),
                  ggplot2::theme_light(), ggplot2::theme_dark(),
                  ggplot2::theme_linedraw(), ggplot2::theme_void())) {
    expect_null(sketchify_theme_layout(th))
  }
  sk_plain <- sketchify(base + ggplot2::theme_minimal(), seed = 1L)
  expect_identical(sk_plain$theme$legend.position, "right")
  expect_identical(sk_plain$theme$text$size, 11)
})

test_that("sketchify() preserves explicit scales on caller plot and warn_unsupported ignores untouched defaults", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl), mpg, colour = factor(cyl))) +
    ggplot2::geom_boxplot() +
    ggplot2::geom_col() +
    ggplot2::geom_violin() +
    ggplot2::scale_colour_brewer(palette = "Dark2")

  layers_before <- lapply(p$layers, function(l) as.list.environment(l, all.names = TRUE))
  scale_bindings_before <- sort(ls(p$scales$scales[[1L]], all.names = TRUE))
  mapping_before <- p$mapping
  labels_before  <- p$labels
  theme_before   <- p$theme

  # Untouched default geom_boxplot(), geom_col(), and geom_violin() emit zero dropped-param noise
  expect_no_message(sketchify(p, seed = 1L, warn_unsupported = TRUE))

  # Caller plot layers, untrained scale range, bindings, mappings, labels, and theme stay untouched
  expect_identical(
    lapply(p$layers, function(l) as.list.environment(l, all.names = TRUE)),
    layers_before
  )
  expect_false(any(grepl("^computed_", unlist(lapply(p$layers, ls, all.names = TRUE)))))
  expect_null(p$scales$scales[[1L]]$range$range)
  expect_identical(sort(ls(p$scales$scales[[1L]], all.names = TRUE)), scale_bindings_before)
  expect_identical(p$mapping, mapping_before)
  expect_identical(p$labels, labels_before)
  expect_identical(p$theme, theme_before)

  # Explicitly changed unsupported params still inform cleanly
  p_notch <- ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl), mpg)) +
    ggplot2::geom_boxplot(notch = TRUE)
  expect_message(
    sketchify(p_notch, seed = 1L, warn_unsupported = TRUE),
    "dropped unsupported parameter.*notch"
  )
})
