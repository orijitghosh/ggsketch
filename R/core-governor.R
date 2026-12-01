# Layer 1 - stroke governor
# A fill's strokes multiply as its gap shrinks: hatching as 1/gap, dots and
# dashes as 1/gap^2. A tiny `hachure_gap`, a large device or thousands of
# shapes can ask one grob for hundreds of thousands of strokes and stall the
# device. Before a grob fills anything, govern_fill_gaps() estimates its strokes
# from the shapes' extents and, past `getOption("ggsketch.max_strokes")`, widens
# every gap by one common factor, so the fill thins evenly rather than stopping
# part way. Under the cap the gaps come back untouched.
# No grid:: or ggplot2:: (T-ARCH-01).

#' The cap on fill strokes per grob: `getOption("ggsketch.max_strokes")`
#' @noRd
max_fill_strokes <- function() {
  cap <- getOption("ggsketch.max_strokes", 20000)
  if (!is.numeric(cap) || length(cap) != 1L || is.na(cap) || cap < 1) {
    cli::cli_abort(c(
      "{.code options(ggsketch.max_strokes)} must be a single number of at least 1.",
      "i" = "Use {.code Inf} to draw every stroke."
    ))
  }
  cap
}

#' Extent of a ring across the hatch direction at `angle` (degrees): the
#' distance its scan lines cover
#' @noRd
span_across <- function(x, y, angle) {
  th <- angle * pi / 180
  v  <- cos(th) * y - sin(th) * x
  v  <- v[is.finite(v)]
  if (length(v) < 2L) return(0)
  max(v) - min(v)
}

#' Area of a ring (shoelace)
#' @noRd
ring_area <- function(x, y) {
  fin <- is.finite(x) & is.finite(y)
  x <- x[fin]; y <- y[fin]
  n <- length(x)
  if (n < 3L) return(0)
  nx <- c(seq.int(2L, n), 1L)
  abs(sum(x * y[nx] - x[nx] * y)) / 2
}

#' Estimated strokes in one fill, split by how they scale with the gap
#'
#' Hatching draws one stroke per scan-line crossing, so its count scales as
#' 1/gap (`lin`); dots and dashes laid along those lines spread over the area,
#' so theirs scales as 1/gap^2 (`quad`), up to a style's own ceiling (`cap`,
#' stipple's 3000 samples). Summing each ring's span counts every crossing of
#' a hole or a separate piece.
#' @param rings A list of rings, each `list(x, y)` in inches, filled together.
#' @param multi Whether the rings go to [sketch_fill_multi()] (kept for caller
#'   clarity; all stroked fill styles are supported natively in multi-ring mode).
#' @return `c(lin, quad, cap)`.
#' @noRd
fill_load <- function(rings, gap, angle, style, multi = FALSE) {
  if (!is.numeric(gap) || length(gap) != 1L || !is.finite(gap) || gap <= 0) {
    return(c(0, 0, Inf))
  }
  lines <- function(a) {
    sum(vapply(rings, function(r) span_across(r$x, r$y, a), numeric(1L))) / gap
  }
  area <- function() {
    sum(vapply(rings, function(r) ring_area(r$x, r$y), numeric(1L))) / gap^2
  }
  switch(style,
    hachure      = ,
    zigzag_line  = ,
    scribble     = c(lines(angle), 0, Inf),
    cross_hatch  = c(lines(angle) + lines(angle + 90), 0, Inf),
    zigzag       = c(2 * lines(angle), 0, Inf),
    # two passes over the base strokes and over the sparser cross set
    pencil_shade = c(2 * (lines(angle) + lines(angle + 18) / 1.7), 0, Inf),
    dots         = c(lines(angle), area(), Inf),
    dashed       = c(lines(angle) / 2, area() / 1.6, Inf),
    stipple      = c(0, 1.1 * area(), 3000),
    c(0, 0, Inf)
  )
}

#' The factor to widen every gap by so the strokes fit under `cap`
#'
#' @param loads A 3-row matrix of `fill_load()` results, one column per fill.
#' @return `1` when the fills fit, otherwise the smallest factor (to about
#'   0.1%) that brings them under `cap`, with the unthinned estimate as its
#'   `"strokes"` attribute.
#' @noRd
gap_factor <- function(loads, cap) {
  strokes <- function(k) {
    sum(loads[1L, ] / k) + sum(pmin(loads[2L, ] / k^2, loads[3L, ]))
  }
  total <- strokes(1)
  if (!is.finite(total) || !(total > cap)) return(1)
  lo <- 1
  hi <- 2
  while (strokes(hi) > cap && hi < 1e9) {
    lo <- hi
    hi <- hi * 2
  }
  while (hi / lo > 1.001) {
    mid <- sqrt(lo * hi)
    if (strokes(mid) > cap) lo <- mid else hi <- mid
  }
  structure(hi, strokes = total)
}

#' Govern one grob's fill: the gaps to draw its fills with
#'
#' @param fills A list with one element per fill: that fill's rings (a list of
#'   `list(x, y)`), in inches.
#' @param gaps Each fill's gap in inches.
#' @param angle Hatch angle in degrees, one or one per fill.
#' @param style The fill style.
#' @param multi Whether the fills go to [sketch_fill_multi()].
#' @return `gaps`, unchanged when the fill fits under
#'   `getOption("ggsketch.max_strokes")`, otherwise all widened by one factor
#'   (with a warning).
#' @noRd
govern_fill_gaps <- function(fills, gaps, angle, style, multi = FALSE) {
  if (is.null(style) || style %in% c("solid", "watercolor") ||
      length(gaps) == 0L) {
    return(gaps)
  }
  cap <- max_fill_strokes()
  if (is.infinite(cap)) return(gaps)
  angle <- rep_len(angle, length(gaps))
  loads <- vapply(seq_along(gaps), function(i) {
    fill_load(fills[[i]], gaps[i], angle[i], style, multi)
  }, numeric(3L))
  k <- gap_factor(matrix(loads, nrow = 3L), cap)
  if (k == 1) return(gaps)
  warn_max_strokes(attr(k, "strokes"), cap, k)
  gaps * as.numeric(k)
}

#' Tell the user a fill was thinned (at most every 8 hours, as a plot is
#' redrawn on every resize)
#' @noRd
warn_max_strokes <- function(strokes, cap, k) {
  n <- function(v) {
    format(round(v), big.mark = ",", scientific = FALSE, trim = TRUE)
  }
  cli::cli_warn(
    c(
      "A sketch fill would draw about {n(strokes)} strokes, past the cap of
       {n(cap)}.",
      "i" = "Its gap was widened {format(signif(k, 2))} times to stay under it.",
      "i" = "Raise the cap with {.code options(ggsketch.max_strokes = )}, or set
             it to {.code Inf} to draw every stroke."
    ),
    class = "ggsketch_max_strokes",
    .frequency = "regularly",
    .frequency_id = "ggsketch_max_strokes"
  )
}
