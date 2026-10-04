#' @section Options:
#' \describe{
#'   \item{`ggsketch.seed`}{The seed a sketch layer uses when its `seed` is
#'     `NULL`. Default `1L`.}
#'   \item{`ggsketch.base_family`}{The default `base_family` of
#'     [theme_sketch()]. Default `""`, the device font; `"auto"` uses the
#'     handwriting face [sketch_font()] returns.}
#'   \item{`ggsketch.max_strokes`}{The most strokes one fill grob draws (a
#'     single bar or tile, or a layer's shapes in one panel). Default `20000`.
#'     A fill that would draw more, from a tiny `hachure_gap`, a very large
#'     device or thousands of hatched shapes, has all its gaps widened by one
#'     factor until it fits, with a warning (shown at most once every 8 hours).
#'     `Inf` turns the cap off.}
#'   \item{`ggsketch.tremor`}{Drift and fatigue in the drawing hand, a
#'     [sketch_tremor()]. Default `NULL`: none, so strokes draw as they always
#'     have.}
#' }
#' @keywords internal
"_PACKAGE"

## usethis namespace: start
#' @importFrom rlang %||% .data
#' @importFrom grid gpar unit grob gList gTree setChildren makeContent nullGrob polylineGrob polygonGrob pathGrob linesGrob segmentsGrob circleGrob rectGrob addGrob convertX convertY convertWidth convertHeight current.viewport is.unit
#' @importFrom ggplot2 %+replace%
#' @importFrom scales rescale alpha
#' @importFrom withr with_seed
## usethis namespace: end
NULL

.onLoad <- function(libname, pkgname) {
  # Let the theme's ink and paper drive the geoms' default colours on
  # ggplot2 >= 4.0 (see R/theme-ink.R).
  use_theme_colour_defaults()
}
