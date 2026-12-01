# Sketchy legend key tests (P5-T5 / T-GEOM-KEY)

png_render <- function(p) {
  tmp <- tempfile(fileext = ".png")
  on.exit(unlink(tmp), add = TRUE)
  png(tmp, width = 5, height = 4, units = "in", res = 72)
  print(p)
  dev.off()
  file.size(tmp)
}

test_that("draw_key_sketch_path returns a grob", {
  g <- draw_key_sketch_path(
    data.frame(colour = "black", linewidth = 0.5, linetype = 1, alpha = NA),
    list(seed = 1L), c(1, 1)
  )
  expect_s3_class(g, "grob")
})

test_that("draw_key_sketch_point returns a grob", {
  g <- draw_key_sketch_point(
    data.frame(colour = "black", size = 1.5, alpha = NA, stroke = 0.5),
    list(seed = 1L), c(1, 1)
  )
  expect_s3_class(g, "grob")
})

test_that("draw_key_sketch_polygon returns a grob", {
  g <- draw_key_sketch_polygon(
    data.frame(colour = "black", fill = "grey65", linewidth = 0.5,
               linetype = 1, alpha = NA),
    list(seed = 1L, fill_style = "hachure"), c(1, 1)
  )
  expect_s3_class(g, "grob")
})

test_that("geoms dispatch to sketchy key grobs", {
  # ggplot2 4.0 wraps draw_key, so check the produced grob class instead.
  k_line <- GeomSketchLine$draw_key(
    data.frame(colour = "black", linewidth = 0.5, linetype = 1, alpha = NA),
    list(seed = 1L), c(1, 1)
  )
  expect_s3_class(k_line, "SketchPathGrob")

  k_point <- GeomSketchPoint$draw_key(
    data.frame(colour = "black", size = 1.5, alpha = NA, stroke = 0.5),
    list(seed = 1L), c(1, 1)
  )
  expect_s3_class(k_point, "SketchPointGrob")

  k_col <- GeomSketchCol$draw_key(
    data.frame(colour = "black", fill = "grey65", linewidth = 0.5,
               linetype = 1, alpha = NA),
    list(seed = 1L, fill_style = "hachure"), c(1, 1)
  )
  expect_s3_class(k_col, "SketchPolygonGrob")
})

test_that("legend with sketchy keys renders (fill)", {
  p <- ggplot2::ggplot(
    data.frame(x = c("A", "B", "C"), y = c(3, 5, 2), g = c("A", "B", "C")),
    ggplot2::aes(x, y, fill = g)
  ) + geom_sketch_col(seed = 1L)
  expect_gt(png_render(p), 0)
})

test_that("legend with sketchy keys renders (colour, point+line)", {
  p <- ggplot2::ggplot(mtcars,
                       ggplot2::aes(wt, mpg, colour = factor(cyl))) +
    geom_sketch_point(seed = 1L) +
    geom_sketch_line(seed = 2L)
  expect_gt(png_render(p), 0)
})

test_that("draw_key_sketch_point reads data$roughness and forwards fill_roughness/fill_seed", {
  k1 <- draw_key_sketch_point(
    data.frame(colour = "black", size = 2, alpha = NA, stroke = 0.5,
               roughness = 1.8),
    list(roughness = 0.3, fill_roughness = 0.25, fill_seed = 9L, seed = 1L),
    c(1, 1)
  )
  expect_equal(k1$roughness, 1.8)
  expect_equal(k1$fill_roughness, 0.25)
  expect_equal(k1$fill_seed, 9L)

  # Falls back to params$roughness then 0.5 when data$roughness is missing
  k2 <- draw_key_sketch_point(
    data.frame(colour = "black", size = 2, alpha = NA, stroke = 0.5),
    list(roughness = 0.9, seed = 1L),
    c(1, 1)
  )
  expect_equal(k2$roughness, 0.9)
})

test_that("draw_key_sketch_icon forwards fill_seed", {
  k <- draw_key_sketch_icon(
    data.frame(icon = "star", colour = "black", fill = "gold", size = 8),
    list(seed = 1L, fill_seed = 42L, fill_roughness = 0.4),
    c(1, 1)
  )
  expect_equal(k$fill_seed, 42L)
  expect_equal(k$fill_roughness, 0.4)
})
