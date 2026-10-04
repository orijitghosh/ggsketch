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

test_that("element_sketch_paper builds an element and draws a grob tree", {
  el <- element_sketch_paper("graph", seed = 1L)
  expect_s3_class(el, "element_sketch_paper")

  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(5, "in"),
                                    height = grid::unit(4, "in")))
  g <- ggplot2::element_grob(el)
  expect_true(length(grid::childNames(g)) > 0L)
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
