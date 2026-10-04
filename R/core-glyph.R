# Layer 1 - point glyphs: the numbered point shapes 0-25 (M5)
# No grid:: or ggplot2:: (T-ARCH-01).
#
# ggplot2's point shapes are base R's plotting symbols. Each glyph here is a few
# strokes in units of the symbol's radius: circles, closed rings (square,
# triangle, diamond) and open lines (plus, times). Sizes follow R's own symbols,
# so the open and filled square, triangle and diamond enclose the same area as
# the circle. Circles are roughened by rough_ellipses(), the rest by
# rough_glyph_lines().

GLYPH_SQRC <- 0.88622692545275801364  # sqrt(pi / 4): square with the circle's area
GLYPH_DMDC <- 1.25331413731550025119  # sqrt(pi / 2): diamond with the circle's area
GLYPH_TRC0 <- 1.55512030155621416073  # sqrt(4 * pi / (3 * sqrt(3))): triangle

# Per unit of roughness: how far a corner may move (fraction of the radius),
# and how far a side may bow (fraction of its length).
GLYPH_JITTER <- 0.25
GLYPH_BOW    <- 0.12

glyph_circle <- function(r = 1) {
  list(kind = "circle", r = r, x = numeric(0), y = numeric(0))
}
glyph_ring <- function(x, y) list(kind = "ring", r = NA_real_, x = x, y = y)
glyph_line <- function(x, y) list(kind = "line", r = NA_real_, x = x, y = y)
glyph_square  <- function(h) glyph_ring(c(-h, h, h, -h), c(-h, -h, h, h))
glyph_diamond <- function(h) glyph_ring(c(0, h, 0, -h), c(-h, 0, h, 0))
glyph_triangle <- function(down = FALSE) {
  r  <- GLYPH_TRC0
  xc <- r * sqrt(3) / 2
  s  <- if (down) -1 else 1
  glyph_ring(c(-xc, xc, 0), s * c(-r / 2, -r / 2, r))
}
glyph_plus <- function(h) {
  list(glyph_line(c(-h, h), c(0, 0)), glyph_line(c(0, 0), c(-h, h)))
}
glyph_times <- function(h) {
  list(glyph_line(c(-h, h), c(-h, h)), glyph_line(c(-h, h), c(h, -h)))
}

# Two overlapping triangles, as R draws shape 11.
glyph_star <- function() {
  r  <- GLYPH_TRC0
  yc <- 0.5 * (r / 2 + r)
  xc <- r * sqrt(3) / 2
  list(glyph_ring(c(-xc, 0, xc), c(yc, -r, yc)),
       glyph_ring(c(-xc, xc, 0), c(-yc, -yc, r)))
}

# The strokes of shapes 0-25 (element `shape + 1`). Stroke 1 of a filled shape
# (15-25) is its boundary.
glyph_shapes <- local({
  sq <- GLYPH_SQRC
  s2 <- sqrt(2)
  list(
    list(glyph_square(sq)),                              #  0 square
    list(glyph_circle()),                                #  1 circle
    list(glyph_triangle()),                              #  2 triangle
    glyph_plus(s2),                                      #  3 plus
    glyph_times(1),                                      #  4 times
    list(glyph_diamond(s2)),                             #  5 diamond
    list(glyph_triangle(down = TRUE)),                   #  6 triangle down
    c(list(glyph_square(1)), glyph_times(1)),            #  7 square times
    c(glyph_times(1), glyph_plus(s2)),                   #  8 asterisk
    c(list(glyph_diamond(s2)), glyph_plus(s2)),          #  9 diamond plus
    c(list(glyph_circle()), glyph_plus(1)),              # 10 circle plus
    glyph_star(),                                        # 11 triangles
    c(list(glyph_square(1)), glyph_plus(1)),             # 12 square plus
    c(list(glyph_circle()), glyph_times(1)),             # 13 circle times
    list(glyph_square(1),                                # 14 square triangle
         glyph_line(c(-1, 0, 1), c(-1, 1, -1))),
    list(glyph_square(1)),                               # 15 square, filled
    list(glyph_circle()),                                # 16 circle, filled
    list(glyph_triangle()),                              # 17 triangle, filled
    list(glyph_diamond(1)),                              # 18 diamond, filled
    list(glyph_circle()),                                # 19 circle, filled
    list(glyph_circle(2 / 3)),                           # 20 small circle, filled
    list(glyph_circle()),                                # 21 circle, fill
    list(glyph_square(sq)),                              # 22 square, fill
    list(glyph_diamond(GLYPH_DMDC)),                     # 23 diamond, fill
    list(glyph_triangle()),                              # 24 triangle, fill
    list(glyph_triangle(down = TRUE))                    # 25 triangle down, fill
  )
})

# glyph_shapes flattened: one row per stroke, corners in one vector.
glyph_table <- local({
  strokes <- unlist(glyph_shapes, recursive = FALSE)
  n       <- vapply(strokes, function(s) length(s$x), integer(1L))
  per     <- lengths(glyph_shapes)
  list(
    kind  = vapply(strokes, `[[`, character(1L), "kind"),
    r     = vapply(strokes, `[[`, numeric(1L), "r"),
    n     = n,
    first = cumsum(c(0L, n))[seq_along(n)] + 1L,
    x     = unlist(lapply(strokes, `[[`, "x")),
    y     = unlist(lapply(strokes, `[[`, "y")),
    rows  = split(seq_along(strokes), rep(seq_along(per), per))
  )
})

#' What fills the inside of a point shape
#'
#' @param shape Integer shape codes 0-25.
#' @return `"colour"` for the solid shapes 15-20, `"fill"` for 21-25, and
#'   `"none"` for the open shapes.
#' @noRd
glyph_fill_with <- function(shape) {
  ifelse(shape >= 21L, "fill", ifelse(shape >= 15L, "colour", "none"))
}

#' The clean (unroughened) boundary of a filled point shape
#'
#' @param shape A single shape code 15-25.
#' @param cx,cy,r Centre and radius in inches.
#' @return `list(x, y)` of boundary vertices.
#' @noRd
glyph_boundary <- function(shape, cx, cy, r) {
  s <- glyph_shapes[[shape + 1L]][[1L]]
  if (identical(s$kind, "circle")) {
    th <- seq(0, 2 * pi, length.out = 33L)[-33L]
    return(list(x = cx + s$r * r * cos(th), y = cy + s$r * r * sin(th)))
  }
  list(x = cx + r * s$x, y = cy + r * s$y)
}

#' Roughen many point glyphs in one batch
#'
#' Every glyph's strokes, each drawn `n_passes` times. A circle stroke is
#' exactly what [rough_ellipse()] draws for that centre, radius and seed, so a
#' circle glyph (shape 1) matches the point drawing that predates shapes. Rings
#' and lines get their corners moved a little and their sides bowed, each pass
#' on its own; a ring runs on past its start ("ends don't meet").
#'
#' @param cx,cy Glyph centres in inches.
#' @param r Glyph radii in inches (recycled).
#' @param shape Shape codes 0-25 (recycled).
#' @param roughness Per-glyph roughness (recycled).
#' @param n_passes Strokes per glyph outline.
#' @param seed Per-glyph seeds (recycled); `NULL` uses the default seed.
#' @return A list of stroke vertices `x`, `y` and their stroke number `id`
#'   (glyph by glyph, stroke by stroke, pass by pass), plus one entry per stroke
#'   number: the `glyph` it belongs to, its `stroke` within the glyph, its
#'   `pass`, and its `kind` (`"circle"`, `"ring"` or `"line"`).
#' @noRd
rough_glyphs <- function(cx, cy, r, shape,
                         roughness = 0.5,
                         n_passes  = 2L,
                         seed      = NULL) {
  m        <- length(cx)
  n_passes <- as.integer(n_passes)
  if (m == 0L || n_passes < 1L) {
    return(list(x = numeric(0), y = numeric(0), id = integer(0),
                glyph = integer(0), stroke = integer(0), pass = integer(0),
                kind = character(0)))
  }
  cy    <- rep_len(cy, m)
  r     <- rep_len(r, m)
  shape <- rep_len(as.integer(shape), m)
  rough <- pmax(rep_len(roughness, m), 0)

  tab  <- glyph_table
  rows <- tab$rows[shape + 1L]
  ns   <- lengths(rows)
  g    <- rep(seq_len(m), ns)                 # glyph of each stroke
  row  <- unlist(rows, use.names = FALSE)     # its row in glyph_table
  k    <- sequence(ns)                        # its number within the glyph
  kind <- tab$kind[row]

  # A stroke pass's place in the output: stroke-major, then pass.
  place <- function(stroke, id) {
    (stroke[(id - 1L) %/% n_passes + 1L] - 1L) * n_passes +
      (id - 1L) %% n_passes + 1L
  }
  xs <- ys <- list()
  key <- list()

  circ <- which(kind == "circle")
  if (length(circ)) {
    gc <- g[circ]
    rr <- tab$r[row[circ]] * r[gc]
    s  <- rough_ellipses(cx[gc], cy[gc], rr, rr, roughness = rough[gc],
                         n_passes = n_passes,
                         seed = if (is.null(seed)) NULL else rep_len(seed, m)[gc])
    xs$c <- s$x; ys$c <- s$y; key$c <- place(circ, s$id)
  }

  lin <- which(kind != "circle")
  if (length(lin)) {
    gl <- g[lin]
    rw <- row[lin]
    corner <- sequence(tab$n[rw], from = tab$first[rw])
    gi     <- rep(gl, tab$n[rw])
    base <- if (is.null(seed)) rep(resolve_seed(NULL), m)
            else vapply(rep_len(seed, m), resolve_seed, integer(1L))
    s <- rough_glyph_lines(
      x = cx[gi] + r[gi] * tab$x[corner],
      y = cy[gi] + r[gi] * tab$y[corner],
      n = tab$n[rw], closed = tab$kind[rw] == "ring",
      size = r[gl], roughness = rough[gl], n_passes = n_passes,
      seed = seed_offset(base[gl], 500L + 31L * k[lin])
    )
    xs$l <- s$x; ys$l <- s$y; key$l <- place(lin, s$id)
  }

  key <- unlist(key, use.names = FALSE)
  o   <- order(key, method = "radix")        # stable: keeps each stroke's order
  key <- key[o]
  u   <- unique(key)
  st  <- (u - 1L) %/% n_passes + 1L
  list(
    x = unlist(xs, use.names = FALSE)[o],
    y = unlist(ys, use.names = FALSE)[o],
    id = match(key, u),
    glyph = g[st], stroke = k[st], pass = (u - 1L) %% n_passes + 1L,
    kind = kind[st]
  )
}

#' Roughen ring and line strokes in one batch
#'
#' Each pass of each stroke takes its own seeded stream: every corner moves by
#' up to `roughness * GLYPH_JITTER * size`, every side bows by up to
#' `roughness * GLYPH_BOW` of its length (a parabola through both ends), and a
#' closed stroke runs on 15-35% of the way along its first side.
#'
#' @param x,y Corner coordinates in inches, stroke after stroke.
#' @param n Corners per stroke.
#' @param closed Whether each stroke is a closed ring.
#' @param size,roughness Per-stroke glyph radius (inches) and roughness.
#' @param n_passes Passes per stroke.
#' @param seed Per-stroke seeds (resolved integers).
#' @return Stroke vertices `x`, `y` and `id` (stroke-major, then pass).
#' @noRd
rough_glyph_lines <- function(x, y, n, closed, size, roughness, n_passes,
                              seed) {
  S  <- length(n)
  U  <- S * n_passes
  su <- rep(seq_len(S), each = n_passes)        # stroke of each stroke pass
  pu <- rep(seq_len(n_passes), times = S)       # its pass
  k  <- n[su]
  cl <- closed[su]
  ns <- k - !cl                                 # sides: a ring closes back
  need <- 2L * k + ns + cl                      # draws: corners, bows, run-on
  u <- unlist(within_seeds(seed_offset(seed[su], (pu - 1L) * 1000L),
                           function(j) stats::runif(need[j])),
              use.names = FALSE)
  base  <- cumsum(c(0L, need))[seq_len(U)]
  first <- cumsum(c(0L, n))[seq_len(S)]
  rough <- pmax(roughness, 0)

  # Corners, moved afresh on every pass.
  cu  <- rep(seq_len(U), k)
  cj  <- sequence(k)
  src <- first[su[cu]] + cj
  ang <- 2 * pi * u[base[cu] + 2L * cj - 1L]
  rad <- rough[su[cu]] * GLYPH_JITTER * size[su[cu]] * u[base[cu] + 2L * cj]
  jx  <- x[src] + rad * cos(ang)
  jy  <- y[src] + rad * sin(ang)
  cfirst <- cumsum(c(0L, k))[seq_len(U)]

  # Sides, each a parabola bowed off the straight line between its corners.
  qu  <- rep(seq_len(U), ns)
  q   <- sequence(ns)
  a   <- cfirst[qu] + q
  b   <- cfirst[qu] + q %% k[qu] + 1L
  ax  <- jx[a]
  ay  <- jy[a]
  dx  <- jx[b] - ax
  dy  <- jy[b] - ay
  len <- sqrt(dx^2 + dy^2)
  bow <- (2 * u[base[qu] + 2L * k[qu] + q] - 1) * rough[su[qu]] * GLYPH_BOW * len
  nx  <- ifelse(len > 0, -dy / len, 0)
  ny  <- ifelse(len > 0, dx / len, 0)
  seg <- pmax(2L, pmin(10L, as.integer(ceiling(len / 0.025))))

  # Sample every side; later sides skip the corner they share with the last.
  from <- as.integer(q > 1L)
  cnt  <- seg + 1L - from
  sq   <- rep(seq_along(q), cnt)
  t    <- sequence(cnt, from = from) / seg[sq]
  w    <- 4 * t * (1 - t) * bow[sq]
  px   <- ax[sq] + t * dx[sq] + w * nx[sq]
  py   <- ay[sq] + t * dy[sq] + w * ny[sq]
  id   <- qu[sq]

  # A ring runs on past its start, along its first side.
  ring <- which(cl)
  if (length(ring)) {
    s1 <- match(ring, qu)
    to <- 0.15 + 0.2 * u[base[ring] + need[ring]]
    wo <- 4 * to * (1 - to) * bow[s1]
    px <- c(px, ax[s1] + to * dx[s1] + wo * nx[s1])
    py <- c(py, ay[s1] + to * dy[s1] + wo * ny[s1])
    id <- c(id, ring)
    o  <- order(id, method = "radix")
    px <- px[o]; py <- py[o]; id <- id[o]
  }
  list(x = px, y = py, id = id)
}
