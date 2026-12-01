# T-v2: paper / canvas system (paper_spec / paper_primitives /
# element_sketch_paper / theme_sketch(paper=)).

# ---- registry & spec --------------------------------------------------------

test_that("sketch_papers lists the grounds with none first", {
  p <- sketch_papers()
  expect_identical(p[1L], "none")
  expect_true(all(c("notebook", "graph", "dotted", "aged",
                    "blueprint", "chalkboard", "kraft", "legal_pad",
                    "index_card", "whiteboard") %in% p))
})

test_that("check_paper rejects unknown grounds", {
  expect_error(check_paper("vellum"), "must be one of")
  expect_silent(check_paper("kraft"))
})

test_that("paper_spec is NULL for none and carries a ground otherwise", {
  expect_null(paper_spec("none"))
  for (k in setdiff(sketch_papers(), "none")) {
    s <- paper_spec(k)
    expect_true(!is.null(s$ground), info = k)
    expect_true(is.logical(s$dark_ground), info = k)
  }
  expect_true(paper_spec("blueprint")$dark_ground)
  expect_false(paper_spec("notebook")$dark_ground)
})

# ---- ruling_positions -------------------------------------------------------

test_that("ruling_positions spaces lines by physical inches inside (0,1)", {
  pos <- ruling_positions(span_in = 4, spacing_in = 1)
  expect_equal(pos, c(0.25, 0.5, 0.75))           # 3 interior lines
  expect_length(ruling_positions(0, 1), 0L)
  expect_length(ruling_positions(4, 0), 0L)
})

# ---- paper_primitives -------------------------------------------------------

test_that("paper_primitives returns the right primitives per kind", {
  expect_null(paper_primitives("none"))

  nb <- paper_primitives("notebook", 6, 4, seed = 1L)
  expect_true(length(nb$segs) >= 2L)              # ruling + margin
  expect_equal(nb$ground, paper_spec("notebook")$ground)

  gr <- paper_primitives("graph", 6, 4, seed = 1L)
  expect_true(length(gr$segs) >= 2L)              # minor + major groups

  dt <- paper_primitives("dotted", 6, 4, seed = 1L)
  expect_true(!is.null(dt$dots))
  expect_true(length(dt$dots$x) > 0L)

  ag <- paper_primitives("aged", 6, 4, seed = 1L)
  expect_length(ag$blotches, paper_spec("aged")$aged$blotches)
})

test_that("paper_primitives is reproducible and leaves .Random.seed alone", {
  set.seed(3L); before <- .Random.seed
  for (k in c("aged", "whiteboard")) {
    a <- paper_primitives(k, 6, 4, seed = 9L)
    b <- paper_primitives(k, 6, 4, seed = 9L)
    expect_identical(a, b, info = k)
    expect_false(identical(a, paper_primitives(k, 6, 4, seed = 10L)), info = k)
  }
  expect_identical(.Random.seed, before)
})

test_that("the notebook keeps one margin rule", {
  nb <- paper_primitives("notebook", 6, 4)
  margin <- nb$segs[[2L]]
  expect_equal(margin$x0, paper_spec("notebook")$margin$x)
  expect_equal(margin$y0, 0)
})

test_that("the legal pad has wide rules and a double margin", {
  spec <- paper_spec("legal_pad")
  lp <- paper_primitives("legal_pad", 6, 4)
  rules <- lp$segs[[1L]]
  expect_equal(diff(rev(rules$y0)) * 4, rep(spec$rule$spacing_in,
                                            length(rules$y0) - 1L))
  margin <- lp$segs[[2L]]
  expect_equal(margin$x0, spec$margin$x + c(0, spec$margin$double_in / 6))
  expect_identical(margin$colour, spec$margin$colour)
})

test_that("the index card rules start below its header rule", {
  spec <- paper_spec("index_card")
  ic <- paper_primitives("index_card", 5, 3)
  rules  <- ic$segs[[1L]]
  header <- ic$segs[[2L]]
  expect_identical(header$colour, spec$header$colour)
  expect_equal(header$y0, 1 - spec$header$top_in / 3)
  # Blue rules sit one, two, ... spacings below the header, none above it.
  from_top <- (1 - rules$y0) * 3
  expect_equal(from_top, spec$header$top_in +
                 seq_along(from_top) * spec$rule$spacing_in)
  expect_true(all(rules$y0 < header$y0))

  # A panel shorter than the header gap gets neither.
  expect_length(paper_primitives("index_card", 5, 0.3)$segs, 0L)
})

test_that("the whiteboard draws faint ghost streaks and no ruling", {
  wb <- paper_primitives("whiteboard", 6, 4, seed = 1L)
  expect_length(wb$segs, 0L)
  expect_null(wb$dots)
  expect_length(wb$blotches, paper_spec("whiteboard")$ghosts$n)
  alpha <- vapply(wb$blotches, function(b) grDevices::col2rgb(b$fill,
                                                              alpha = TRUE)[4L],
                  numeric(1L)) / 255
  expect_true(all(alpha > 0 & alpha < 0.1))
  expect_identical(paper_grain("whiteboard"), 0)

  # With no ruling of its own, the theme keeps a faint major grid.
  th <- theme_sketch(paper = "whiteboard")
  expect_s3_class(th$panel.grid.major, "element_line")
  expect_s3_class(theme_sketch(paper = "legal_pad")$panel.grid.major,
                  "element_blank")
})

# ---- element_sketch_paper ---------------------------------------------------

test_that("element_sketch_paper builds an element and draws a SketchPaperGrob", {
  el <- element_sketch_paper("graph", seed = 1L)
  expect_s3_class(el, "element_sketch_paper")

  g <- ggplot2::element_grob(el)
  expect_s3_class(g, "SketchPaperGrob")

  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(5, "in"),
                                    height = grid::unit(4, "in")))
  mc <- grid::makeContent(g)
  expect_true(length(grid::childNames(mc)) > 0L)
  grid::popViewport()
})

test_that("element_sketch_paper and ggplot_build do not open a graphics device", {
  devs_before <- grDevices::dev.list()
  g <- ggplot2::element_grob(element_sketch_paper("notebook", seed = 1L))
  expect_identical(grDevices::dev.list(), devs_before)
  expect_s3_class(g, "SketchPaperGrob")
  expect_length(grid::childNames(g), 0L)

  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    theme_sketch(paper = "notebook")
  expect_no_error(ggplot2::ggplot_build(p))
  expect_identical(grDevices::dev.list(), devs_before)

  # ggplotGrob embeds the lazy SketchPaperGrob without evaluating makeContent().
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  gt <- ggplot2::ggplotGrob(p)
  expect_s3_class(gt, "gtable")
  find_paper <- function(x) {
    if (inherits(x, "SketchPaperGrob")) return(list(x))
    out <- list()
    if (!is.null(x$grobs))    out <- c(out, unlist(lapply(x$grobs, find_paper), recursive = FALSE))
    if (!is.null(x$children)) out <- c(out, unlist(lapply(x$children, find_paper), recursive = FALSE))
    out
  }
  papers <- find_paper(gt)
  expect_length(papers, 1L)
  expect_length(grid::childNames(papers[[1L]]), 0L)
})

test_that("theme_sketch(paper =) and paper drawing do not mutate global options()", {
  withr::local_options(ggsketch.wash_grain = NULL)
  th <- theme_sketch(paper = "aged")
  expect_null(getOption("ggsketch.wash_grain"))

  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    th
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  gt <- ggplot2::ggplotGrob(p)
  expect_null(getOption("ggsketch.wash_grain"))

  grid::grid.draw(gt)
  expect_null(getOption("ggsketch.wash_grain"))
})

test_that("current_wash_grain() tracks per-viewport paper grain and resets on grid.newpage()", {
  withr::local_options(ggsketch.wash_grain = NULL)
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::grid.newpage()
  expect_identical(current_wash_grain(), 0)

  grid::pushViewport(grid::viewport(name = "aged_panel",
                                    width = grid::unit(4, "in"),
                                    height = grid::unit(3, "in")))
  g <- ggplot2::element_grob(element_sketch_paper("aged", seed = 1L))
  grid::makeContent(g)
  expect_identical(current_wash_grain(), paper_grain("aged"))

  # Explicit option overrides per-viewport state.
  withr::with_options(list(ggsketch.wash_grain = 0.42), {
    expect_identical(current_wash_grain(), 0.42)
  })
  grid::popViewport()

  # Outside the panel viewport, grain is 0.
  expect_identical(current_wash_grain(), 0)

  # A new page clears all per-viewport grains.
  grid::grid.newpage()
  grid::pushViewport(grid::viewport(name = "aged_panel",
                                    width = grid::unit(4, "in"),
                                    height = grid::unit(3, "in")))
  expect_identical(current_wash_grain(), 0)
  grid::popViewport()
})

test_that("SketchPaperGrob honours x/y/width/height/fill overrides and resize", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  el <- element_sketch_paper("notebook", seed = 1L)
  g_custom <- ggplot2::element_grob(
    el, x = 0.25, y = 0.75, width = 0.5, height = 0.5, fill = "#FFEECC"
  )

  grid::pushViewport(grid::viewport(width = grid::unit(6, "in"),
                                    height = grid::unit(4, "in")))
  mc_small <- grid::makeContent(g_custom)
  # First child is the ground rectGrob with the fill override and geometry.
  expect_identical(mc_small$children[[1L]]$gp$fill, "#FFEECC")
  expect_equal(as.numeric(mc_small$children[[1L]]$width), 0.5)
  n_rules_small <- length(mc_small$children[[2L]]$y0)
  grid::popViewport()

  # Resizing the viewport to twice the height produces more notebook rules.
  grid::pushViewport(grid::viewport(width = grid::unit(6, "in"),
                                    height = grid::unit(8, "in")))
  mc_tall <- grid::makeContent(g_custom)
  n_rules_tall <- length(mc_tall$children[[2L]]$y0)
  expect_gt(n_rules_tall, n_rules_small)
  grid::popViewport()
})

# ---- theme_sketch(paper=) ---------------------------------------------------

test_that("theme_sketch(paper='none') keeps a plain panel background", {
  th <- theme_sketch()
  expect_false(inherits(th$panel.background, "element_sketch_paper"))
})

test_that("theme_sketch(paper=) installs the paper element and renders", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  for (k in setdiff(sketch_papers(), "none")) {
    th <- theme_sketch(paper = k)
    expect_s3_class(th$panel.background, "element_sketch_paper")
    p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
      geom_sketch_point(seed = 1L) +
      th
    expect_no_error(print(p))
  }
})

test_that("a dark-ground paper flips text colour light", {
  th <- theme_sketch(paper = "blueprint")
  expect_identical(th$axis.title$colour, paper_spec("blueprint")$ink)
})

# ---- ink-into-paper grain on stroke media -----------------------------------

test_that("paper grain feathers medium strokes but is a no-op on plain ground", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(4, "in"),
                                    height = grid::unit(4, "in")))
  mk <- function() sketch_stroke_grob(c(0.1, 0.9), c(0.5, 0.5), width = 0.05,
                                      n_passes = 2L, jitter_w = 0.1, seed = 1L,
                                      gp = grid::gpar(col = "black"))
  withr::local_options(ggsketch.wash_grain = 0)
  flat <- as.numeric(grid::makeContent(mk())$children[[1L]]$y)
  base <- as.numeric(grid::makeContent(mk())$children[[1L]]$y)
  expect_identical(flat, base)                      # grain 0 reproduces exactly

  withr::local_options(ggsketch.wash_grain = 1)
  toothy <- as.numeric(grid::makeContent(mk())$children[[1L]]$y)
  expect_false(isTRUE(all.equal(flat, toothy)))     # tooth perturbs the stroke
  grid::popViewport()
})
