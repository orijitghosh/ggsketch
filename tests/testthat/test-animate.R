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

# ---- Stroke-by-stroke reveal core (v2.2) ------------------------------------

test_that("reveal_strokes handles boundaries, empty input, and invalid t", {
  s1 <- cbind(x = c(0, 10), y = c(0, 0))
  strokes <- list(s1)

  expect_identical(reveal_strokes(strokes, 0), list())
  expect_identical(reveal_strokes(strokes, -0.5), list())
  expect_identical(reveal_strokes(strokes, -Inf), list())
  expect_identical(reveal_strokes(strokes, 1), strokes)
  expect_identical(reveal_strokes(strokes, 1.5), strokes)
  expect_identical(reveal_strokes(strokes, Inf), strokes)
  expect_identical(reveal_strokes(list(), 0.5), list())

  for (bad in list(NA, NA_real_, NaN, "0.5", NULL, c(0.2, 0.5),
                   numeric(0), TRUE)) {
    expect_error(reveal_strokes(strokes, bad), "t")
  }
})

test_that("reveal_strokes interpolates exact midpoints and preserves colnames", {
  # Input intentionally lacks column names to verify colnames preservation
  seg <- matrix(c(0, 10, 0, 0), ncol = 2L)
  strokes <- list(seg)

  for (frac in c(0.25, 0.5, 0.75)) {
    res <- reveal_strokes(strokes, frac)
    expect_length(res, 1L)
    expect_identical(colnames(res[[1L]]), c("x", "y"))
    expect_equal(res[[1L]][1L, ], c(x = 0, y = 0))
    expect_equal(res[[1L]][2L, ], c(x = 10 * frac, y = 0))
  }

  # L-shaped polyline: (0,0) -> (4,0) -> (4,4), total arc length = 8
  lshape <- list(cbind(x = c(0, 4, 4), y = c(0, 0, 4)))
  r25 <- reveal_strokes(lshape, 0.25)[[1L]]
  expect_equal(nrow(r25), 2L)
  expect_equal(r25[2L, ], c(x = 2, y = 0))

  # t = 0.5 lands directly on the corner (4, 0) without a duplicate vertex
  r50 <- reveal_strokes(lshape, 0.5)[[1L]]
  expect_equal(nrow(r50), 2L)
  expect_equal(r50[2L, ], c(x = 4, y = 0))

  r75 <- reveal_strokes(lshape, 0.75)[[1L]]
  expect_equal(nrow(r75), 3L)
  expect_equal(r75[3L, ], c(x = 4, y = 2))
})

test_that("reveal_strokes respects multi-stroke boundaries and arc-length monotonicity", {
  arc_len <- function(st) {
    sum(vapply(st, function(m) {
      if (nrow(m) < 2L) return(0)
      sum(sqrt(diff(m[, 1L])^2 + diff(m[, 2L])^2))
    }, numeric(1L)))
  }

  # Two strokes: length 3 and length 7 (total 10)
  s1 <- cbind(x = c(0, 3), y = c(0, 0))
  s2 <- cbind(x = c(0, 0), y = c(0, 7))
  pair <- list(s1, s2)

  # Exactly at the stroke boundary t = 0.3: only stroke 1 kept, complete
  at_boundary <- reveal_strokes(pair, 0.3)
  expect_length(at_boundary, 1L)
  expect_equal(at_boundary[[1L]], s1)

  # Inside stroke 2 at t = 0.65: stroke 1 complete + half of stroke 2
  mid_s2 <- reveal_strokes(pair, 0.65)
  expect_length(mid_s2, 2L)
  expect_equal(mid_s2[[1L]], s1)
  expect_equal(mid_s2[[2L]][2L, ], c(x = 0, y = 3.5))

  # Roughened multi-pass polyline: revealed arc length grows linearly with t
  rough <- roughen_polyline(c(0, 1, 2, 3), c(0, 1, 0, 1), n_passes = 2L, seed = 7L)
  full_len <- arc_len(rough)
  ts <- seq(0, 1, by = 0.1)
  lens <- vapply(ts, function(tt) arc_len(reveal_strokes(rough, tt)), numeric(1L))
  expect_true(all(diff(lens) >= -1e-9))
  expect_equal(lens, ts * full_len, tolerance = 1e-8)

  # Zero-length strokes fall back to keeping ceiling(t * n) strokes
  degen <- replicate(4L, cbind(x = 1, y = 1), simplify = FALSE)
  expect_length(reveal_strokes(degen, 0.25), 1L)
  expect_length(reveal_strokes(degen, 0.5),  2L)
  expect_length(reveal_strokes(degen, 0.75), 3L)
})

test_that("reveal_flat_strokes truncates batched vectors and returns kept_ids", {
  x  <- c(0, 3, 0, 0)
  y  <- c(0, 0, 0, 7)
  id <- c(10L, 10L, 20L, 20L)

  r0 <- ggsketch:::reveal_flat_strokes(x, y, id, 0)
  expect_length(r0$x, 0L)
  expect_length(r0$kept_ids, 0L)

  r1 <- ggsketch:::reveal_flat_strokes(x, y, id, 1)
  expect_identical(r1$x, x)
  expect_identical(r1$y, y)
  expect_identical(r1$id, id)
  expect_identical(r1$kept_ids, c(10L, 20L))

  # At t = 0.15 (length 1.5): half of stroke 10 only
  r15 <- ggsketch:::reveal_flat_strokes(x, y, id, 0.15)
  expect_equal(r15$x, c(0, 1.5))
  expect_equal(r15$y, c(0, 0))
  expect_identical(r15$id, c(10L, 10L))
  expect_identical(r15$kept_ids, 10L)

  # At t = 0.3 (exact boundary): full stroke 10 only
  r30 <- ggsketch:::reveal_flat_strokes(x, y, id, 0.3)
  expect_equal(r30$x, c(0, 3))
  expect_identical(r30$kept_ids, 10L)

  # At t = 0.65: full stroke 10 + half of stroke 20
  r65 <- ggsketch:::reveal_flat_strokes(x, y, id, 0.65)
  expect_equal(r65$x, c(0, 3, 0, 0))
  expect_equal(r65$y, c(0, 0, 0, 3.5))
  expect_identical(r65$id, c(10L, 10L, 20L, 20L))
  expect_identical(r65$kept_ids, c(10L, 20L))

  # Empty input, NULL id, and zero-length fallback
  re <- ggsketch:::reveal_flat_strokes(numeric(0), numeric(0), integer(0), 0.5)
  expect_length(re$x, 0L)
  expect_length(re$kept_ids, 0L)

  rn <- ggsketch:::reveal_flat_strokes(c(0, 4), c(0, 0), NULL, 0.5)
  expect_equal(rn$x, c(0, 2))
  expect_identical(rn$kept_ids, 1L)

  rz <- ggsketch:::reveal_flat_strokes(c(1, 2, 3, 4), c(1, 2, 3, 4), 1:4, 0.5)
  expect_identical(rz$kept_ids, c(1L, 2L))

  expect_error(ggsketch:::reveal_flat_strokes(x, y, id, NA_real_), "t")
})

test_that("reveal_phases splits outline (0 -> 0.55) and fill (0.35 -> 1.0)", {
  expect_equal(ggsketch:::reveal_phases(0),    list(outline = 0, fill = 0))
  expect_equal(ggsketch:::reveal_phases(1),    list(outline = 1, fill = 1))
  expect_equal(ggsketch:::reveal_phases(-0.2), list(outline = 0, fill = 0))
  expect_equal(ggsketch:::reveal_phases(1.5),  list(outline = 1, fill = 1))

  p35 <- ggsketch:::reveal_phases(0.35)
  expect_equal(p35$outline, 0.35 / 0.55)
  expect_equal(p35$fill, 0)

  p55 <- ggsketch:::reveal_phases(0.55)
  expect_equal(p55$outline, 1)
  expect_equal(p55$fill, 0.20 / 0.65)

  ts <- seq(0, 1, length.out = 21)
  outlines <- vapply(ts, function(tt) ggsketch:::reveal_phases(tt)$outline, numeric(1L))
  fills    <- vapply(ts, function(tt) ggsketch:::reveal_phases(tt)$fill,    numeric(1L))
  expect_true(all(diff(outlines) >= -1e-12))
  expect_true(all(diff(fills)    >= -1e-12))
  expect_true(all(outlines >= fills - 1e-12))

  expect_error(ggsketch:::reveal_phases(NA_real_), "t")
})

test_that("current_reveal returns NULL unless ggsketch.reveal is a valid fraction < 1", {
  for (off in list(NULL, 1, 1.5, Inf, NA_real_, NaN, "0.5", c(0.2, 0.4), TRUE)) {
    withr::with_options(list(ggsketch.reveal = off), {
      expect_null(ggsketch:::current_reveal())
    })
  }
  withr::with_options(list(ggsketch.reveal = 0), {
    expect_identical(ggsketch:::current_reveal(), 0)
  })
  withr::with_options(list(ggsketch.reveal = 0.42), {
    expect_identical(ggsketch:::current_reveal(), 0.42)
  })
  withr::with_options(list(ggsketch.reveal = -0.5), {
    expect_identical(ggsketch:::current_reveal(), 0)
  })
})

test_that("animate_sketch draw_strokes restores options and last frame matches static render", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L)

  # Static render reference
  ref_path <- tempfile(fileext = ".png")
  open_dev <- ggsketch:::pick_png_device(NULL)
  open_dev(ref_path, width = 3, height = 2, units = "in", res = 72, background = "white")
  grid::grid.newpage()
  grid::grid.draw(ggplot2::ggplotGrob(p))
  grDevices::dev.off()
  ref_md5 <- unname(tools::md5sum(ref_path))
  unlink(ref_path)

  # Options restored on exit when pre-set (and no warning when direction omitted)
  withr::local_options(ggsketch.reveal = 0.33, ggsketch.seed_jitter = 19L)
  expect_no_warning(
    f_ds <- animate_sketch(p, type = "draw_strokes", nframes = 3,
                           renderer = "none", width = 3, height = 2, res = 72)
  )
  on.exit(unlink(dirname(f_ds[1L]), recursive = TRUE), add = TRUE)

  expect_identical(getOption("ggsketch.reveal"), 0.33)
  expect_identical(getOption("ggsketch.seed_jitter"), 19L)
  expect_length(f_ds, 3L)
  expect_true(all(file.exists(f_ds)))

  # With default jitter (NULL), frame nframes matches static render bit-for-bit
  withr::local_options(ggsketch.reveal = NULL, ggsketch.seed_jitter = NULL)
  f_static <- animate_sketch(p, type = "draw_strokes", nframes = 3,
                             renderer = "none", width = 3, height = 2, res = 72)
  on.exit(unlink(dirname(f_static[1L]), recursive = TRUE), add = TRUE)
  expect_null(getOption("ggsketch.reveal"))
  expect_identical(unname(tools::md5sum(f_static[3L])), ref_md5)
})

test_that("animate_sketch draw_strokes drives ggsketch.reveal with easing and respects seed", {
  # Record ggsketch.reveal seen during each frame's draw pass
  seen <- new.env(parent = emptyenv())
  seen$vals <- list()
  spy_grob <- grid::gTree(cl = "TestRevealSpyGrob")
  registerS3method("makeContent", "TestRevealSpyGrob", function(x) {
    seen$vals <- c(seen$vals, list(ggsketch:::current_reveal()))
    grid::setChildren(x, grid::gList(grid::nullGrob()))
  }, envir = asNamespace("grid"))

  p_spy <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    ggplot2::annotation_custom(spy_grob)

  f_ease <- animate_sketch(p_spy, type = "draw_strokes", easing = "ease_in",
                           nframes = 4, renderer = "none",
                           width = 3, height = 2, res = 72)
  on.exit(unlink(dirname(f_ease[1L]), recursive = TRUE), add = TRUE)

  expected <- ggsketch:::ease_fraction(seq_len(4L) / 4, "ease_in")
  expect_length(seen$vals, 4L)
  expect_equal(seen$vals[[1L]], expected[1L])
  expect_equal(seen$vals[[2L]], expected[2L])
  expect_equal(seen$vals[[3L]], expected[3L])
  expect_null(seen$vals[[4L]])  # reveal = 1 -> NULL (static fast path)

  # Reproducibility with seed
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L)
  withr::local_options(ggsketch.seed_jitter = 55L)
  f_s1    <- animate_sketch(p, type = "draw_strokes", nframes = 2, seed = 1L,
                            renderer = "none", width = 3, height = 2, res = 72)
  f_s999  <- animate_sketch(p, type = "draw_strokes", nframes = 2, seed = 999L,
                            renderer = "none", width = 3, height = 2, res = 72)
  f_s999b <- animate_sketch(p, type = "draw_strokes", nframes = 2, seed = 999L,
                            renderer = "none", width = 3, height = 2, res = 72)
  on.exit(unlink(unique(dirname(c(f_s1, f_s999, f_s999b))), recursive = TRUE),
          add = TRUE)

  expect_identical(getOption("ggsketch.seed_jitter"), 55L)
  expect_identical(unname(tools::md5sum(f_s999)), unname(tools::md5sum(f_s999b)))
  expect_false(identical(unname(tools::md5sum(f_s1[2L])),
                         unname(tools::md5sum(f_s999[2L]))))
})

test_that("animate_sketch draw_strokes renders cleanly on transparent and textured grounds", {
  p_tr <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    ggplot2::theme(
      plot.background  = ggplot2::element_rect(fill = "transparent", colour = NA),
      panel.background = ggplot2::element_rect(fill = "#FFE0B2", colour = NA)
    )
  f_tr <- animate_sketch(
    p_tr, type = "draw_strokes", nframes = 3,
    renderer = "none", background = "transparent",
    width = 3, height = 2, res = 72
  )
  on.exit(unlink(dirname(f_tr[1L]), recursive = TRUE), add = TRUE)
  expect_length(f_tr, 3L)
  expect_true(all(file.exists(f_tr)))

  p_paper <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L) +
    theme_sketch(paper = "notebook")
  f_paper <- animate_sketch(
    p_paper, type = "draw_strokes", nframes = 3,
    renderer = "none", width = 3, height = 2, res = 72
  )
  on.exit(unlink(dirname(f_paper[1L]), recursive = TRUE), add = TRUE)
  expect_length(f_paper, 3L)
  expect_true(all(file.exists(f_paper)))
})

test_that("R/core-reveal.R obeys Layer-1 purity (no grid:: or ggplot2::)", {
  core_path <- testthat::test_path("..", "..", "R", "core-reveal.R")
  skip_if_not(file.exists(core_path))
  lines <- readLines(core_path, warn = FALSE)
  code_lines <- lines[!grepl("^\\s*#", lines)]
  expect_false(any(grepl("\\bgrid::", code_lines)))
  expect_false(any(grepl("\\bggplot2::", code_lines)))
})

test_that("reveal_strokes handles data.frame strokes and preserves c('x','y') colnames at t >= 1", {
  # Unnamed matrix at t >= 1 carries c("x", "y") colnames
  unnamed <- list(matrix(c(0, 10, 0, 0), ncol = 2L))
  r1 <- reveal_strokes(unnamed, 1)
  r2 <- reveal_strokes(unnamed, 1.5)
  expect_identical(colnames(r1[[1L]]), c("x", "y"))
  expect_identical(colnames(r2[[1L]]), c("x", "y"))
  expect_equal(r1[[1L]], cbind(x = c(0, 10), y = c(0, 0)))

  # 2-column numeric data.frame strokes are truncated by arc length at t = 0.5
  df_strokes <- list(
    data.frame(a = c(0, 10), b = c(0, 0)),
    data.frame(x = c(0, 0),  y = c(0, 10))
  )
  half <- reveal_strokes(df_strokes, 0.5)
  expect_length(half, 1L)
  expect_true(is.matrix(half[[1L]]))
  expect_identical(colnames(half[[1L]]), c("x", "y"))
  expect_equal(half[[1L]], cbind(x = c(0, 10), y = c(0, 0)))

  quarter <- reveal_strokes(df_strokes, 0.25)
  expect_length(quarter, 1L)
  expect_true(is.matrix(quarter[[1L]]))
  expect_identical(colnames(quarter[[1L]]), c("x", "y"))
  expect_equal(quarter[[1L]][2L, ], c(x = 5, y = 0))

  # Single data.frame stroke truncated at t = 0.5
  one_df <- list(data.frame(x = c(0, 8), y = c(2, 2)))
  one_half <- reveal_strokes(one_df, 0.5)
  expect_length(one_half, 1L)
  expect_true(is.matrix(one_half[[1L]]))
  expect_identical(colnames(one_half[[1L]]), c("x", "y"))
  expect_equal(one_half[[1L]], cbind(x = c(0, 4), y = c(2, 2)))

  # data.frame strokes at t >= 1 return c("x", "y") matrices
  full_df <- reveal_strokes(one_df, 1)
  expect_true(is.matrix(full_df[[1L]]))
  expect_identical(colnames(full_df[[1L]]), c("x", "y"))
  expect_equal(full_df[[1L]], cbind(x = c(0, 8), y = c(2, 2)))
})

test_that("animate_sketch rejects direction = 'stroke' and warns when direction is ignored", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    geom_sketch_point(seed = 1L)

  expect_error(
    animate_sketch(p, type = "draw_on", direction = "stroke",
                   nframes = 2, renderer = "none"),
    "lr"
  )
  expect_error(
    animate_sketch(p, type = "draw_strokes", direction = "stroke",
                   nframes = 2, renderer = "none"),
    "lr"
  )

  # Passing an explicit direction with type = "draw_strokes" or "boil" warns cleanly
  expect_warning(
    f_ds <- animate_sketch(p, type = "draw_strokes", direction = "rl",
                           nframes = 2, renderer = "none",
                           width = 3, height = 2, res = 72),
    "direction.*ignored.*draw_strokes"
  )
  on.exit(unlink(dirname(f_ds[1L]), recursive = TRUE), add = TRUE)

  expect_warning(
    f_boil <- animate_sketch(p, type = "boil", direction = "rl",
                             nframes = 2, renderer = "none",
                             width = 3, height = 2, res = 72),
    "direction.*ignored.*boil"
  )
  on.exit(unlink(dirname(f_boil[1L]), recursive = TRUE), add = TRUE)

  # Default (direction omitted) produces no warning for either type
  expect_no_warning(
    f_ds_ok <- animate_sketch(p, type = "draw_strokes", nframes = 2,
                              renderer = "none", width = 3, height = 2, res = 72)
  )
  on.exit(unlink(dirname(f_ds_ok[1L]), recursive = TRUE), add = TRUE)
  expect_no_warning(
    f_boil_ok <- animate_sketch(p, type = "boil", nframes = 2,
                                renderer = "none", width = 3, height = 2, res = 72)
  )
  on.exit(unlink(dirname(f_boil_ok[1L]), recursive = TRUE), add = TRUE)
})
