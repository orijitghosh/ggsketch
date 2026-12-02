# Rough theme elements (v1.4): element_sketch_line/rect + theme_sketch(rough_frame).

png_render <- function(p) {
  tmp <- tempfile(fileext = ".png")
  on.exit(unlink(tmp), add = TRUE)
  if (requireNamespace("ragg", quietly = TRUE)) {
    ragg::agg_png(tmp, width = 5, height = 4, units = "in", res = 72)
  } else {
    png(tmp, width = 5, height = 4, units = "in", res = 72)
  }
  print(p)
  dev.off()
  file.size(tmp)
}

test_that("element_sketch_line() is a line element carrying sketch attrs", {
  el <- element_sketch_line(colour = "red", roughness = 0.7, seed = 3L)
  expect_s3_class(el, "element_sketch_line")
  expect_s3_class(el, "element_line")
  expect_identical(attr(el, "sk_roughness"), 0.7)
  expect_identical(attr(el, "sk_seed"), 3L)
})

test_that("element_sketch_rect() is a rect element carrying sketch attrs", {
  el <- element_sketch_rect(colour = "grey40", fill = NA, roughness = 0.6)
  expect_s3_class(el, "element_sketch_rect")
  expect_s3_class(el, "element_rect")
  expect_identical(attr(el, "sk_roughness"), 0.6)
})

test_that("element_grob methods return drawable grobs", {
  lg <- ggplot2::element_grob(
    element_sketch_line(colour = "grey80", seed = 1L),
    x = c(0, 1, 0, 1), y = c(0, 0, 1, 1), id.lengths = c(2, 2)
  )
  expect_s3_class(lg, "gTree")

  rg <- ggplot2::element_grob(
    element_sketch_rect(colour = "grey40", fill = NA, seed = 1L)
  )
  expect_s3_class(rg, "grob")
})

test_that("element_grob.element_sketch_line drops NA (out-of-range) gridlines", {
  # First line group is all-NA, as ggplot2 passes for off-panel gridlines.
  g <- ggplot2::element_grob(
    element_sketch_line(seed = 1L),
    x = c(NA, NA, 0.5, 0.5), y = c(0, 1, 0, 1), id.lengths = c(2, 2)
  )
  expect_s3_class(g, "grob")
  expect_no_error(grid::makeContent(g))  # would choke on NA before the fix
})

test_that("theme_sketch(rough_frame = TRUE) builds and renders", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    theme_sketch(rough_frame = TRUE)
  expect_no_error(ggplot2::ggplot_build(p))
  expect_gt(png_render(p), 0)
})

test_that("rough frame is reproducible for a fixed seed", {
  mk <- function() ggplot2::element_grob(
    element_sketch_line(seed = 99L),
    x = c(0, 1), y = c(0.5, 0.5)
  )
  g1 <- grid::makeContent(mk())
  g2 <- grid::makeContent(mk())
  expect_equal(g1$children[[1]]$x, g2$children[[1]]$x)
})

# ---- P0-1: merge_element on element_sketch_* --------------------------------

test_that("merge_element preserves sketch class and attrs on plain overrides", {
  sl <- element_sketch_line(colour = "grey40", linewidth = 0.6,
                            roughness = 0.7, seed = 5L)
  # Subclass overriding plain element works on both ggplot2 3.5 and 4.0+
  m_sub <- ggplot2::merge_element(
    element_sketch_line(colour = "blue", roughness = 0.7, seed = 5L),
    ggplot2::element_line(colour = "grey40", linewidth = 0.6)
  )
  expect_s3_class(m_sub, "element_sketch_line")
  expect_identical(m_sub$colour, "blue")
  expect_identical(m_sub$linewidth, 0.6)

  skip_if(utils::packageVersion("ggplot2") < "4.0.0",
          "plain-over-subclass merge_element requires ggplot2 >= 4.0")

  m_line <- ggplot2::merge_element(ggplot2::element_line(colour = "blue"), sl)
  expect_s3_class(m_line, "element_sketch_line")
  expect_identical(m_line$colour, "blue")
  expect_identical(m_line$linewidth, 0.6)
  expect_identical(attr(m_line, "sk_roughness"), 0.7)
  expect_identical(attr(m_line, "sk_seed"), 5L)

  sr <- element_sketch_rect(colour = "grey40", fill = "white", linewidth = 0.8,
                            roughness = 0.6, seed = 9L)
  m_rect <- ggplot2::merge_element(ggplot2::element_rect(colour = "red"), sr)
  expect_s3_class(m_rect, "element_sketch_rect")
  expect_identical(m_rect$colour, "red")
  expect_identical(m_rect$fill, "white")
  expect_identical(m_rect$linewidth, 0.8)
  expect_identical(attr(m_rect, "sk_roughness"), 0.6)

  expect_s3_class(
    ggplot2::merge_element(ggplot2::element_blank(), sr),
    "element_blank"
  )
  expect_error(ggplot2::merge_element(ggplot2::element_line(colour = "red"), sr))
})

# ---- P1-14: element_sketch_line lineend & compound NA units -----------------

test_that("element_grob.element_sketch_line honours lineend", {
  g_default <- ggplot2::element_grob(element_sketch_line(seed = 1L))
  expect_identical(g_default$gp$lineend, "round")

  g_el <- ggplot2::element_grob(element_sketch_line(lineend = "butt", seed = 1L))
  expect_identical(g_el$gp$lineend, "butt")

  g_arg <- ggplot2::element_grob(
    element_sketch_line(lineend = "butt", seed = 1L),
    lineend = "square"
  )
  expect_identical(g_arg$gp$lineend, "square")
})

test_that("element_grob.element_sketch_line handles NA inside compound grid units", {
  devs_before <- grDevices::dev.list()
  xu <- grid::unit(c(NA, NA, 0.5, 0.5), "npc") + grid::unit(1, "mm")
  yu <- grid::unit(c(0, 1, 0, 1), "npc")
  g <- ggplot2::element_grob(
    element_sketch_line(seed = 1L),
    x = xu, y = yu, id.lengths = c(2L, 2L)
  )
  expect_identical(grDevices::dev.list(), devs_before)
  expect_s3_class(g, "SketchPathGrob")

  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(5, "in"),
                                    height = grid::unit(4, "in")))
  mc <- expect_no_error(grid::makeContent(g))
  expect_equal(length(mc$children), 2L) # 1 finite line group x 2 passes

  # All-NA compound units resolve to nullGrob without error.
  g_all_na <- ggplot2::element_grob(
    element_sketch_line(seed = 1L),
    x = grid::unit(c(NA, NA), "npc") + grid::unit(2, "mm"),
    y = grid::unit(c(0, 1), "npc")
  )
  mc_na <- expect_no_error(grid::makeContent(g_all_na))
  expect_s3_class(mc_na$children[[1L]], "null")
  grid::popViewport()
})

# ---- P1-14: element_sketch_rect unit preservation & length > 1 --------------

test_that("element_grob.element_sketch_rect preserves non-npc grid units", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(6, "in"),
                                    height = grid::unit(4, "in")))
  g <- ggplot2::element_grob(
    element_sketch_rect(colour = "black", fill = NA, roughness = 0, bowing = 0,
                        n_passes = 1L, seed = 1L),
    x = grid::unit(0.5, "npc"), y = grid::unit(0.5, "npc"),
    width = grid::unit(2, "cm"), height = grid::unit(1, "in")
  )
  outline <- grid::makeContent(g$children[[1L]])
  xs <- as.numeric(outline$children[[1L]]$x)
  ys <- as.numeric(outline$children[[1L]]$y)
  expect_equal(diff(range(xs)), 2 / 2.54, tolerance = 0.05)
  expect_equal(diff(range(ys)), 1, tolerance = 0.05)
  grid::popViewport()
})

test_that("element_grob.element_sketch_rect supports length > 1 rects cleanly", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(6, "in"),
                                    height = grid::unit(4, "in")))
  g <- ggplot2::element_grob(
    element_sketch_rect(colour = "black", fill = "grey90", roughness = 0,
                        bowing = 0, n_passes = 2L, seed = 1L),
    x = c(0.25, 0.75), y = c(0.5, 0.5),
    width = c(0.3, 0.3), height = c(0.5, 0.5)
  )
  # Child 1 is solid fill rectGrob, child 2 is the outline gTree.
  expect_length(g$children, 2L)
  outline <- grid::makeContent(g$children[[2L]])
  expect_length(outline$children, 4L) # 2 rects x 2 passes

  # First rect stays in left half (< 3 in), second stays in right half (> 3 in).
  r1_x <- as.numeric(outline$children[[1L]]$x)
  r2_x <- as.numeric(outline$children[[3L]]$x)
  expect_true(all(r1_x < 3))
  expect_true(all(r2_x > 3))
  grid::popViewport()
})
