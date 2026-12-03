# Layer 2 - diagram grobs: comic bubbles and box-anchored connectors (v2.2)
# All sizing, routing, roughening, and text measurement happen in device inches
# inside makeContent() so text boxes, tails, arrowheads, and wobble stay
# crisp on every panel aspect ratio.

# ---- Fill helper for a single inch-space ring -------------------------------

#' Build fill grobs for one inch-space polygon ring
#' @noRd
bubble_fill_grobs <- function(rx, ry, first_pass, fill_col, gp_alpha,
                              fill_style, hachure_angle, hachure_gap,
                              fill_weight, fill_rough, fill_base, ph = NULL) {
  out <- list()
  if (length(fill_col) == 0L || is.na(fill_col[1L])) return(out)
  if (!is.null(ph) && ph$fill <= 0) return(out)
  col1 <- fill_col[1L]
  eff_col <- if (gp_alpha < 1) mul_alpha(col1, gp_alpha) else col1
  if (is.na(eff_col)) return(out)

  if (identical(fill_style, "watercolor")) {
    layer_col <- mul_alpha(col1, 0.13 * gp_alpha)
    gran_col  <- mul_alpha(col1, 0.18 * gp_alpha)
    if (!is.na(layer_col)) {
      wash <- watercolor_wash(
        rx, ry,
        granulation = 0.4,
        grain       = current_wash_grain(),
        seed        = seed_offset(fill_base, 1000L)
      )
      w_layers <- wash$washes
      if (!is.null(ph) && length(w_layers) > 0L) {
        n_keep <- min(length(w_layers),
                      as.integer(ceiling(ph$fill * length(w_layers))))
        w_layers <- w_layers[seq_len(n_keep)]
      }
      for (poly in w_layers) {
        out[[length(out) + 1L]] <- polygonGrob(
          x  = unit(poly[, "x"], "inches"),
          y  = unit(poly[, "y"], "inches"),
          gp = gpar(fill = layer_col, col = NA)
        )
      }
      if (!is.null(wash$granules) && !is.na(gran_col)) {
        gr <- wash$granules
        if (!is.null(ph)) {
          n_gr <- as.integer(floor(ph$fill * length(gr$x)))
          if (n_gr > 0L) {
            idx_gr <- seq_len(n_gr)
            out[[length(out) + 1L]] <- circleGrob(
              x  = unit(gr$x[idx_gr], "inches"),
              y  = unit(gr$y[idx_gr], "inches"),
              r  = unit(gr$r[idx_gr], "inches"),
              gp = gpar(fill = gran_col, col = NA)
            )
          }
        } else {
          out[[length(out) + 1L]] <- circleGrob(
            x  = unit(gr$x, "inches"),
            y  = unit(gr$y, "inches"),
            r  = unit(gr$r, "inches"),
            gp = gpar(fill = gran_col, col = NA)
          )
        }
      }
    }
    return(out)
  }

  if (is.null(fill_style) || identical(fill_style, "solid")) {
    solid_col <- if (!is.null(ph)) mul_alpha(eff_col, ph$fill) else eff_col
    if (is.na(solid_col)) return(out)
    if (!is.null(first_pass) && nrow(first_pass) >= 3L) {
      fx <- first_pass[, "x"]; fy <- first_pass[, "y"]
    } else {
      fx <- rx; fy <- ry
    }
    out[[1L]] <- polygonGrob(
      x  = unit(fx, "inches"),
      y  = unit(fy, "inches"),
      gp = gpar(fill = solid_col, col = NA)
    )
    return(out)
  }

  gap <- resolve_hachure_gap(hachure_gap, rx, ry)
  segs <- sketch_fill(
    rx, ry,
    fill_style    = fill_style,
    hachure_gap   = gap,
    hachure_angle = hachure_angle,
    fill_weight   = fill_weight,
    roughness     = fill_rough,
    bowing        = 0,
    seed          = seed_offset(fill_base, 1000L)
  )
  if (!is.null(ph)) {
    segs <- reveal_strokes(segs, ph$fill)
  }
  fgp <- gpar(col = eff_col, lwd = fill_weight * ggplot2::.pt, lineend = "round")
  for (seg in segs) {
    out[[length(out) + 1L]] <- polylineGrob(
      x  = unit(seg[, "x"], "inches"),
      y  = unit(seg[, "y"], "inches"),
      gp = fgp
    )
  }
  out
}

# ---- sketch_bubble_grob -----------------------------------------------------

#' Create a sketchy comic bubble grob (speech, thought, or shout)
#'
#' Draws a handwriting label inside a hand-drawn speech bubble (with optional
#' spliced triangular tail), thought cloud (with optional shrinking trail of
#' three thought circles), or comic starburst shout bubble. The bubble sizes
#' itself to `label` in device inches inside `makeContent()`, adding extra
#' radial padding for `"thought"` and `"shout"` so text never collides with
#' scallops or spikes.
#'
#' @param x,y Bubble centre in npc \[0,1\] (scalars).
#' @param label Label text; `"\n"` breaks lines.
#' @param xend,yend Optional target point in npc for the speech tail or thought
#'   trail. `NA_real_` (default) draws a bubble without a tail/trail.
#' @param kind Bubble style: `"speech"` (default), `"thought"`, or `"shout"`.
#'   Note that `"shout"` has no tail or trail and ignores `xend`/`yend`.
#' @param padding Box padding around the measured label, in inches. Default
#'   `0.10`.
#' @param corner_radius Corner rounding fraction of `min(w, h) / 2`. Default
#'   `0.35`.
#' @param tail_width Speech tail base width as a fraction of `min(w, h)`.
#'   Default `0.22`.
#' @param fill_style Fill texture: `"solid"` (default), `"watercolor"`,
#'   `"hachure"`, `"cross_hatch"`, or any other fill style supported by
#'   [sketch_fill()].
#' @param hachure_angle,hachure_gap,fill_weight,fill_roughness,fill_seed Fill
#'   controls passed to [sketch_fill()] / [watercolor_wash()].
#' @param roughness,bowing,n_passes,seed Sketch parameters for the outline.
#' @param text_gp,box_gp [grid::gpar()] objects for the label and bubble box
#'   (`box_gp$fill` sets the fill colour; `box_gp$col` sets the outline colour).
#' @param name,vp Passed to [grid::gTree()].
#' @return A `SketchBubbleGrob` grob subclass.
#' @family grob-layer
#' @export
sketch_bubble_grob <- function(x, y, label,
                               xend           = NA_real_,
                               yend           = NA_real_,
                               kind           = c("speech", "thought", "shout"),
                               padding        = 0.10,
                               corner_radius  = 0.35,
                               tail_width     = 0.22,
                               fill_style     = "solid",
                               hachure_angle  = 45,
                               hachure_gap    = NULL,
                               fill_weight    = 0.5,
                               fill_roughness = NULL,
                               fill_seed      = NULL,
                               roughness      = 1,
                               bowing         = 0.7,
                               n_passes       = 2L,
                               seed           = NULL,
                               text_gp        = gpar(),
                               box_gp         = gpar(),
                               name           = NULL,
                               vp             = NULL) {
  kind <- match.arg(kind)
  if (!is.null(fill_style)) check_fill_style(fill_style)
  seed <- resolve_seed(seed)
  gTree(
    x = x, y = y, label = label, xend = xend, yend = yend,
    kind = kind, padding = padding, corner_radius = corner_radius,
    tail_width = tail_width,
    fill_style = fill_style, hachure_angle = hachure_angle,
    hachure_gap = hachure_gap, fill_weight = fill_weight,
    fill_roughness = fill_roughness, fill_seed = fill_seed,
    roughness = roughness, bowing = bowing, n_passes = as.integer(n_passes),
    seed = seed, text_gp = text_gp, box_gp = box_gp,
    name = name, vp = vp,
    tremor = resolve_tremor(),
    cl = "SketchBubbleGrob"
  )
}

#' @method makeContent SketchBubbleGrob
#' @export
makeContent.SketchBubbleGrob <- function(x) {
  local_tremor(x$tremor)
  rv <- current_reveal()
  if ((!is.null(rv) && rv <= 0) || length(x$x) == 0L || length(x$y) == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }
  ph <- if (!is.null(rv)) reveal_phases(rv) else NULL

  xi <- as.numeric(convertX(unit(x$x[1L], "npc"), "inches"))
  yi <- as.numeric(convertY(unit(x$y[1L], "npc"), "inches"))
  if (!is.finite(xi) || !is.finite(yi)) {
    return(setChildren(x, gList(nullGrob())))
  }

  xe <- NA_real_; ye <- NA_real_
  if (length(x$xend) >= 1L && length(x$yend) >= 1L &&
      is.finite(x$xend[1L]) && is.finite(x$yend[1L])) {
    xe <- as.numeric(convertX(unit(x$xend[1L], "npc"), "inches"))
    ye <- as.numeric(convertY(unit(x$yend[1L], "npc"), "inches"))
    if (!is.finite(xe) || !is.finite(ye)) {
      xe <- NA_real_; ye <- NA_real_
    }
  }

  pad <- x$padding
  if (!is.numeric(pad) || length(pad) != 1L || !is.finite(pad) || pad < 0) {
    pad <- 0.10
  }
  cr <- x$corner_radius
  if (!is.numeric(cr) || length(cr) != 1L || !is.finite(cr) || cr < 0) {
    cr <- 0.35
  }
  tw_frac <- x$tail_width
  if (!is.numeric(tw_frac) || length(tw_frac) != 1L || !is.finite(tw_frac) ||
      tw_frac <= 0) {
    tw_frac <- 0.22
  }

  lab_str <- if (is.null(x$label) || length(x$label) == 0L || is.na(x$label[1L])) {
    ""
  } else {
    as.character(x$label[1L])
  }
  tg <- grid::textGrob(lab_str, gp = x$text_gp)
  tw <- as.numeric(convertWidth(grid::grobWidth(tg), "inches"))
  th <- as.numeric(convertHeight(grid::grobHeight(tg), "inches"))
  if (!is.finite(tw) || tw < 0) tw <- 0
  if (!is.finite(th) || th < 0) th <- 0

  w <- max(tw + 2 * pad, 0.25)
  h <- max(th + 2 * pad, 0.20)
  if (identical(x$kind, "thought")) {
    w <- w * 1.25 + 0.08
    h <- h * 1.32 + 0.08
  } else if (identical(x$kind, "shout")) {
    w <- w * 1.62 + 0.10
    h <- h * 1.72 + 0.10
  }

  bo <- bubble_outline(
    cx = xi, cy = yi, w = w, h = h,
    tail_x = xe, tail_y = ye,
    kind = x$kind, corner_radius = cr, tail_width = tw_frac
  )
  rx <- bo$ring$x
  ry <- bo$ring$y
  n_v <- length(rx)
  if (n_v >= 2L &&
      (abs(rx[n_v] - rx[1L]) > 1e-12 || abs(ry[n_v] - ry[1L]) > 1e-12)) {
    cxv <- c(rx, rx[1L]); cyv <- c(ry, ry[1L])
  } else {
    cxv <- rx; cyv <- ry
  }

  rough      <- max(as.double(x$roughness %||% 1), 0)
  bow        <- max(as.double(x$bowing %||% 0.7), 0)
  n_passes   <- max(0L, as.integer(x$n_passes %||% 2L))
  fill_rough <- x$fill_roughness %||% (rough * 0.5)
  fill_base  <- if (is.null(x$fill_seed)) x$seed else resolve_seed(x$fill_seed)

  passes <- if (n_passes >= 1L) {
    roughen_polyline(
      cxv, cyv,
      roughness = rough, bowing = bow,
      n_passes  = n_passes,
      seed      = seed_offset(x$seed, 2000L)
    )
  } else {
    list()
  }

  fill_col <- x$box_gp$fill
  gp_alpha <- x$box_gp$alpha %||% 1
  if (is.na(gp_alpha)) gp_alpha <- 1

  out_gp <- x$box_gp
  out_gp$fill <- NA

  children <- list()

  # --- main bubble fill ---
  first_pass <- if (length(passes) > 0L) passes[[1L]] else NULL
  fill_kids  <- bubble_fill_grobs(
    rx, ry, first_pass = first_pass,
    fill_col = fill_col, gp_alpha = gp_alpha,
    fill_style = x$fill_style,
    hachure_angle = x$hachure_angle, hachure_gap = x$hachure_gap,
    fill_weight = x$fill_weight, fill_rough = fill_rough,
    fill_base = fill_base, ph = ph
  )
  children <- c(children, fill_kids)

  # --- main bubble outline ---
  out_passes <- if (!is.null(ph)) reveal_strokes(passes, ph$outline) else passes
  for (pass in out_passes) {
    if (nrow(pass) >= 2L) {
      children[[length(children) + 1L]] <- polylineGrob(
        x  = unit(pass[, "x"], "inches"),
        y  = unit(pass[, "y"], "inches"),
        gp = out_gp
      )
    }
  }

  # --- thought trail circles ---
  if (length(bo$trail) > 0L) {
    n_tr <- length(bo$trail)
    trail_strokes <- list()
    for (k in seq_len(n_tr)) {
      tc <- bo$trail[[k]]
      tpasses <- if (n_passes >= 1L) {
        rough_ellipse(
          cx = tc$cx, cy = tc$cy, rx = tc$r, ry = tc$r,
          roughness = rough * 0.3, n_passes = n_passes,
          seed = seed_offset(x$seed, 4000L + k * 53L)
        )
      } else {
        list()
      }
      th_c <- seq(0, 2 * pi, length.out = 25L)
      tcx  <- tc$cx + tc$r * cos(th_c)
      tcy  <- tc$cy + tc$r * sin(th_c)
      t_first <- if (length(tpasses) > 0L) tpasses[[1L]] else NULL
      t_fills <- bubble_fill_grobs(
        tcx, tcy, first_pass = t_first,
        fill_col = fill_col, gp_alpha = gp_alpha,
        fill_style = x$fill_style,
        hachure_angle = x$hachure_angle, hachure_gap = x$hachure_gap,
        fill_weight = x$fill_weight, fill_rough = fill_rough,
        fill_base = seed_offset(fill_base, 4000L + k * 53L),
        ph = ph
      )
      children <- c(children, t_fills)
      if (length(tpasses) > 0L) {
        trail_strokes <- c(trail_strokes, tpasses)
      }
    }
    if (length(trail_strokes) > 0L) {
      if (!is.null(ph)) {
        trail_strokes <- reveal_strokes(trail_strokes, ph$outline)
      }
      for (tp in trail_strokes) {
        if (nrow(tp) >= 2L) {
          children[[length(children) + 1L]] <- polylineGrob(
            x  = unit(tp[, "x"], "inches"),
            y  = unit(tp[, "y"], "inches"),
            gp = out_gp
          )
        }
      }
    }
  }

  # --- centred label ---
  if (nzchar(lab_str) && (is.null(ph) || ph$fill > 0)) {
    lbl_gp <- x$text_gp
    if (!is.null(ph)) {
      lbl_col <- mul_alpha(lbl_gp$col %||% "black", ph$fill)
      if (!is.na(lbl_col)) lbl_gp$col <- lbl_col
    }
    children[[length(children) + 1L]] <- grid::textGrob(
      lab_str,
      x  = unit(xi, "inches"),
      y  = unit(yi, "inches"),
      gp = lbl_gp
    )
  }

  if (length(children) == 0L) children <- list(nullGrob())
  setChildren(x, do.call(gList, children))
}

# ---- sketch_connector_grob --------------------------------------------------

#' Create a sketchy auto-anchored box connector grob
#'
#' Routes a hand-drawn connector between source box `(x, y)` and target box
#' `(xend, yend)` in device inches inside `makeContent()`, anchoring cleanly to
#' box borders (sized explicitly via `from_width`/`from_height`/`to_width`/
#' `to_height` or auto-measured from `from_label`/`to_label` + `2 * padding`).
#' Supports all four [connector_path()] routing styles, all [sketch_media()]
#' drawing media, all [sketch_arrowheads()] head styles at either or both ends,
#' and an optional rounded pill label centred at the exact arc-length midpoint.
#'
#' @param x,y Source box centre in npc \[0,1\] (scalars).
#' @param xend,yend Target box centre in npc \[0,1\] (scalars).
#' @param label Optional edge label drawn in a rounded pill at the path's
#'   arc-length midpoint.
#' @param from_width,from_height,to_width,to_height Explicit source/target box
#'   dimensions in **device inches** (not data units). Default `0` (a point
#'   anchor unless `from_label`/`to_label` is provided).
#' @param from_label,to_label Optional source/target label strings; when an
#'   explicit dimension is `0`, the corresponding box extent is measured from
#'   the text (using `box_label_gp`, or `label_gp` if `NULL`) plus
#'   `2 * padding`.
#' @param padding Box padding in inches when measuring `from_label`/`to_label`.
#'   Default `0.06` (matching [sketch_callout_grob()]).
#' @param route Connector routing: `"orthogonal"` (default), `"elbow"`,
#'   `"curved"`, or `"straight"`.
#' @param port_from,port_to Box ports: `"auto"` (default), `"top"`, `"bottom"`,
#'   `"left"`, or `"right"`.
#' @param curvature Signed bow magnitude for `route = "curved"`. Default `0.25`.
#' @param arrow_head Arrowhead style, one of [sketch_arrowheads()]. Default
#'   `"triangle_open"`.
#' @param ends Which end(s) receive an arrowhead: `"last"` (default), `"first"`,
#'   `"both"`, or `"none"`.
#' @param arrow_length Arrowhead length in inches; `NULL` adapts to shaft
#'   length.
#' @param arrow_angle Half-angle of the arrowhead in degrees. Default `25`.
#' @param medium Drawing medium for the shaft, one of [sketch_media()]. Default
#'   `"pen"`.
#' @param roughness,bowing,n_passes,seed Sketch parameters.
#' @param gp [grid::gpar()] for the connector shaft and arrowheads.
#' @param label_gp [grid::gpar()] for the midpoint pill label (and fallback for
#'   measuring `from_label`/`to_label` when `box_label_gp` is `NULL`).
#' @param box_label_gp Optional [grid::gpar()] used when auto-measuring
#'   `from_label`/`to_label` boxes; `NULL` (default) falls back to `label_gp`.
#' @param label_bg Background fill colour of the midpoint label pill. Default
#'   `"white"`; pass `NA` for a transparent pill.
#' @param name,vp Passed to [grid::gTree()].
#' @return A `SketchConnectorGrob` grob subclass.
#' @family grob-layer
#' @export
sketch_connector_grob <- function(x, y, xend, yend,
                                  label        = NULL,
                                  from_width   = 0,
                                  from_height  = 0,
                                  to_width     = 0,
                                  to_height    = 0,
                                  from_label   = NULL,
                                  to_label     = NULL,
                                  padding      = 0.06,
                                  route        = c("orthogonal", "elbow", "curved", "straight"),
                                  port_from    = "auto",
                                  port_to      = "auto",
                                  curvature    = 0.25,
                                  arrow_head   = "triangle_open",
                                  ends         = c("last", "first", "both", "none"),
                                  arrow_length = NULL,
                                  arrow_angle  = 25,
                                  medium       = "pen",
                                  roughness    = 0.8,
                                  bowing       = 0.6,
                                  n_passes     = 2L,
                                  seed         = NULL,
                                  gp           = gpar(),
                                  label_gp     = gpar(),
                                  box_label_gp = NULL,
                                  label_bg     = "white",
                                  name         = NULL,
                                  vp           = NULL) {
  route     <- match.arg(route)
  ends      <- match.arg(ends)
  port_from <- match.arg(port_from, c("auto", "top", "bottom", "left", "right"))
  port_to   <- match.arg(port_to,   c("auto", "top", "bottom", "left", "right"))
  check_medium(medium)
  if (ends != "none") check_arrowhead(arrow_head)
  seed <- resolve_seed(seed)

  gTree(
    x = x, y = y, xend = xend, yend = yend, label = label,
    from_width = from_width, from_height = from_height,
    to_width = to_width, to_height = to_height,
    from_label = from_label, to_label = to_label,
    padding = padding, route = route,
    port_from = port_from, port_to = port_to, curvature = curvature,
    arrow_head = arrow_head, ends = ends,
    arrow_length = arrow_length, arrow_angle = arrow_angle,
    medium = medium, roughness = roughness, bowing = bowing,
    n_passes = as.integer(n_passes), seed = seed,
    gp = gp, label_gp = label_gp, box_label_gp = box_label_gp,
    label_bg = label_bg,
    name = name, vp = vp,
    tremor = resolve_tremor(),
    cl = "SketchConnectorGrob"
  )
}

#' Measure optional box dimensions from explicit inches or label text
#' @noRd
resolve_connector_box <- function(w, h, lbl, pad, label_gp) {
  bw <- if (is.numeric(w) && length(w) >= 1L && is.finite(w[1L]) && w[1L] > 0) {
    as.double(w[1L])
  } else {
    0
  }
  bh <- if (is.numeric(h) && length(h) >= 1L && is.finite(h[1L]) && h[1L] > 0) {
    as.double(h[1L])
  } else {
    0
  }
  if ((bw == 0 || bh == 0) && !is.null(lbl) && length(lbl) >= 1L &&
      !is.na(lbl[1L]) && nzchar(as.character(lbl[1L]))) {
    tg <- grid::textGrob(as.character(lbl[1L]), gp = label_gp)
    tw <- as.numeric(convertWidth(grid::grobWidth(tg), "inches"))
    th <- as.numeric(convertHeight(grid::grobHeight(tg), "inches"))
    if (bw == 0 && is.finite(tw)) bw <- tw + 2 * pad
    if (bh == 0 && is.finite(th)) bh <- th + 2 * pad
  }
  c(bw, bh)
}

#' @method makeContent SketchConnectorGrob
#' @export
makeContent.SketchConnectorGrob <- function(x) {
  local_tremor(x$tremor)
  rv <- current_reveal()
  if ((!is.null(rv) && rv <= 0) || length(x$x) == 0L || length(x$y) == 0L ||
      length(x$xend) == 0L || length(x$yend) == 0L) {
    return(setChildren(x, gList(nullGrob())))
  }
  ph <- if (!is.null(rv)) reveal_phases(rv) else NULL

  x0i <- as.numeric(convertX(unit(x$x[1L], "npc"), "inches"))
  y0i <- as.numeric(convertY(unit(x$y[1L], "npc"), "inches"))
  x1i <- as.numeric(convertX(unit(x$xend[1L], "npc"), "inches"))
  y1i <- as.numeric(convertY(unit(x$yend[1L], "npc"), "inches"))
  if (!all(is.finite(c(x0i, y0i, x1i, y1i)))) {
    return(setChildren(x, gList(nullGrob())))
  }

  pad <- x$padding
  if (!is.numeric(pad) || length(pad) != 1L || !is.finite(pad) || pad < 0) {
    pad <- 0.06
  }
  curv <- if (is.numeric(x$curvature) && length(x$curvature) >= 1L &&
              is.finite(x$curvature[1L])) {
    as.double(x$curvature[1L])
  } else {
    0.25
  }

  box_gp_meas <- x$box_label_gp %||% x$label_gp
  from_sz <- resolve_connector_box(x$from_width, x$from_height,
                                   x$from_label, pad, box_gp_meas)
  to_sz   <- resolve_connector_box(x$to_width, x$to_height,
                                   x$to_label, pad, box_gp_meas)

  cp <- connector_path(
    x0 = x0i, y0 = y0i, w0 = from_sz[1L], h0 = from_sz[2L],
    x1 = x1i, y1 = y1i, w1 = to_sz[1L],   h1 = to_sz[2L],
    route     = x$route,
    port_from = x$port_from,
    port_to   = x$port_to,
    curvature = curv
  )

  seglen    <- sqrt(diff(cp$x)^2 + diff(cp$y)^2)
  total_len <- sum(seglen)
  same_centre <- abs(x1i - x0i) < 1e-6 && abs(y1i - y0i) < 1e-6
  has_shaft   <- is.finite(total_len) && total_len >= 1e-6
  if (!has_shaft && same_centre) {
    return(setChildren(x, gList(nullGrob())))
  }

  rough    <- max(as.double(x$roughness %||% 0.8), 0)
  bow      <- max(as.double(x$bowing %||% 0.6), 0)
  n_passes <- max(0L, as.integer(x$n_passes %||% 2L))
  medium   <- x$medium %||% "pen"

  stroke_col   <- x$gp$col %||% "black"
  stroke_lwd   <- x$gp$lwd %||% (0.5 * ggplot2::.pt)
  stroke_alpha <- x$gp$alpha %||% 1
  if (is.na(stroke_alpha)) stroke_alpha <- 1
  base_width_in <- as.double(stroke_lwd[1L]) / 96

  children <- list()

  # --- shaft rendering by drawing medium ---
  if (!has_shaft) {
    # Touching distinct boxes: borders meet at a point, so only arrowheads/label draw
  } else if (identical(medium, "pen")) {
    passes <- if (n_passes >= 1L) {
      roughen_polyline(
        cp$x, cp$y,
        roughness = rough, bowing = bow,
        n_passes  = n_passes,
        seed      = seed_offset(x$seed, 100L)
      )
    } else {
      list()
    }
    if (!is.null(ph)) passes <- reveal_strokes(passes, ph$outline)
    for (pass in passes) {
      if (nrow(pass) >= 2L) {
        children[[length(children) + 1L]] <- polylineGrob(
          x  = unit(pass[, "x"], "inches"),
          y  = unit(pass[, "y"], "inches"),
          gp = x$gp
        )
      }
    }
  } else if (identical(medium, "spray")) {
    spec     <- medium_spec("spray")
    width_in <- base_width_in * spec$width_mult
    if (length(stroke_col) > 0L && !is.na(stroke_col[1L])) {
      rgba  <- grDevices::col2rgb(stroke_col[1L], alpha = TRUE)
      col_a <- (rgba[4L, 1L] / 255) * stroke_alpha * spec$alpha_mult
      if (is.finite(col_a) && col_a > 0 && n_passes >= 1L) {
        passes <- roughen_polyline(
          cp$x, cp$y,
          roughness = rough, bowing = bow,
          n_passes  = max(1L, spec$n_passes),
          seed      = seed_offset(x$seed, 100L)
        )
        if (!is.null(ph)) passes <- reveal_strokes(passes, ph$outline)
        for (p in seq_along(passes)) {
          p_draw <- passes[[p]]
          if (nrow(p_draw) < 2L) next
          dots <- spray_scatter(
            p_draw[, "x"], p_draw[, "y"],
            spread  = width_in * spec$spread_mult,
            density = spec$density,
            dot_r   = width_in * spec$dot_r_mult,
            seed    = seed_offset(x$seed, 100L + (p - 1L) * 13L)
          )
          if (nrow(dots) == 0L) next
          dot_a    <- pmin(1, pmax(0, col_a * dots[, "a"]))
          dot_fill <- grDevices::rgb(
            rgba[1L, 1L], rgba[2L, 1L], rgba[3L, 1L],
            alpha = round(dot_a * 255), maxColorValue = 255
          )
          children[[length(children) + 1L]] <- circleGrob(
            x  = unit(dots[, "x"], "inches"),
            y  = unit(dots[, "y"], "inches"),
            r  = unit(dots[, "r"], "inches"),
            gp = gpar(fill = dot_fill, col = NA)
          )
        }
      }
    }
  } else {
    # Variable-width ribbon media (ink, brush, pencil, charcoal, chalk, marker, ...)
    spec      <- medium_spec(medium)
    pg        <- max(0, current_wash_grain())
    rough_eff <- rough * (1 + pg * 0.6)
    jit_eff   <- spec$jitter_w + pg * 0.12
    width_in  <- base_width_in * spec$width_mult
    prof      <- if (is.null(spec$profile)) NULL else stroke_profile(spec$profile)
    np        <- if (is.na(spec$n_passes)) max(1L, n_passes) else as.integer(spec$n_passes)

    if (length(stroke_col) > 0L && !is.na(stroke_col[1L]) && np >= 1L) {
      # Chalk dust halo pass underneath the core ribbon
      if (!is.null(spec$dust_width_mult)) {
        dust_fill <- mul_alpha(stroke_col[1L], spec$dust_alpha * stroke_alpha)
        if (!is.na(dust_fill)) {
          dpasses <- roughen_polyline(
            cp$x, cp$y,
            roughness = rough_eff, bowing = bow,
            n_passes  = 1L,
            seed      = seed_offset(x$seed, 191L)
          )
          if (!is.null(ph)) dpasses <- reveal_strokes(dpasses, ph$outline)
          if (length(dpasses) >= 1L && nrow(dpasses[[1L]]) >= 2L) {
            d_draw <- dpasses[[1L]]
            drib <- stroke_ribbon(
              d_draw[, "x"], d_draw[, "y"],
              width      = base_width_in * spec$dust_width_mult,
              taper      = spec$taper, taper_frac = spec$taper_frac,
              pressure   = prof,
              jitter_w   = spec$dust_jitter + pg * 0.12,
              cap        = spec$cap,
              seed       = seed_offset(x$seed, 196L)
            )
            if (nrow(drib) > 0L) {
              children[[length(children) + 1L]] <- polygonGrob(
                x  = unit(drib[, "x"], "inches"),
                y  = unit(drib[, "y"], "inches"),
                gp = gpar(fill = dust_fill, col = NA)
              )
            }
          }
        }
      }

      rib_fill <- mul_alpha(stroke_col[1L], spec$alpha_mult * stroke_alpha)
      if (!is.na(rib_fill)) {
        passes <- roughen_polyline(
          cp$x, cp$y,
          roughness = rough_eff, bowing = bow,
          n_passes  = np,
          seed      = seed_offset(x$seed, 100L)
        )
        if (!is.null(ph)) passes <- reveal_strokes(passes, ph$outline)
        for (p in seq_along(passes)) {
          p_draw <- passes[[p]]
          if (nrow(p_draw) < 2L) next
          rib <- stroke_ribbon(
            p_draw[, "x"], p_draw[, "y"],
            width      = width_in,
            taper      = spec$taper, taper_frac = spec$taper_frac,
            pressure   = prof,
            jitter_w   = jit_eff,
            cap        = spec$cap,
            seed       = seed_offset(x$seed, 100L + p * 5L)
          )
          if (nrow(rib) > 0L) {
            children[[length(children) + 1L]] <- polygonGrob(
              x  = unit(rib[, "x"], "inches"),
              y  = unit(rib[, "y"], "inches"),
              gp = gpar(fill = rib_fill, col = NA)
            )
          }
        }
      }
    }
  }

  # --- arrowheads oriented to exact start/end tangents ---
  if (!identical(x$ends, "none")) {
    half     <- as.double(x$arrow_angle %||% 25) * pi / 180
    head_len <- x$arrow_length %||% max(0.07, min(0.18, total_len * 0.22))
    head_gp  <- x$gp
    if (!identical(medium, "pen") && length(stroke_col) > 0L && !is.na(stroke_col[1L])) {
      spec <- medium_spec(medium)
      head_gp$col   <- mul_alpha(stroke_col[1L], spec$alpha_mult * stroke_alpha)
      head_gp$alpha <- NULL
    }

    n_pt <- length(cp$x)
    if (x$ends %in% c("last", "both")) {
      # Walk backward from tip to find non-zero tangent segment; fall back to
      # the target port's inward normal when touching borders give zero length.
      j <- n_pt - 1L
      while (j > 1L && (cp$x[n_pt] - cp$x[j])^2 + (cp$y[n_pt] - cp$y[j])^2 < 1e-18) {
        j <- j - 1L
      }
      dx_last <- cp$x[n_pt] - cp$x[j]
      dy_last <- cp$y[n_pt] - cp$y[j]
      ang_last <- if (dx_last^2 + dy_last^2 >= 1e-18) {
        atan2(dy_last, dx_last)
      } else {
        atan2(cp$to_dir[2L], cp$to_dir[1L])
      }
      h_rev <- if (is.null(ph)) NULL else max(0, (ph$outline - 0.6) / 0.4)
      children <- c(children, arrowhead_grobs(
        cp$x[n_pt], cp$y[n_pt], ang_last, head_len, half,
        x$arrow_head, rough, n_passes, seed_offset(x$seed, 200L), head_gp,
        reveal = h_rev
      ))
    }
    if (x$ends %in% c("first", "both")) {
      j <- 2L
      while (j < n_pt && (cp$x[1L] - cp$x[j])^2 + (cp$y[1L] - cp$y[j])^2 < 1e-18) {
        j <- j + 1L
      }
      dx_first <- cp$x[1L] - cp$x[j]
      dy_first <- cp$y[1L] - cp$y[j]
      ang_first <- if (dx_first^2 + dy_first^2 >= 1e-18) {
        atan2(dy_first, dx_first)
      } else {
        atan2(cp$from_dir[2L], cp$from_dir[1L])
      }
      h_rev <- if (is.null(ph)) NULL else min(1, ph$outline / 0.3)
      children <- c(children, arrowhead_grobs(
        cp$x[1L], cp$y[1L], ang_first, head_len, half,
        x$arrow_head, rough, n_passes, seed_offset(x$seed, 300L), head_gp,
        reveal = h_rev
      ))
    }
  }

  # --- optional midpoint label pill ---
  if (!is.null(x$label) && length(x$label) >= 1L && !is.na(x$label[1L]) &&
      nzchar(as.character(x$label[1L])) && (is.null(ph) || ph$fill > 0)) {
    lab_str <- as.character(x$label[1L])
    tg <- grid::textGrob(lab_str, gp = x$label_gp)
    tw <- as.numeric(convertWidth(grid::grobWidth(tg), "inches"))
    th <- as.numeric(convertHeight(grid::grobHeight(tg), "inches"))
    if (!is.finite(tw) || tw < 0) tw <- 0
    if (!is.finite(th) || th < 0) th <- 0
    hw <- tw / 2 + 0.06
    hh <- th / 2 + 0.04
    pr <- min(hw, hh) * 0.55

    if (!is.null(x$label_bg) && length(x$label_bg) >= 1L && !is.na(x$label_bg[1L])) {
      pill_col <- if (!is.null(ph)) mul_alpha(x$label_bg[1L], ph$fill) else x$label_bg[1L]
      if (!is.na(pill_col)) {
        pill <- rounded_rect_xy(
          cp$mid_x - hw, cp$mid_x + hw,
          cp$mid_y - hh, cp$mid_y + hh,
          rx = pr, ry = pr
        )
        children[[length(children) + 1L]] <- polygonGrob(
          x  = unit(pill$x, "inches"),
          y  = unit(pill$y, "inches"),
          gp = gpar(fill = pill_col, col = NA)
        )
      }
    }

    lbl_gp <- x$label_gp
    if (!is.null(ph)) {
      lbl_col <- mul_alpha(lbl_gp$col %||% "black", ph$fill)
      if (!is.na(lbl_col)) lbl_gp$col <- lbl_col
    }
    children[[length(children) + 1L]] <- grid::textGrob(
      lab_str,
      x  = unit(cp$mid_x, "inches"),
      y  = unit(cp$mid_y, "inches"),
      gp = lbl_gp
    )
  }

  if (length(children) == 0L) children <- list(nullGrob())
  setChildren(x, do.call(gList, children))
}
