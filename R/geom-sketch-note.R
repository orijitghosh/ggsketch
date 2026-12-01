# Layer 3 - geom_sketch_note() / annotate_sketch_note() / annotate_sketch_tape()
# (v2.1) Sticky notes: a handwriting label on a tilted square of paper with a
# roughened outline, a faint shadow and strips of tape. Built on
# sketch_note_grob(), which sizes the note to the label; the tape strips on
# their own are sketch_tape_grob().

# ---- Validation helper ------------------------------------------------------

check_note_dim <- function(x, allow_null = FALSE, allow_zero = FALSE,
                           arg = rlang::caller_arg(x),
                           call = rlang::caller_env()) {
  if (is.null(x)) {
    if (allow_null) return(NULL)
    cli::cli_abort("{.arg {arg}} must be a finite numeric value.", call = call)
  }
  bad <- !is.numeric(x) || length(x) == 0L || any(!is.finite(x)) ||
    if (allow_zero) any(x < 0) else any(x <= 0)
  if (bad) {
    bound <- if (allow_zero) "non-negative" else "positive"
    cli::cli_abort(
      "{.arg {arg}} must be a finite {bound} numeric value.",
      call = call
    )
  }
  as.numeric(x)
}

# ---- GeomSketchNote ---------------------------------------------------------

#' @rdname geom_sketch_note
#' @export
GeomSketchNote <- ggplot2::ggproto(
  "GeomSketchNote", ggplot2::Geom,

  required_aes = c("x", "y", "label"),

  # The note is paper of its own, so its ink and colour stay fixed rather than
  # following the theme's ink and paper (a hex grey, not "grey15", for that).
  default_aes = ggplot2::aes(
    colour    = "#262626",
    fill      = "#FFF176",
    linewidth = 0.4,
    alpha     = NA,
    size      = 3.88,
    angle     = NA
  ),

  draw_key = function(data, params, size) {
    params$fill_style <- "solid"
    draw_key_sketch_polygon(data, params, size)
  },

  parameters = function(self, extra = FALSE) {
    c("roughness", "bowing", "n_passes", "seed", "width", "height", "padding",
      "shadow", "tape", "tape_fill", "tape_alpha", "family", "na.rm")
  },

  draw_panel = function(data, panel_params, coord,
                        roughness  = 0.6,
                        bowing     = 0.5,
                        n_passes   = 2L,
                        seed       = NULL,
                        width      = NULL,
                        height     = NULL,
                        padding    = 0.12,
                        shadow     = TRUE,
                        tape       = "top",
                        tape_fill  = "#E3D6AF",
                        tape_alpha = 0.7,
                        family     = NULL,
                        ...) {
    if (nrow(data) == 0L) return(nullGrob())
    width   <- check_note_dim(width,   allow_null = TRUE,  allow_zero = FALSE)
    height  <- check_note_dim(height,  allow_null = TRUE,  allow_zero = FALSE)
    padding <- check_note_dim(padding, allow_null = FALSE, allow_zero = TRUE)
    sp  <- resolve_sketch_params(roughness, bowing, n_passes, seed)
    fam <- resolve_label_family(family)
    pos <- coord$transform(data.frame(x = data$x, y = data$y), panel_params)
    n   <- nrow(data)
    w_vec <- if (is.null(width)) NULL else rep_len(width, n)
    h_vec <- if (is.null(height)) NULL else rep_len(height, n)
    p_vec <- rep_len(padding, n)

    grobs <- lapply(seq_len(n), function(i) {
      note_seed <- seed_offset(sp$seed, i * 53L)
      angle <- data$angle[i]
      if (is.null(angle) || is.na(angle)) {
        angle <- within_seed(seed_offset(note_seed, 3300L),
                             stats::runif(1L, -4, 4))
      }
      sketch_note_grob(
        x = pos$x[i], y = pos$y[i], label = data$label[i],
        width = w_vec[i], height = h_vec[i], angle = angle, padding = p_vec[i],
        shadow = shadow, tape = tape,
        roughness = sp$roughness, bowing = sp$bowing, n_passes = sp$n_passes,
        seed = note_seed,
        text_gp = grid::gpar(
          col = scales::alpha(data$colour[i], data$alpha[i]),
          fontfamily = fam, fontsize = data$size[i] * ggplot2::.pt
        ),
        note_gp = grid::gpar(
          col = scales::alpha(data$colour[i], data$alpha[i]),
          fill = scales::alpha(data$fill[i], data$alpha[i]),
          lwd = data$linewidth[i] * ggplot2::.pt,
          lineend = "round", linejoin = "round"
        ),
        tape_gp = grid::gpar(fill = scales::alpha(tape_fill, tape_alpha))
      )
    })
    do.call(gList, grobs)
  }
)

# ---- geom_sketch_note -------------------------------------------------------

#' Sketchy sticky notes
#'
#' Draws each `label` in handwriting on a sticky note: a square of paper,
#' tilted a little, with a roughened outline, a faint shadow and a strip of
#' translucent tape with torn ends across its top. The note sizes itself to the
#' label (at least 0.6 inches a side); break long labels with `"\n"`.
#'
#' For one-off notes, [annotate_sketch_note()] is the easiest entry point.
#'
#' @section Aesthetics:
#' `geom_sketch_note()` understands `x`, `y` and `label` (required), plus
#' `colour` (the ink of the label and outline, default a near-black that does
#' not follow the theme's ink), `fill` (the paper, default sticky-note yellow),
#' `alpha`, `linewidth` (the outline), `size` (the label's font size, in mm as
#' for [ggplot2::geom_text()]) and `angle` (the tilt in degrees; the default
#' `NA` tilts each note by a seeded random amount within 4 degrees either way).
#'
#' @param mapping Aesthetic mappings created by [ggplot2::aes()]. Requires `x`,
#'   `y` and `label`.
#' @param data Data with one row per note.
#' @param stat Statistical transformation. Default `"identity"`.
#' @param position Position adjustment. Default `"identity"`.
#' @param roughness Non-negative roughness of the outline (0 = clean). Default
#'   0.6.
#' @param bowing Non-negative bowing multiplier. Default 0.5.
#' @param n_passes Number of outline passes. Default 2.
#' @param seed Integer seed. `NULL` uses `getOption("ggsketch.seed", 1L)`.
#' @param width,height Note size in inches. `NULL` (the default) fits a square
#'   to each label; give `width` alone for square notes of that side.
#' @param padding Space between the label and the note's edge, in inches.
#'   Default 0.12.
#' @param shadow Draw a faint shadow under each note? Default `TRUE`.
#' @param tape Tape: `"top"` (a strip across the top edge, the default),
#'   `"corners"` (a strip across each top corner) or `"none"`.
#' @param tape_fill,tape_alpha The tape's colour and opacity. Default a
#'   masking-tape beige at 0.7.
#' @param family Font family for the labels. Defaults to the same family as
#'   [theme_sketch()] (`getOption("ggsketch.base_family", "")`, i.e. the device
#'   default), so the labels match the plot's other text; set
#'   `options(ggsketch.base_family = "auto")` for a handwriting face, or pass an
#'   explicit family here.
#' @param na.rm Remove missing values silently? Default `FALSE`.
#' @param show.legend Logical; include in legend? Default `FALSE`.
#' @param inherit.aes Inherit aesthetics from the plot? Default `TRUE`.
#' @param ... Other arguments passed on to the layer.
#' @return A `ggplot2` layer object.
#' @family sketch-geoms
#' @export
#' @examples
#' library(ggplot2)
#' todo <- data.frame(
#'   x = c(1, 2, 3), y = 1,
#'   label = c("collect\ndata", "fit\nmodel", "write\nit up")
#' )
#' ggplot(todo, aes(x, y, label = label)) +
#'   geom_sketch_note(fill = c("#FFF176", "#F8BBD0", "#B3E5FC"), seed = 3L) +
#'   xlim(0.5, 3.5) +
#'   theme_sketch()
geom_sketch_note <- function(mapping    = NULL,
                             data       = NULL,
                             stat       = "identity",
                             position   = "identity",
                             ...,
                             roughness  = 0.6,
                             bowing     = 0.5,
                             n_passes   = 2L,
                             seed       = NULL,
                             width      = NULL,
                             height     = NULL,
                             padding    = 0.12,
                             shadow     = TRUE,
                             tape       = c("top", "corners", "none"),
                             tape_fill  = "#E3D6AF",
                             tape_alpha = 0.7,
                             family     = NULL,
                             na.rm      = FALSE,
                             show.legend = FALSE,
                             inherit.aes = TRUE) {
  tape    <- rlang::arg_match(tape)
  width   <- check_note_dim(width,   allow_null = TRUE,  allow_zero = FALSE)
  height  <- check_note_dim(height,  allow_null = TRUE,  allow_zero = FALSE)
  padding <- check_note_dim(padding, allow_null = FALSE, allow_zero = TRUE)
  ggplot2::layer(
    data = data, mapping = mapping, stat = stat, geom = GeomSketchNote,
    position = position, show.legend = show.legend, inherit.aes = inherit.aes,
    params = list(
      roughness = roughness, bowing = bowing, n_passes = as.integer(n_passes),
      seed = seed, width = width, height = height, padding = padding,
      shadow = isTRUE(shadow), tape = tape, tape_fill = tape_fill,
      tape_alpha = tape_alpha, family = family, na.rm = na.rm, ...
    )
  )
}

# ---- annotate_sketch_note ---------------------------------------------------

#' Add one-off sticky notes and tape
#'
#' * `annotate_sketch_note()` sticks a hand-drawn sticky note on the plot: a
#'   handwriting label on a tilted square of yellow paper with a strip of tape
#'   across its top. A thin wrapper around [geom_sketch_note()] in the spirit
#'   of [ggplot2::annotate()] (constant positions, `inherit.aes = FALSE`).
#' * `annotate_sketch_tape()` lays a strip of translucent tape with torn ends
#'   from `(x, y)` to `(xend, yend)` -- over a corner of an inset, a label or
#'   anything else that should look taped down.
#'
#' @param x,y Note centre, or the tape's start, in data units. Vectors recycle.
#' @param label Label text; `"\n"` breaks lines.
#' @param xend,yend The tape's end, in data units.
#' @param width The tape's width in inches. Default 0.18.
#' @param fill,alpha The tape's colour and opacity. Default a masking-tape beige
#'   at 0.7.
#' @param seed Integer seed for the note's tilt and outline, or the tape's torn
#'   ends.
#' @param ... Other arguments passed on to [geom_sketch_note()] (e.g. `fill`,
#'   `colour`, `angle`, `size`, `tape`, `family`) or to the tape layer.
#' @return A `ggplot2` layer object.
#' @family sketch-geoms
#' @export
#' @examples
#' library(ggplot2)
#' ggplot(mtcars, aes(wt, mpg)) +
#'   geom_sketch_point(seed = 1L) +
#'   annotate_sketch_note(x = 4.6, y = 30, label = "heavier cars\nuse more\nfuel",
#'                        seed = 2L) +
#'   annotate_sketch_tape(x = 1.6, y = 12, xend = 2.4, yend = 13.5, seed = 4L) +
#'   theme_sketch()
annotate_sketch_note <- function(x, y, label, seed = NULL, ...) {
  pos  <- list(x = x, y = y, label = label)
  lens <- lengths(pos)
  n    <- max(lens)
  if (!all(lens %in% c(1L, n))) {
    cli::cli_abort("Each of {.arg x}, {.arg y}, {.arg label} must be length 1
                    or {n}.")
  }
  data <- as.data.frame(lapply(pos, rep_len, length.out = n),
                        stringsAsFactors = FALSE)
  geom_sketch_note(
    mapping = ggplot2::aes(x = x, y = y, label = label), data = data,
    seed = seed, inherit.aes = FALSE, ...
  )
}

#' @rdname annotate_sketch_note
#' @export
annotate_sketch_tape <- function(x, y, xend, yend,
                                 width = 0.18,
                                 fill  = "#E3D6AF",
                                 alpha = 0.7,
                                 seed  = NULL,
                                 ...) {
  width <- check_note_dim(width, allow_null = FALSE, allow_zero = FALSE)
  pos  <- list(x = x, y = y, xend = xend, yend = yend)
  lens <- lengths(pos)
  n    <- max(lens)
  if (!all(lens %in% c(1L, n))) {
    cli::cli_abort("Each of {.arg x}, {.arg y}, {.arg xend}, {.arg yend} must
                    be length 1 or {n}.")
  }
  data <- as.data.frame(lapply(pos, rep_len, length.out = n))
  ggplot2::layer(
    data = data,
    mapping = ggplot2::aes(x = x, y = y, xend = xend, yend = yend),
    stat = "identity", geom = GeomSketchTape, position = "identity",
    show.legend = FALSE, inherit.aes = FALSE,
    params = list(width = width, seed = seed, fill = fill, alpha = alpha, ...)
  )
}

# ---- GeomSketchTape ---------------------------------------------------------

#' @rdname annotate_sketch_note
#' @export
GeomSketchTape <- ggplot2::ggproto(
  "GeomSketchTape", ggplot2::Geom,

  required_aes = c("x", "y", "xend", "yend"),

  default_aes = ggplot2::aes(colour = NA, fill = "#E3D6AF", alpha = 0.7),

  draw_key = function(data, params, size) {
    params$fill_style <- "solid"
    draw_key_sketch_polygon(data, params, size)
  },

  parameters = function(self, extra = FALSE) {
    c("width", "seed", "na.rm")
  },

  draw_panel = function(data, panel_params, coord, width = 0.18, seed = NULL,
                        ...) {
    if (nrow(data) == 0L) return(nullGrob())
    width <- check_note_dim(width, allow_null = FALSE, allow_zero = FALSE)
    seed  <- resolve_seed(seed)
    from  <- coord$transform(data.frame(x = data$x, y = data$y), panel_params)
    to    <- coord$transform(data.frame(x = data$xend, y = data$yend),
                             panel_params)
    w_vec <- rep_len(width, nrow(data))
    grobs <- lapply(seq_len(nrow(data)), function(i) {
      sketch_tape_grob(
        x = from$x[i], y = from$y[i], xend = to$x[i], yend = to$y[i],
        width = w_vec[i], seed = seed_offset(seed, i * 53L),
        gp = grid::gpar(fill = scales::alpha(data$fill[i], data$alpha[i]))
      )
    })
    do.call(gList, grobs)
  }
)
