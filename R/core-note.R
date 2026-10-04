# Layer 1 - sticky-note and tape geometry (v2.1)
# Pure geometry in inches: the corners of a tilted note and the outline of a
# tape strip with torn ends. The grobs in R/grob-sketch.R roughen and draw
# them. No grid:: or ggplot2::.

#' The corners of a tilted note
#'
#' @param cx,cy The note's centre, in inches.
#' @param w,h Its width and height, in inches.
#' @param angle Its tilt in degrees, anticlockwise.
#' @return A list of the four corners' `x` and `y`, anticlockwise from the
#'   bottom left.
#' @noRd
note_corners_xy <- function(cx, cy, w, h, angle) {
  r <- rotate_pts(c(-1, 1, 1, -1) * w / 2, c(-1, -1, 1, 1) * h / 2,
                  angle * pi / 180)
  list(x = cx + r$x, y = cy + r$y)
}

#' A tape strip with torn ends
#'
#' A band `width` wide along the line from `(x0, y0)` to `(x1, y1)`. Its long
#' edges are straight, as tape's are; each end is torn, a zig-zag across the
#' band whose teeth vary in depth.
#'
#' @param x0,y0,x1,y1 The strip's centre line, in inches.
#' @param width Its width in inches.
#' @param seed Integer seed for the tears.
#' @param teeth Teeth across each end. Default 4.
#' @return A list of the outline's `x` and `y` in inches, or `NULL` for a strip
#'   with no length or width.
#' @noRd
torn_strip_xy <- function(x0, y0, x1, y1, width, seed, teeth = 4L) {
  len <- sqrt((x1 - x0)^2 + (y1 - y0)^2)
  if (!is.finite(len) || len <= 0 || !is.finite(width) || width <= 0) {
    return(NULL)
  }
  ux <- (x1 - x0) / len
  uy <- (y1 - y0) / len
  k  <- 2L * as.integer(teeth) + 1L
  across <- seq(-width / 2, width / 2, length.out = k)
  depth  <- min(width * 0.3, len * 0.15)
  jag    <- within_seed(seed, matrix(stats::runif(2L * k), ncol = 2L))
  # Alternate teeth stick out of and into the strip, by varying amounts.
  tooth <- rep_len(c(0.5, -0.5), k) * depth * (0.4 + 0.6 * jag)
  s <- c(tooth[, 1L], len + rev(tooth[, 2L]))
  t <- c(across, rev(across))
  list(x = x0 + s * ux - t * uy, y = y0 + s * uy + t * ux)
}
