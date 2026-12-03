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
#'   \item{`ggsketch.wash_grain`}{Paper-tooth grain factor in `[0, 1]` used to
#'     feather watercolour washes and textured medium strokes. Default `NULL`:
#'     automatically tracks the active panel viewport's [paper_grain()] (or `0`
#'     on a plain ground). Set to a number to override.}
#'   \item{`ggsketch.wash_bleed`}{Logical; when `TRUE` (the default),
#'     overlapping watercolour washes mingle pigment along their shared
#'     boundaries. Set to `FALSE` to disable wet-on-wet bleed.}
#'   \item{`ggsketch.max_bleed_pairs`}{Maximum number of overlapping watercolour
#'     polygon pairs per grob for which wet-on-wet bleed is computed (evenly
#'     sampled across the panel when exceeded). Default `200L`; `Inf` disables
#'     the cap.}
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
  # Allow plain ggplot2 elements to merge onto element_sketch_* elements.
  register_sketch_merge_methods()
  # Ensure new grid makeContent methods are registered even prior to NAMESPACE
  # regeneration (harmlessly idempotent once roxygen2 updates NAMESPACE).
  ns_grid <- asNamespace("grid")
  registerS3method("makeContent", "SketchPaperGrob",
                   makeContent.SketchPaperGrob, envir = ns_grid)
  registerS3method("makeContent", "SketchLineElementGrob",
                   makeContent.SketchLineElementGrob, envir = ns_grid)
  # Clear per-viewport paper grain state at the start of each new page.
  register_newpage_hook()
}
