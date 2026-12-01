# Layer 1 - the hand's tremor: drift and fatigue (v2.1)
# An opt-in pass over roughened strokes, switched on with
# options(ggsketch.tremor = sketch_tremor()). Unset, none of this runs, so the
# default drawing is unchanged. No grid:: or ggplot2::.

#' Drift and fatigue in the drawing hand
#'
#' Two habits of a real hand that the default sketch strokes leave out, for
#' `options(ggsketch.tremor = )`:
#'
#' * **Drift.** Over a long stroke the hand wanders: the line bends gently off
#'   its course and back, about an inch at a time. Both ends of a stroke stay
#'   where they were, so arrows still reach their targets and outlines still
#'   close, and short strokes barely move.
#' * **Fatigue.** The hand tires as it goes: each stroke starts steady and
#'   picks up a fine tremor that grows over its first four inches, so a long
#'   stroke ends shakier than it began.
#'
#' The tremor reaches every roughened stroke: lines and paths, the outlines of
#' bars, polygons, circles and other shapes, arrows, leaders, note and callout
#' boxes, and the hand-drawn frame of [element_sketch_line()] and
#' [coord_sketch()]. Fills, points, icons and text are left as they are. Its
#' size scales with each stroke's `roughness`, so `roughness = 0` stays clean,
#' and it is seeded from each stroke's own seed.
#'
#' A plot takes the tremor in force when it is printed or saved and keeps it:
#' resizing its window, or knitr saving a figure after its chunk has run,
#' redraws it with the same tremor even if the option has been reset since.
#'
#' @param drift How far long strokes wander, non-negative. At 1, a stroke drawn
#'   with `roughness = 1` wanders up to about a sixteenth of an inch. Default 0
#'   (off).
#' @param fatigue How shaky strokes grow, non-negative. At 1, a stroke drawn
#'   with `roughness = 1` shakes by up to about a thirtieth of an inch by its
#'   fourth inch. Default 0 (off).
#' @return A `ggsketch_tremor` object to set as `options(ggsketch.tremor = )`.
#'   `options(ggsketch.tremor = NULL)` (the default) turns the tremor off.
#' @family sketch-media
#' @export
#' @examples
#' library(ggplot2)
#' p <- ggplot(economics, aes(date, unemploy)) +
#'   geom_sketch_line(seed = 1L) +
#'   theme_sketch()
#' old <- options(ggsketch.tremor = sketch_tremor(drift = 1, fatigue = 1))
#' p
#' options(old)
sketch_tremor <- function(drift = 0, fatigue = 0) {
  check_tremor_amount(drift, "drift")
  check_tremor_amount(fatigue, "fatigue")
  structure(list(drift = as.double(drift), fatigue = as.double(fatigue)),
            class = "ggsketch_tremor")
}

#' @export
print.ggsketch_tremor <- function(x, ...) {
  cat("<sketch_tremor> drift ", format(x$drift), ", fatigue ",
      format(x$fatigue), "\n", sep = "")
  invisible(x)
}

#' @noRd
check_tremor_amount <- function(value, arg) {
  if (!is.numeric(value) || length(value) != 1L || !is.finite(value) ||
      value < 0) {
    cli::cli_abort(
      "{.arg {arg}} must be a single non-negative number.",
      call = rlang::caller_env()
    )
  }
  invisible(value)
}

#' The tremor in force, or `NULL` for none
#'
#' @param tremor A `sketch_tremor()`, or `NULL`.
#' @return The tremor, or `NULL` when it is unset or both amounts are 0.
#' @noRd
resolve_tremor <- function(tremor = getOption("ggsketch.tremor")) {
  if (is.null(tremor)) return(NULL)
  if (!inherits(tremor, "ggsketch_tremor")) {
    cli::cli_abort(c(
      "{.code options(ggsketch.tremor)} must be {.code NULL} or a
       {.fn sketch_tremor}.",
      i = "Set it with {.code options(ggsketch.tremor = sketch_tremor())}."
    ), call = NULL)
  }
  if (tremor$drift <= 0 && tremor$fatigue <= 0) return(NULL)
  tremor
}

#' Smooth noise along a stroke
#'
#' Two independent smooth curves of arc length, each through random values in
#' \[-1, 1\] at knots `step` inches apart. The knots' values are drawn in
#' pairs from the start of the stroke, so two strokes of slightly different
#' length drawn with the same seed share their noise wherever they overlap.
#' Call within a seeded stream.
#' @param s Arc lengths in inches, increasing from 0.
#' @param step Knot spacing in inches.
#' @return A list of `x` and `y` noise at `s`.
#' @noRd
smooth_noise_2d <- function(s, step) {
  len  <- s[length(s)]
  k    <- step * (seq_len(ceiling(len / step) + 3L) - 2L)
  vals <- matrix(stats::runif(2L * length(k), -1, 1), ncol = 2L, byrow = TRUE)
  list(
    x = stats::spline(k, vals[, 1L], xout = s, method = "natural")$y,
    y = stats::spline(k, vals[, 2L], xout = s, method = "natural")$y
  )
}

#' Add drift and fatigue to one roughened stroke
#'
#' Drift: a smooth wander with knots 1.2 inches apart, pinned to zero at both
#' ends of the stroke and shared by its passes (seed offset 5000). Fatigue: a
#' finer tremor with knots 0.18 inches apart whose size grows linearly over
#' the first four inches of the stroke, fresh for each pass (seed offset
#' 5100 + pass); the stroke is first subdivided so no step is longer than
#' 0.025 inches, keeping every original vertex.
#' @param m A 2-column (`x`, `y`) matrix of stroke points, in inches.
#' @param tremor A resolved `sketch_tremor()`.
#' @param roughness The stroke's roughness; the tremor scales with it (capped
#'   at 3).
#' @param seed The stroke's seed.
#' @param pass The stroke's pass number.
#' @return The stroke, as a matrix with columns `x` and `y`.
#' @noRd
tremor_path <- function(m, tremor, roughness, seed, pass = 1L) {
  r <- min(max(roughness, 0), 3)
  if (r <= 0 || nrow(m) < 2L) return(m)
  x   <- m[, "x"]
  y   <- m[, "y"]
  seg <- sqrt(diff(x)^2 + diff(y)^2)
  len <- sum(seg)
  if (!is.finite(len) || len <= 0) return(m)

  if (tremor$fatigue > 0) {
    pieces <- pmax(1L, ceiling(seg / 0.025))
    if (any(pieces > 1L)) {
      from <- rep(seq_along(seg), pieces)
      t    <- (sequence(pieces) - 1L) / pieces[from]
      n    <- length(x)
      x <- c(x[from] + t * (x[from + 1L] - x[from]), x[n])
      y <- c(y[from] + t * (y[from + 1L] - y[from]), y[n])
      seg <- sqrt(diff(x)^2 + diff(y)^2)
    }
  }
  s <- c(0, cumsum(seg))
  n <- length(s)

  if (tremor$drift > 0) {
    d <- within_seed(seed_offset(seed, 5000L), smooth_noise_2d(s, 1.2))
    w <- s / len
    a <- tremor$drift * 0.06 * r
    x <- x + a * (d$x - d$x[1L] * (1 - w) - d$x[n] * w)
    y <- y + a * (d$y - d$y[1L] * (1 - w) - d$y[n] * w)
  }
  if (tremor$fatigue > 0) {
    f   <- within_seed(seed_offset(seed, 5100L + pass), smooth_noise_2d(s, 0.18))
    amp <- tremor$fatigue * 0.03 * r * pmin(s / 4, 1)
    x <- x + amp * f$x
    y <- y + amp * f$y
  }
  cbind(x = x, y = y)
}

#' Add drift and fatigue to a batch of strokes
#'
#' The batched form of `tremor_path()` for `rough_ellipses()` output: strokes
#' are numbered shape by shape, `n_passes` to a shape.
#' @param strokes A list of stroke vertices `x`, `y` and stroke number `id`.
#' @param tremor A resolved `sketch_tremor()`, or `NULL` (returns `strokes`).
#' @param roughness,seed Per-shape roughness and seed.
#' @param n_passes Strokes per shape.
#' @return `strokes` with the tremor added (and possibly more vertices).
#' @noRd
tremor_strokes <- function(strokes, tremor, roughness, seed, n_passes) {
  if (is.null(tremor) || length(strokes$id) == 0L) return(strokes)
  by_id     <- split(seq_along(strokes$id), strokes$id)
  ids       <- as.integer(names(by_id))
  n_shapes  <- max((ids - 1L) %/% n_passes + 1L)
  roughness <- rep_len(roughness, n_shapes)
  seed      <- if (is.null(seed)) rep(resolve_seed(NULL), n_shapes)
               else rep_len(seed, n_shapes)
  out <- lapply(seq_along(by_id), function(k) {
    i     <- by_id[[k]]
    shape <- (ids[k] - 1L) %/% n_passes + 1L
    pass  <- (ids[k] - 1L) %% n_passes + 1L
    tremor_path(cbind(x = strokes$x[i], y = strokes$y[i]), tremor,
                roughness[shape], seed[shape], pass)
  })
  list(
    x  = unlist(lapply(out, function(m) m[, "x"]), use.names = FALSE),
    y  = unlist(lapply(out, function(m) m[, "y"]), use.names = FALSE),
    id = rep(ids, vapply(out, nrow, integer(1L)))
  )
}

#' Draw with the tremor a grob was built with
#'
#' The sketch grobs capture `getOption("ggsketch.tremor")` when they are built
#' (when the plot is printed) and draw with it, so a redraw -- a resized
#' window, or knitr saving a recorded plot after its chunk has run -- keeps the
#' tremor the plot was printed with. Sets the option until the calling
#' `makeContent()` returns.
#' @param tremor The grob's captured tremor, or `NULL`.
#' @noRd
local_tremor <- function(tremor, .local_envir = parent.frame()) {
  withr::local_options(list(ggsketch.tremor = tremor),
                       .local_envir = .local_envir)
}
