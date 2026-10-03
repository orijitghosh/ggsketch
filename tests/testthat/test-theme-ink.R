# T-INK: the theme's ink and paper drive the geoms' default colours
# (ggplot2 >= 4.0); ggplot2 3.5 keeps the fixed defaults.

has_ink <- function() utils::packageVersion("ggplot2") >= "4.0.0"
ink_df  <- data.frame(x = 1:3, y = c(2, 3, 1))

layer_colour <- function(p, aesthetic = "colour") {
  unique(ggplot2::layer_data(p)[[aesthetic]])
}
same_colour <- function(a, b) {
  identical(grDevices::col2rgb(a, alpha = TRUE), grDevices::col2rgb(b, alpha = TRUE))
}

test_that("themed defaults reproduce the literal colours on the default theme", {
  skip_if_not(has_ink())
  # ggplot2's default geom element: black ink, white paper, blue accent, and
  # no explicit colour / fill.
  el <- list(ink = "black", paper = "white", accent = "#3366FF",
             colour = NULL, fill = NULL)
  for (lit in c("black", "white", "#3366FF", "grey15", "grey30", "grey50",
                "grey65", "gray80", "grey0", "grey100")) {
    q <- ggsketch:::themed_colour_default("fill", lit)
    expect_true(rlang::is_quosure(q), info = lit)
    got <- rlang::eval_tidy(q, data = el)
    expect_true(same_colour(got, lit), info = lit)
  }
})

test_that("non-neutral and missing defaults stay fixed", {
  for (lit in list(NA, NA_character_, "steelblue", "#7BAFD4", 1, c("a", "b"))) {
    expect_null(ggsketch:::themed_colour_default("colour", lit))
  }
})

test_that("no sketch geom is left with a fixed neutral default", {
  skip_if_not(has_ink())
  ns <- asNamespace("ggsketch")
  for (name in ls(ns, pattern = "^GeomSketch")) {
    geom <- get(name, envir = ns)
    if (!inherits(geom, "Geom")) next
    for (aesthetic in intersect(names(geom$default_aes), c("colour", "fill"))) {
      value <- geom$default_aes[[aesthetic]]
      if (rlang::is_quosure(value)) value <- rlang::quo_get_expr(value)
      expect_null(ggsketch:::themed_colour_default(aesthetic, value),
                  info = paste(name, aesthetic))
    }
  }
})

test_that("rewriting the defaults is idempotent", {
  skip_if_not(has_ink())
  expect_length(ggsketch:::use_theme_colour_defaults(), 0L)
})

test_that("default output is unchanged on the default theme", {
  p <- ggplot2::ggplot(ink_df, ggplot2::aes(x, y))
  expect_true(same_colour(layer_colour(p + geom_sketch_point()), "black"))
  expect_true(same_colour(layer_colour(p + geom_sketch_line()), "black"))
  expect_true(same_colour(layer_colour(p + geom_sketch_col(), "fill"), "grey65"))
  expect_true(same_colour(layer_colour(p + geom_sketch_line() + theme_sketch()),
                          "black"))
})

test_that("unmapped geoms follow the theme ink", {
  skip_if_not(has_ink())
  ink <- ggplot2::theme(geom = ggplot2::element_geom(ink = "red", paper = "black"))
  p <- ggplot2::ggplot(ink_df, ggplot2::aes(x, y))
  expect_equal(layer_colour(p + geom_sketch_point() + ink), "red")
  expect_equal(layer_colour(p + geom_sketch_path() + ink), "red")
  # Inherited defaults (chicklet extends the col geom) follow too.
  expect_equal(layer_colour(p + geom_sketch_chicklet() + ink), "red")
  # Fills mix ink into paper.
  fill <- layer_colour(p + geom_sketch_col() + ink, "fill")
  expect_false(same_colour(fill, "grey65"))
})

test_that("set and mapped colours still win over the theme", {
  skip_if_not(has_ink())
  ink <- ggplot2::theme(geom = ggplot2::element_geom(ink = "red"))
  p <- ggplot2::ggplot(ink_df, ggplot2::aes(x, y))
  expect_equal(layer_colour(p + geom_sketch_point(colour = "blue") + ink), "blue")
  mapped <- ggplot2::ggplot(ink_df, ggplot2::aes(x, y, colour = factor(x))) +
    geom_sketch_point() + ink
  expect_false("red" %in% layer_colour(mapped))
})

test_that("dark sketch themes and styles flip the default geom ink", {
  skip_if_not(has_ink())
  p <- ggplot2::ggplot(ink_df, ggplot2::aes(x, y)) + geom_sketch_point()
  chalk <- paper_spec("chalkboard")
  expect_equal(layer_colour(p + theme_sketch(paper = "chalkboard")), chalk$ink)
  expect_equal(layer_colour(p + theme_sketch(paper = "blueprint")),
               paper_spec("blueprint")$ink)
  expect_false(same_colour(layer_colour(p + theme_sketch(dark = TRUE)), "black"))
  expect_equal(layer_colour(p + sketch_style("chalkboard")),
               ggsketch:::style_spec("chalkboard")$ink)
  # Light grounds leave the default ink alone.
  expect_equal(layer_colour(p + theme_sketch(paper = "notebook")), "black")
  expect_equal(layer_colour(p + theme_sketch(dark = TRUE, paper = "notebook")),
               "black")
})

test_that("themed plots render, legends included", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(ggplot2::mpg, ggplot2::aes(displ, hwy, fill = drv)) +
    geom_sketch_point(seed = 1L) +
    geom_sketch_smooth(method = "lm", formula = y ~ x, seed = 1L) +
    sketch_style("chalkboard")
  expect_no_error(print(p))
})

test_that("ggplot2 3.5 keeps the fixed defaults and adds no geom element", {
  skip_if(has_ink())
  expect_null(ggsketch:::geom_ink_theme(ink = "red"))
  # aes() keeps a constant as is on 3.5; wrap it so either form compares
  expect_equal(rlang::quo_get_expr(rlang::as_quosure(
    GeomSketchPoint$default_aes$colour, emptyenv())), "black")
  expect_length(ggsketch:::use_theme_colour_defaults(), 0L)
})
