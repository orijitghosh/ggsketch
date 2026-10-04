# Layer 3 - reproducible handwriting fonts (v1.6)
# The sketch look of text comes from a handwriting *font* (ADR-0005). Relying on
# an OS-installed face is not reproducible across machines/CI. These helpers let
# a user register a font file once (via systemfonts) so the same family is
# available to font-aware devices (ragg, svglite, cairo) everywhere - no system
# install required. systemfonts is an optional dependency (Suggests).

#' Register a handwriting font for reproducible sketch text
#'
#' Registers a font file under a family name with \pkg{systemfonts}, so
#' font-aware devices (ragg, svglite, cairo) can draw it by that name without
#' the font being installed system-wide. Pass the name to `family =` or
#' `base_family =`. Registered under one of the handwriting names ggsketch
#' looks for (such as `"Caveat"`, the first it tries; see
#' [ggsketch_check_fonts()]), it is found like an installed face, so it can
#' become the default face of [geom_sketch_text()] and
#' `theme_sketch(base_family = "auto")`, the one [sketch_font()] returns. Call
#' it once per session (e.g. in a script or `.Rprofile`); ship the
#' `.ttf`/`.otf` alongside your project for fully reproducible output.
#'
#' @param family Family name to register the font under (e.g. `"Caveat"`). This
#'   is the name you then pass to `family =` or `base_family =`.
#' @param plain Path to the regular/plain font file (`.ttf` or `.otf`).
#' @param bold,italic,bolditalic Optional paths to the bold/italic faces;
#'   default to `plain`.
#' @param ... Passed to [systemfonts::register_font()].
#' @return Invisibly, the registered `family` name.
#' @family sketch-theme
#' @export
#' @examplesIf requireNamespace("systemfonts", quietly = TRUE)
#' # Register any font file under a family name you choose. Here we reuse a font
#' # already on the system; in practice point `plain` at a handwriting .ttf/.otf
#' # (e.g. Caveat from Google Fonts).
#' f <- systemfonts::system_fonts()$path[1]
#' register_sketch_font("MySketchFont", f)
register_sketch_font <- function(family, plain,
                                 bold       = plain,
                                 italic     = plain,
                                 bolditalic = plain,
                                 ...) {
  if (!requireNamespace("systemfonts", quietly = TRUE)) {
    cli::cli_abort(c(
      "{.pkg systemfonts} is required to register fonts.",
      "i" = "Install it with {.code install.packages(\"systemfonts\")}."
    ))
  }
  if (!file.exists(plain)) {
    cli::cli_abort("Font file {.path {plain}} does not exist.")
  }
  systemfonts::register_font(
    name = family, plain = plain, bold = bold,
    italic = italic, bolditalic = bolditalic, ...
  )
  cli::cli_inform(c("v" = "Registered font family {.val {family}}."))
  invisible(family)
}

#' The handwriting font sketch text is drawn in
#'
#' Returns the font family that [geom_sketch_text()] and [geom_sketch_label()]
#' use when no `family` is given, and that `theme_sketch(base_family = "auto")`
#' uses: the first installed handwriting face from the list
#' [ggsketch_check_fonts()] checks. Pass it to your own text layers, theme
#' elements or grid text so they match the sketch layers.
#'
#' Some installed faces (notably variable fonts such as Caveat) can't be drawn
#' by name on ragg or svglite, so ggsketch registers a drawable copy with
#' \pkg{systemfonts} under the family name plus `" (ggsketch)"` and returns that
#' name instead. Either way the family needs a font-aware device (ragg,
#' svglite or cairo); the base `pdf()` and `postscript()` devices can't draw
#' it.
#'
#' @return A single font family name, or `""` (the device default) when no
#'   handwriting font is installed or \pkg{systemfonts} is not available. It
#'   never errors.
#' @family sketch-theme
#' @export
#' @examples
#' sketch_font()
#'
#' # Match your own text to the sketch layers:
#' library(ggplot2)
#' p <- ggplot(mtcars, aes(wt, mpg)) +
#'   geom_sketch_point(seed = 1L) +
#'   annotate("text", x = 4.5, y = 30, label = "a note in the same hand",
#'            family = sketch_font()) +
#'   theme_sketch()
#' # Draw `p` on a font-aware device, such as ragg::agg_png() or
#' # svglite::svglite().
sketch_font <- function() {
  resolve_sketch_font()
}
