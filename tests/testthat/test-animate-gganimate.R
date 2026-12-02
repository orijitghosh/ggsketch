# Tier D motion: gganimate bridge (boil_gganimate). gganimate is an optional
# Suggests, so every test that needs it skips when it is not installed.

make_anim <- function() {
  ggplot2::ggplot(ggplot2::mpg, ggplot2::aes(class, fill = drv)) +
    geom_sketch_bar(position = "dodge", seed = 1L) +
    gganimate::transition_states(drv, transition_length = 2, state_length = 1)
}

test_that("boil_gganimate rejects a non-gganim plot", {
  p <- ggplot2::ggplot(ggplot2::mpg, ggplot2::aes(class)) + geom_sketch_bar()
  expect_error(boil_gganimate(p), "gganimate animation")
})

test_that("boil_gganimate returns one frame path per frame and boils them", {
  skip_if_not_installed("gganimate")
  skip_if_not_installed("ragg")
  fp <- boil_gganimate(make_anim(), nframes = 3L, renderer = "none",
                       width = 3, height = 2, res = 70)
  on.exit(unlink(unique(dirname(fp)), recursive = TRUE), add = TRUE)
  expect_length(fp, 3L)
  expect_true(all(file.exists(fp)))
  # boiling re-seeds each frame, so the rendered bytes differ frame to frame.
  sizes <- file.info(fp)$size
  expect_gt(length(unique(sizes)), 1L)
})

test_that("boil_gganimate restores the seed-jitter option afterwards", {
  skip_if_not_installed("gganimate")
  skip_if_not_installed("ragg")
  withr::local_options(ggsketch.seed_jitter = 12345L)
  fp <- boil_gganimate(make_anim(), nframes = 2L, renderer = "none",
                       width = 2, height = 2, res = 60)
  on.exit(unlink(unique(dirname(fp)), recursive = TRUE), add = TRUE)
  expect_identical(getOption("ggsketch.seed_jitter"), 12345L)
})

test_that("boil_gganimate validates nframes, fps, seed, detail, and intensity", {
  skip_if_not_installed("gganimate")
  anim <- make_anim()
  expect_error(boil_gganimate(anim, nframes = 1L), "nframes")
  expect_error(boil_gganimate(anim, nframes = 0L), "nframes")
  expect_error(boil_gganimate(anim, nframes = NA_integer_), "nframes")
  expect_error(boil_gganimate(anim, nframes = Inf), "nframes")
  expect_error(boil_gganimate(anim, fps = 0), "fps")
  expect_error(boil_gganimate(anim, fps = -10), "fps")
  expect_error(boil_gganimate(anim, fps = NA_real_), "fps")
  expect_error(boil_gganimate(anim, fps = Inf), "fps")
  expect_error(boil_gganimate(anim, seed = NA_integer_), "seed")
  expect_error(boil_gganimate(anim, seed = Inf), "seed")
  expect_error(boil_gganimate(anim, detail = 0L), "detail")
  expect_error(boil_gganimate(anim, intensity = -1), "intensity")
})

test_that("boil_gganimate handles large seeds without 32-bit integer overflow", {
  skip_if_not_installed("gganimate")
  skip_if_not_installed("ragg")
  # Constant data across states so frames differ ONLY if jitter is active
  df <- data.frame(x = c(1, 2, 1, 2), y = c(1, 2, 1, 2), s = c("a", "a", "b", "b"))
  anim <- ggplot2::ggplot(df, ggplot2::aes(x, y)) +
    geom_sketch_point(seed = 1L) +
    gganimate::transition_states(s, transition_length = 1, state_length = 1)

  expect_no_warning(
    fp_big <- boil_gganimate(anim, nframes = 3L, seed = 20260101L,
                             renderer = "none", width = 2, height = 2, res = 60)
  )
  fp_zero <- boil_gganimate(anim, nframes = 3L, seed = 0L,
                            renderer = "none", width = 2, height = 2, res = 60)
  on.exit(unlink(unique(dirname(c(fp_big, fp_zero))), recursive = TRUE), add = TRUE)

  expect_length(fp_big, 3L)
  expect_equal(length(unique(tools::md5sum(fp_big))), 3L)
  expect_false(identical(unname(tools::md5sum(fp_big[1L])),
                         unname(tools::md5sum(fp_zero[1L]))))
})

test_that("boil_gganimate guards svglite device when writing a GIF", {
  skip_if_not_installed("gganimate")
  skip_if_not_installed("svglite")
  anim <- make_anim()

  # file = NULL returns .svg frame paths cleanly
  svgs <- boil_gganimate(anim, nframes = 2L, device = "svglite",
                         renderer = "none", width = 2, height = 2, res = 60)
  on.exit(unlink(unique(dirname(svgs)), recursive = TRUE), add = TRUE)
  expect_length(svgs, 2L)
  expect_true(all(grepl("\\.svg$", svgs)))

  # file != NULL with renderer = "auto" routes cleanly to magick when installed
  skip_if_not_installed("magick")
  muffle_librsvg <- function(expr) {
    withCallingHandlers(expr, warning = function(w) {
      if (grepl("librsvg", conditionMessage(w), fixed = TRUE)) {
        invokeRestart("muffleWarning")
      }
    })
  }
  gif1 <- tempfile(fileext = ".gif")
  on.exit(unlink(gif1), add = TRUE)
  expect_message(
    out1 <- muffle_librsvg(
      boil_gganimate(anim, nframes = 2L, fps = 10, device = "svglite",
                     file = gif1, renderer = "auto",
                     width = 2, height = 2, res = 60)
    ),
    "magick"
  )
  expect_identical(out1, gif1)
  expect_true(file.exists(gif1))
  expect_gt(file.info(gif1)$size, 0)

  # file != NULL with renderer = "gifski" warns and falls back cleanly
  gif2 <- tempfile(fileext = ".gif")
  on.exit(unlink(gif2), add = TRUE)
  expect_warning(
    out2 <- muffle_librsvg(
      boil_gganimate(anim, nframes = 2L, fps = 10, device = "svglite",
                     file = gif2, renderer = "gifski",
                     width = 2, height = 2, res = 60)
    ),
    "gifski"
  )
  expect_identical(out2, gif2)
  expect_true(file.exists(gif2))
  expect_gt(file.info(gif2)$size, 0)
})

test_that("boil_gganimate handles device = 'current' cleanly", {
  skip_if_not_installed("gganimate")
  anim <- make_anim()

  expect_no_warning(
    res <- boil_gganimate(anim, nframes = 2L, device = "current",
                          width = 2, height = 2, res = 60)
  )
  expect_identical(res, character(0))

  gif <- tempfile(fileext = ".gif")
  expect_warning(
    res2 <- boil_gganimate(anim, nframes = 2L, device = "current",
                           file = gif, width = 2, height = 2, res = 60),
    "active device"
  )
  expect_identical(res2, character(0))
  expect_false(file.exists(gif))
})
