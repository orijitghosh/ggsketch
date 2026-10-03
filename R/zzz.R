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
