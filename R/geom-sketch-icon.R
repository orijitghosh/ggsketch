# Layer 3 - geom_sketch_icon() (v2.1)
# Each observation is a hand-drawn icon (see core-icon.R) rendered in
# makeContent(). The pictogram waffle draws its cells with the same grob.

# ---- SketchIconGrob ---------------------------------------------------------

#' Create a sketchy icon grob
#'
#' Each icon is drawn as two paths of one path grob, its fill then its
#' strokes, so overlapping icons stack in data order. Strokes are walked out
#' and back, so as parts of a filled path they add no area.
#'
#' @param x,y npc coordinates of the icons' centres.
#' @param icon Icon names (checked by the caller).
#' @param size The side of each icon's box in inches; ignored when `box` is
#'   given.
#' @param box `NULL`, or `list(w, h)`: each icon's cell in npc; the icon fills
#'   the cell's shorter side.
#' @param angle Turns in degrees, counter-clockwise.
#' @param roughness,n_passes,seed Sketch parameters (`roughness` per icon).
#' @param seed_index Which seed stream each icon takes; icons that share one
#'   are drawn alike (the pieces of a split waffle cell).
#' @param part_from,part_to `NULL`, or the share of each icon's width to draw,
#'   from its left edge (0) to its right (1).
#' @param paint Each icon's fill colour (alpha applied), `NA` for none.
#' @param fill_style The fill style.
#' @param hachure_angle,hachure_gap,fill_weight,fill_roughness,fill_seed Fill
#'   parameters, as for points (`hachure_gap` in inches; `NULL` picks it from
#'   each icon's size).
#' @param gp `gpar()` for the outlines: `col` and `lwd`, one per icon.
#' @noRd
sketch_icon_grob <- function(x, y, icon,
                             size           = 6 / 25.4,
                             box            = NULL,
                             angle          = 0,
                             roughness      = 1,
                             n_passes       = 2L,
                             seed           = NULL,
                             seed_index     = seq_along(x),
                             part_from      = NULL,
                             part_to        = NULL,
                             paint          = NA,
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
    x = x, y = y, icon = icon, size = size, box = box, angle = angle,
    roughness = roughness, n_passes = as.integer(n_passes), seed = seed,
    seed_index = seed_index, part_from = part_from, part_to = part_to,
    paint = paint, fill_style = fill_style, hachure_angle = hachure_angle,
    hachure_gap = hachure_gap, fill_weight = fill_weight,
    fill_roughness = fill_roughness, fill_seed = fill_seed,
    gp = gp, name = name, vp = vp,
    cl = "SketchIconGrob"
  )
}

#' @method makeContent SketchIconGrob
#' @export
makeContent.SketchIconGrob <- function(x) {
  n <- length(x$x)
  if (n == 0L || is.na(x$n_passes) || x$n_passes < 1L) {
    return(setChildren(x, gList(nullGrob())))
  }
  rev_t <- current_reveal()
  if (!is.null(rev_t) && rev_t <= 0) {
    return(setChildren(x, gList(nullGrob())))
  }
  xi <- as.numeric(convertX(unit(x$x, "npc"), "inches"))
  yi <- rep_len(as.numeric(convertY(unit(x$y, "npc"), "inches")), n)
  side <- if (is.null(x$box)) {
    rep_len(as.numeric(x$size), n)
  } else {
    pmin(as.numeric(convertWidth(unit(rep_len(x$box$w, n), "npc"), "inches")),
         as.numeric(convertHeight(unit(rep_len(x$box$h, n), "npc"), "inches")))
  }
  icon <- rep_len(as.character(x$icon), n)
  ok <- which(is.finite(xi) & is.finite(yi) & is.finite(side) & side > 0 &
                !is.na(icon))
  if (length(ok) == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }

  rough <- rep_len(as.numeric(x$roughness %||% 1), n)
  rough[!is.finite(rough)] <- 1
  rough <- pmax(rough, 0)
  angle <- rep_len(as.numeric(x$angle %||% 0), n)
  angle[!is.finite(angle)] <- 0
  seed_idx <- rep_len(x$seed_index, n)
  seeds <- seed_offset(x$seed, seed_idx * 53L)
  g <- rough_icons(xi[ok], yi[ok], side[ok], icon[ok],
                   angle = angle[ok],
                   roughness = rough[ok], n_passes = x$n_passes,
                   seed = seeds[ok])
  m <- length(ok)
  stroke_of <- function(v, id) {
    split(seq_along(v), factor(id, levels = seq_along(g$item)))
  }
  passes  <- split(seq_along(g$x), g$id)          # vertices of each pass
  by_icon <- split(seq_along(g$stroke), factor(g$item[g$stroke],
                                               levels = seq_len(m)))
  plain   <- stroke_of(g$plain$x, g$plain$id)     # each stroke, unroughened
  bound   <- stroke_of(g$bound$x, g$bound$id)     # each fill ring's pass 1
  strokes <- split(seq_along(g$item), factor(g$item, levels = seq_len(m)))

  # Where to cut: a share of each icon's drawn width, from its left edge.
  from <- rep_len(as.numeric(x$part_from %||% 0), n)[ok]
  to   <- rep_len(as.numeric(x$part_to %||% 1), n)[ok]
  from[!is.finite(from)] <- 0
  to[!is.finite(to)] <- 1
  cut  <- from > 0 | to < 1
  ink  <- lapply(strokes, function(s) {
    v <- unlist(plain[s], use.names = FALSE)
    c(range(g$plain$x[v]), range(g$plain$y[v]))
  })
  lo <- vapply(seq_len(m), function(j) {
    if (from[j] > 0) ink[[j]][1L] + from[j] * diff(ink[[j]][1:2]) else -Inf
  }, numeric(1L))
  hi <- vapply(seq_len(m), function(j) {
    if (to[j] < 1) ink[[j]][1L] + to[j] * diff(ink[[j]][1:2]) else Inf
  }, numeric(1L))

  # Fill rings, unroughened, for the hatched and watercolour fills.
  rings <- lapply(seq_len(m), function(j) {
    s <- strokes[[j]][g$kind[strokes[[j]]] == "fill"]
    r <- lapply(s, function(k) {
      v <- plain[[k]]
      ring <- list(x = g$plain$x[v], y = g$plain$y[v])
      if (cut[j]) clip_ring_x(ring$x, ring$y, lo[j], hi[j]) else ring
    })
    Filter(Negate(is.null), r)
  })

  row      <- ok
  col      <- rep_len(x$gp$col %||% grid::get.gpar("col")$col, n)
  lwd      <- rep_len(x$gp$lwd %||% grid::get.gpar("lwd")$lwd, n)
  paint    <- rep_len(x$paint %||% NA, n)
  styles   <- rep_len(as.character(x$fill_style %||% "solid"), n)
  styles[is.na(styles)] <- "solid"
  for (st in unique(styles)) check_fill_style(st, arg = "fill_style", call = NULL)
  styles_m <- styles[row]
  is_hatch <- !styles_m %in% c("solid", "watercolor")
  painted  <- !is.na(paint[row])

  gaps <- rep(NA_real_, m)
  if (any(is_hatch & painted)) {
    for (j in which(is_hatch & painted)) {
      r <- rings[[j]]
      if (length(r)) {
        gaps[j] <- resolve_hachure_gap(
          x$hachure_gap,
          unlist(lapply(r, `[[`, "x")),
          unlist(lapply(r, `[[`, "y"))
        )
      }
    }
    for (st in unique(styles_m[is_hatch & painted])) {
      use <- which(painted & styles_m == st & !is.na(gaps))
      if (length(use)) {
        gaps[use] <- govern_fill_gaps(
          rings[use], gaps[use],
          x$hachure_angle %||% 45, st, multi = TRUE
        )
      }
    }
  }

  # Optional progressive reveal (zero overhead when rev_t is NULL).
  rev_x <- g$x
  rev_y <- g$y
  rev_passes <- passes
  rev_kept   <- NULL
  fill_t     <- 1
  painted_pos <- cumsum(painted)
  n_painted   <- sum(painted)
  if (!is.null(rev_t)) {
    if (n_painted > 0L) {
      ph        <- reveal_phases(rev_t)
      outline_t <- ph$outline
      fill_t    <- ph$fill
    } else {
      outline_t <- rev_t
      fill_t    <- 0
    }
    rf <- reveal_flat_strokes(g$x, g$y, g$id, outline_t)
    rev_x      <- rf$x
    rev_y      <- rf$y
    rev_kept   <- rf$kept_ids
    rev_passes <- if (length(rf$x) > 0L) {
      split(seq_along(rf$x), factor(rf$id, levels = rf$kept_ids))
    } else {
      list()
    }
  }

  walk <- function(px, py) {
    list(x = c(px, rev(px)[-1L]), y = c(py, rev(py)[-1L]))
  }
  stroke_pieces <- function(ids, j) {
    if (!is.null(rev_kept)) {
      ids <- ids[ids %in% rev_kept]
      if (!length(ids)) return(list())
      unlist(lapply(ids, function(p) {
        v <- rev_passes[[match(p, rev_kept)]]
        if (!cut[j]) return(list(walk(rev_x[v], rev_y[v])))
        lapply(clip_path_x(rev_x[v], rev_y[v], lo[j], hi[j]),
               function(mm) walk(mm[, "x"], mm[, "y"]))
      }), recursive = FALSE)
    } else {
      unlist(lapply(ids, function(p) {
        v <- passes[[p]]
        if (!cut[j]) return(list(walk(g$x[v], g$y[v])))
        lapply(clip_path_x(g$x[v], g$y[v], lo[j], hi[j]),
               function(mm) walk(mm[, "x"], mm[, "y"]))
      }), recursive = FALSE)
    }
  }
  # A path with neither fill nor colour draws nothing, and is left out.
  path <- function(subs, fill, col, lwd, owner) {
    if (!length(subs) || (is.na(fill) && is.na(col))) return(NULL)
    list(subs = subs, fill = as.character(fill), col = as.character(col),
         lwd = lwd, owner = owner)
  }

  paths <- lapply(seq_len(m), function(j) {
    i  <- row[j]
    sp <- by_icon[[j]]
    st <- styles_m[j]
    fill_base <- if (is.null(x$fill_seed)) seeds[i]
                 else seed_offset(resolve_seed(x$fill_seed), seed_idx[i] * 53L)
    out <- list()
    local_f <- if (is.null(rev_t)) {
      1
    } else if (!painted[j] || n_painted == 0L) {
      0
    } else {
      min(1, max(0, fill_t * n_painted - (painted_pos[j] - 1L)))
    }
    if (painted[j] && local_f > 0 && st == "solid") {
      s <- strokes[[j]][g$kind[strokes[[j]]] == "fill"]
      subs <- lapply(s, function(k) {
        v <- bound[[k]]
        if (!cut[j]) return(list(x = g$bound$x[v], y = g$bound$y[v]))
        clip_ring_x(g$bound$x[v], g$bound$y[v], lo[j], hi[j])
      })
      fill_col <- if (local_f < 1) mul_alpha(paint[i], local_f) else paint[i]
      out <- c(out, list(path(Filter(Negate(is.null), subs), fill_col, NA,
                              lwd[i], i)))
    } else if (painted[j] && local_f > 0 && st == "watercolor" && length(rings[[j]])) {
      wash <- watercolor_wash_multi(
        rings[[j]], granulation = 0,
        grain = current_wash_grain(),
        seed = seed_offset(fill_base, 1000L)
      )
      rgba <- grDevices::col2rgb(paint[i], alpha = TRUE)
      wash_col <- scales::alpha(paint[i], (rgba[4L, 1L] / 255) * 0.13)
      washes <- wash$washes
      if (local_f < 1 && length(washes) > 0L) {
        k_w <- max(1L, as.integer(ceiling(local_f * length(washes))))
        washes <- washes[seq_len(min(length(washes), k_w))]
      }
      for (layer in washes) {
        subs <- lapply(layer, function(mm) {
          if (cut[j]) clip_ring_x(mm[, "x"], mm[, "y"], lo[j], hi[j])
          else list(x = mm[, "x"], y = mm[, "y"])
        })
        subs <- Filter(Negate(is.null), subs)
        out <- c(out, list(path(subs, wash_col, NA, lwd[i], i)))
      }
    } else if (painted[j] && local_f > 0 && is_hatch[j] && !is.na(gaps[j])) {
      fill_rough <- if (is.null(x$fill_roughness)) rough[i] * 0.5
                    else rep_len(as.numeric(x$fill_roughness), n)[i]
      if (!is.finite(fill_rough)) fill_rough <- rough[i] * 0.5
      segs <- sketch_fill_multi(
        rings[[j]], fill_style = st, hachure_gap = gaps[j],
        hachure_angle = x$hachure_angle %||% 45,
        fill_weight = x$fill_weight %||% 0.5, roughness = fill_rough,
        bowing = 0, seed = seed_offset(fill_base, 1000L)
      )
      if (local_f < 1) segs <- reveal_strokes(segs, local_f)
      subs <- lapply(segs, function(mm) walk(mm[, "x"], mm[, "y"]))
      out <- c(out, list(path(subs, NA, paint[i],
                              (x$fill_weight %||% 0.5) * ggplot2::.pt, i)))
    }
    out <- c(out, list(path(stroke_pieces(sp, j), NA, col[i], lwd[i], i)))
    Filter(Negate(is.null), out)
  })
  paths <- unlist(paths, recursive = FALSE)

  children <- list()
  if (length(paths)) {
    subs  <- unlist(lapply(paths, `[[`, "subs"), recursive = FALSE)
    nv    <- lengths(lapply(subs, `[[`, "x"))
    per   <- lengths(lapply(paths, `[[`, "subs"))
    pid   <- rep(seq_along(paths), per)
    owner <- vapply(paths, `[[`, integer(1L), "owner")
    pick  <- function(f, type) vapply(paths, `[[`, type, f)
    out <- pathGrob(
      x = unit(unlist(lapply(subs, `[[`, "x")), "inches"),
      y = unit(unlist(lapply(subs, `[[`, "y")), "inches"),
      id = rep(seq_along(subs), nv), pathId = rep(pid, nv),
      rule = "evenodd",
      gp = gpar(fill = pick("fill", NA_character_),
                col = pick("col", NA_character_),
                lwd = pick("lwd", numeric(1L)),
                linejoin = "round", lineend = "round")
    )
    out$owner <- rep(owner[pid], nv)  # the icon each vertex belongs to
    children[[1L]] <- out
  }
  if (length(children) == 0L) children <- list(nullGrob())

  # The part of its box each icon draws in, for the hover areas of an
  # interactive layer.
  x$drawn <- list(
    row = row,
    x0 = pmax(vapply(ink, `[`, numeric(1L), 1L), lo),
    x1 = pmin(vapply(ink, `[`, numeric(1L), 2L), hi),
    y0 = vapply(ink, `[`, numeric(1L), 3L),
    y1 = vapply(ink, `[`, numeric(1L), 4L)
  )
  setChildren(x, do.call(gList, children))
}

#' The grob for a panel of icons, from transformed layer data
#'
#' Shared by geom_sketch_icon() and the pictogram waffle.
#' @param coords Transformed layer data (npc).
#' @param size Box sides in inches, or `NULL` with `box`.
#' @noRd
icon_panel_grob <- function(coords, filled, n_passes, seed, fill_style,
                            hachure_angle, hachure_gap, fill_weight,
                            fill_roughness, fill_seed, size = NULL,
                            box = NULL, seed_index = seq_len(nrow(coords))) {
  check_icon_names(coords$icon, call = NULL)
  fill  <- coords[["fill"]] %||% rep(NA, nrow(coords))
  paint <- ifelse(is.na(fill), if (isTRUE(filled)) coords$colour else NA, fill)
  sketch_icon_grob(
    x = coords$x, y = coords$y, icon = coords$icon,
    size = size, box = box, angle = coords$angle %||% 0,
    roughness = coords$roughness %||% 1,
    n_passes = max(1L, as.integer(n_passes)), seed = resolve_seed(seed),
    seed_index = seed_index,
    part_from = coords$part_from, part_to = coords$part_to,
    paint = scales::alpha(paint, coords$alpha),
    fill_style = fill_style, hachure_angle = hachure_angle,
    hachure_gap = hachure_gap, fill_weight = fill_weight,
    fill_roughness = fill_roughness, fill_seed = fill_seed,
    gp = gpar(
      col = scales::alpha(coords$colour, coords$alpha),
      lwd = (coords$stroke %||% 0.5) * ggplot2::.pt
    )
  )
}

# ---- GeomSketchIcon ---------------------------------------------------------

#' @rdname geom_sketch_icon
#' @format NULL
#' @usage NULL
#' @export
GeomSketchIcon <- ggplot2::ggproto(
  "GeomSketchIcon", ggplot2::Geom,

  required_aes = c("x", "y"),

  # A missing icon drops the icon (with ggplot2's warning), like a missing
  # shape drops a point.
  non_missing_aes = c("icon", "size"),

  default_aes = ggplot2::aes(
    icon       = "person",
    colour     = "black",
    fill       = NA,
    alpha      = NA,
    size       = 6,
    stroke     = 0.5,
    angle      = 0,
    roughness  = 1,
    fill_style = "solid"
  ),

  draw_key = draw_key_sketch_icon,

  parameters = function(self, extra = FALSE) {
    c("filled", "n_passes", "seed", "hachure_angle", "hachure_gap",
      "fill_weight", "fill_roughness", "fill_seed", "na.rm")
  },

  draw_panel = function(data, panel_params, coord, filled = TRUE,
                        n_passes = 2L, seed = NULL, fill_style = "solid",
                        hachure_angle = 45, hachure_gap = NULL,
                        fill_weight = 0.5, fill_roughness = NULL,
                        fill_seed = NULL, na.rm = FALSE) {
    if (nrow(data) == 0L) return(nullGrob())
    coords <- coord$transform(data, panel_params)
    fs     <- rep_len(resolve_row_fill_style(coords$fill_style, fill_style),
                      nrow(coords))
    fs_arg <- if (length(unique(fs)) == 1L) fs[1L] else fs
    icon_panel_grob(
      coords, filled = filled, n_passes = n_passes, seed = seed,
      fill_style = fs_arg, hachure_angle = hachure_angle,
      hachure_gap = hachure_gap, fill_weight = fill_weight,
      fill_roughness = fill_roughness, fill_seed = fill_seed,
      size = coords$size / 25.4
    )
  }
)

# ---- geom_sketch_icon -------------------------------------------------------

#' Sketchy icons
#'
#' Draws a hand-drawn icon at each point: a person, a house, a car, a heart
#' and two dozen more ([sketch_icons()] lists them), or one of your own
#' ([register_sketch_icon()]). Map a variable to `icon` to tell groups apart
#' by picture, as `shape` does for points: [scale_icon_discrete()] picks the
#' icons, and when the values are icon names already it draws those.
#'
#' Icons are filled silhouettes in their `colour` by default. Set `fill` to
#' paint the insides in another colour, or `filled = FALSE` to draw outlines
#' only; every stroke, such as a sun's rays or a bicycle's frame, is drawn in
#' `colour`. Each icon fills a square box `size` millimetres across, turned
#' `angle` degrees counter-clockwise. Overlapping icons stack in data order,
#' each one's fill under its own outline.
#'
#' Like `geom_sketch_point()`, `roughness` is an aesthetic here: set it to a
#' constant or map it to a variable (see [scale_roughness_continuous()]).
#'
#' @inheritParams geom_sketch_point
#' @param mapping Set of aesthetic mappings. Supports `x`, `y`, `icon`,
#'   `colour`, `fill`, `fill_style`, `alpha`, `size` (the icon's box, in
#'   millimetres), `stroke` (the outline's width), `angle` and `roughness`.
#' @param filled Fill icons whose `fill` is `NA` with their `colour`? Default
#'   `TRUE`; `FALSE` draws them as outlines.
#' @param fill_style How the inside is drawn: one of [sketch_fill_styles()]
#'   (including `"watercolor"`). `NULL` (default) uses `default_aes` (`"solid"`),
#'   or map it per icon with `aes(fill_style = )` and
#'   [scale_fill_style_discrete()]. Hatched styles read best on larger icons.
#' @param hachure_angle,hachure_gap,fill_weight,fill_roughness,fill_seed Fill
#'   settings for the hatched styles, as in [geom_sketch_polygon()].
#'   `hachure_gap` is in inches; `NULL` picks it from each icon's size.
#' @return A `ggplot2` layer (a `LayerInstance` object) that can be added to a
#'   plot with `+`.
#' @family sketch-geoms
#' @seealso [sketch_icons()] for the icons, [scale_icon_discrete()] to map
#'   them, and [geom_sketch_waffle()] with `icon` for pictogram waffles.
#' @export
#' @examples
#' library(ggplot2)
#' trips <- data.frame(
#'   mode = c("car", "bus", "bike", "plane"),
#'   km   = c(42, 18, 9, 610),
#'   cost = c(12, 4, 1, 95)
#' )
#' # Values that are icon names are drawn as those icons.
#' ggplot(trips, aes(km, cost, icon = mode, colour = mode)) +
#'   geom_sketch_icon(size = 10, seed = 1L) +
#'   scale_x_log10() +
#'   theme_sketch()
#'
#' # Outlines with a hatched fill.
#' ggplot(trips, aes(mode, cost)) +
#'   geom_sketch_icon(icon = "star", size = 14, fill = "gold",
#'                    fill_style = "hachure", seed = 1L) +
#'   theme_sketch()
geom_sketch_icon <- function(mapping        = NULL,
                             data           = NULL,
                             stat           = "identity",
                             position       = "identity",
                             ...,
                             filled         = TRUE,
                             roughness      = NULL,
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
  if (!is.null(fill_style)) check_fill_style(fill_style)
  if (!is.logical(filled) || length(filled) != 1L || is.na(filled)) {
    cli::cli_abort("{.arg filled} must be {.code TRUE} or {.code FALSE}.")
  }
  dots <- list(...)
  if (!is.null(dots$icon)) check_icon_names(dots$icon)
  # `roughness` and `fill_style` are mappable aesthetics: set as constants only
  # when given, so aes(...) mappings or default_aes are not overridden.
  params <- list(filled = filled, n_passes = as.integer(n_passes),
                 seed = seed,
                 hachure_angle = hachure_angle, hachure_gap = hachure_gap,
                 fill_weight = fill_weight, fill_roughness = fill_roughness,
                 fill_seed = fill_seed, na.rm = na.rm, ...)
  if (!is.null(roughness))  params$roughness  <- roughness
  if (!is.null(fill_style)) params$fill_style <- fill_style
  ggplot2::layer(
    data        = data,
    mapping     = mapping,
    stat        = stat,
    geom        = GeomSketchIcon,
    position    = position,
    show.legend = show.legend,
    inherit.aes = inherit.aes,
    params      = params
  )
}
