# Layer 1 - hand-drawn icons for geom_sketch_icon() and pictogram waffles (v2.1)
# No grid:: or ggplot2:: (T-ARCH-01).
#
# Each icon is drawn in a box from -1 to 1 on both axes (y up) as a few parts:
# closed `fill` rings, filled together under the even-odd rule so that a ring
# inside another is a hole (a window, an eye), and `line` strokes (sun rays, a
# bicycle's frame), open or closed. The geometry is original, built below from
# arcs, circles and polygons. rough_icons() places, turns, sizes and roughens
# icons; clip_path_x() and clip_ring_x() cut them for the split cells of a
# partial waffle.

# Per unit of roughness: how far a vertex may move (a fraction of its sides'
# mean length, at most of the icon's half-size), how far a side may bow on
# each pass (a fraction of its length), and how far each pass wanders off the
# shape (a fraction of the icon's half-size).
ICON_JITTER <- 0.10
ICON_BOW    <- 0.08
ICON_DRIFT  <- 0.03

# ---- Building blocks ---------------------------------------------------------

icon_pts <- function(x, y) list(x = as.double(x), y = as.double(y))

# An arc from angle `from` to `to` (degrees, counter-clockwise when to > from).
icon_arc <- function(cx, cy, r, from, to, ry = r, step = 15) {
  n <- max(2L, ceiling(abs(to - from) / step))
  a <- seq(from, to, length.out = n + 1L) * pi / 180
  icon_pts(cx + r * cos(a), cy + ry * sin(a))
}

icon_circle <- function(cx, cy, r, ry = r, n = 24L) {
  a <- (seq_len(n) - 1) * 2 * pi / n
  icon_pts(cx + r * cos(a), cy + ry * sin(a))
}

# A rectangle with corners rounded by `r`, counter-clockwise from bottom left.
icon_rect <- function(x0, y0, x1, y1, r = 0) {
  if (r <= 0) return(icon_pts(c(x0, x1, x1, x0), c(y0, y0, y1, y1)))
  icon_join(
    icon_arc(x0 + r, y0 + r, r, 180, 270, step = 30),
    icon_arc(x1 - r, y0 + r, r, 270, 360, step = 30),
    icon_arc(x1 - r, y1 - r, r, 0, 90, step = 30),
    icon_arc(x0 + r, y1 - r, r, 90, 180, step = 30)
  )
}

# Joins outline pieces into one ring, dropping repeated points.
icon_join <- function(...) {
  p <- list(...)
  x <- unlist(lapply(p, `[[`, "x"), use.names = FALSE)
  y <- unlist(lapply(p, `[[`, "y"), use.names = FALSE)
  keep <- c(TRUE, abs(diff(x)) + abs(diff(y)) > 1e-9)
  x <- x[keep]
  y <- y[keep]
  n <- length(x)
  if (n > 1L && abs(x[n] - x[1L]) + abs(y[n] - y[1L]) < 1e-9) {
    x <- x[-n]
    y <- y[-n]
  }
  icon_pts(x, y)
}

# A ring symmetric about x = 0, from its right half traced top to bottom.
icon_mirror <- function(half) {
  icon_join(half, icon_pts(-rev(half$x), rev(half$y)))
}

icon_turn <- function(p, deg) {
  a <- deg * pi / 180
  icon_pts(p$x * cos(a) - p$y * sin(a), p$x * sin(a) + p$y * cos(a))
}

icon_move <- function(p, sx = 1, sy = sx, dx = 0, dy = 0) {
  icon_pts(p$x * sx + dx, p$y * sy + dy)
}

#' An icon: fill rings, plus line strokes (each closed or open)
#' @noRd
new_icon <- function(fill = list(), line = list(),
                     closed = rep(FALSE, length(line))) {
  list(fill = fill, line = line, closed = as.logical(closed))
}

icon_parts_map <- function(icon, f) {
  icon$fill <- lapply(icon$fill, f)
  icon$line <- lapply(icon$line, f)
  icon
}

# Centres an icon's extent on 0 and scales it so its longer side spans
# -extent to extent.
icon_fit <- function(icon, extent = 1) {
  parts <- c(icon$fill, icon$line)
  x <- unlist(lapply(parts, `[[`, "x"), use.names = FALSE)
  y <- unlist(lapply(parts, `[[`, "y"), use.names = FALSE)
  cx <- (min(x) + max(x)) / 2
  cy <- (min(y) + max(y)) / 2
  s  <- extent / (max(diff(range(x)), diff(range(y))) / 2)
  icon_parts_map(icon, function(p) icon_move(p, s, s, -cx * s, -cy * s))
}

# ---- The icons ---------------------------------------------------------------

icon_person_body <- function() {
  icon_mirror(icon_join(
    icon_pts(0, 0.40),
    icon_arc(0.26, 0.20, 0.20, 90, 0, step = 30),
    icon_pts(c(0.46, 0.30, 0.28, 0.07, 0.06, 0),
             c(-0.30, -0.30, -1, -1, -0.42, -0.38))
  ))
}

icon_person <- function() {
  new_icon(fill = list(icon_circle(0, 0.74, 0.26), icon_person_body()))
}

icon_child <- function() {
  body <- icon_move(icon_person_body(), 0.68, 0.62, 0, -0.38)
  new_icon(fill = list(icon_circle(0, 0.16, 0.21, n = 20L), body))
}

icon_people <- function() {
  one <- function(s, dx) {
    icon_parts_map(icon_person(), function(p) icon_move(p, s, s, dx, -1 + s))
  }
  a <- one(0.56, -0.64)
  b <- one(0.68, 0)
  d <- one(0.56, 0.64)
  icon_fit(new_icon(fill = c(a$fill, b$fill, d$fill)))
}

icon_hand <- function() {
  # An open hand: four fingers, little to index, then the thumb out to the
  # upper left.
  cx  <- c(0.39, 0.13, -0.13, -0.39)
  top <- c(0.36, 0.62, 0.70, 0.56)
  w   <- 0.085
  fingers <- lapply(seq_along(cx), function(i) {
    icon_join(
      icon_pts(cx[i] + w, 0.04),
      icon_arc(cx[i], top[i], w, 0, 180, step = 30),
      icon_pts(cx[i] - w, 0.04)
    )
  })
  # The thumb's tip is round about its end, facing out at 145 degrees.
  thumb <- icon_join(
    icon_pts(-0.475, -0.18),
    icon_arc(-0.80, -0.07, 0.11, 55, 235, step = 30),
    icon_pts(-0.475, -0.44)
  )
  icon_fit(new_icon(fill = list(icon_join(
    icon_pts(c(-0.30, 0.32, 0.475), c(-1, -1, -0.45)),
    do.call(icon_join, fingers),
    thumb
  ))))
}

icon_face <- function() {
  smile <- icon_join(
    icon_arc(0, 0.06, 0.56, 200, 340),
    icon_arc(0, 0.06, 0.38, 340, 200)
  )
  new_icon(fill = list(
    icon_circle(0, 0, 1, n = 32L),
    icon_circle(-0.33, 0.30, 0.14, n = 16L),
    icon_circle(0.33, 0.30, 0.14, n = 16L),
    smile
  ))
}

icon_tree <- function() {
  a <- asin(0.11 / 0.62) * 180 / pi
  icon_fit(new_icon(fill = list(icon_join(
    icon_arc(0, 0.38, 0.62, -90 + a, 270 - a),
    icon_pts(c(-0.11, -0.16, 0.16, 0.11), c(-0.62, -1, -1, -0.62))
  ))))
}

icon_leaf <- function() {
  # A lens between two arcs, tipped up at 45 degrees, with a stem and midrib.
  s <- 0.40
  R <- (1 + s^2) / (2 * s)
  a <- asin(1 / R) * 180 / pi
  lens <- icon_join(
    icon_arc(0, s - R, R, 90 - a, 90 + a, step = 6),
    icon_arc(0, R - s, R, 270 - a, 270 + a, step = 6)
  )
  stem   <- icon_pts(c(-1, -1.32), c(0, -0.08))
  midrib <- icon_pts(c(-0.90, 0.70), c(0, 0.04))
  turn <- function(p) icon_turn(p, 45)
  icon_fit(new_icon(fill = list(turn(lens)),
                    line = list(turn(stem), turn(midrib))))
}

icon_sun <- function() {
  a <- seq(0, 315, by = 45) * pi / 180
  rays <- lapply(a, function(t) {
    icon_pts(c(0.62, 0.96) * cos(t), c(0.62, 0.96) * sin(t))
  })
  icon_fit(new_icon(fill = list(icon_circle(0, 0, 0.44, n = 24L)), line = rays))
}

# The outline of a union of circles and one rectangle (`box`: x0, y0, x1, y1)
# that holds `centre`, traced as the farthest point inside along rays from
# `centre` (the union must be star-shaped about it).
icon_union <- function(cx, cy, r, box, centre, n = 120L) {
  a <- (seq_len(n) - 1) * 2 * pi / n
  far <- vapply(a, function(t) {
    ux <- cos(t)
    uy <- sin(t)
    # Where the ray leaves the box, and each circle it meets.
    tx <- if (ux > 0) (box[3L] - centre[1L]) / ux
          else if (ux < 0) (box[1L] - centre[1L]) / ux else Inf
    ty <- if (uy > 0) (box[4L] - centre[2L]) / uy
          else if (uy < 0) (box[2L] - centre[2L]) / uy else Inf
    ox <- centre[1L] - cx
    oy <- centre[2L] - cy
    b  <- ox * ux + oy * uy
    d  <- b^2 - (ox^2 + oy^2 - r^2)
    hit <- d >= 0
    max(min(tx, ty), -b[hit] + sqrt(d[hit]))
  }, numeric(1L))
  icon_pts(centre[1L] + far * cos(a), centre[2L] + far * sin(a))
}

icon_cloud <- function() {
  # Three puffs on a flat base with round ends.
  ring <- icon_union(
    cx = c(-0.44, 0.06, 0.52, -0.62, 0.66),
    cy = c(-0.06, 0.18, -0.08, -0.25, -0.25),
    r  = c(0.36, 0.48, 0.34, 0.2, 0.2),
    box = c(-0.62, -0.45, 0.66, -0.05),
    centre = c(0.02, -0.10)
  )
  icon_fit(new_icon(fill = list(ring)))
}

icon_drop_ring <- function(n = 40L) {
  t <- seq(0, 2 * pi, length.out = n + 1L)[-(n + 1L)]
  icon_pts(sin(t) * sin(t / 2), cos(t))
}

icon_drop <- function() icon_fit(new_icon(fill = list(icon_drop_ring())))

icon_flame <- function() {
  # A drop whose tip bends to one side, with a smaller flame inside.
  bend <- function(p, k) icon_pts(p$x + k * ((p$y + 1) / 2)^3, p$y)
  outer <- bend(icon_move(icon_drop_ring(), 0.82, 1), 0.30)
  inner <- bend(icon_move(icon_drop_ring(28L), 0.34, 0.42, 0.02, -0.50), 0.10)
  icon_fit(new_icon(fill = list(outer, inner)))
}

icon_bolt <- function() {
  icon_fit(new_icon(fill = list(icon_pts(
    c(0.16, -0.56, -0.06, -0.26, 0.56, 0.06),
    c(1, -0.08, -0.08, -1, 0.14, 0.14)
  ))))
}

icon_car <- function() {
  arch <- function(cx) {
    a <- asin(0.04 / 0.29) * 180 / pi
    icon_arc(cx, -0.40, 0.29, 180 - a, a)
  }
  body <- icon_join(
    icon_pts(-0.92, -0.36), arch(-0.52), arch(0.55),
    icon_pts(c(0.95, 0.97, 0.88, 0.40, 0.18, -0.38, -0.62, -0.90, -0.95),
             c(-0.36, -0.12, -0.02, 0.02, 0.36, 0.38, 0.04, 0, -0.12))
  )
  windows <- list(
    icon_pts(c(-0.36, -0.14, -0.14, -0.53), c(0.30, 0.30, 0.12, 0.12)),
    icon_pts(c(-0.06, 0.13, 0.28, -0.06), c(0.30, 0.30, 0.12, 0.12))
  )
  wheels <- list(icon_circle(-0.52, -0.40, 0.21, n = 18L),
                 icon_circle(0.55, -0.40, 0.21, n = 18L))
  icon_fit(new_icon(fill = c(list(body), windows, wheels)))
}

icon_bus <- function() {
  arch <- function(cx) {
    a <- asin(0.02 / 0.25) * 180 / pi
    icon_arc(cx, -0.42, 0.25, 180 - a, a)
  }
  r <- 0.12
  body <- icon_join(
    icon_pts(-0.92, -0.40), arch(-0.52), arch(0.52), icon_pts(0.92, -0.40),
    icon_arc(0.92 - r, 0.62 - r, r, 0, 90, step = 30),
    icon_arc(-0.92 + r, 0.62 - r, r, 90, 180, step = 30)
  )
  wx <- c(-0.80, -0.38, 0.04, 0.46)
  windows <- lapply(wx, function(x0) icon_rect(x0, 0.12, x0 + 0.34, 0.48))
  wheels <- list(icon_circle(-0.52, -0.42, 0.18, n = 16L),
                 icon_circle(0.52, -0.42, 0.18, n = 16L))
  icon_fit(new_icon(fill = c(list(body), windows, wheels)))
}

icon_bike <- function() {
  rh <- c(-0.56, -0.30); fh <- c(0.56, -0.30); bb <- c(-0.06, -0.30)
  st <- c(-0.22, 0.18); ht <- c(0.36, 0.18)
  path <- function(...) {
    p <- rbind(...)
    icon_pts(p[, 1L], p[, 2L])
  }
  wheels <- list(icon_circle(rh[1L], rh[2L], 0.36, n = 24L),
                 icon_circle(fh[1L], fh[2L], 0.36, n = 24L))
  frame <- list(
    path(rh, st, ht, bb, rh),
    path(bb, st, c(-0.24, 0.30)),
    path(c(-0.36, 0.31), c(-0.12, 0.31)),
    path(fh, ht, c(0.32, 0.34), c(0.46, 0.38))
  )
  icon_fit(new_icon(
    fill = list(icon_circle(bb[1L], bb[2L], 0.07, n = 12L)),
    line = c(wheels, frame), closed = c(TRUE, TRUE, rep(FALSE, 4L))
  ))
}

icon_plane <- function() {
  half <- icon_join(
    icon_arc(0, 0.80, 0.10, 90, 0, step = 30),
    icon_pts(c(0.10, 0.95, 0.95, 0.10, 0.09, 0.38, 0.38, 0.06, 0),
             c(0.25, -0.15, -0.30, -0.12, -0.62, -0.86, -0.96, -0.86, -0.92))
  )
  icon_fit(new_icon(fill = list(icon_turn(icon_mirror(half), -45))))
}

icon_boat <- function() {
  icon_fit(new_icon(fill = list(
    icon_pts(c(-0.92, 0.92, 0.62, -0.62), c(-0.50, -0.50, -0.85, -0.85)),
    icon_pts(c(0.05, 0.05, 0.72), c(1, -0.40, -0.40)),
    icon_pts(c(-0.05, -0.62, -0.05), c(0.80, -0.40, -0.40))
  )))
}

icon_house <- function() {
  # The door is a notch in the wall; the chimney sits on the right slope.
  slope <- function(x) 0.05 + 0.85 * (0.92 - x) / 0.92
  outline <- icon_pts(
    c(-0.70, -0.16, -0.16, 0.16, 0.16, 0.70, 0.70, 0.92,
      0.58, 0.58, 0.42, 0.42, 0, -0.92, -0.70),
    c(-0.90, -0.90, -0.30, -0.30, -0.90, -0.90, 0.05, 0.05,
      slope(0.58), 0.80, 0.80, slope(0.42), 0.90, 0.05, 0.05)
  )
  windows <- list(icon_rect(-0.54, -0.44, -0.30, -0.20),
                  icon_rect(0.30, -0.44, 0.54, -0.20))
  icon_fit(new_icon(fill = c(list(outline), windows)))
}

icon_heart <- function() {
  t <- seq(0, 2 * pi, length.out = 49L)[-49L]
  icon_fit(new_icon(fill = list(icon_pts(
    16 * sin(t)^3,
    13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t)
  ))))
}

icon_star <- function() {
  a <- (90 + (0:9) * 36) * pi / 180
  r <- rep(c(1, 0.42), 5L)
  icon_fit(new_icon(fill = list(icon_pts(r * cos(a), r * sin(a)))))
}

icon_book <- function() {
  # An open book: two pages bending away from the spine.
  t <- seq(0, 1, length.out = 9L)
  sag <- 0.10 * sin(pi * t)
  x <- -0.06 - 0.89 * t
  page <- icon_join(
    icon_pts(x, 0.62 + 0.08 * t - sag),
    icon_pts(rev(x), rev(-0.72 + 0.08 * t - sag))
  )
  icon_fit(new_icon(fill = list(page, icon_pts(-page$x, page$y))))
}

icon_cup <- function() {
  body <- icon_join(
    icon_pts(c(-0.62, 0.30, 0.30), c(0.30, 0.30, 0.08)),
    icon_arc(0.30, -0.22, 0.36, 90, -90, ry = 0.30),
    icon_pts(0.30, -0.62),
    icon_arc(0.12, -0.62, 0.18, 0, -90, step = 30),
    icon_arc(-0.44, -0.62, 0.18, -90, -180, step = 30)
  )
  hole <- icon_circle(0.38, -0.22, 0.15, ry = 0.13, n = 16L)
  steam <- lapply(c(-0.38, 0.02), function(x0) {
    y <- seq(0.46, 0.96, length.out = 9L)
    icon_pts(x0 + 0.07 * sin(2 * pi * (y - 0.46) / 0.5), y)
  })
  icon_fit(new_icon(fill = list(body, hole), line = steam))
}

icon_bulb <- function() {
  glass <- icon_join(
    icon_arc(0, 0.30, 0.62, -55, 235),
    icon_pts(c(-0.24, 0.24), c(-0.42, -0.42))
  )
  icon_fit(new_icon(fill = list(
    glass,
    icon_rect(-0.24, -0.66, 0.24, -0.52, r = 0.04),
    icon_rect(-0.19, -0.90, 0.19, -0.76, r = 0.06)
  )))
}

icon_flag <- function() {
  t <- seq(0, 1, length.out = 12L)
  x <- -0.66 + 1.58 * t
  wave <- 0.07 * sin(2 * pi * t)
  cloth <- icon_join(icon_pts(x, 0.12 + wave),
                     icon_pts(rev(x), rev(0.86 + wave)))
  # The pole is a stroke: as a thin filled bar, its long sides would bow
  # apart wider than the bar. Short sides keep its two passes together.
  pole <- icon_pts(rep(-0.8, 4L), seq(-1, 0.95, length.out = 4L))
  icon_fit(new_icon(fill = list(cloth), line = list(pole)))
}

icon_pin <- function() {
  drop <- icon_drop_ring()
  icon_fit(new_icon(fill = list(
    icon_pts(drop$x * 1.08, -drop$y),
    icon_circle(0, 0.42, 0.28, n = 18L)
  )))
}

icon_check <- function() {
  icon_fit(new_icon(fill = list(icon_pts(
    c(-0.95, -0.66, -0.32, 0.66, 0.95, -0.32),
    c(0.02, 0.30, -0.04, 0.94, 0.65, -0.62)
  ))))
}

icon_cross <- function() {
  w <- 0.17
  l <- 1.17
  plus <- icon_pts(
    c(w, w, -w, -w, -l, -l, -w, -w, w, w, l, l),
    c(w, l, l, w, w, -w, -w, -l, -l, -w, -w, w)
  )
  icon_fit(new_icon(fill = list(icon_turn(plus, 45))))
}

icon_square <- function() new_icon(fill = list(icon_rect(-1, -1, 1, 1)))

icon_circle_icon <- function() {
  new_icon(fill = list(icon_circle(0, 0, 1, n = 32L)))
}

# The built-in icons, in the order sketch_icons() lists them: people, nature
# and weather, transport, objects and marks, then two plain shapes.
icon_library <- list(
  person = icon_person(),  child = icon_child(),   people = icon_people(),
  hand   = icon_hand(),    face  = icon_face(),
  tree   = icon_tree(),    leaf  = icon_leaf(),    sun    = icon_sun(),
  cloud  = icon_cloud(),   drop  = icon_drop(),    flame  = icon_flame(),
  bolt   = icon_bolt(),
  car    = icon_car(),     bus   = icon_bus(),     bike   = icon_bike(),
  plane  = icon_plane(),   boat  = icon_boat(),
  house  = icon_house(),   heart = icon_heart(),   star   = icon_star(),
  book   = icon_book(),    cup   = icon_cup(),     bulb   = icon_bulb(),
  flag   = icon_flag(),    pin   = icon_pin(),     check  = icon_check(),
  cross  = icon_cross(),
  square = icon_square(),  circle = icon_circle_icon()
)

# ---- The icon set: built in and registered -----------------------------------

icon_registry <- new.env(parent = emptyenv())

#' Icons for sketch plots
#'
#' The names of the hand-drawn icons that [geom_sketch_icon()] and the
#' pictogram waffle ([geom_sketch_waffle()] with `icon`) can draw: the
#' built-in set, then any added with [register_sketch_icon()].
#'
#' The built-in icons come in four groups, plus two plain shapes:
#' * people: `"person"`, `"child"`, `"people"`, `"hand"`, `"face"`;
#' * nature and weather: `"tree"`, `"leaf"`, `"sun"`, `"cloud"`, `"drop"`,
#'   `"flame"`, `"bolt"`;
#' * transport: `"car"`, `"bus"`, `"bike"`, `"plane"`, `"boat"`;
#' * objects and marks: `"house"`, `"heart"`, `"star"`, `"book"`, `"cup"`,
#'   `"bulb"`, `"flag"`, `"pin"`, `"check"`, `"cross"`;
#' * shapes: `"square"`, `"circle"`.
#'
#' Each fills its box, except `"child"`, which stands two-thirds the height of
#' a `"person"` on the same ground, so the two compare in one chart.
#'
#' @return A character vector of icon names.
#' @family sketch-icons
#' @export
#' @examples
#' sketch_icons()
sketch_icons <- function() {
  c(names(icon_library), sort(ls(icon_registry, all.names = TRUE)))
}

#' Add your own icon
#'
#' Registers an icon drawn from your own coordinates, so that
#' [geom_sketch_icon()], the pictogram waffle ([geom_sketch_waffle()]) and the
#' icon scales ([scale_icon_discrete()]) can draw it by name, as they draw the
#' built-in ones. It lasts for the session.
#'
#' An icon is made of closed `fill` shapes and `line` strokes, both roughened
#' when drawn. The fill shapes are filled together under the even-odd rule, so
#' a shape inside another cuts a hole in it (a window in a house, an eye in a
#' face). Give coordinates with y pointing up. With `fit = TRUE` they can be in
#' any units: the icon is centred and scaled so its longer side spans its box,
#' as the built-in icons are. With `fit = FALSE` they are used as they are, in
#' a box from -1 to 1 on both axes, so an icon can stay smaller than its box
#' (as `"child"` does).
#'
#' @param name The icon's name, a single string. It can't be the name of a
#'   built-in icon (see [sketch_icons()]); registering a name again replaces
#'   that icon.
#' @param fill,line The shapes to fill and the strokes to draw. Each is a list
#'   of shapes, every one a data frame or list with `x` and `y` (or a
#'   two-column matrix); or a single data frame with `x`, `y` and a `group`
#'   column that names each shape. A fill shape needs at least three points
#'   and is closed for you; a line needs at least two and is left open. Give at
#'   least one of them.
#' @param fit Centre and scale the icon to fill its box? Default `TRUE`.
#' @return Invisibly, `name`.
#' @family sketch-icons
#' @export
#' @examples
#' library(ggplot2)
#' # A kite with a tail
#' register_sketch_icon(
#'   "kite",
#'   fill = data.frame(x = c(0, 0.6, 0, -0.6), y = c(1, 0.2, -0.6, 0.2)),
#'   line = data.frame(x = c(0, 0.15, -0.15, 0), y = c(-0.6, -0.8, -1, -1.2))
#' )
#' ggplot(data.frame(x = 1:3, y = 1), aes(x, y)) +
#'   geom_sketch_icon(icon = "kite", size = 12, seed = 1L) +
#'   theme_sketch()
register_sketch_icon <- function(name, fill = NULL, line = NULL, fit = TRUE) {
  if (!is.character(name) || length(name) != 1L || is.na(name) ||
      !nzchar(name)) {
    cli::cli_abort("{.arg name} must be a single string.")
  }
  if (name %in% names(icon_library)) {
    cli::cli_abort(c(
      "{.val {name}} is a built-in icon.",
      i = "Pick another name; {.fn sketch_icons} lists the ones in use."
    ))
  }
  if (!is.logical(fit) || length(fit) != 1L || is.na(fit)) {
    cli::cli_abort("{.arg fit} must be {.code TRUE} or {.code FALSE}.")
  }
  fill <- icon_shapes(fill, "fill", 3L)
  line <- icon_shapes(line, "line", 2L)
  if (length(fill) + length(line) == 0L) {
    cli::cli_abort(
      "Give the icon at least one {.arg fill} shape or {.arg line}."
    )
  }
  icon <- new_icon(fill = fill, line = line)
  if (fit) {
    parts <- c(fill, line)
    all_x <- unlist(lapply(parts, `[[`, "x"), use.names = FALSE)
    all_y <- unlist(lapply(parts, `[[`, "y"), use.names = FALSE)
    if (max(diff(range(all_x)), diff(range(all_y))) <= 0) {
      cli::cli_abort(
        "Icon coordinates must have non-zero extent when {.code fit = TRUE}."
      )
    }
    icon <- icon_fit(icon)
  } else {
    xy <- unlist(lapply(c(fill, line), function(p) c(p$x, p$y)))
    if (any(abs(xy) > 1)) {
      cli::cli_abort(c(
        "With {.code fit = FALSE}, coordinates must lie between -1 and 1.",
        i = "Use {.code fit = TRUE} to scale the icon to its box."
      ))
    }
  }
  assign(name, icon, envir = icon_registry)
  invisible(name)
}

#' Remove custom icons
#'
#' Unregisters custom icons previously added with [register_sketch_icon()].
#' Built-in icons cannot be removed.
#'
#' @param name Character vector of custom icon names to remove, or `NULL`
#'   (default) to remove all custom icons.
#' @return Invisibly, a character vector of the removed icon names.
#' @family sketch-icons
#' @export
#' @examples
#' register_sketch_icon(
#'   "diamond_icon",
#'   fill = data.frame(x = c(0, 1, 0, -1), y = c(1, 0, -1, 0))
#' )
#' "diamond_icon" %in% sketch_icons()
#' unregister_sketch_icon("diamond_icon")
#' "diamond_icon" %in% sketch_icons()
unregister_sketch_icon <- function(name = NULL) {
  if (is.null(name)) {
    removed <- sort(ls(icon_registry, all.names = TRUE))
    if (length(removed) > 0L) rm(list = removed, envir = icon_registry)
    return(invisible(removed))
  }
  if (!is.character(name) || length(name) == 0L || anyNA(name) ||
      any(!nzchar(name))) {
    cli::cli_abort(
      "{.arg name} must be a non-empty character vector of icon names, or {.code NULL}."
    )
  }
  builtin <- intersect(name, names(icon_library))
  if (length(builtin) > 0L) {
    cli::cli_abort("Cannot unregister built-in icon{?s}: {.val {builtin}}.")
  }
  registered <- ls(icon_registry, all.names = TRUE)
  missing_nm <- setdiff(unique(name), registered)
  if (length(missing_nm) > 0L) {
    cli::cli_abort("Unknown custom icon{?s}: {.val {missing_nm}}.")
  }
  removed <- unique(name)
  rm(list = removed, envir = icon_registry)
  invisible(removed)
}

#' Parse an SVG path string into icon shapes
#'
#' Converts an SVG `<path d="...">` string into `fill` (closed) and `line`
#' (open) coordinate lists suitable for [register_sketch_icon()]. Supports
#' absolute and relative moveto (`M`/`m`), lineto (`L`/`l`, `H`/`h`, `V`/`v`),
#' cubic Bezier (`C`/`c`, `S`/`s`), quadratic Bezier (`Q`/`q`, `T`/`t`), and
#' closepath (`Z`/`z`) commands. SVG's y-down coordinate system is flipped to
#' R's y-up (`-y`).
#'
#' @param d A single character string containing an SVG path `d` attribute.
#' @param samples Positive integer giving the number of line segments used to
#'   approximate each Bezier curve segment. Default `12L`.
#' @return A list with components `fill` (a list of data frames with `x` and
#'   `y` columns for each closed subpath) and `line` (a list of data frames
#'   with `x` and `y` columns for each open subpath), ready to pass to
#'   `register_sketch_icon(name, fill = res$fill, line = res$line)`.
#' @family sketch-icons
#' @export
#' @examples
#' star <- icon_from_svg_path(
#'   "M 0 -10 L 3 -3 L 10 -3 L 4 2 L 6 10 L 0 5 L -6 10 L -4 2 L -10 -3 L -3 -3 Z"
#' )
#' register_sketch_icon("svg_star", fill = star$fill, line = star$line)
#' unregister_sketch_icon("svg_star")
icon_from_svg_path <- function(d, samples = 12L) {
  if (!is.character(d) || length(d) != 1L || is.na(d)) {
    cli::cli_abort("{.arg d} must be a single SVG path string.")
  }
  if (!is.numeric(samples) || length(samples) != 1L || !is.finite(samples) ||
      samples < 1 || samples != floor(samples)) {
    cli::cli_abort("{.arg samples} must be a single positive integer (>= 1).")
  }
  samples <- as.integer(samples)

  tok_pat <- "[A-Za-z]|[+-]?(?:[0-9]+\\.?[0-9]*|\\.[0-9]+)(?:[eE][+-]?[0-9]+)?"
  leftover <- gsub(tok_pat, "", d, perl = TRUE)
  if (nzchar(gsub("[\\s,]+", "", leftover, perl = TRUE))) {
    cli::cli_abort("Invalid syntax in SVG path {.arg d}.")
  }
  m <- gregexpr(tok_pat, d, perl = TRUE)
  tokens <- regmatches(d, m)[[1L]]
  if (length(tokens) == 0L) {
    return(list(fill = list(), line = list()))
  }

  is_cmd <- grepl("^[A-Za-z]$", tokens)
  if (!is_cmd[1L]) {
    cli::cli_abort("SVG path {.arg d} must start with a command letter.")
  }

  fills <- list()
  lines <- list()
  cur_x <- numeric(0)
  cur_y <- numeric(0)
  cx <- 0
  cy <- 0
  sx <- 0
  sy <- 0
  prev_cx <- 0
  prev_cy <- 0
  prev_cmd <- ""

  flush_subpath <- function(closed) {
    if (length(cur_x) == 0L) return(invisible(NULL))
    keep <- c(TRUE, abs(diff(cur_x)) + abs(diff(cur_y)) > 1e-12)
    px <- cur_x[keep]
    py <- -cur_y[keep]
    n  <- length(px)
    if (closed) {
      if (n > 1L && abs(px[n] - px[1L]) + abs(py[n] - py[1L]) <= 1e-12) {
        px <- px[-n]
        py <- py[-n]
        n  <- n - 1L
      }
      if (n >= 3L) {
        fills[[length(fills) + 1L]] <<- data.frame(x = px, y = py)
      }
    } else if (n >= 2L) {
      lines[[length(lines) + 1L]] <<- data.frame(x = px, y = py)
    }
    cur_x <<- numeric(0)
    cur_y <<- numeric(0)
    invisible(NULL)
  }

  ensure_started <- function() {
    if (length(cur_x) == 0L) {
      cur_x <<- cx
      cur_y <<- cy
      sx <<- cx
      sy <<- cy
    }
  }

  t_grid <- seq_len(samples) / samples
  u_grid <- 1 - t_grid

  cmd_idx <- which(is_cmd)
  n_tok   <- length(tokens)
  for (ci in seq_along(cmd_idx)) {
    pos <- cmd_idx[ci]
    cmd <- tokens[pos]
    end <- if (ci < length(cmd_idx)) cmd_idx[ci + 1L] - 1L else n_tok
    nums <- if (end > pos) as.numeric(tokens[(pos + 1L):end]) else numeric(0)
    nn   <- length(nums)

    need_args <- function(k, exact = FALSE) {
      if (exact) {
        if (nn != k) {
          cli::cli_abort(
            "SVG command {.val {cmd}} expects {k} coordinate{?s}, got {nn}."
          )
        }
      } else if (nn == 0L || (nn %% k) != 0L) {
        cli::cli_abort(
          "SVG command {.val {cmd}} expects a positive multiple of {k} coordinate{?s}, got {nn}."
        )
      }
    }

    if (cmd %in% c("M", "m")) {
      need_args(2L)
      flush_subpath(FALSE)
      rel <- cmd == "m"
      for (k in seq(1L, nn, by = 2L)) {
        nx <- nums[k]
        ny <- nums[k + 1L]
        if (rel) {
          cx <- cx + nx
          cy <- cy + ny
        } else {
          cx <- nx
          cy <- ny
        }
        if (k == 1L) {
          sx <- cx
          sy <- cy
          cur_x <- cx
          cur_y <- cy
        } else {
          cur_x <- c(cur_x, cx)
          cur_y <- c(cur_y, cy)
        }
      }
      prev_cx <- cx
      prev_cy <- cy
    } else if (cmd %in% c("L", "l")) {
      need_args(2L)
      ensure_started()
      rel <- cmd == "l"
      for (k in seq(1L, nn, by = 2L)) {
        if (rel) {
          cx <- cx + nums[k]
          cy <- cy + nums[k + 1L]
        } else {
          cx <- nums[k]
          cy <- nums[k + 1L]
        }
        cur_x <- c(cur_x, cx)
        cur_y <- c(cur_y, cy)
      }
      prev_cx <- cx
      prev_cy <- cy
    } else if (cmd %in% c("H", "h")) {
      need_args(1L)
      ensure_started()
      rel <- cmd == "h"
      for (k in seq_len(nn)) {
        cx <- if (rel) cx + nums[k] else nums[k]
        cur_x <- c(cur_x, cx)
        cur_y <- c(cur_y, cy)
      }
      prev_cx <- cx
      prev_cy <- cy
    } else if (cmd %in% c("V", "v")) {
      need_args(1L)
      ensure_started()
      rel <- cmd == "v"
      for (k in seq_len(nn)) {
        cy <- if (rel) cy + nums[k] else nums[k]
        cur_x <- c(cur_x, cx)
        cur_y <- c(cur_y, cy)
      }
      prev_cx <- cx
      prev_cy <- cy
    } else if (cmd %in% c("C", "c")) {
      need_args(6L)
      ensure_started()
      rel <- cmd == "c"
      for (k in seq(1L, nn, by = 6L)) {
        ox <- if (rel) cx else 0
        oy <- if (rel) cy else 0
        p1x <- ox + nums[k]
        p1y <- oy + nums[k + 1L]
        p2x <- ox + nums[k + 2L]
        p2y <- oy + nums[k + 3L]
        p3x <- ox + nums[k + 4L]
        p3y <- oy + nums[k + 5L]
        bx <- u_grid^3 * cx + 3 * u_grid^2 * t_grid * p1x +
          3 * u_grid * t_grid^2 * p2x + t_grid^3 * p3x
        by <- u_grid^3 * cy + 3 * u_grid^2 * t_grid * p1y +
          3 * u_grid * t_grid^2 * p2y + t_grid^3 * p3y
        cur_x <- c(cur_x, bx)
        cur_y <- c(cur_y, by)
        prev_cx <- p2x
        prev_cy <- p2y
        cx <- p3x
        cy <- p3y
      }
    } else if (cmd %in% c("S", "s")) {
      need_args(4L)
      ensure_started()
      rel <- cmd == "s"
      for (k in seq(1L, nn, by = 4L)) {
        if ((k > 1L) || prev_cmd %in% c("C", "c", "S", "s")) {
          p1x <- 2 * cx - prev_cx
          p1y <- 2 * cy - prev_cy
        } else {
          p1x <- cx
          p1y <- cy
        }
        ox <- if (rel) cx else 0
        oy <- if (rel) cy else 0
        p2x <- ox + nums[k]
        p2y <- oy + nums[k + 1L]
        p3x <- ox + nums[k + 2L]
        p3y <- oy + nums[k + 3L]
        bx <- u_grid^3 * cx + 3 * u_grid^2 * t_grid * p1x +
          3 * u_grid * t_grid^2 * p2x + t_grid^3 * p3x
        by <- u_grid^3 * cy + 3 * u_grid^2 * t_grid * p1y +
          3 * u_grid * t_grid^2 * p2y + t_grid^3 * p3y
        cur_x <- c(cur_x, bx)
        cur_y <- c(cur_y, by)
        prev_cx <- p2x
        prev_cy <- p2y
        cx <- p3x
        cy <- p3y
      }
    } else if (cmd %in% c("Q", "q")) {
      need_args(4L)
      ensure_started()
      rel <- cmd == "q"
      for (k in seq(1L, nn, by = 4L)) {
        ox <- if (rel) cx else 0
        oy <- if (rel) cy else 0
        p1x <- ox + nums[k]
        p1y <- oy + nums[k + 1L]
        p2x <- ox + nums[k + 2L]
        p2y <- oy + nums[k + 3L]
        bx <- u_grid^2 * cx + 2 * u_grid * t_grid * p1x + t_grid^2 * p2x
        by <- u_grid^2 * cy + 2 * u_grid * t_grid * p1y + t_grid^2 * p2y
        cur_x <- c(cur_x, bx)
        cur_y <- c(cur_y, by)
        prev_cx <- p1x
        prev_cy <- p1y
        cx <- p2x
        cy <- p2y
      }
    } else if (cmd %in% c("T", "t")) {
      need_args(2L)
      ensure_started()
      rel <- cmd == "t"
      for (k in seq(1L, nn, by = 2L)) {
        if ((k > 1L) || prev_cmd %in% c("Q", "q", "T", "t")) {
          p1x <- 2 * cx - prev_cx
          p1y <- 2 * cy - prev_cy
        } else {
          p1x <- cx
          p1y <- cy
        }
        ox <- if (rel) cx else 0
        oy <- if (rel) cy else 0
        p2x <- ox + nums[k]
        p2y <- oy + nums[k + 1L]
        bx <- u_grid^2 * cx + 2 * u_grid * t_grid * p1x + t_grid^2 * p2x
        by <- u_grid^2 * cy + 2 * u_grid * t_grid * p1y + t_grid^2 * p2y
        cur_x <- c(cur_x, bx)
        cur_y <- c(cur_y, by)
        prev_cx <- p1x
        prev_cy <- p1y
        cx <- p2x
        cy <- p2y
      }
    } else if (cmd %in% c("Z", "z")) {
      need_args(0L, exact = TRUE)
      flush_subpath(TRUE)
      cx <- sx
      cy <- sy
      prev_cx <- cx
      prev_cy <- cy
    } else {
      cli::cli_abort("Unsupported SVG path command {.val {cmd}}.")
    }
    prev_cmd <- cmd
  }
  flush_subpath(FALSE)
  list(fill = fills, line = lines)
}

#' The shapes given to register_sketch_icon(), as a list of list(x, y)
#' @noRd
icon_shapes <- function(shapes, arg, min_n, call = rlang::caller_env()) {
  if (is.null(shapes)) return(list())
  is_shape <- function(s) {
    (is.matrix(s) && ncol(s) >= 2L) ||
      (is.list(s) && all(c("x", "y") %in% names(s)))
  }
  if (is.data.frame(shapes) && "group" %in% names(shapes)) {
    g <- shapes$group
    if (anyNA(g)) {
      cli::cli_abort(
        "{.field group} in {.arg {arg}} must not contain missing values.",
        call = call
      )
    }
    shapes <- lapply(split(seq_along(g), factor(g, levels = unique(g))),
                     function(i) shapes[i, , drop = FALSE])
  } else if (is_shape(shapes)) {
    shapes <- list(shapes)
  }
  if (!is.list(shapes) || !all(vapply(shapes, is_shape, logical(1L)))) {
    cli::cli_abort(
      "{.arg {arg}} must be a list of shapes, each with {.field x} and
       {.field y}.",
      call = call
    )
  }
  lapply(unname(shapes), function(s) {
    x <- if (is.matrix(s)) s[, 1L] else s$x
    y <- if (is.matrix(s)) s[, 2L] else s$y
    if (!is.numeric(x) || !is.numeric(y) || length(x) != length(y) ||
        !all(is.finite(c(x, y)))) {
      cli::cli_abort(
        "Each shape in {.arg {arg}} needs finite numeric {.field x} and
         {.field y} of the same length.",
        call = call
      )
    }
    if (length(x) < min_n) {
      cli::cli_abort(
        "Each shape in {.arg {arg}} needs at least {min_n} points.",
        call = call
      )
    }
    icon_pts(x, y)
  })
}

#' Look up an icon by name
#' @noRd
icon_def <- function(name) {
  icon_library[[name]] %||% get0(name, envir = icon_registry, inherits = FALSE)
}

#' Check that every icon name is known
#' @noRd
check_icon_names <- function(icon, call = rlang::caller_env()) {
  icon <- unique(as.character(icon[!is.na(icon)]))
  bad <- icon[!icon %in% sketch_icons()]
  if (length(bad)) {
    cli::cli_abort(c(
      "Unknown icon{?s}: {.val {bad}}.",
      i = "{.fn sketch_icons} lists the icons; add your own with
           {.fn register_sketch_icon}."
    ), call = call)
  }
  invisible(icon)
}

# An icon's strokes as flat vectors: fill rings first, then lines.
icon_flat <- function(icon) {
  parts <- c(icon$fill, icon$line)
  list(
    x = unlist(lapply(parts, `[[`, "x"), use.names = FALSE),
    y = unlist(lapply(parts, `[[`, "y"), use.names = FALSE),
    n = lengths(lapply(parts, `[[`, "x")),
    closed = c(rep(TRUE, length(icon$fill)), icon$closed),
    kind = rep(c("fill", "line"), c(length(icon$fill), length(icon$line)))
  )
}

# ---- Roughening --------------------------------------------------------------

#' Place, turn, size and roughen icons
#'
#' @param cx,cy Icon centres in inches.
#' @param size The side of each icon's box, in inches.
#' @param icon Icon names (all known; see `check_icon_names()`).
#' @param angle Turns in degrees, counter-clockwise.
#' @param roughness Per-icon roughness.
#' @param n_passes Passes per stroke.
#' @param seed Per-icon seeds, or `NULL` for the session's.
#' @return A list: `x`, `y` and `id`, the stroke passes' vertices (stroke after
#'   stroke, pass after pass); `stroke` and `pass` for each stroke pass;
#'   `item`, `kind` (`"fill"` or `"line"`) and `closed` for each stroke;
#'   `plain`, the strokes before roughening, and `bound`, the outlines a solid
#'   fill paints inside (each `list(x, y, id)`, `id` the stroke).
#' @noRd
rough_icons <- function(cx, cy, size, icon,
                        angle     = 0,
                        roughness = 1,
                        n_passes  = 2L,
                        seed      = NULL) {
  m        <- length(cx)
  n_passes <- as.integer(n_passes)
  none <- list(x = numeric(0), y = numeric(0), id = integer(0))
  if (m == 0L || n_passes < 1L) {
    return(c(none, list(stroke = integer(0), pass = integer(0),
                        item = integer(0), kind = character(0),
                        closed = logical(0), plain = none, bound = none)))
  }
  cy    <- rep_len(cy, m)
  size  <- rep_len(size, m)
  icon  <- rep_len(as.character(icon), m)
  angle <- rep_len(angle, m)
  rough <- pmax(rep_len(roughness, m), 0)
  base  <- if (is.null(seed)) rep(resolve_seed(NULL), m)
           else vapply(rep_len(seed, m), resolve_seed, integer(1L))

  kinds <- unique(icon)
  check_icon_names(kinds, call = NULL)
  flat  <- lapply(kinds, function(k) icon_flat(icon_def(k)))
  w     <- match(icon, kinds)
  pick  <- function(field) {
    unlist(lapply(flat, `[[`, field)[w], use.names = FALSE)
  }
  per    <- vapply(flat, function(f) length(f$n), integer(1L))[w]
  item   <- rep(seq_len(m), per)        # the icon of each stroke
  n      <- pick("n")
  closed <- pick("closed")

  # Turn, scale and place every vertex.
  vi <- rep(item, n)
  a  <- angle[vi] * pi / 180
  h  <- size[vi] / 2
  ux <- pick("x")
  uy <- pick("y")
  px <- cx[vi] + h * (ux * cos(a) - uy * sin(a))
  py <- cy[vi] + h * (ux * sin(a) + uy * cos(a))

  S <- length(n)
  r <- rough_icon_lines(
    px, py, n, closed, size = size[item] / 2, roughness = rough[item],
    n_passes = n_passes,
    seed = seed_offset(base[item], 500L + 31L * sequence(per))
  )
  list(
    x = r$x, y = r$y, id = r$id,
    stroke = rep(seq_len(S), each = n_passes),
    pass = rep(seq_len(n_passes), times = S),
    item = item, kind = pick("kind"), closed = closed,
    plain = list(x = px, y = py, id = rep(seq_len(S), n)),
    bound = r$bound
  )
}

#' Roughen icon strokes in one batch
#'
#' Every vertex moves once, the same on every pass, by up to `ICON_JITTER` of
#' its sides' mean length (at most of the icon's half-size): the passes meet
#' at corners, and a curve drawn as many short sides stays smooth. Then each
#' pass bows every side into a parabola, by up to `ICON_BOW` of its length,
#' and wanders smoothly off the shape, by up to `ICON_DRIFT` of the half-size
#' (or of the stroke's length, if shorter), so the two passes part and meet
#' again. A closed stroke runs on past its start by 4-12% of its length.
#'
#' @param x,y Vertices in inches, stroke after stroke.
#' @param n Vertices per stroke.
#' @param closed Whether each stroke is closed.
#' @param size,roughness Per-stroke icon half-size (inches) and roughness.
#' @param n_passes Passes per stroke.
#' @param seed Per-stroke seeds (resolved integers).
#' @return The stroke passes' vertices `x`, `y` and `id` (stroke-major, then
#'   pass), and `bound`: the first pass of each closed stroke, without its
#'   run-on, as `list(x, y, id)`, `id` the stroke.
#' @noRd
rough_icon_lines <- function(x, y, n, closed, size, roughness, n_passes,
                             seed) {
  S     <- length(n)
  nv    <- length(x)
  first <- cumsum(c(0L, n))[seq_len(S)]
  rough <- pmax(roughness, 0)

  # Move every vertex once.
  vs  <- rep(seq_len(S), n)
  j   <- sequence(n)
  at  <- seq_len(nv)
  nxt <- ifelse(j < n[vs], at + 1L, ifelse(closed[vs], first[vs] + 1L, NA))
  prv <- ifelse(j > 1L, at - 1L, ifelse(closed[vs], first[vs] + n[vs], NA))
  side <- rowMeans(cbind(sqrt((x[nxt] - x)^2 + (y[nxt] - y)^2),
                         sqrt((x[prv] - x)^2 + (y[prv] - y)^2)), na.rm = TRUE)
  side[!is.finite(side)] <- 0
  u   <- unlist(within_seeds(seed_offset(seed, 7L),
                             function(k) stats::runif(2L * n[k])),
                use.names = FALSE)
  ang <- 2 * pi * u[2L * at - 1L]
  rad <- rough[vs] * ICON_JITTER * pmin(side, size[vs]) * u[2L * at]
  jx  <- x + rad * cos(ang)
  jy  <- y + rad * sin(ang)

  # Each pass's own draws: a bow per side, the drift (5), the run-on.
  U    <- S * n_passes
  su   <- rep(seq_len(S), each = n_passes)
  pu   <- rep(seq_len(n_passes), times = S)
  ns   <- n - !closed
  need <- ns[su] + 6L
  v  <- unlist(within_seeds(seed_offset(seed[su], (pu - 1L) * 1000L),
                            function(k) stats::runif(need[k])),
               use.names = FALSE)
  vb <- cumsum(c(0L, need))[seq_len(U)]

  # Sides, each bowed off the line between its corners into a parabola.
  qu  <- rep(seq_len(U), ns[su])
  q   <- sequence(ns[su])
  sq  <- su[qu]
  a   <- first[sq] + q
  b   <- first[sq] + q %% n[sq] + 1L
  ax  <- jx[a]
  ay  <- jy[a]
  dx  <- jx[b] - ax
  dy  <- jy[b] - ay
  len <- sqrt(dx^2 + dy^2)
  bow <- (2 * v[vb[qu] + q] - 1) * rough[sq] * ICON_BOW * len
  nx  <- ifelse(len > 0, -dy / len, 0)
  ny  <- ifelse(len > 0, dx / len, 0)
  seg <- pmax(1L, pmin(8L, as.integer(ceiling(len / 0.02))))

  # Sample every side; later sides skip the corner they share with the last.
  from <- as.integer(q > 1L)
  cnt  <- seg + 1L - from
  k    <- rep(seq_along(q), cnt)
  t    <- sequence(cnt, from = from) / seg[k]
  w    <- 4 * t * (1 - t) * bow[k]
  px   <- ax[k] + t * dx[k] + w * nx[k]
  py   <- ay[k] + t * dy[k] + w * ny[k]
  id   <- qu[k]

  # Distance along each pass.
  N  <- length(px)
  st <- c(TRUE, id[-1L] != id[-N])
  dl <- c(0, sqrt(diff(px)^2 + diff(py)^2))
  dl[st] <- 0
  cs <- cumsum(dl)
  s  <- cs - cs[cummax(ifelse(st, seq_len(N), 0L))]
  end <- c(st[-1L], TRUE)
  L  <- numeric(U)
  L[id[end]] <- s[end]
  L[L <= 0] <- 1

  # A closed pass runs on past its start, ending part way along a side.
  ring <- closed[su]
  ro   <- (0.04 + 0.08 * v[vb + need]) * L
  on   <- which(ring[id] & s > 0 & s <= ro[id])
  hi   <- which(ring[id] & s > ro[id])
  hi   <- hi[!duplicated(id[hi])]
  lo   <- hi - 1L
  f    <- (ro[id[hi]] - s[lo]) / (s[hi] - s[lo])
  px <- c(px, px[on], px[lo] + f * (px[hi] - px[lo]))
  py <- c(py, py[on], py[lo] + f * (py[hi] - py[lo]))
  s  <- c(s, L[id[on]] + s[on], L[id[hi]] + ro[id[hi]])
  id <- c(id, id[on], id[hi])
  o  <- order(id, s, method = "radix")
  px <- px[o]
  py <- py[o]
  s  <- s[o]
  id <- id[o]

  # Each pass wanders off the shape and back; a short stroke, less far.
  drift <- function(i) v[vb + ns[su] + i]
  amp <- rough[su] * ICON_DRIFT * pmin(size[su], L)
  fr  <- 0.5 + drift(5L)
  tt  <- s / L[id]
  px  <- px + (amp * (0.5 + 0.5 * drift(1L)))[id] *
    sin(2 * pi * (fr[id] * tt + drift(3L)[id]))
  py  <- py + (amp * (0.5 + 0.5 * drift(2L)))[id] *
    sin(2 * pi * (fr[id] * tt + drift(4L)[id]))

  # A solid fill paints inside each closed stroke's first pass, up to where
  # it runs on.
  inb <- which(ring[id] & pu[id] == 1L & s <= L[id])
  list(x = px, y = py, id = id,
       bound = list(x = px[inb], y = py[inb], id = su[id[inb]]))
}

# ---- Cutting, for the split cells of a partial waffle ------------------------

#' Cut a path to the strip `lo <= x <= hi`
#' @return A list of two-column matrices (`x`, `y`): the pieces inside.
#' @noRd
clip_path_x <- function(x, y, lo, hi) {
  k <- length(x)
  if (k < 2L) return(list())
  i  <- seq_len(k - 1L)
  dx <- x[i + 1L] - x[i]
  tc <- c((lo - x[i]) / dx, (hi - x[i]) / dx)
  ok <- is.finite(tc) & tc > 0 & tc < 1
  at <- sort(c(seq_len(k), c(i, i)[ok] + tc[ok]))
  px <- stats::approx(seq_len(k), x, at)$y
  py <- stats::approx(seq_len(k), y, at)$y
  inside <- px >= lo - 1e-9 & px <= hi + 1e-9
  run  <- cumsum(c(TRUE, inside[-1L] != inside[-length(inside)]))
  runs <- split(which(inside), run[inside])
  runs <- runs[lengths(runs) >= 2L]
  unname(lapply(runs, function(r) cbind(x = px[r], y = py[r])))
}

#' Cut a ring to the strip `lo <= x <= hi`
#' @return `list(x, y)`, or `NULL` when nothing of it is left.
#' @noRd
clip_ring_x <- function(x, y, lo, hi) {
  r <- clip_ring_side(x, y, lo, 1)
  if (is.null(r)) return(NULL)
  clip_ring_side(r$x, r$y, hi, -1)
}

# One edge of Sutherland-Hodgman: keeps the side where dir * (x - at) >= 0.
clip_ring_side <- function(x, y, at, dir) {
  k <- length(x)
  if (k < 3L) return(NULL)
  if (!is.finite(at)) {
    return(if (dir * (-at) > 0) list(x = x, y = y) else NULL)
  }
  d <- dir * (x - at)
  j <- c(seq_len(k)[-1L], 1L)
  inside <- d >= 0
  cross  <- inside != inside[j]
  t  <- d / (d - d[j])
  ox <- rbind(ifelse(inside, x, NA), ifelse(cross, x + t * (x[j] - x), NA))
  oy <- rbind(ifelse(inside, y, NA), ifelse(cross, y + t * (y[j] - y), NA))
  keep <- !is.na(ox)
  rx <- ox[keep]
  ry <- oy[keep]
  m  <- length(rx)
  if (m < 3L) return(NULL)
  # Drop consecutive and wrap-around duplicates emitted when a polygon touches
  # the clip line at a single vertex or edge.
  uniq <- c(TRUE, abs(diff(rx)) + abs(diff(ry)) > 1e-12)
  rx <- rx[uniq]
  ry <- ry[uniq]
  m  <- length(rx)
  if (m > 1L && abs(rx[m] - rx[1L]) + abs(ry[m] - ry[1L]) <= 1e-12) {
    rx <- rx[-m]
    ry <- ry[-m]
    m  <- m - 1L
  }
  if (m < 3L) return(NULL)
  list(x = rx, y = ry)
}
