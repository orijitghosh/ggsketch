# Theme-driven default colours (ggplot2 >= 4.0).
#
# ggplot2 4.0 lets a theme set the ink and paper colours that unmapped geoms
# draw with: `theme(geom = element_geom(ink =, paper =))`. Its own geoms read
# them through `from_theme()` in their `default_aes`. The sketch geoms spell
# their defaults as plain colours so they also work on ggplot2 3.5; on load,
# `use_theme_colour_defaults()` rewrites those colours into the equivalent
# theme lookups when the installed ggplot2 supports them. Under the default
# theme (black ink on white paper) every lookup resolves to exactly the colour
# it replaces, so plots that don't touch the theme are unchanged.

#' Does the installed ggplot2 support theme-driven geom defaults?
#' @noRd
has_theme_geom_defaults <- function() {
  utils::packageVersion("ggplot2") >= "4.0.0"
}

#' The theme lookup equivalent to a literal default colour
#'
#' Maps `"black"` to the theme ink, `"white"` to the paper, ggplot2's
#' `"#3366FF"` to the accent, and `"greyNN"` to the ink/paper mix that
#' reproduces that grey exactly on black ink and white paper. A theme's
#' explicit `colour` / `fill` in `element_geom()` wins, as for ggplot2's own
#' geoms. Anything else (NA, a hue) returns `NULL`: it stays a fixed colour.
#'
#' The quosure's environment is the ggplot2 namespace, where `from_theme()`,
#' `col_mix()` and `%||%` resolve, so no 4.0-only symbol is referenced here.
#' @param aesthetic `"colour"` or `"fill"`.
#' @param value The literal default.
#' @return A quosure, or `NULL`.
#' @noRd
themed_colour_default <- function(aesthetic, value) {
  if (!is.character(value) || length(value) != 1L || is.na(value)) {
    return(NULL)
  }
  key <- tolower(value)
  base <- if (key == "black") {
    quote(ink)
  } else if (key == "white") {
    quote(paper)
  } else if (key == "#3366ff") {
    quote(accent)
  } else if (grepl("^gr[ae]y([0-9]|[1-9][0-9]|100)$", key)) {
    level <- unname(grDevices::col2rgb(key)[1L, 1L])
    call("col_mix", quote(ink), quote(paper), level / 255)
  } else {
    return(NULL)
  }
  rlang::new_quosure(
    call("from_theme", call("%||%", as.name(aesthetic), base)),
    env = asNamespace("ggplot2")
  )
}

#' Rewrite the sketch geoms' colour defaults as theme lookups
#'
#' Walks every `GeomSketch*` object in the namespace and, for those defining
#' their own `default_aes`, replaces literal colour / fill defaults with
#' `themed_colour_default()`. Children that inherit `default_aes` pick the
#' change up through their parent. A no-op before ggplot2 4.0.
#' @param ns The namespace to patch.
#' @return Invisibly, the names of the geoms that were updated.
#' @noRd
use_theme_colour_defaults <- function(ns = asNamespace("ggsketch")) {
  if (!has_theme_geom_defaults()) return(invisible(character()))
  updated <- character()
  for (name in ls(ns, pattern = "^GeomSketch")) {
    geom <- get(name, envir = ns)
    if (!inherits(geom, "Geom") ||
        !exists("default_aes", envir = geom, inherits = FALSE)) {
      next
    }
    defaults <- geom$default_aes
    changed  <- FALSE
    for (aesthetic in intersect(names(defaults), c("colour", "fill"))) {
      value <- defaults[[aesthetic]]
      if (rlang::is_quosure(value)) value <- rlang::quo_get_expr(value)
      themed <- themed_colour_default(aesthetic, value)
      if (!is.null(themed)) {
        defaults[[aesthetic]] <- themed
        changed <- TRUE
      }
    }
    if (changed) {
      geom$default_aes <- defaults
      updated <- c(updated, name)
    }
  }
  invisible(updated)
}

#' A theme setting the default geom ink and paper
#'
#' On ggplot2 >= 4.0 returns `theme(geom = element_geom(ink =, paper =))`;
#' earlier versions have no such element, so it returns `NULL` (adding `NULL`
#' to a theme or plot is a no-op). `element_geom()` is looked up at run time so
#' R CMD check against ggplot2 3.5 sees no static reference to it.
#' @param ink,paper Colours; `NULL` leaves that property to the base theme.
#' @return A `theme`, or `NULL`.
#' @noRd
geom_ink_theme <- function(ink = NULL, paper = NULL) {
  if (!has_theme_geom_defaults()) return(NULL)
  element_geom <- getExportedValue("ggplot2", "element_geom")
  args <- list(ink = ink, paper = paper)
  args <- args[!vapply(args, is.null, logical(1L))]
  ggplot2::theme(geom = do.call(element_geom, args))
}
