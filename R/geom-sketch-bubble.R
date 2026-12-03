# Layer 3 - geom_sketch_bubble() / annotate_sketch_bubble() (v2.2)
# Comic & Excalidraw speech, thought, and shout bubbles built on
# sketch_bubble_grob(), which sizes each bubble to its label in device inches.

# ---- Validation helper ------------------------------------------------------

check_bubble_kinds <- function(x, arg = rlang::caller_arg(x),
                               call = rlang::caller_env()) {
  choices <- c("speech", "thought", "shout")
  if (!is.character(x) || length(x) == 0L || anyNA(x) || any(!x %in% choices)) {
    cli::cli_abort(
      "{.arg {arg}} must contain only {.or {choices}}.",
      call = call
    )
  }
  x
}

# ---- GeomSketchBubble -------------------------------------------------------

#' @rdname geom_sketch_bubble
#' @export
GeomSketchBubble <- ggplot2::ggproto(
  "GeomSketchBubble", ggplot2::Geom,

  required_aes = c("x", "y", "label"),

  default_aes = ggplot2::aes(
    xend      = NA,
    yend      = NA,
    colour    = "black",
    fill      = "white",
    linewidth = 0.5,
    alpha     = NA,
    size      = 3.88
  ),

  draw_key = function(data, params, size) {
    params$fill_style <- "solid"
    draw_key_sketch_polygon(data, params, size)
  },

  parameters = function(self, extra = FALSE) {
    c("kind", "padding", "corner_radius", "tail_width",
      "fill_style", "hachure_angle", "hachure_gap", "fill_weight",
      "fill_roughness", "fill_seed",
      "roughness", "bowing", "n_passes", "seed", "family", "na.rm")
  },

  draw_panel = function(data, panel_params, coord,
                        kind           = "speech",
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
                        family         = NULL,
                        ...) {
    if (nrow(data) == 0L) return(nullGrob())
    sp  <- resolve_sketch_params(roughness, bowing, n_passes, seed)
    fam <- resolve_label_family(family)

    box <- coord$transform(data.frame(x = data$x, y = data$y), panel_params)

    has_target <- !is.null(data$xend) && !is.null(data$yend) &&
      any(is.finite(data$xend) & is.finite(data$yend))
    if (has_target) {
      tgt <- coord$transform(
        data.frame(x = data$xend, y = data$yend), panel_params
      )
    } else {
      tgt <- data.frame(
        x = rep(NA_real_, nrow(data)),
        y = rep(NA_real_, nrow(data))
      )
    }

    n       <- nrow(data)
    k_vec   <- rep_len(check_bubble_kinds(kind), n)
    pad_vec <- rep_len(padding, n)
    cr_vec  <- rep_len(corner_radius, n)
    tw_vec  <- rep_len(tail_width, n)

    grobs <- lapply(seq_len(n), function(i) {
      f_seed <- if (is.null(fill_seed)) {
        NULL
      } else {
        seed_offset(resolve_seed(fill_seed), i * 53L)
      }
      sketch_bubble_grob(
        x = box$x[i], y = box$y[i],
        label = data$label[i],
        xend = tgt$x[i], yend = tgt$y[i],
        kind = k_vec[i],
        padding = pad_vec[i],
        corner_radius = cr_vec[i],
        tail_width = tw_vec[i],
        fill_style = fill_style,
        hachure_angle = hachure_angle,
        hachure_gap = hachure_gap,
        fill_weight = fill_weight,
        fill_roughness = fill_roughness,
        fill_seed = f_seed,
        roughness = sp$roughness,
        bowing = sp$bowing,
        n_passes = sp$n_passes,
        seed = seed_offset(sp$seed, i * 53L),
        text_gp = grid::gpar(
          col = scales::alpha(data$colour[i], data$alpha[i]),
          fontfamily = fam,
          fontsize = data$size[i] * ggplot2::.pt
        ),
        box_gp = grid::gpar(
          col = scales::alpha(data$colour[i], data$alpha[i]),
          fill = scales::alpha(data$fill[i], data$alpha[i]),
          lwd = data$linewidth[i] * ggplot2::.pt,
          lineend = "round", linejoin = "round"
        )
      )
    })
    do.call(gList, grobs)
  }
)

# ---- geom_sketch_bubble -----------------------------------------------------

#' Sketchy comic speech, thought, and shout bubbles
#'
#' Draws each `label` inside a hand-drawn comic bubble:
#'
#' * `kind = "speech"` (default): a roughened rounded box; when `xend`/`yend`
#'   are mapped to a target outside the box, a clean triangular speech tail is
#'   spliced seamlessly into the outline.
#' * `kind = "thought"`: a scalloped cloud perimeter, plus three shrinking
#'   thought circles trailing toward `(xend, yend)` when supplied.
#' * `kind = "shout"`: a spiky comic starburst polygon.
#'
#' Each bubble auto-sizes to its label in device inches, with extra radial
#' padding for `"thought"` and `"shout"` so text never touches scallops or
#' spikes. For one-off bubbles, [annotate_sketch_bubble()] is the easiest entry
#' point.
#'
#' @param mapping Aesthetic mappings created by [ggplot2::aes()]. Requires `x`,
#'   `y`, and `label`; optionally map `xend`/`yend` for a speech tail or
#'   thought-circle trail.
#' @param data Data with one row per bubble.
#' @param stat Statistical transformation. Default `"identity"`.
#' @param position Position adjustment. Default `"identity"`.
#' @param kind Bubble style: `"speech"` (default), `"thought"`, or `"shout"`
#'   (character vector of length 1 or `n`, recycled per bubble). Note that
#'   `"shout"` has no tail and ignores `xend`/`yend`.
#' @param padding Box padding around the measured label, in inches. Default
#'   `0.10`.
#' @param corner_radius Corner rounding as a fraction of `min(w, h) / 2`.
#'   Default `0.35`.
#' @param tail_width Speech tail base width as a fraction of `min(w, h)`.
#'   Default `0.22`.
#' @param fill_style Fill texture: `"solid"` (default), `"watercolor"`,
#'   `"hachure"`, `"cross_hatch"`, or any style supported by [sketch_fill()].
#' @param hachure_angle,hachure_gap,fill_weight,fill_roughness,fill_seed Fill
#'   controls passed to [sketch_bubble_grob()].
#' @param roughness Non-negative roughness (0 = clean). Default `1`.
#' @param bowing Non-negative bowing multiplier. Default `0.7`.
#' @param n_passes Number of outline passes. Default `2L`.
#' @param seed Integer seed. `NULL` uses `getOption("ggsketch.seed", 1L)`.
#' @param family Font family for the label. Defaults to the same family as
#'   [theme_sketch()] (`getOption("ggsketch.base_family", "")`).
#' @param na.rm Remove missing values silently? Default `FALSE`.
#' @param show.legend Logical; include in legend? Default `FALSE`.
#' @param inherit.aes Inherit aesthetics from the plot? Default `TRUE`.
#' @param ... Other arguments passed on to the layer.
#' @return A `ggplot2` layer object.
#' @family sketch-geoms
#' @export
#' @examples
#' library(ggplot2)
#' ggplot(mtcars, aes(wt, mpg)) +
#'   geom_sketch_point(seed = 1L) +
#'   annotate_sketch_bubble(
#'     x = 4.2, y = 30, label = "Heavy & thirsty!",
#'     xend = 5.25, yend = 15, kind = "speech", seed = 2L
#'   ) +
#'   theme_sketch()
geom_sketch_bubble <- function(mapping        = NULL,
                               data           = NULL,
                               stat           = "identity",
                               position       = "identity",
                               ...,
                               kind           = "speech",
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
                               family         = NULL,
                               na.rm          = FALSE,
                               show.legend    = FALSE,
                               inherit.aes    = TRUE) {
  kind <- check_bubble_kinds(kind)
  if (!is.null(fill_style)) check_fill_style(fill_style)
  ggplot2::layer(
    data = data, mapping = mapping, stat = stat, geom = GeomSketchBubble,
    position = position, show.legend = show.legend, inherit.aes = inherit.aes,
    params = list(
      kind = kind, padding = padding, corner_radius = corner_radius,
      tail_width = tail_width,
      fill_style = fill_style, hachure_angle = hachure_angle,
      hachure_gap = hachure_gap, fill_weight = fill_weight,
      fill_roughness = fill_roughness, fill_seed = fill_seed,
      roughness = roughness, bowing = bowing, n_passes = as.integer(n_passes),
      seed = seed, family = family, na.rm = na.rm, ...
    )
  )
}

# ---- annotate_sketch_bubble -------------------------------------------------

#' Add a one-off sketchy speech, thought, or shout bubble
#'
#' A thin wrapper around [geom_sketch_bubble()] in the spirit of
#' [ggplot2::annotate()] (constant positions, `inherit.aes = FALSE`) that
#' preserves `Date`, `POSIXct`, and `factor` axis classes.
#'
#' @param x,y Bubble centre coordinates in data units (vectors recycle).
#' @param label Label text; `"\n"` breaks lines.
#' @param xend,yend Optional target point in data units for a speech tail or
#'   thought-circle trail. `NA` (default) omits the tail/trail.
#' @param kind Bubble style: `"speech"` (default), `"thought"`, or `"shout"`
#'   (character vector of length 1 or `n`, recycled per bubble). Note that
#'   `"shout"` has no tail and ignores `xend`/`yend`.
#' @param seed Integer seed passed to [geom_sketch_bubble()].
#' @param ... Other arguments passed on to [geom_sketch_bubble()] (e.g.
#'   `fill`, `colour`, `fill_style`, `padding`, `roughness`, `family`).
#' @return A `ggplot2` layer object.
#' @family sketch-geoms
#' @export
#' @examples
#' library(ggplot2)
#' ggplot(mtcars, aes(wt, mpg)) +
#'   geom_sketch_point(seed = 1L) +
#'   annotate_sketch_bubble(
#'     x = 2.6, y = 26, label = "Hmm...",
#'     xend = 2.2, yend = 32, kind = "thought", fill = "#FFF9C4", seed = 3L
#'   ) +
#'   annotate_sketch_bubble(
#'     x = 4.6, y = 25, label = "BOOM!", kind = "shout",
#'     fill = "#FFCDD2", seed = 4L
#'   ) +
#'   theme_sketch()
annotate_sketch_bubble <- function(x, y, label,
                                   xend = NA, yend = NA,
                                   kind = "speech",
                                   seed = NULL,
                                   ...) {
  kind <- check_bubble_kinds(kind)
  has_xend <- !is.null(xend) && !all(is.na(xend))
  has_yend <- !is.null(yend) && !all(is.na(yend))

  pos <- list(x = x, y = y, label = label)
  if (has_xend) pos$xend <- xend
  if (has_yend) pos$yend <- yend

  lens <- lengths(pos)
  n    <- max(lens)
  if (!all(lens %in% c(1L, n))) {
    cli::cli_abort(c(
      "Unequal bubble aesthetic lengths.",
      i = "Each supplied argument must be length 1 or {n}."
    ))
  }
  if (!(length(kind) %in% c(1L, n))) {
    cli::cli_abort(c(
      "Unequal bubble aesthetic lengths.",
      i = "{.arg kind} must be length 1 or {n}."
    ))
  }

  # Use rep(..., length.out = n) rather than rep_len() to preserve Date /
  # POSIXct / factor S3 classes on axis columns.
  pos  <- lapply(pos, function(v) rep(v, length.out = n))
  data <- as.data.frame(pos, stringsAsFactors = FALSE)

  mapping <- ggplot2::aes(x = x, y = y, label = label)
  if (has_xend) mapping$xend <- rlang::sym("xend")
  if (has_yend) mapping$yend <- rlang::sym("yend")

  geom_sketch_bubble(
    mapping = mapping, data = data, kind = kind, seed = seed,
    inherit.aes = FALSE, ...
  )
}
