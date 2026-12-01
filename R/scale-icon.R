# Layer 3 - icon scales (v2.1)
# Scales for the `icon` aesthetic of geom_sketch_icon() and the pictogram
# waffle. scale_icon_discrete() is found automatically when a discrete
# variable is mapped to `icon` (the scale_<aes>_<type> convention); when every
# value is an icon name it draws those icons.

# The order the default palette hands icons out in: distinct shapes first.
icon_palette <- c(
  "person", "house", "car", "tree", "heart", "star", "drop", "bolt", "cup",
  "book", "plane", "bike", "sun", "cloud", "flag", "pin", "leaf", "flame",
  "bus", "boat", "bulb", "hand", "face", "check", "cross", "people", "child",
  "square", "circle"
)

#' Scales for the `icon` aesthetic
#'
#' Map a discrete variable to icons (see [sketch_icons()]) with
#' `aes(icon = )` in [geom_sketch_icon()] or [geom_sketch_waffle()].
#' `scale_icon_discrete()` is used automatically: when every value of the
#' variable is an icon name, such as `"car"` or `"bike"`, it draws those icons;
#' otherwise it hands icons out in turn. Pass `icons` to choose them, or use
#' `scale_icon_manual()` to pair each value with an icon, and
#' `scale_icon_identity()` to draw the values as icon names without a legend.
#'
#' @param ... Passed to [ggplot2::discrete_scale()] (e.g. `name`, `labels`,
#'   `guide`).
#' @param icons Icons to hand out, in order, each one of [sketch_icons()].
#'   `NULL` (default) draws values that are icon names as themselves, and
#'   otherwise starts with icons that are easy to tell apart.
#' @param values Icons for `scale_icon_manual()`: a character vector of icon
#'   names, named by the values they draw or matched to `breaks` in order.
#' @param breaks,na.value See [ggplot2::scale_discrete_manual()].
#' @param guide As for [ggplot2::scale_discrete_identity()]: `"none"` (default)
#'   draws no legend; `"legend"` draws one.
#' @return A `ggplot2` scale object.
#' @family sketch-icons
#' @export
#' @examples
#' library(ggplot2)
#' pets <- data.frame(
#'   x = 1:4, y = c(3, 1, 4, 2),
#'   kind = c("cat", "dog", "fish", "bird")
#' )
#' ggplot(pets, aes(x, y, icon = kind)) +
#'   geom_sketch_icon(size = 10, seed = 1L) +
#'   scale_icon_discrete(icons = c("heart", "star", "drop", "leaf")) +
#'   theme_sketch()
#'
#' ggplot(pets, aes(x, y, icon = kind, colour = kind)) +
#'   geom_sketch_icon(size = 10, seed = 1L) +
#'   scale_icon_manual(values = c(cat = "face", dog = "hand",
#'                                fish = "boat", bird = "plane")) +
#'   theme_sketch()
scale_icon_discrete <- function(..., icons = NULL) {
  by_name <- is.null(icons)
  if (!by_name) {
    check_icon_names(icons)
    icons <- as.character(icons)
  }
  pal <- function(n) {
    have <- icons %||% c(icon_palette, sort(ls(icon_registry, all.names = TRUE)))
    if (n > length(have)) {
      cli::cli_abort(c(
        "{n} values need {n} icons, but there {?is/are} only
         {length(have)}.",
        i = if (by_name) "Pass {.arg icons}, or add icons with
                          {.fn register_sketch_icon}."
            else "Pass {.arg icons} a longer vector."
      ), call = NULL)
    }
    have[seq_len(n)]
  }
  sc <- ggplot2::discrete_scale(aesthetics = "icon", palette = pal,
                                super = ScaleDiscreteIcon, ...)
  sc$by_name <- by_name
  sc
}

#' @rdname scale_icon_discrete
#' @export
scale_icon_manual <- function(..., values, breaks = ggplot2::waiver(),
                              na.value = NA) {
  check_icon_names(values)
  if (length(na.value) != 1L) {
    cli::cli_abort("{.arg na.value} must be a single icon name or {.code NA}.")
  }
  if (!is.na(na.value)) {
    if (!is.character(na.value)) {
      cli::cli_abort("{.arg na.value} must be a single icon name or {.code NA}.")
    }
    check_icon_names(na.value)
  }
  ggplot2::scale_discrete_manual(aesthetics = "icon", ..., values = values,
                                 breaks = breaks, na.value = na.value)
}

#' @rdname scale_icon_discrete
#' @export
scale_icon_identity <- function(..., guide = "none") {
  ggplot2::scale_discrete_identity(aesthetics = "icon", ..., guide = guide)
}

#' @rdname scale_icon_discrete
#' @export
scale_icon_continuous <- function(...) {
  cli::cli_abort(c(
    "A continuous variable cannot be mapped to the {.field icon} aesthetic.",
    i = "Map a discrete variable, or cut this one into groups with
         {.fn cut}."
  ))
}

# A discrete scale that draws values which are icon names as those icons.
ScaleDiscreteIcon <- ggplot2::ggproto(
  "ScaleDiscreteIcon", ggplot2::ScaleDiscrete,

  by_name = TRUE,

  map = function(self, x, limits = self$get_limits()) {
    lim <- limits[!is.na(limits)]
    if (isTRUE(self$by_name) && length(lim) &&
        all(as.character(lim) %in% sketch_icons())) {
      out <- as.character(x)
      out[!out %in% lim] <- if (self$na.translate) self$na.value else NA
      return(out)
    }
    ggplot2::ggproto_parent(ggplot2::ScaleDiscrete, self)$map(x, limits)
  }
)
