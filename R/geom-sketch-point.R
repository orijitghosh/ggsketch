# Layer 3 - geom_sketch_point() (P2-T4)
# Each point is a small rough glyph (shapes 0-25) rendered in makeContent().

# ---- SketchPointGrob --------------------------------------------------------

#' Create a sketchy point grob
#'
#' Each observation is rendered as a small roughened glyph: one of the point
#' shapes 0-25 (see `rough_glyphs()`), sized by the `size` aesthetic. Solid
#' shapes (15-20) are filled with the stroke colour, shapes 21-25 with `fill`.
#'
#' @param x,y npc coordinates.
#' @param size Numeric vector of sizes (in mm, same convention as ggplot2).
#' @param roughness,n_passes,seed Sketch parameters.
#' @param shape Point shapes: codes 0-25 are drawn as sketch glyphs; any other
#'   `pch` (a character, codes 32-127) is drawn as is.
#' @param fill Fill colours for shapes 21-25 (alpha already applied).
#' @param fill_style `"solid"` paints the inside of filled shapes; any other
#'   [sketch_fill()] style hatches it.
#' @param hachure_angle,hachure_gap,fill_weight,fill_roughness,fill_seed Fill
#'   parameters for the hatched styles (`hachure_gap` in inches; `NULL` picks
#'   it from each point's size).
#' @param gp `gpar()` for the strokes.
#' @noRd
sketch_point_grob <- function(x, y,
                               size           = 1.5,
                               roughness      = 0.5,
                               n_passes       = 2L,
                               seed           = NULL,
                               shape          = 1,
                               fill           = NA,
                               fill_style     = "solid",
                               hachure_angle  = 45,
                               hachure_gap    = NULL,
                               fill_weight    = 0.5,
                               fill_roughness = NULL,
                               fill_seed      = NULL,
                               gp             = gpar(),
                               name           = NULL,
                               vp             = NULL) {
  seed <- resolve_seed(seed)
  gTree(
    x = x, y = y, size = size,
    roughness = roughness, n_passes = as.integer(n_passes), seed = seed,
    shape = shape, fill = fill, fill_style = fill_style,
    hachure_angle = hachure_angle, hachure_gap = hachure_gap,
    fill_weight = fill_weight, fill_roughness = fill_roughness,
    fill_seed = fill_seed,
    gp = gp, name = name, vp = vp,
    cl = "SketchPointGrob"
  )
}

#' @method makeContent SketchPointGrob
#' @export
makeContent.SketchPointGrob <- function(x) {
  n <- length(x$x)
  if (n == 0L || is.na(x$n_passes) || x$n_passes < 1L) {
    return(setChildren(x, gList(nullGrob())))
  }
  rev_t <- current_reveal()
  if (!is.null(rev_t) && rev_t <= 0) {
    return(setChildren(x, gList(nullGrob())))
  }

  # Convert npc -> inches
  xi   <- as.numeric(convertX(unit(x$x, "npc"), "inches"))
  yi   <- rep_len(as.numeric(convertY(unit(x$y, "npc"), "inches")), n)

  r <- point_radius(x$size, n)
  rough <- rep_len(as.numeric(x$roughness %||% 0.5), n)
  rough[!is.finite(rough)] <- 1
  rough <- pmax(rough, 0)  # per-point (mappable)
  seeds <- seed_offset(x$seed, seq_len(n) * 53L)

  ok    <- is.finite(xi) & is.finite(yi) & is.finite(r)
  shape <- rep_len(x$shape %||% 1, n)
  code  <- glyph_code(shape)
  idx   <- which(ok & !is.na(code))
  # Each child keeps, in `owner`, the point every vertex (or symbol) belongs
  # to, so an interactive layer can give each point its own tooltip.
  children <- list()

  if (length(idx)) {
    g <- rough_glyphs(xi[idx], yi[idx], r[idx], code[idx], roughness = rough[idx],
                      n_passes = x$n_passes, seed = seeds[idx])
    point <- idx[g$glyph]  # the point each stroke belongs to

    # What fills each point: its stroke colour (15-20), `fill` (21-25), or none.
    col  <- rep_len(x$gp$col %||% grid::get.gpar("col")$col, n)
    with <- glyph_fill_with(code)
    paint <- rep(NA_character_, n)
    paint[which(with == "colour")] <- col[which(with == "colour")]
    fill <- rep_len(x$fill %||% NA, n)
    paint[which(with == "fill")] <- fill[which(with == "fill")]
    painted <- intersect(idx, which(!is.na(paint)))

    if (length(painted) == 0L) {
      # Nothing filled: every point's passes in one polyline grob, point by
      # point so overlapping points stack in data order; each stroke takes its
      # point's colour/lwd.
      if (is.null(rev_t)) {
        children[[1L]] <- polylineGrob(
          x  = unit(g$x, "inches"), y = unit(g$y, "inches"), id = g$id,
          gp = row_gpar(x$gp, point)
        )
        children[[1L]]$owner <- point[g$id]
      } else {
        rf <- reveal_flat_strokes(g$x, g$y, g$id, rev_t)
        if (length(rf$x) > 0L) {
          children[[1L]] <- polylineGrob(
            x  = unit(rf$x, "inches"), y = unit(rf$y, "inches"),
            id = match(rf$id, rf$kept_ids),
            gp = row_gpar(x$gp, point[rf$kept_ids])
          )
          children[[1L]]$owner <- point[rf$id]
        }
      }
    } else {
      pg <- filled_point_grob(x, g, point, painted, paint, xi, yi,
                              r, rough, seeds, code, rev_t = rev_t)
      if (!is.null(pg)) children[[1L]] <- pg
    }
  }

  # Characters and other pch codes: drawn as is, like geom_point().
  other <- which(ok & is.na(code) & !is.na(shape))
  if (!is.null(rev_t) && length(other)) {
    k_other <- as.integer(ceiling(rev_t * length(other)))
    other   <- other[seq_len(min(length(other), max(0L, k_other)))]
  }
  if (length(other)) {
    gp <- unclass(row_gpar(x$gp, other))
    gp$fontsize <- rep_len(as.numeric(x$size), n)[other] * ggplot2::.pt
    gp$fill <- rep_len(x$fill %||% NA, n)[other]
    children[[length(children) + 1L]] <- grid::pointsGrob(
      x = unit(xi[other], "inches"), y = unit(yi[other], "inches"),
      pch = shape[other], gp = do.call(gpar, gp)
    )
    children[[length(children)]]$owner <- other
  }

  if (length(children) == 0L) children <- list(nullGrob())
  setChildren(x, do.call(gList, children))
}

#' Point radii in inches, from ggplot2 sizes in mm
#'
#' 1 mm is about 0.0394 inches, so the default size 1.5 is a radius of about
#' 0.03 inches; a size shorter than `n` repeats its last value.
#' @noRd
point_radius <- function(size, n) {
  r <- as.numeric(size) * 0.0394 / 2
  if (length(r)) pmax(r[pmin(seq_len(n), length(r))], 0.002) else rep(0.002, n)
}

#' Glyph codes for point shapes
#'
#' @param shape Shapes as numbers (or numeric strings) or single characters.
#' @return Integer codes 0-25 where `shape` is one, `NA` otherwise.
#' @noRd
glyph_code <- function(shape) {
  num  <- suppressWarnings(as.numeric(shape))
  code <- as.integer(round(num))
  code[is.na(num) | num != code | code < 0L | code > 25L] <- NA_integer_
  code
}

#' A gpar's values for the given rows
#'
#' Picks row `rows[i]` of every per-row component (recycled), keeping scalars,
#' so one grob with `id`s can draw many shapes in their own colours.
#' @noRd
row_gpar <- function(gp, rows) {
  parts <- unclass(gp)
  if (length(parts) == 0L) return(gp)
  parts <- lapply(parts, function(v) {
    if (length(v) > 1L) v[((rows - 1L) %% length(v)) + 1L] else v
  })
  do.call(grid::gpar, parts)
}

#' Points with filled shapes, as one polygon grob in data order
#'
#' grid draws a polygon grob's polygons one after another, each filled then
#' stroked, so one grob can lay down each point's fill and then its outline
#' before the next point, and overlapping points stack exactly as
#' `geom_point()` stacks them. Open strokes (lines, hatching) are walked out
#' and back, so closing them as polygons adds nothing.
#' @noRd
filled_point_grob <- function(x, g, point, painted, paint, xi, yi, r, rough,
                              seeds, code, rev_t = NULL) {
  n_pts  <- length(xi)
  styles <- rep_len(as.character(x$fill_style %||% "solid"), n_pts)
  styles[is.na(styles)] <- "solid"
  for (s in unique(styles[painted])) {
    check_point_fill_style(s, arg = "fill_style", call = NULL)
  }
  painted_solid <- painted[styles[painted] == "solid"]
  painted_hatch <- painted[styles[painted] != "solid"]

  ph <- if (!is.null(rev_t)) reveal_phases(rev_t) else NULL

  # Outline strokes (optionally revealed by ph$outline).
  if (is.null(ph)) {
    ox     <- g$x
    oy     <- g$y
    oid    <- g$id
    o_pt   <- point
    o_kind <- g$kind
    n_out  <- length(g$glyph)
  } else {
    rf     <- reveal_flat_strokes(g$x, g$y, g$id, ph$outline)
    ox     <- rf$x
    oy     <- rf$y
    oid    <- match(rf$id, rf$kept_ids)
    o_pt   <- point[rf$kept_ids]
    o_kind <- g$kind[rf$kept_ids]
    n_out  <- length(rf$kept_ids)
  }

  # Fill items: solid boundaries and/or hatched strokes, optionally revealed.
  fx    <- numeric(0)
  fy    <- numeric(0)
  fitem <- integer(0)
  fpt   <- integer(0)
  fkind <- character(0)
  fcol  <- character(0)

  if (is.null(ph) || ph$fill > 0) {
    if (length(painted_solid) > 0L) {
      bound <- which(g$stroke == 1L & g$pass == 1L & point %in% painted_solid)
      if (length(bound) > 0L) {
        if (is.null(ph)) {
          rows  <- which(g$id %in% bound)
          fx    <- c(fx, g$x[rows])
          fy    <- c(fy, g$y[rows])
          fitem <- c(fitem, match(g$id[rows], bound))
          fpt   <- c(fpt, point[bound])
          fkind <- c(fkind, rep("solid", length(bound)))
          fcol  <- c(fcol, paint[point[bound]])
        } else {
          nb      <- length(bound)
          local_f <- pmin(1, pmax(0, ph$fill * nb - (seq_len(nb) - 1L)))
          kb      <- which(local_f > 0)
          if (length(kb) > 0L) {
            b_keep <- bound[kb]
            rows   <- which(g$id %in% b_keep)
            cols_b <- vapply(seq_along(kb), function(ii) {
              col_i <- paint[point[b_keep[ii]]]
              if (local_f[kb[ii]] < 1) mul_alpha(col_i, local_f[kb[ii]]) else col_i
            }, character(1L))
            fx    <- c(fx, g$x[rows])
            fy    <- c(fy, g$y[rows])
            fitem <- c(fitem, match(g$id[rows], b_keep))
            fpt   <- c(fpt, point[b_keep])
            fkind <- c(fkind, rep("solid", length(b_keep)))
            fcol  <- c(fcol, cols_b)
          }
        }
      }
    }

    if (length(painted_hatch) > 0L) {
      hf <- hatched_point_fills(x, painted_hatch, styles, xi, yi, r, rough,
                                seeds, code)
      if (length(hf$x) > 0L) {
        if (is.null(ph)) {
          hx    <- hf$x
          hy    <- hf$y
          hitem <- hf$item
          hpt   <- hf$point
          hkind <- hf$kind
        } else {
          rh    <- reveal_flat_strokes(hf$x, hf$y, hf$item, ph$fill)
          hx    <- rh$x
          hy    <- rh$y
          hitem <- match(rh$id, rh$kept_ids)
          hpt   <- hf$point[rh$kept_ids]
          hkind <- hf$kind[rh$kept_ids]
        }
        if (length(hx) > 0L) {
          off   <- length(fpt)
          fx    <- c(fx, hx)
          fy    <- c(fy, hy)
          fitem <- c(fitem, off + hitem)
          fpt   <- c(fpt, hpt)
          fkind <- c(fkind, hkind)
          fcol  <- c(fcol, paint[hpt])
        }
      }
    }
  }

  if (length(ox) == 0L && length(fx) == 0L) return(NULL)

  vx         <- c(ox, fx)
  vy         <- c(oy, fy)
  item       <- c(oid, n_out + fitem)
  owner      <- c(o_pt, fpt)
  kind       <- c(o_kind, fkind)
  fill_paint <- c(rep(NA_character_, n_out), fcol)

  # Walk every stroked path (open lines, hatching, and run-on rings/circles)
  # out and back so polygonGrob() never closes them with a straight chord.
  open  <- kind != "solid"

  # Walk open strokes back to their start.
  back <- which(open[item])
  if (length(back)) {
    back <- back[order(item[back], -back, method = "radix")]
    back <- back[duplicated(item[back])]  # each one's far end is its turn
    vx <- c(vx, vx[back]); vy <- c(vy, vy[back]); item <- c(item, item[back])
  }

  # Point by point: its fill under its outline.
  under <- kind %in% c("solid", "hatch")
  o     <- order(owner, !under, seq_along(owner), method = "radix")
  rank  <- integer(length(o))
  rank[o] <- seq_along(o)
  id    <- rank[item]
  ov    <- order(id, method = "radix")

  kind <- kind[o]
  pt   <- owner[o]
  fp   <- fill_paint[o]
  gp   <- unclass(row_gpar(x$gp, pt))
  stroke_col <- rep_len(x$gp$col %||% grid::get.gpar("col")$col, length(xi))[pt]
  stroke_lwd <- rep_len(x$gp$lwd %||% grid::get.gpar("lwd")$lwd, length(xi))[pt]
  gp$col  <- ifelse(kind == "solid", NA,
                    ifelse(kind == "hatch", fp, stroke_col))
  gp$fill <- ifelse(kind == "solid", fp, NA)
  gp$lwd  <- ifelse(kind == "hatch", (x$fill_weight %||% 0.5) * ggplot2::.pt,
                    stroke_lwd)
  # A mitre join would spike where an open stroke turns back on itself.
  gp$linejoin <- "round"
  out <- polygonGrob(
    x = unit(vx[ov], "inches"), y = unit(vy[ov], "inches"), id = id[ov],
    gp = do.call(gpar, gp)
  )
  out$owner <- pt[id[ov]]  # the point each vertex belongs to
  out
}

#' The hatching strokes inside the painted points (a non-solid fill_style)
#' @return `list(x, y, item, point, kind)`: stroke vertices, their stroke
#'   number, and each stroke's point and kind (`"hatch"`).
#' @noRd
hatched_point_fills <- function(x, painted, styles, xi, yi, r, rough, seeds,
                                code) {
  # Every glyph's boundary and gap up front, so the stroke governor can thin
  # each fill style's hatching evenly.
  bound <- lapply(painted, function(i) glyph_boundary(code[i], xi[i], yi[i], r[i]))
  gaps  <- vapply(bound, function(b) resolve_hachure_gap(x$hachure_gap, b$x, b$y),
                  numeric(1L))
  p_styles <- styles[painted]
  for (st in unique(p_styles)) {
    use <- which(p_styles == st)
    gaps[use] <- govern_fill_gaps(
      lapply(bound[use], list), gaps[use],
      x$hachure_angle %||% 45, st
    )
  }
  segs <- lapply(seq_along(painted), function(j) {
    i <- painted[j]
    b <- bound[[j]]
    fill_rough <- if (is.null(x$fill_roughness)) rough[i] * 0.5
                  else rep_len(as.numeric(x$fill_roughness), length(xi))[i]
    if (!is.finite(fill_rough)) fill_rough <- rough[i] * 0.5
    fill_base  <- if (is.null(x$fill_seed)) seeds[i]
                  else seed_offset(resolve_seed(x$fill_seed), i * 53L)
    sketch_fill(
      b$x, b$y,
      fill_style    = p_styles[j],
      hachure_gap   = gaps[[j]],
      hachure_angle = x$hachure_angle %||% 45,
      roughness     = fill_rough,
      bowing        = 0,
      seed          = seed_offset(fill_base, 1000L)
    )
  })
  per  <- lengths(segs)
  segs <- unlist(segs, recursive = FALSE)
  nr   <- vapply(segs, nrow, integer(1L))
  list(
    x = unlist(lapply(segs, function(s) s[, "x"]), use.names = FALSE),
    y = unlist(lapply(segs, function(s) s[, "y"]), use.names = FALSE),
    item = rep(seq_along(segs), nr),
    point = rep(painted, per),
    kind = rep("hatch", length(segs))
  )
}

# ---- GeomSketchPoint --------------------------------------------------------

#' @rdname geom_sketch_point
#' @export
GeomSketchPoint <- ggplot2::ggproto(
  "GeomSketchPoint", ggplot2::Geom,

  required_aes = c("x", "y"),

  # A missing size or shape drops the point (with ggplot2's warning), as in
  # geom_point().
  non_missing_aes = c("size", "shape"),

  # Shape 1 (open circle) is the sketch point as it has always been drawn.
  default_aes = ggplot2::aes(
    colour     = "black",
    size       = 1.5,
    fill       = NA,
    alpha      = NA,
    shape      = 1,
    stroke     = 0.5,
    roughness  = 0.5,
    fill_style = "solid"
  ),

  # roughness and fill_style are aesthetics here (mappable per point);
  # n_passes/seed stay layer params. bowing is accepted but unused.
  parameters = function(self, extra = FALSE) {
    c("bowing", "n_passes", "seed", "hachure_angle",
      "hachure_gap", "fill_weight", "fill_roughness", "fill_seed", "na.rm")
  },

  draw_key = draw_key_sketch_point,

  draw_panel = function(self, data, panel_params, coord,
                        bowing = 1, n_passes = 2L, seed = NULL,
                        fill_style = "solid", hachure_angle = 45,
                        hachure_gap = NULL, fill_weight = 0.5,
                        fill_roughness = NULL, fill_seed = NULL, ...) {
    if (nrow(data) == 0L) return(nullGrob())

    coords <- coord$transform(data, panel_params)
    fs     <- rep_len(resolve_row_fill_style(coords$fill_style, fill_style),
                      nrow(coords))
    for (s in unique(fs)) check_point_fill_style(s, arg = "fill_style", call = NULL)
    fs_arg <- if (length(unique(fs)) == 1L) fs[1L] else fs

    grob <- sketch_point_grob(
      x              = coords$x,
      y              = coords$y,
      size           = coords$size,
      roughness      = coords$roughness,
      n_passes       = max(1L, as.integer(n_passes)),
      seed           = resolve_seed(seed),
      shape          = point_shape(coords$shape),
      fill           = scales::alpha(coords$fill, coords$alpha),
      fill_style     = fs_arg,
      hachure_angle  = hachure_angle,
      hachure_gap    = hachure_gap,
      fill_weight    = fill_weight,
      fill_roughness = fill_roughness,
      fill_seed      = fill_seed,
      gp             = gpar(
        col = scales::alpha(coords$colour, coords$alpha),
        lwd = coords$stroke * ggplot2::.pt,
        lineend = "round"
      )
    )
    if (inherits(self, "GeomSketchPointInteractive") &&
        !exists("draw_panel", envir = self, inherits = FALSE)) {
      grob <- tag_interactive(grob, data)
    }
    grob
  }
)

#' Point shapes as numbers: names ("circle filled") become their codes
#' @noRd
point_shape <- function(shape) {
  if (is.null(shape)) return(1)
  if (!is.character(shape)) return(shape)
  ok <- !is.na(shape)
  if (!any(ok)) return(rep(NA_integer_, length(shape)))
  translated <- ggplot2::translate_shape_string(shape[ok])
  out <- rep(if (is.character(translated)) NA_character_ else NA_real_,
             length(shape))
  out[ok] <- translated
  out
}

#' Sketchy point geom
#'
#' Draws points as small roughened glyphs, giving each a hand-drawn feel.
#' Equivalent to `geom_point()` with a sketch aesthetic.
#'
#' Unlike the other geoms, `roughness` is a *mappable aesthetic* here: set it to a
#' constant (`geom_sketch_point(roughness = 2)`) so every point wobbles the same
#' amount, or map it to a variable (`aes(roughness = z)`) so each point wobbles
#' more or less. A mapped variable is rescaled to a legible roughness band by
#' [scale_roughness_continuous()] (the default range is `c(0.01, 0.75)`), exactly
#' as `scale_size()` rescales to a size range. Wrap values in [base::I()] to use
#' them as raw roughness instead.
#'
#' @section Shapes:
#' `shape` takes ggplot2's point shapes 0-25, by number or by name (`"square"`,
#' `"triangle filled"`, ...), each drawn as a hand-drawn glyph at the size R
#' draws it. The default, shape 1, is an open circle. The solid shapes 15-20
#' are filled with the point's `colour` and shapes 21-25 with its `fill`, so
#' mapping a variable to `shape` gives filled glyphs, as in `geom_point()`; use
#' `scale_shape(solid = FALSE)` for open ones. Filled points are drawn one at a
#' time, fill then outline, so overlapping points stack in data order. Any other
#' shape (a single character, say) is drawn as an ordinary point.
#'
#' @inheritParams geom_sketch_path
#' @param mapping Set of aesthetic mappings. Supports `x`, `y`, `colour`,
#'   `fill`, `fill_style`, `shape`, `size`, `stroke`, `alpha`, and `roughness`.
#' @param fill_style How the inside of a filled shape is drawn: any style in
#'   [sketch_fill_styles()] except `"watercolor"` (watercolour washes are not
#'   supported for points). `NULL` (default) uses `default_aes` (`"solid"`), or
#'   map it per point with `aes(fill_style = )` and
#'   [scale_fill_style_discrete()]. Hatched styles read best on larger points.
#' @param hachure_angle,hachure_gap,fill_weight,fill_roughness,fill_seed Fill
#'   settings for the hatched styles, as in [geom_sketch_polygon()].
#'   `hachure_gap` is in inches; `NULL` picks it from each point's size.
#' @return A `ggplot2` layer (a `LayerInstance` object) that can be added to a
#'   plot with `+`.
#' @family sketch-geoms
#' @seealso [scale_roughness_continuous()] to control how a mapped variable is
#'   turned into roughness.
#' @export
#' @examples
#' library(ggplot2)
#' ggplot(mtcars, aes(wt, mpg)) +
#'   geom_sketch_point(roughness = 0.5, seed = 1L)
#'
#' # A constant sets how wobbly every point is.
#' ggplot(mtcars, aes(wt, mpg)) +
#'   geom_sketch_point(roughness = 0, size = 3, seed = 1L)    # clean circles
#' ggplot(mtcars, aes(wt, mpg)) +
#'   geom_sketch_point(roughness = 1.5, size = 3, seed = 1L)  # very sketchy
#'
#' # Map roughness to a variable: rescaled to c(0.01, 0.75) by default.
#' ggplot(mtcars, aes(wt, mpg, roughness = hp)) +
#'   geom_sketch_point(size = 3, seed = 1L)
#'
#' # Shapes: map a variable, or fill shapes 21-25.
#' ggplot(mtcars, aes(wt, mpg, shape = factor(cyl))) +
#'   geom_sketch_point(size = 3, seed = 1L)
#' ggplot(mtcars, aes(wt, mpg, fill = factor(gear))) +
#'   geom_sketch_point(shape = 21, size = 4, seed = 1L)
#'
#' # Hatch big filled points instead of painting them.
#' ggplot(mtcars, aes(wt, mpg)) +
#'   geom_sketch_point(shape = 22, fill = "steelblue", size = 7,
#'                     fill_style = "hachure", seed = 1L)
geom_sketch_point <- function(mapping        = NULL,
                               data           = NULL,
                               stat           = "identity",
                               position       = "identity",
                               ...,
                               roughness      = NULL,
                               bowing         = NULL,
                               n_passes       = 2L,
                               seed           = NULL,
                               fill_style     = NULL,
                               hachure_angle  = 45,
                               hachure_gap    = NULL,
                               fill_weight    = 0.5,
                               fill_roughness = NULL,
                               fill_seed      = NULL,
                               na.rm          = FALSE,
                               show.legend    = NA,
                               inherit.aes    = TRUE) {
  if (!is.null(fill_style)) check_point_fill_style(fill_style)
  # `roughness` and `fill_style` are mappable aesthetics here: push as constants
  # only when supplied so aes(...) mappings or default_aes are not overridden.
  params <- list(n_passes = as.integer(n_passes), seed = seed,
                 hachure_angle = hachure_angle,
                 hachure_gap = hachure_gap, fill_weight = fill_weight,
                 fill_roughness = fill_roughness, fill_seed = fill_seed,
                 na.rm = na.rm, ...)
  if (!is.null(roughness))  params$roughness  <- roughness
  if (!is.null(bowing))     params$bowing     <- bowing
  if (!is.null(fill_style)) params$fill_style <- fill_style
  ggplot2::layer(
    data        = data,
    mapping     = mapping,
    stat        = stat,
    geom        = GeomSketchPoint,
    position    = position,
    show.legend = show.legend,
    inherit.aes = inherit.aes,
    params      = params
  )
}

#' A point's fill_style: any fill style but watercolour
#' @noRd
check_point_fill_style <- function(x, arg = rlang::caller_arg(x),
                                   call = rlang::caller_env()) {
  check_fill_style(x, arg = arg, call = call)
  if (identical(x, "watercolor")) {
    cli::cli_abort(
      "{.arg {arg}} can't be {.val watercolor} for points.",
      call = call
    )
  }
  invisible(x)
}
