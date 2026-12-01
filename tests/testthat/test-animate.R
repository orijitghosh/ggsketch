# animate_sketch() - "boil" a sketch plot by shifting every roughening seed per
# frame. The shift rides on the ggsketch.seed_jitter option, applied in
# resolve_seed().

test_that("resolve_seed adds the jitter option, default unchanged", {
  withr::local_options(ggsketch.seed_jitter = 0L)
  expect_equal(ggsketch:::resolve_seed(5L), 5L)        # 0 jitter = no change
  withr::local_options(ggsketch.seed_jitter = 100L)
  expect_equal(ggsketch:::resolve_seed(5L), ggsketch:::seed_offset(5L, 100L))
  # works for inherited (NULL) seeds too
  withr::local_options(ggsketch.seed = 1L)
  expect_equal(ggsketch:::resolve_seed(NULL), ggsketch:::seed_offset(1L, 100L))
})

test_that("a missing/invalid jitter option is ignored", {
  withr::local_options(ggsketch.seed_jitter = NULL)
  expect_equal(ggsketch:::resolve_seed(7L), 7L)
  withr::local_options(ggsketch.seed_jitter = NA_integer_)
  expect_equal(ggsketch:::resolve_seed(7L), 7L)
})

test_that("animate_sketch rejects a non-ggplot", {
  expect_error(animate_sketch(1:10), "ggplot")
})

test_that("animate_sketch returns one frame path per frame", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L)
  frames <- animate_sketch(p, nframes = 3, renderer = "none",
                           width = 3, height = 2, res = 72)
  expect_length(frames, 3L)
  expect_true(all(file.exists(frames)))
  unlink(dirname(frames[1]), recursive = TRUE)
})

test_that("boil frames differ but frame 1 is the static render", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L)
  frames <- animate_sketch(p, nframes = 4, renderer = "none",
                           width = 3, height = 2, res = 72)
  md5 <- tools::md5sum(frames)
  expect_equal(length(unique(md5)), 4L)   # every frame distinct
  unlink(dirname(frames[1]), recursive = TRUE)
})

test_that("animate_sketch restores the jitter option afterwards", {
  withr::local_options(ggsketch.seed_jitter = 42L)
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L)
  frames <- animate_sketch(p, nframes = 2, renderer = "none",
                           width = 3, height = 2, res = 72)
  expect_equal(getOption("ggsketch.seed_jitter"), 42L)
  unlink(dirname(frames[1]), recursive = TRUE)
})

test_that("draw_on returns one frame per frame, each revealing more", {
  p <- ggplot2::ggplot(ggplot2::economics, ggplot2::aes(date, unemploy)) +
    geom_sketch_line(seed = 1L)
  frames <- animate_sketch(p, type = "draw_on", nframes = 4, renderer = "none",
                           width = 3, height = 2, res = 72)
  expect_length(frames, 4L)
  expect_true(all(file.exists(frames)))
  expect_equal(length(unique(tools::md5sum(frames))), 4L)  # progressive reveal
  unlink(dirname(frames[1]), recursive = TRUE)
})

test_that("draw_on accepts every reveal direction", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L)
  for (d in c("lr", "rl", "bt", "tb", "diag", "radial")) {
    frames <- animate_sketch(p, type = "draw_on", direction = d, nframes = 3,
                             renderer = "none", width = 3, height = 2, res = 72)
    expect_length(frames, 3L)
    # The reveal progresses, so frames differ.
    expect_equal(length(unique(tools::md5sum(frames))), 3L)
    unlink(dirname(frames[1]), recursive = TRUE)
  }
})

test_that("draw_on accepts every easing curve", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L)
  for (e in c("linear", "ease_in", "ease_out", "ease_in_out")) {
    frames <- animate_sketch(p, type = "draw_on", easing = e, nframes = 3,
                             renderer = "none", width = 3, height = 2, res = 72)
    expect_length(frames, 3L)
    unlink(dirname(frames[1]), recursive = TRUE)
  }
})

test_that("ease_fraction is monotone, pinned at the ends, and ordered", {
  for (e in c("linear", "ease_in", "ease_out", "ease_in_out")) {
    v <- ggsketch:::ease_fraction(seq(0, 1, length.out = 11), e)
    expect_equal(v[1], 0)
    expect_equal(v[length(v)], 1)
    expect_true(all(diff(v) >= -1e-9))            # non-decreasing
    expect_true(all(v >= -1e-9 & v <= 1 + 1e-9))  # stays in [0, 1]
  }
  # Clamps out-of-range input.
  expect_equal(ggsketch:::ease_fraction(c(-1, 2), "linear"), c(0, 1))
  # ease_in starts slower than linear; ease_out faster.
  expect_lt(ggsketch:::ease_fraction(0.25, "ease_in"), 0.25)
  expect_gt(ggsketch:::ease_fraction(0.25, "ease_out"), 0.25)
})

test_that("clip_halfplane keeps the correct side of the line", {
  sq <- matrix(c(0, 0, 1, 0, 1, 1, 0, 1), ncol = 2L, byrow = TRUE)
  # Keep x <= 0.5: a vertical half of the unit square (area 0.5).
  half <- ggsketch:::clip_halfplane(sq, a = 1, b = 0, c = 0.5)
  expect_true(all(half[, 1L] <= 0.5 + 1e-9))
  expect_gte(nrow(half), 3L)
  # A line entirely outside (keep x <= -1) clips to nothing.
  expect_equal(nrow(ggsketch:::clip_halfplane(sq, 1, 0, -1)), 0L)
})

test_that("grob_canvas falls back when no background fill is found", {
  expect_equal(ggsketch:::grob_canvas(list(), "white"), "white")
})

test_that("writing a GIF works when a renderer is present and cleans temp frames", {
  skip_if_not(requireNamespace("gifski", quietly = TRUE) ||
              requireNamespace("magick", quietly = TRUE))
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L)
  before_dirs <- list.files(tempdir(), pattern = "^ggsketch_frames_", full.names = TRUE)
  gif <- tempfile(fileext = ".gif")
  out <- animate_sketch(p, nframes = 3, fps = 10, file = gif,
                        width = 3, height = 2, res = 72)
  after_dirs <- list.files(tempdir(), pattern = "^ggsketch_frames_", full.names = TRUE)
  expect_identical(out, gif)
  expect_true(file.exists(gif))
  expect_gt(file.info(gif)$size, 0)
  expect_length(setdiff(after_dirs, before_dirs), 0L)
  unlink(gif)
})

test_that("animate_sketch seed shifts frames deterministically for boil and draw_on", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L)

  # Static render reference (identical device + dimensions)
  ref_path <- tempfile(fileext = ".png")
  open_dev <- ggsketch:::pick_png_device(NULL)
  open_dev(ref_path, width = 3, height = 2, units = "in", res = 72, background = "white")
  grid::grid.newpage()
  grid::grid.draw(ggplot2::ggplotGrob(p))
  grDevices::dev.off()
  ref_md5 <- unname(tools::md5sum(ref_path))
  unlink(ref_path)

  # Boil: NULL and seed = 1L match static render on frame 1
  f_null <- animate_sketch(p, nframes = 3, renderer = "none",
                           width = 3, height = 2, res = 72)
  f_s1   <- animate_sketch(p, nframes = 3, seed = 1L, renderer = "none",
                           width = 3, height = 2, res = 72)
  f_s999 <- animate_sketch(p, nframes = 3, seed = 999L, renderer = "none",
                           width = 3, height = 2, res = 72)
  f_s999b <- animate_sketch(p, nframes = 3, seed = 999L, renderer = "none",
                            width = 3, height = 2, res = 72)
  on.exit(unlink(unique(dirname(c(f_null, f_s1, f_s999, f_s999b))),
                 recursive = TRUE), add = TRUE)

  expect_identical(unname(tools::md5sum(f_null[1L])), ref_md5)
  expect_identical(unname(tools::md5sum(f_s1[1L])), ref_md5)
  expect_false(identical(unname(tools::md5sum(f_s1[1L])),
                         unname(tools::md5sum(f_s999[1L]))))
  expect_identical(unname(tools::md5sum(f_s999)),
                   unname(tools::md5sum(f_s999b)))

  # Large seed never overflows 32-bit integer
  f_big <- animate_sketch(p, nframes = 3, seed = 20260101L, renderer = "none",
                          width = 3, height = 2, res = 72)
  on.exit(unlink(dirname(f_big[1L]), recursive = TRUE), add = TRUE)
  expect_equal(length(unique(tools::md5sum(f_big))), 3L)

  # draw_on: distinct seeds produce distinct wobble, identical seeds match
  withr::local_options(ggsketch.seed_jitter = 77L)
  d_s1   <- animate_sketch(p, type = "draw_on", nframes = 2, seed = 1L,
                           renderer = "none", width = 3, height = 2, res = 72)
  d_s999 <- animate_sketch(p, type = "draw_on", nframes = 2, seed = 999L,
                           renderer = "none", width = 3, height = 2, res = 72)
  d_s999b <- animate_sketch(p, type = "draw_on", nframes = 2, seed = 999L,
                            renderer = "none", width = 3, height = 2, res = 72)
  on.exit(unlink(unique(dirname(c(d_s1, d_s999, d_s999b))),
                 recursive = TRUE), add = TRUE)

  expect_identical(getOption("ggsketch.seed_jitter"), 77L)
  expect_false(identical(unname(tools::md5sum(d_s1[2L])),
                         unname(tools::md5sum(d_s999[2L]))))
  expect_identical(unname(tools::md5sum(d_s999)),
                   unname(tools::md5sum(d_s999b)))
})

test_that("animate_sketch validates nframes, fps, and seed", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L)
  expect_error(animate_sketch(p, nframes = 1), "nframes")
  expect_error(animate_sketch(p, nframes = 0), "nframes")
  expect_error(animate_sketch(p, nframes = -3), "nframes")
  expect_error(animate_sketch(p, nframes = NA_integer_), "nframes")
  expect_error(animate_sketch(p, nframes = Inf), "nframes")
  expect_error(animate_sketch(p, nframes = "4"), "nframes")
  expect_error(animate_sketch(p, fps = 0), "fps")
  expect_error(animate_sketch(p, fps = -5), "fps")
  expect_error(animate_sketch(p, fps = NA_real_), "fps")
  expect_error(animate_sketch(p, fps = Inf), "fps")
  expect_error(animate_sketch(p, seed = NA_integer_), "seed")
  expect_error(animate_sketch(p, seed = Inf), "seed")
  expect_error(animate_sketch(p, seed = "abc"), "seed")
})

test_that("render_frame_file closes its device on error without leaking", {
  devs_before <- grDevices::dev.list()
  tf <- tempfile(fileext = ".png")
  on.exit(unlink(tf), add = TRUE)
  expect_error(
    ggsketch:::render_frame_file(
      ggsketch:::pick_png_device(NULL), tf,
      width = 2, height = 2, units = "in", res = 72, background = "white",
      draw_fn = function() stop("boom")
    ),
    "boom"
  )
  expect_identical(grDevices::dev.list(), devs_before)
})

test_that("grob_canvas detects element_sketch_rect and SketchPolygonGrob fills", {
  p_rect <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    ggplot2::theme(plot.background = element_sketch_rect(fill = "#FFF0D0",
                                                         colour = "grey30"))
  expect_identical(ggsketch:::grob_canvas(ggplot2::ggplotGrob(p_rect), "white"),
                   "#FFF0D0")

  p_na <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    ggplot2::theme(plot.background = element_sketch_rect(fill = NA,
                                                         colour = "grey30"))
  expect_identical(ggsketch:::grob_canvas(ggplot2::ggplotGrob(p_na), "white"),
                   "white")

  poly <- sketch_polygon_grob(c(0, 1, 1, 0), c(0, 0, 1, 1),
                              fill_gp = grid::gpar(col = "#DDEEFF"))
  expect_identical(ggsketch:::extract_grob_fill(poly), "#DDEEFF")

  p_tr <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    ggplot2::theme(plot.background = ggplot2::element_rect(fill = "transparent",
                                                           colour = NA))
  expect_identical(ggsketch:::grob_canvas(ggplot2::ggplotGrob(p_tr), "white"),
                   "transparent")
})

test_that("draw_on radial iris is circular on non-square plots across devices", {
  skip_if_not_installed("magick")
  read_alpha <- function(path) {
    raw <- magick::image_data(magick::image_read(path), channels = "rgba")
    t(matrix(as.integer(raw[4L, , ]) / 255, nrow = dim(raw)[2L]))
  }
  devices <- c("png", if (requireNamespace("ragg", quietly = TRUE)) "ragg")
  solid_grob <- grid::rectGrob(gp = grid::gpar(fill = "steelblue", col = NA))
  for (dev in devices) {
    tf <- tempfile(fileext = ".png")
    open_dev <- ggsketch:::pick_png_device(dev)
    ggsketch:::render_frame_file(
      open_dev, tf, width = 7, height = 3, units = "in", res = 72,
      background = "transparent",
      draw_fn = function() {
        ggsketch:::draw_reveal(solid_grob, reveal = 0.35, direction = "radial",
                               canvas = "transparent")
      }
    )
    alpha <- read_alpha(tf)
    unlink(tf)
    mask <- alpha > 0.5
    rows <- which(rowSums(mask) > 0L)
    cols <- which(colSums(mask) > 0L)
    h_px <- max(rows) - min(rows) + 1L
    w_px <- max(cols) - min(cols) + 1L
    expect_lt(abs(w_px / h_px - 1), 0.05)
    expect_equal(alpha[1L, 1L], 0)
  }
})

test_that("draw_on reveals cleanly on transparent grounds and textured papers", {
  skip_if_not_installed("magick")
  read_alpha <- function(path) {
    raw <- magick::image_data(magick::image_read(path), channels = "rgba")
    t(matrix(as.integer(raw[4L, , ]) / 255, nrow = dim(raw)[2L]))
  }
  p_tr <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    ggplot2::theme(
      plot.background  = ggplot2::element_rect(fill = "transparent", colour = NA),
      panel.background = ggplot2::element_rect(fill = "#FFE0B2", colour = NA)
    )
  devices <- c("png", if (requireNamespace("ragg", quietly = TRUE)) "ragg")
  for (dev in devices) {
    frames <- animate_sketch(
      p_tr, type = "draw_on", direction = "lr", nframes = 2,
      renderer = "none", device = dev, background = "transparent",
      width = 3, height = 2, res = 72
    )
    alpha <- read_alpha(frames[1L])
    unlink(dirname(frames[1L]), recursive = TRUE)
    w <- ncol(alpha)
    # Left half (revealed) has opaque pixels; right half (unrevealed) is transparent
    expect_gt(max(alpha[, seq_len(floor(w * 0.4))]), 0.9)
    expect_equal(max(alpha[, seq(ceiling(w * 0.6), w)]), 0)
  }

  # Textured paper ground (notebook) reveals cleanly across frames
  p_paper <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    theme_sketch(paper = "notebook")
  frames_p <- animate_sketch(
    p_paper, type = "draw_on", direction = "lr", nframes = 3,
    renderer = "none", width = 3, height = 2, res = 72
  )
  expect_length(frames_p, 3L)
  expect_equal(length(unique(tools::md5sum(frames_p))), 3L)
  unlink(dirname(frames_p[1L]), recursive = TRUE)
})
