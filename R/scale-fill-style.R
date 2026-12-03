# Layer 3 - fill_style scales (v2.2)
# Scales for the mappable `fill_style` aesthetic across filled sketch geoms.
# `scale_fill_style_discrete()` is discovered automatically by ggplot2 when a
# discrete variable is mapped to `fill_style` (the scale_<aes>_<type>
# convention); when every mapped value is already a fill style name it draws
# those styles directly.

#' Available fill styles for sketch geoms
#'
#' Returns the fill styles supported by [sketch_fill()] and the filled sketch
#' geoms, ordered with visually distinct hatch and texture styles first so
#' [scale_fill_style_discrete()] assigns easy-to-distinguish patterns to the
#' first few discrete levels.
#'
#' @return A character vector of fill style names.
#' @family sketch-scales
#' @export
#' @examples
#' sketch_fill_styles()
sketch_fill_styles <- function() {
  c(
    "hachure", "cross_hatch", "dots", "dashed", "zigzag",
    "stipple", "pencil_shade", "scribble", "zigzag_line",
    "solid", "watercolor"
  )
}

#' Validate a character vector of fill style names
#' @noRd
check_fill_style_vec <- function(x, arg = rlang::caller_arg(x),
                                 call = rlang::caller_env()) {
  if (!is.character(x) || length(x) == 0L || any(is.na(x))) {
    cli::cli_abort(
      "{.arg {arg}} must be a non-empty character vector of fill styles from {.fn sketch_fill_styles}.",
      call = call
    )
  }
  for (s in unique(x)) {
    check_fill_style(s, arg = arg, call = call)
  }
  invisible(x)
}

#' Resolve per-row fill_style from layer data with fallback
#' @noRd
resolve_row_fill_style <- function(x, fallback = "hachure") {
  if (is.null(x) || length(x) == 0L) return(fallback)
  fs <- as.character(x)
  fs[is.na(fs)] <- fallback
  for (s in unique(fs)) {
    check_fill_style(s, arg = "fill_style", call = NULL)
  }
  fs
}

#' Delegate a GeomSketchRect-backed panel while respecting per-row fill_style
#' @noRd
draw_rect_panel_with_fill_style <- function(parent, data, panel_params, coord,
                                            fill_style = "hachure",
                                            seed = NULL, ...) {
  fs <- resolve_row_fill_style(data[["fill_style"]], fill_style %||% "hachure")
  fs <- rep_len(fs, nrow(data))
  data$fill_style <- fs
  parent$draw_panel(
    data, panel_params, coord,
    fill_style = fs[1L], seed = seed, ...
  )
}

#' Scales for the `fill_style` aesthetic
#'
#' Map a discrete variable to sketch fill textures (see [sketch_fill_styles()])
#' with `aes(fill_style = )` on filled sketch geoms. `scale_fill_style_discrete()`
#' is picked up automatically by ggplot2: when every non-missing value of the
#' mapped variable is already a fill style name (such as `"hachure"`, `"dots"`,
#' or `"cross_hatch"`), it draws those styles directly; otherwise it assigns
#' distinct styles in order from `setdiff(sketch_fill_styles(), "watercolor")`
#' (or from `styles`), recycling with a warning if there are more levels than
#' styles. `"watercolor"` is excluded from the automatic discrete palette
#' because not all geoms (such as [geom_sketch_point()]) support watercolour
#' washes; select it explicitly via `scale_fill_style_manual()`,
#' `scale_fill_style_identity()`, or `scale_fill_style_discrete(styles = )`.
#'
#' Use `scale_fill_style_manual()` to pair specific levels with specific fill
#' styles, and `scale_fill_style_identity()` to use fill style names directly
#' without a legend.
#'
#' @param ... Passed to [ggplot2::discrete_scale()] (e.g. `name`, `labels`,
#'   `guide`).
#' @param styles Optional character vector of fill styles (each one of
#'   [sketch_fill_styles()]) to hand out in order. `NULL` (default) uses mapped
#'   values directly when every level is a valid style name, and otherwise
#'   assigns from [sketch_fill_styles()] excluding `"watercolor"`.
#' @param values Fill styles for `scale_fill_style_manual()`: a character vector
#'   of fill style names, named by the levels they represent or matched to
#'   `breaks` in order.
#' @param breaks,na.value See [ggplot2::scale_discrete_manual()].
#' @param guide As for [ggplot2::scale_discrete_identity()]: `"none"` (default)
#'   draws no legend; `"legend"` draws one.
#' @return A `ggplot2` scale object.
#' @family sketch-scales
#' @export
#' @examples
#' library(ggplot2)
#' df <- data.frame(
#'   x = c("A", "B", "C"),
#'   y = c(3, 5, 4)
#' )
#' ggplot(df, aes(x, y, fill = x, fill_style = x)) +
#'   geom_sketch_col(seed = 1L) +
#'   scale_fill_style_manual(
#'     values = c(A = "hachure", B = "cross_hatch", C = "dots")
#'   ) +
#'   theme_sketch()
scale_fill_style_discrete <- function(..., styles = NULL) {
  by_name <- is.null(styles)
  if (!by_name) {
    check_fill_style_vec(styles)
    styles <- as.character(styles)
  }
  pal <- function(n) {
    have <- styles %||% setdiff(sketch_fill_styles(), "watercolor")
    if (n > length(have)) {
      cli::cli_warn(c(
        "More levels ({n}) than fill styles ({length(have)}); fill styles will be recycled.",
        i = "Pass {.arg styles} a longer vector to avoid repeats."
      ))
    }
    have[((seq_len(n) - 1L) %% length(have)) + 1L]
  }
  sc <- ggplot2::discrete_scale(
    aesthetics = "fill_style",
    palette    = pal,
    super      = ScaleDiscreteFillStyle,
    ...
  )
  sc$by_name <- by_name
  sc
}

#' @rdname scale_fill_style_discrete
#' @export
scale_fill_style_manual <- function(..., values, breaks = ggplot2::waiver(),
                                    na.value = "hachure") {
  check_fill_style_vec(values)
  if (length(na.value) != 1L) {
    cli::cli_abort("{.arg na.value} must be a single fill style name or {.code NA}.")
  }
  if (!is.na(na.value)) {
    if (!is.character(na.value)) {
      cli::cli_abort("{.arg na.value} must be a single fill style name or {.code NA}.")
    }
    check_fill_style(na.value)
  }
  ggplot2::scale_discrete_manual(
    aesthetics = "fill_style",
    ...,
    values     = values,
    breaks     = breaks,
    na.value   = na.value
  )
}

#' @rdname scale_fill_style_discrete
#' @export
scale_fill_style_identity <- function(..., guide = "none") {
  ggplot2::scale_discrete_identity(
    aesthetics = "fill_style",
    ...,
    guide      = guide
  )
}

#' @rdname scale_fill_style_discrete
#' @export
scale_fill_style_continuous <- function(...) {
  cli::cli_abort(c(
    "A continuous (or date/time) variable cannot be mapped to the {.field fill_style} aesthetic.",
    i = "Map a discrete variable, or cut this one into groups with {.fn cut}."
  ))
}

# A discrete scale that draws values which are already fill style names as
# those styles directly.
ScaleDiscreteFillStyle <- ggplot2::ggproto(
  "ScaleDiscreteFillStyle", ggplot2::ScaleDiscrete,

  by_name = TRUE,

  map = function(self, x, limits = self$get_limits()) {
    lim <- limits[!is.na(limits)]
    if (isTRUE(self$by_name) && length(lim) &&
        all(as.character(lim) %in% sketch_fill_styles())) {
      out <- as.character(x)
      out[!out %in% lim] <- if (self$na.translate) self$na.value else NA
      return(out)
    }
    ggplot2::ggproto_parent(ggplot2::ScaleDiscrete, self)$map(x, limits)
  }
)
