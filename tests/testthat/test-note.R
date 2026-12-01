# Sticky notes and tape (v2.1): geometry, grobs, geom and annotations

# ---- geometry ---------------------------------------------------------------

test_that("note_corners_xy places a tilted rectangle around its centre", {
  sq <- note_corners_xy(1, 2, 0.8, 0.6, 0)
  expect_equal(sq$x, c(0.6, 1.4, 1.4, 0.6))
  expect_equal(sq$y, c(1.7, 1.7, 2.3, 2.3))

  turned <- note_corners_xy(1, 2, 0.8, 0.6, 90)
  expect_equal(turned$x, c(1.3, 1.3, 0.7, 0.7))
  expect_equal(turned$y, c(1.6, 2.4, 2.4, 1.6))
  expect_equal(mean(turned$x), 1)
  expect_equal(mean(turned$y), 2)
})

test_that("torn_strip_xy tears both ends of a straight band", {
  s <- torn_strip_xy(0, 0, 2, 0, width = 0.2, seed = 1L)
  expect_length(s$x, 2L * (2L * 4L + 1L))
  # Straight long edges: the band spans exactly its width across.
  expect_equal(range(s$y), c(-0.1, 0.1))
  # Torn ends: the start teeth straddle x = 0 and the end teeth x = 2, no
  # deeper than 30% of the width.
  start <- s$x[1:9]
  end   <- s$x[10:18]
  expect_true(all(abs(start) <= 0.03 + 1e-12))
  expect_true(all(abs(end - 2) <= 0.03 + 1e-12))
  expect_true(any(start > 0) && any(start < 0))

  expect_identical(s, torn_strip_xy(0, 0, 2, 0, width = 0.2, seed = 1L))
  expect_false(identical(s$x, torn_strip_xy(0, 0, 2, 0, 0.2, seed = 2L)$x))

  # Turned with its centre line.
  up <- torn_strip_xy(0, 0, 0, 2, width = 0.2, seed = 1L)
  expect_equal(range(up$x), c(-0.1, 0.1))

  expect_null(torn_strip_xy(1, 1, 1, 1, width = 0.2, seed = 1L))
  expect_null(torn_strip_xy(0, 0, 1, 0, width = 0, seed = 1L))
})

# ---- grobs ------------------------------------------------------------------

note_kids <- function(g) {
  grDevices::pdf(NULL, width = 4, height = 4)
  on.exit(grDevices::dev.off())
  grid::makeContent(g)$children
}
kid_classes <- function(kids) {
  unname(vapply(kids, function(z) class(z)[1L], ""))
}

test_that("sketch_note_grob draws shadow, paper, outline, label and tape", {
  kids <- note_kids(sketch_note_grob(0.5, 0.5, "hello", angle = 3,
                                     seed = 1L))
  expect_identical(
    kid_classes(kids),
    c("polygon", "polygon", "polyline", "polyline", "text", "polygon")
  )
  expect_identical(kids[[5L]]$rot, 3)
  expect_identical(kids[[5L]]$label, "hello")

  bare <- note_kids(sketch_note_grob(0.5, 0.5, "hello", shadow = FALSE,
                                     tape = "none", seed = 1L))
  expect_identical(kid_classes(bare),
                   c("polygon", "polyline", "polyline", "text"))

  corners <- note_kids(sketch_note_grob(0.5, 0.5, "hello", tape = "corners",
                                        seed = 1L))
  expect_identical(sum(kid_classes(corners) == "polygon"), 4L)

  expect_error(sketch_note_grob(0.5, 0.5, "x", tape = "sides"))
})

test_that("sketch_note_grob sizes a square note to its label", {
  side <- function(...) {
    kids <- note_kids(sketch_note_grob(0.5, 0.5, roughness = 0, angle = 0,
                                       shadow = FALSE, tape = "none",
                                       seed = 1L, ...))
    outline <- kids[[2L]]
    c(diff(range(as.numeric(outline$x))), diff(range(as.numeric(outline$y))))
  }
  # Short labels get the 0.6 inch minimum.
  expect_equal(side(label = "x"), c(0.6, 0.6))
  long <- side(label = "a much longer label than that")
  expect_gt(long[[1L]], 0.6)
  expect_equal(long[[1L]], long[[2L]])
  expect_equal(side(label = "x", width = 1.2), c(1.2, 1.2))
  expect_equal(side(label = "x", width = 1.2, height = 0.8), c(1.2, 0.8))
})

test_that("sketch_note_grob is reproducible and seeded", {
  xs <- function(seed) {
    lapply(unname(note_kids(sketch_note_grob(0.5, 0.5, "hi", seed = seed))),
           function(z) as.numeric(z$x))
  }
  expect_identical(xs(1L), xs(1L))
  expect_false(identical(xs(1L), xs(2L)))
})

test_that("sketch_note_grob draws nothing at a non-finite position", {
  expect_length(note_kids(sketch_note_grob(NA_real_, 0.5, "hi")), 0L)
})

test_that("sketch_tape_grob draws one torn strip", {
  kids <- note_kids(sketch_tape_grob(0.2, 0.5, 0.8, 0.5, seed = 1L))
  expect_identical(kid_classes(kids), "polygon")
  # 0.6 npc of a 4 inch device, give or take the torn ends
  expect_equal(diff(range(as.numeric(kids[[1L]]$x))), 2.4, tolerance = 0.03)
  expect_equal(diff(range(as.numeric(kids[[1L]]$y))), 0.18)
  expect_true(is.na(kids[[1L]]$gp$col))

  expect_length(note_kids(sketch_tape_grob(0.5, 0.5, 0.5, 0.5)), 0L)
})

# ---- geom and annotations ---------------------------------------------------

todo <- data.frame(x = 1:3, y = 1, label = c("collect", "fit", "write"))

note_grobs <- function(p) {
  g <- ggplot2::layer_grob(p)[[1L]]
  if (inherits(g, "gTree")) g <- g$children
  g
}

test_that("geom_sketch_note draws one note per row", {
  p <- ggplot2::ggplot(todo, ggplot2::aes(x, y, label = label)) +
    geom_sketch_note(seed = 1L)
  notes <- note_grobs(p)
  expect_length(notes, 3L)
  expect_true(all(vapply(notes, inherits, TRUE, "SketchNoteGrob")))
  expect_identical(vapply(notes, function(n) n$label, ""), todo$label)
  expect_identical(notes[[1L]]$tape, "top")
  expect_true(notes[[1L]]$shadow)
  expect_identical(notes[[1L]]$note_gp$fill, "#FFF176FF")

  expect_error(geom_sketch_note(tape = "sides"))
})

test_that("geom_sketch_note tilts notes by a seeded amount unless told", {
  p <- ggplot2::ggplot(todo, ggplot2::aes(x, y, label = label))
  tilt <- function(layer) vapply(note_grobs(p + layer), function(n) n$angle, 1)

  seeded <- tilt(geom_sketch_note(seed = 1L))
  expect_true(all(abs(seeded) <= 4))
  expect_identical(length(unique(seeded)), 3L)
  expect_identical(seeded, tilt(geom_sketch_note(seed = 1L)))
  expect_false(identical(seeded, tilt(geom_sketch_note(seed = 2L))))

  expect_identical(tilt(geom_sketch_note(angle = 0, seed = 1L)), c(0, 0, 0))
  mapped <- p + geom_sketch_note(ggplot2::aes(angle = x * 2), seed = 1L)
  expect_identical(vapply(note_grobs(mapped), function(n) n$angle, 1),
                   c(2, 4, 6))
})

test_that("note labels use the device-safe label family", {
  p <- ggplot2::ggplot(todo, ggplot2::aes(x, y, label = label)) +
    geom_sketch_note(seed = 1L)
  withr::local_options(ggsketch.base_family = "")
  expect_identical(note_grobs(p)[[1L]]$text_gp$fontfamily, "")
  withr::local_options(ggsketch.base_family = "serif")
  expect_identical(note_grobs(p)[[1L]]$text_gp$fontfamily, "serif")
  p2 <- ggplot2::ggplot(todo, ggplot2::aes(x, y, label = label)) +
    geom_sketch_note(family = "mono", seed = 1L)
  expect_identical(note_grobs(p2)[[1L]]$text_gp$fontfamily, "mono")

  # The default draws on the postscript device (no registered font names).
  # Postscript drops the translucent shadow and tape with a warning.
  f <- tempfile(fileext = ".ps")
  on.exit(unlink(f))
  withr::local_options(ggsketch.base_family = "")
  grDevices::postscript(f, width = 4, height = 3)
  expect_no_error(suppressWarnings(print(p)))
  grDevices::dev.off()
})

test_that("a note keeps its own ink under a themed geom ink", {
  skip_if_not(has_theme_geom_defaults())
  p <- ggplot2::ggplot(todo, ggplot2::aes(x, y, label = label)) +
    geom_sketch_note(seed = 1L) +
    ggplot2::theme(geom = ggplot2::element_geom(ink = "white",
                                                paper = "black"))
  note <- note_grobs(p)[[1L]]
  expect_identical(note$text_gp$col, "#262626FF")
  expect_identical(note$note_gp$fill, "#FFF176FF")
})

test_that("annotate_sketch_note adds constant notes", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    annotate_sketch_note(x = c(2, 4), y = 30, label = "look",
                         fill = "pink", tape = "corners", seed = 2L)
  expect_false(p$layers[[2L]]$inherit.aes)
  notes <- ggplot2::layer_grob(p, i = 2L)[[1L]]
  if (inherits(notes, "gTree")) notes <- notes$children
  expect_length(notes, 2L)
  expect_identical(notes[[1L]]$tape, "corners")
  expect_identical(notes[[2L]]$note_gp$fill, "#FFC0CBFF")

  expect_error(annotate_sketch_note(x = 1:2, y = 1:3, label = "a"),
               "length 1 or 3")
})

test_that("annotate_sketch_tape lays torn strips", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    annotate_sketch_tape(x = c(2, 3), y = 12, xend = c(2.5, 3.5), yend = 13,
                         width = 0.25, fill = "white", alpha = 0.5,
                         seed = 4L)
  expect_false(p$layers[[2L]]$inherit.aes)
  tapes <- ggplot2::layer_grob(p, i = 2L)[[1L]]
  if (inherits(tapes, "gTree")) tapes <- tapes$children
  expect_length(tapes, 2L)
  expect_true(all(vapply(tapes, inherits, TRUE, "SketchTapeGrob")))
  expect_identical(tapes[[1L]]$width, 0.25)
  expect_identical(tapes[[1L]]$tape_gp$fill, "#FFFFFF80")
  expect_false(identical(tapes[[1L]]$seed, tapes[[2L]]$seed))

  expect_error(annotate_sketch_tape(x = 1:2, y = 1:3, xend = 1, yend = 1),
               "length 1 or 3")
})

test_that("geom_sketch_note validates and recycles width, height, and padding", {
  expect_error(geom_sketch_note(width = -1), "positive")
  expect_error(geom_sketch_note(width = 0), "positive")
  expect_error(geom_sketch_note(width = NA_real_), "positive")
  expect_error(geom_sketch_note(height = "tall"), "positive")
  expect_error(geom_sketch_note(padding = -0.1), "non-negative")
  expect_error(geom_sketch_note(padding = NULL), "padding")
  expect_no_error(geom_sketch_note(padding = 0))

  # Per-row vector width/height/padding recycle cleanly into scalar grobs
  p <- ggplot2::ggplot(todo, ggplot2::aes(x, y, label = label)) +
    geom_sketch_note(width = c(0.8, 1.0, 1.2), height = c(0.7, 0.9, 1.1),
                     padding = c(0.05, 0.1, 0.15), seed = 1L)
  notes <- note_grobs(p)
  expect_equal(vapply(notes, function(n) n$width, 1), c(0.8, 1.0, 1.2))
  expect_equal(vapply(notes, function(n) n$height, 1), c(0.7, 0.9, 1.1))
  expect_equal(vapply(notes, function(n) n$padding, 1), c(0.05, 0.1, 0.15))
  expect_no_error(lapply(notes, note_kids))
})

test_that("GeomSketchNote legend key draws solid paper, not hachured", {
  key <- GeomSketchNote$draw_key(
    data.frame(colour = "#262626", fill = "#FFF176", linewidth = 0.4, alpha = NA),
    list(seed = 1L), c(1, 1)
  )
  expect_s3_class(key, "SketchPolygonGrob")
  expect_identical(key$fill_style, "solid")

  tape_key <- GeomSketchTape$draw_key(
    data.frame(colour = NA, fill = "#E3D6AF", alpha = 0.7),
    list(seed = 1L), c(1, 1)
  )
  expect_s3_class(tape_key, "SketchPolygonGrob")
  expect_identical(tape_key$fill_style, "solid")
})
