# theme_sketch tests (P2-T5, P6-T1) + font fallback (P6-T2 / T-DEV-03)

png_render <- function(p) {
  tmp <- tempfile(fileext = ".png")
  on.exit(unlink(tmp), add = TRUE)
  png(tmp, width = 4, height = 4, units = "in", res = 72)
  print(p)
  dev.off()
  file.size(tmp)
}

test_that("theme_sketch() returns a complete theme", {
  th <- theme_sketch()
  expect_s3_class(th, "theme")
  expect_true(attr(th, "complete"))
})

test_that("light and dark presets differ in panel background", {
  light <- theme_sketch(dark = FALSE)
  dark  <- theme_sketch(dark = TRUE)
  expect_false(identical(light$panel.background$fill,
                         dark$panel.background$fill))
})

test_that("dark preset renders without error", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) + theme_sketch(dark = TRUE)
  expect_gt(png_render(p), 0)
})

test_that("base_family = 'auto' resolves to a string without error", {
  th <- theme_sketch(base_family = "auto")
  expect_s3_class(th, "theme")
})

test_that("resolve_sketch_font never errors and returns one string", {
  f <- resolve_sketch_font()
  expect_type(f, "character")
  expect_length(f, 1L)
})

test_that("ggsketch_check_fonts() is silent-safe and returns logical (T-DEV-03)", {
  res <- suppressMessages(ggsketch_check_fonts())
  expect_type(res, "logical")
  expect_named(res)
})

# ---- rough_frame roughens facet strips --------------------------------------

test_that("rough_frame gives facet strips a sketch background", {
  t <- theme_sketch(rough_frame = TRUE, seed = 1L)
  expect_s3_class(t$strip.background, "element_sketch_rect")
  # plain theme keeps the ordinary strip background
  expect_false(inherits(theme_sketch()$strip.background, "element_sketch_rect"))
})

test_that("a faceted plot renders with rough_frame strips", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(ggplot2::mpg, ggplot2::aes(displ, hwy)) +
    geom_sketch_point(seed = 1L) +
    ggplot2::facet_wrap(~drv) +
    theme_sketch(rough_frame = TRUE, seed = 2L)
  expect_no_error(print(p))
})

# ---- rough_frame roughens the colourbar -------------------------------------

test_that("rough_frame roughens the colourbar frame and ticks", {
  t <- theme_sketch(rough_frame = TRUE, seed = 1L)
  expect_s3_class(t$legend.frame, "element_sketch_rect")
  expect_s3_class(t$legend.ticks, "element_sketch_line")
})

test_that("a continuous-fill plot renders with rough_frame colourbar", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(ggplot2::faithfuld,
                       ggplot2::aes(waiting, eruptions, fill = density)) +
    ggplot2::geom_raster() +
    theme_sketch(rough_frame = TRUE, seed = 1L)
  expect_no_error(print(p))
})

# ---- P0-1: rough_frame + paper & + theme(...) overrides ---------------------

test_that("theme_sketch(rough_frame = TRUE, paper = ...) works for all papers", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  for (k in setdiff(sketch_papers(), "none")) {
    th <- theme_sketch(rough_frame = TRUE, paper = k, seed = 1L)
    expect_s3_class(th$panel.background, "element_sketch_paper")
    expect_s3_class(th$panel.border, "element_sketch_rect")
    expect_s3_class(th$axis.ticks, "element_sketch_line")
    expect_s3_class(th$strip.background, "element_sketch_rect")
    psp <- paper_spec(k)
    has_ruling <- !is.null(psp$rule) || !is.null(psp$grid) || !is.null(psp$dots)
    if (has_ruling) {
      expect_s3_class(th$panel.grid.major, "element_blank")
    } else {
      expect_s3_class(th$panel.grid.major, "element_sketch_line")
    }
    p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
      geom_sketch_point(seed = 1L) +
      ggplot2::facet_wrap(~cyl) +
      th
    expect_no_error(print(p))
  }
})

test_that("user + theme(...) overrides merge cleanly onto rough_frame and paper", {
  skip_if(utils::packageVersion("ggplot2") < "4.0.0",
          "plain-over-subclass theme merge requires ggplot2 >= 4.0")
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())

  th1 <- theme_sketch(rough_frame = TRUE) +
    ggplot2::theme(panel.border = ggplot2::element_rect(colour = "red"))
  expect_s3_class(th1$panel.border, "element_sketch_rect")
  expect_identical(th1$panel.border$colour, "red")
  expect_identical(th1$panel.border$linewidth, 0.8)

  th2 <- theme_sketch(rough_frame = TRUE) +
    ggplot2::theme(axis.ticks = ggplot2::element_line(colour = "blue"))
  expect_s3_class(th2$axis.ticks, "element_sketch_line")
  expect_identical(th2$axis.ticks$colour, "blue")

  th3 <- theme_sketch(paper = "notebook") +
    ggplot2::theme(panel.background = ggplot2::element_rect(colour = "red"))
  expect_s3_class(th3$panel.background, "element_sketch_paper")
  expect_identical(th3$panel.background$colour, "red")

  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    th3
  expect_no_error(print(p))
})

# ---- P1-4: dark themes & papers text, strips, and borders -------------------

test_that("paper != 'none' uses paper_spec()$ink even when dark = TRUE", {
  th_nb <- theme_sketch(dark = TRUE, paper = "notebook")
  expect_identical(th_nb$axis.title$colour, paper_spec("notebook")$ink)
  expect_identical(th_nb$plot.title$colour, paper_spec("notebook")$ink)
  expect_identical(th_nb$strip.text$colour, paper_spec("notebook")$ink)

  for (k in c("aged", "kraft", "whiteboard")) {
    th <- theme_sketch(paper = k)
    expect_identical(th$axis.title$colour, paper_spec(k)$ink, info = k)
    expect_identical(th$strip.text$colour, paper_spec(k)$ink, info = k)
  }
})

test_that("dark themes and dark papers style strips and borders for readability", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())

  th_dark <- theme_sketch(dark = TRUE, rough_frame = FALSE)
  expect_identical(th_dark$strip.background$fill, "#2C2C34")
  expect_identical(th_dark$strip.background$colour, "#9A9AA2")
  expect_identical(th_dark$strip.text$colour, "#E8E6DF")
  expect_identical(th_dark$panel.border$colour, "#9A9AA2")

  for (k in c("blueprint", "chalkboard")) {
    th <- theme_sketch(paper = k)
    psp <- paper_spec(k)
    expect_identical(th$strip.text$colour, psp$ink, info = k)
    expect_identical(th$panel.border$colour, scales::alpha(psp$ink, 0.5), info = k)
    expect_false(identical(th$strip.background$fill, "grey85"), info = k)
    p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
      geom_sketch_point(seed = 1L) +
      ggplot2::facet_wrap(~cyl) +
      th
    expect_no_error(print(p))
  }
})
