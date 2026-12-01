# Layer 3 - theme_sketch() (P2-T5, P6-T1)
# Typography + panel aesthetics with light and dark presets. The sketch *look*
# of the marks comes from the geoms (Layer 2 rough grobs); the theme provides a
# matching muted palette.

#' Pick the first available handwriting font, or fall back to the device default
#'
#' Cosmetic only (ADR-0005): the sketch look comes from geometry, not fonts.
#' Returns `""` (device default) when none of `fonts` are installed, or when
#' `systemfonts` is not available - never errors. The default list tries the
#' preferred (brand) handwriting faces first, then falls back to handwriting
#' fonts that ship with Windows / macOS so a sketchy face is usually found
#' without the user installing anything.
#'
#' Variable fonts (e.g. Caveat ships as `Caveat-VariableFont_wght.ttf`) cannot be
#' rendered by name on ragg/svglite - the device silently falls back to the
#' default family, which is why a handwriting face often "does not show up".
#' systemfonts does not reliably flag variable fonts, so we pin the matched
#' family to a renderable instance under a derived name and return that. The pin
#' is idempotent (cached in the registry) and a no-op alias for plain fonts.
#' @param fonts Candidate families, tried in order.
#' @return A single font family string (`""` = device default).
#' @noRd
resolve_sketch_font <- function(fonts = sketch_font_candidates()) {
  if (!requireNamespace("systemfonts", quietly = TRUE)) return("")
  sys <- systemfonts::system_fonts()
  # Fonts registered via register_sketch_font() (or a previous pin below) live
  # in the systemfonts registry, not system_fonts(); honour both.
  reg <- tryCatch(systemfonts::registry_fonts(), error = function(e) NULL)
  registered <- unique(reg$family)

  for (f in fonts) {
    if (f %in% registered) return(f)              # already renderable by name
    if (!(f %in% sys$family)) next
    pinned <- paste0(f, " (ggsketch)")
    if (pinned %in% registered) return(pinned)
    if (pin_sketch_font(f, sys, pinned)) return(pinned)
    return(f)                                     # best effort if the pin fails
  }
  ""
}

#' Default font family for geom-drawn annotation labels
#'
#' Follows the same convention as [theme_sketch()]'s `base_family` so a label
#' matches the rest of the plot's text and never forces a registered family onto
#' a device that cannot render it (e.g. the postscript device R CMD check uses
#' for examples). An explicit `family` wins; otherwise use
#' `getOption("ggsketch.base_family", "")`, resolving the handwriting font only
#' when that option is `"auto"`.
#' @noRd
resolve_label_family <- function(family = NULL) {
  if (!is.null(family)) return(family)
  base <- getOption("ggsketch.base_family", "")
  if (identical(base, "auto")) resolve_sketch_font() else base
}

#' Pin an installed family to a renderable instance under `name`
#'
#' Works around devices not rendering some installed faces (notably variable
#' fonts) by name. Prefers `systemfonts::register_variant()` (handles variable
#' axes), falling back to `register_font()` with the regular face's file path.
#' Returns `TRUE` on success.
#' @noRd
pin_sketch_font <- function(family, sys, name) {
  if ("register_variant" %in% getNamespaceExports("systemfonts")) {
    ok <- tryCatch({
      systemfonts::register_variant(name = name, family = family)
      TRUE
    }, error = function(e) FALSE)
    if (ok) return(TRUE)
  }
  rows  <- sys[sys$family == family, , drop = FALSE]
  plain <- rows[grepl("regular|book|normal", tolower(rows$style)), , drop = FALSE]
  if (nrow(plain) == 0L) plain <- rows[1L, , drop = FALSE]
  tryCatch({
    systemfonts::register_font(name = name, plain = plain$path[[1L]])
    TRUE
  }, error = function(e) FALSE)
}

#' Default handwriting-font candidates, most preferred first
#'
#' Preferred (brand) faces lead, then handwriting fonts preinstalled on Windows
#' and macOS so the resolver usually finds one without the user installing
#' anything. `Comic Sans MS` is the last resort (near-universal).
#' @return Character vector of font families.
#' @noRd
sketch_font_candidates <- function() {
  c(
    # preferred / brand (best match for the pkgdown theme)
    "Caveat", "xkcd", "Humor Sans", "Permanent Marker", "Indie Flower",
    # macOS preinstalled
    "Chalkboard", "Chalkboard SE", "Bradley Hand",
    # Windows preinstalled
    "Segoe Print", "Ink Free", "Bradley Hand ITC", "Segoe Script",
    # near-universal last resort
    "Comic Sans MS"
  )
}

#' Mix two colours in sRGB space
#' @noRd
mix_colour <- function(col1, col2, weight = 0.14) {
  rgb1 <- grDevices::col2rgb(col1)[, 1L]
  rgb2 <- grDevices::col2rgb(col2)[, 1L]
  m    <- rgb1 * (1 - weight) + rgb2 * weight
  grDevices::rgb(m[1L], m[2L], m[3L], maxColorValue = 255)
}

#' A hand-drawn theme for ggplot2
#'
#' A sketch-style theme based on [ggplot2::theme_bw()] with a muted palette to
#' match the rough geoms.  Light (default) and dark presets
#' are available via `dark`.  The sketchiness of the *marks* comes from the
#' geoms themselves; this theme styles the surrounding frame, typography, and
#' background.
#'
#' @param base_size Base font size (default 11).
#' @param base_family Base font family. Defaults to
#'   `getOption("ggsketch.base_family", "")`; `""` uses the device default.
#'   `"auto"` picks the first installed handwriting font, the one
#'   [sketch_font()] returns, falling back to the device default. Set
#'   `options(ggsketch.base_family = "auto")` to make every sketch plot's text
#'   (titles, axes, legend) use handwriting, not just the labels drawn by
#'   [geom_sketch_text()] / [geom_sketch_bracket()]. Or pass an explicit family
#'   name.
#' @param base_line_size Line size (default `base_size / 22`).
#' @param base_rect_size Rect size (default `base_size / 22`).
#' @param dark If `TRUE`, use the dark "chalkboard" preset. Default `FALSE`
#'   (light "paper" preset). On ggplot2 >= 4.0 the geoms' default ink switches
#'   to a light colour too, so marks without a mapped or set colour stay
#'   visible.
#' @param rough_frame If `TRUE`, draw the *frame* itself hand-drawn: the major
#'   gridlines, panel border, axis ticks, facet strip backgrounds, and the
#'   continuous-scale colourbar frame and ticks become roughened sketch grobs
#'   (via [element_sketch_line()] / [element_sketch_rect()]) so the whole frame
#'   matches the marks. Default `FALSE`.
#' @param roughness Roughness for the rough frame (only used when
#'   `rough_frame = TRUE`). Default 0.5.
#' @param paper Paper ground drawn behind the data: one of [sketch_papers()]
#'   (`"none"` (default), `"notebook"`, `"graph"`, `"dotted"`, `"aged"`,
#'   `"blueprint"`, `"chalkboard"`, `"kraft"`, `"legal_pad"`, `"index_card"`,
#'   `"whiteboard"`). A non-`"none"` paper paints a simulated texture as the
#'   panel background, recolours the plot ground and text to suit it (light text on the dark blueprint / chalkboard grounds, and
#'   on ggplot2 >= 4.0 light default geom ink as well), and suppresses the
#'   default gridlines where the paper supplies its own ruling.
#' @param seed Integer seed for the rough frame, for reproducible wobble. `NULL`
#'   uses `getOption("ggsketch.seed", 1L)`.
#' @return A `ggplot2::theme` object.
#' @family sketch-theme
#' @export
#' @examples
#' library(ggplot2)
#' p <- ggplot(mtcars, aes(wt, mpg)) + geom_sketch_point(seed = 1L)
#' p + theme_sketch()
#' p + theme_sketch(dark = TRUE)
#' p + theme_sketch(rough_frame = TRUE)
#' p + theme_sketch(paper = "notebook")
theme_sketch <- function(base_size      = 11,
                          base_family    = getOption("ggsketch.base_family", ""),
                          base_line_size = base_size / 22,
                          base_rect_size = base_size / 22,
                          dark           = FALSE,
                          rough_frame    = FALSE,
                          roughness      = 0.5,
                          paper          = "none",
                          seed           = NULL) {
  if (identical(base_family, "auto")) base_family <- resolve_sketch_font()
  check_paper(paper)

  psp <- if (!identical(paper, "none")) paper_spec(paper)

  pal <- if (!is.null(psp)) {
    is_dark    <- isTRUE(psp$dark_ground)
    has_ruling <- !is.null(psp$rule) || !is.null(psp$grid) || !is.null(psp$dots)
    ink        <- psp$ink
    ink_soft   <- scales::alpha(ink, 0.72)
    border     <- if (is_dark) {
      scales::alpha(ink, 0.5)
    } else if (identical(ink, "grey20")) {
      "grey40"
    } else {
      scales::alpha(ink, 0.65)
    }
    list(
      paper      = psp$ground,
      ink        = ink,
      ink_soft   = ink_soft,
      grid_major = scales::alpha(ink, 0.12),
      grid_minor = NA,
      border     = border,
      strip_fill = mix_colour(psp$ground, ink, if (is_dark) 0.14 else 0.08),
      is_dark    = is_dark,
      has_ruling = has_ruling
    )
  } else if (isTRUE(dark)) {
    list(
      paper      = "#1E1E24",
      ink        = "#E8E6DF",
      ink_soft   = "#B8B6AF",
      grid_major = "#3A3A44",
      grid_minor = "#2C2C34",
      border     = "#9A9AA2",
      strip_fill = "#2C2C34",
      is_dark    = TRUE,
      has_ruling = FALSE
    )
  } else {
    list(
      paper      = "#FFFEF5",
      ink        = "grey20",
      ink_soft   = "grey40",
      grid_major = "grey85",
      grid_minor = "grey92",
      border     = "grey40",
      strip_fill = "grey90",
      is_dark    = FALSE,
      has_ruling = FALSE
    )
  }

  grid_major_el <- if (pal$has_ruling) {
    ggplot2::element_blank()
  } else {
    ggplot2::element_line(colour = pal$grid_major, linewidth = 0.3)
  }
  grid_minor_el <- if (!is.null(psp)) {
    ggplot2::element_blank()
  } else {
    ggplot2::element_line(colour = pal$grid_minor, linewidth = 0.2)
  }
  panel_bg_el <- if (!is.null(psp)) {
    element_sketch_paper(paper, seed = seed)
  } else {
    ggplot2::element_rect(fill = pal$paper, colour = NA)
  }
  legend_key_fill <- if (!is.null(psp)) NA else pal$paper

  t <- ggplot2::theme_bw(
    base_size      = base_size,
    base_family    = base_family,
    base_line_size = base_line_size,
    base_rect_size = base_rect_size
  ) %+replace%
    ggplot2::theme(
      panel.grid.major  = grid_major_el,
      panel.grid.minor  = grid_minor_el,
      panel.border      = ggplot2::element_rect(colour = pal$border, fill = NA,
                                                linewidth = 0.8),
      panel.background  = panel_bg_el,
      plot.background   = ggplot2::element_rect(fill = pal$paper, colour = NA),
      axis.ticks        = ggplot2::element_line(colour = pal$border,
                                                linewidth = 0.4),
      axis.text         = ggplot2::element_text(colour = pal$ink_soft,
                                                size = base_size * 0.8),
      axis.title        = ggplot2::element_text(colour = pal$ink,
                                                size = base_size),
      plot.title        = ggplot2::element_text(colour = pal$ink, face = "bold",
                                                size = base_size * 1.2,
                                                hjust = 0,
                                                margin = ggplot2::margin(b = 8)),
      plot.subtitle     = ggplot2::element_text(colour = pal$ink_soft,
                                                size = base_size * 0.9,
                                                hjust = 0,
                                                margin = ggplot2::margin(b = 8)),
      plot.caption      = ggplot2::element_text(colour = pal$ink_soft,
                                                size = base_size * 0.7,
                                                hjust = 1),
      strip.background  = ggplot2::element_rect(fill = pal$strip_fill,
                                                colour = pal$border,
                                                linewidth = 0.6),
      strip.text        = ggplot2::element_text(
        colour = pal$ink,
        size   = ggplot2::rel(0.8),
        margin = ggplot2::margin(
          0.4 * base_size, 0.4 * base_size,
          0.4 * base_size, 0.4 * base_size
        )
      ),
      legend.background = ggplot2::element_rect(fill = pal$paper, colour = NA),
      legend.key        = ggplot2::element_rect(fill = legend_key_fill,
                                                colour = NA),
      legend.text       = ggplot2::element_text(colour = pal$ink_soft),
      legend.title      = ggplot2::element_text(colour = pal$ink),
      complete          = TRUE
    )

  if (isTRUE(rough_frame)) {
    rough_grid_el <- if (pal$has_ruling) {
      ggplot2::element_blank()
    } else {
      element_sketch_line(
        colour = pal$grid_major, linewidth = 0.3,
        roughness = roughness * 0.8, bowing = roughness, seed = seed
      )
    }

    t <- t %+replace% ggplot2::theme(
      panel.grid.major = rough_grid_el,
      panel.border = element_sketch_rect(
        colour = pal$border, fill = NA, linewidth = 0.8,
        roughness = roughness, bowing = roughness * 0.6,
        seed = seed_offset(resolve_seed(seed), 9001L)
      ),
      axis.ticks = element_sketch_line(
        colour = pal$border, linewidth = 0.4,
        roughness = roughness, bowing = roughness,
        seed = seed_offset(resolve_seed(seed), 4242L)
      ),
      # Facet strips get a hand-drawn box too, so a faceted plot's frame matches
      # the marks (element_sketch_rect doubles as a strip.background element).
      strip.background = element_sketch_rect(
        colour = pal$border, fill = pal$strip_fill, linewidth = 0.6,
        roughness = roughness, bowing = roughness * 0.6,
        seed = seed_offset(resolve_seed(seed), 1357L)
      ),
      # Continuous-scale colourbars: roughen the frame and ticks so the legend
      # matches the marks (these are theme elements in ggplot2 >= 3.5).
      legend.frame = element_sketch_rect(
        colour = pal$border, fill = NA, linewidth = 0.6,
        roughness = roughness, bowing = roughness * 0.6,
        seed = seed_offset(resolve_seed(seed), 2468L)
      ),
      legend.ticks = element_sketch_line(
        colour = pal$paper, linewidth = 0.5,
        roughness = roughness, bowing = roughness,
        seed = seed_offset(resolve_seed(seed), 8642L)
      )
    )
  }

  # On a dark ground the geoms' default ink flips light too (ggplot2 >= 4.0),
  # so unmapped marks don't vanish into the background.
  if (pal$is_dark) {
    geom_theme <- geom_ink_theme(ink = pal$ink, paper = pal$paper)
    if (!is.null(geom_theme)) t <- t + geom_theme
  }

  t
}

#' Check for optional handwriting fonts
#'
#' Diagnoses whether a handwriting-style font is available on this device.
#' The sketch *look* in ggsketch comes from geometry, not fonts, so this is
#' purely cosmetic (ADR-0005).
#'
#' A font counts as available when it is installed or was registered with
#' [register_sketch_font()]. When one is, the report also names the family
#' sketch text is drawn in, which [sketch_font()] returns.
#'
#' @param fonts Character vector of font families to check. Defaults to the
#'   same candidate list [geom_sketch_text()] resolves against - preferred
#'   handwriting faces first, then fonts preinstalled on Windows / macOS.
#' @return Invisibly returns a logical vector (font available?); prints a
#'   formatted report.
#' @family sketch-theme
#' @export
ggsketch_check_fonts <- function(fonts = sketch_font_candidates()) {
  if (!requireNamespace("systemfonts", quietly = TRUE)) {
    cli::cli_inform(c(
      "!" = "Install {.pkg systemfonts} to detect system fonts.",
      "i" = "ggsketch works fine without a handwriting font."
    ))
    return(invisible(stats::setNames(rep(NA, length(fonts)), fonts)))
  }

  sys_fonts  <- systemfonts::system_fonts()
  registered <- tryCatch(systemfonts::registry_fonts()$family,
                         error = function(e) NULL)
  available  <- stats::setNames(fonts %in% c(sys_fonts$family, registered),
                                fonts)

  if (any(available)) {
    found  <- names(available)[available]
    in_use <- sketch_font()
    cli::cli_inform(c(
      "v" = "Available handwriting fonts:",
      stats::setNames(found, rep("*", length(found))),
      if (nzchar(in_use)) c("i" = "Sketch text uses {.val {in_use}}.")
    ))
  } else {
    cli::cli_inform(c(
      "!" = "No handwriting fonts found. ggsketch will use the default device font.",
      "i" = "The sketch look comes from geometry, not fonts."
    ))
  }
  invisible(available)
}
