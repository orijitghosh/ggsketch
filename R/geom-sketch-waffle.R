# Layer 3 - geom_sketch_waffle() (v2.0; icons and partial cells v2.1)
# A waffle chart: a square grid where each cell is coloured by category, so the
# count of cells reads as a part-to-whole proportion. StatSketchWaffle tallies
# the categories and lays them out on an integer grid. GeomSketchWaffle draws
# the cells as GeomSketchTile does, with the usual roughened outline and
# hachure / watercolour fill, or as icons (see geom-sketch-icon.R) for a
# pictogram. No new dependencies (cf. waffle::geom_waffle()).

# ---- Validation helpers ------------------------------------------------------

check_positive_int <- function(x, arg = rlang::caller_arg(x),
                               call = rlang::caller_env()) {
  if (!is.numeric(x) || length(x) != 1L || !is.finite(x) ||
      x < 1 || x != floor(x)) {
    cli::cli_abort(
      "{.arg {arg}} must be a single positive integer (>= 1).",
      call = call
    )
  }
  as.integer(x)
}

# ---- StatSketchWaffle --------------------------------------------------------

#' @rdname geom_sketch_waffle
#' @export
StatSketchWaffle <- ggplot2::ggproto(
  "StatSketchWaffle", ggplot2::Stat,

  required_aes = "fill",

  non_missing_aes = "weight",

  default_aes = ggplot2::aes(weight = 1),

  setup_data = function(data, params) {
    if (!is.null(data$weight)) {
      w <- as.numeric(data$weight)
      if (any(is.finite(w) & w < 0)) {
        cli::cli_abort(
          "{.field weight} values in {.fn geom_sketch_waffle} must be non-negative."
        )
      }
    }
    data
  },

  # No `...`: ggplot2 reads recognised stat params from these formals.
  compute_panel = function(data, scales, n_rows = 10L, cells = 100L,
                            flip = FALSE, partial = FALSE, na.rm = FALSE) {
    n_rows <- check_positive_int(n_rows)
    cells  <- check_positive_int(cells)
    if (nrow(data) == 0L) return(data)

    w  <- as.numeric(data$weight %||% rep(1, nrow(data)))
    ok <- is.finite(w)
    if (!all(ok)) {
      data <- data[ok, , drop = FALSE]
      w    <- w[ok]
    }
    if (nrow(data) == 0L) return(data)
    if (any(w < 0)) {
      cli::cli_abort(
        "{.field weight} values in {.fn geom_sketch_waffle} must be non-negative."
      )
    }

    fills  <- unique(data$fill)                       # first-appearance order
    counts <- vapply(fills, function(f) sum(w[data$fill %in% f]), numeric(1))
    total  <- sum(counts)
    if (total <= 0) return(data[0L, , drop = FALSE])
    raw <- counts / total * cells

    if (isTRUE(partial)) {
      # Exact shares: each category runs from `lo` to `hi` along the cells, so
      # a cell two categories share is split between them.
      hi   <- cumsum(raw)
      hi[length(hi)] <- cells
      lo   <- c(0, hi[-length(hi)])
      n    <- pmax(ceiling(hi) - floor(lo), 0)
      k    <- rep(seq_along(fills), n)
      cell <- as.integer(floor(lo))[k] + sequence(n)
      from <- pmax(lo[k] - (cell - 1), 0)
      to   <- pmin(hi[k] - (cell - 1), 1)
      keep <- to - from > 1e-9
      k    <- k[keep]
      cell <- cell[keep]
    } else {
      # Largest-remainder rounding so the cell counts sum exactly to `cells`.
      base <- floor(raw)
      rem  <- cells - sum(base)
      if (rem > 0) {
        ord <- order(raw - base, decreasing = TRUE)
        base[ord[seq_len(rem)]] <- base[ord[seq_len(rem)]] + 1
      }
      k    <- rep(seq_along(fills), base)
      cell <- seq_along(k)
    }
    if (length(k) == 0L) return(data[0L, , drop = FALSE])

    idx <- cell - 1L
    col <- idx %/% n_rows
    row <- idx %%  n_rows

    # Each category's cells take that category's first row (its colour,
    # icon, tooltip and so on).
    out <- data[match(fills[k], data$fill), , drop = FALSE]
    rownames(out) <- NULL
    out$fill   <- fills[k]
    out$x      <- col + 1
    out$y      <- if (isTRUE(flip)) (n_rows - row) else (row + 1)
    out$group  <- k
    out$cell   <- cell
    if (isTRUE(partial)) {
      out$part_from <- from[keep]
      out$part_to   <- to[keep]
    }
    out$weight <- NULL
    out
  }
)

# ---- GeomSketchWaffle --------------------------------------------------------

#' @rdname geom_sketch_waffle
#' @format NULL
#' @usage NULL
#' @export
GeomSketchWaffle <- ggplot2::ggproto(
  "GeomSketchWaffle", GeomSketchTile,

  # GeomSketchTile's, plus `icon`: set or mapped, it draws the cells as icons.
  # (A default aesthetic, not an optional one, so legend keys see it. Hex grey
  # "#595959" = grey35 keeps outlines opaque on blank plot backgrounds.)
  default_aes = ggplot2::aes(
    colour     = "#595959",
    fill       = "grey65",
    linewidth  = 0.5,
    linetype   = 1,
    alpha      = NA,
    roughness  = 1,
    icon       = NA,
    fill_style = NA
  ),

  parameters = function(self, extra = FALSE) {
    setdiff(ggplot2::ggproto_parent(GeomSketchTile, self)$parameters(extra),
            "fill_style")
  },

  draw_key = function(data, params, size) {
    if (is.na(data$icon %||% NA)) {
      return(draw_key_sketch_polygon(data, params, size))
    }
    data$stroke <- data$linewidth
    params$fill_style <- params$fill_style %||% "solid"
    draw_key_sketch_icon(data, params, size)
  },

  draw_panel = function(self, data, panel_params, coord, roughness = 1,
                        bowing = 1, n_passes = 2L, seed = NULL,
                        fill_style = NULL, hachure_angle = 45,
                        hachure_gap = NULL, fill_weight = 0.5,
                        fill_roughness = NULL, fill_seed = NULL,
                        corner_radius = 0, ...) {
    if (nrow(data) == 0L) return(nullGrob())
    if (all(is.na(data$icon %||% NA))) {
      # Squares; the pieces of a split cell are narrower tiles.
      if (!is.null(data$part_from)) {
        x0 <- data$xmin
        w  <- data$xmax - data$xmin
        data$xmin <- x0 + data$part_from * w
        data$xmax <- x0 + data$part_to * w
      }
      return(draw_rect_panel_with_fill_style(
        ggplot2::ggproto_parent(GeomSketchTile, self),
        data, panel_params, coord,
        fill_style = fill_style %||% "hachure", seed = seed,
        roughness = roughness, bowing = bowing,
        n_passes = n_passes, hachure_angle = hachure_angle,
        hachure_gap = hachure_gap, fill_weight = fill_weight,
        fill_roughness = fill_roughness, fill_seed = fill_seed,
        corner_radius = corner_radius
      ))
    }
    # Icons, each filling its cell; the pieces of a split cell share the
    # cell's strokes, so they meet where it is cut.
    coords <- coord$transform(data, panel_params)
    coords$stroke <- coords$linewidth
    fs <- resolve_row_fill_style(coords$fill_style, fill_style %||% "solid")
    fs_arg <- if (length(unique(fs)) == 1L) fs[1L] else fs
    icon_panel_grob(
      coords, filled = TRUE, n_passes = n_passes, seed = seed,
      fill_style = fs_arg, hachure_angle = hachure_angle,
      hachure_gap = hachure_gap, fill_weight = fill_weight,
      fill_roughness = fill_roughness, fill_seed = fill_seed,
      box = list(w = abs(coords$xmax - coords$xmin),
                 h = abs(coords$ymax - coords$ymin)),
      seed_index = data$cell %||% seq_len(nrow(data))
    )
  }
)

# ---- geom_sketch_waffle ------------------------------------------------------

#' Sketchy waffle chart
#'
#' Draws a hand-drawn waffle: a square grid (default 10x10 = 100 cells) where
#' each cell is coloured by category, so the number of cells of a colour reads
#' as that category's share of the whole. Map the category to `fill`; map a
#' count to `weight` if the data is already summarised (otherwise each row
#' counts as one). Cells are drawn like [geom_sketch_tile()], so they take the
#' usual roughened outline and `fill_style` (including `"watercolor"`). Add
#' [ggplot2::coord_equal()] to keep the cells square. (cf.
#' `waffle::geom_waffle()`).
#'
#' Set `icon` to draw each cell as a hand-drawn icon instead, for a pictogram:
#' one of [sketch_icons()], such as `"person"`, or map `icon` to a variable to
#' give each category its own (see [scale_icon_discrete()]). Icons are painted
#' in their `fill`, solid unless `fill_style` says otherwise, and outlined in
#' `colour`.
#'
#' Shares are rounded to whole cells (by largest remainder, so the cells add up
#' to `cells`). With `partial = TRUE` they are drawn exactly instead: a cell
#' that two categories share is cut across, each side in its own colour, so
#' 37.5% fills 37 cells and half of the next. A cut square is drawn as two
#' narrower ones; a cut icon's two parts are drawn from the same strokes, so
#' its outline stays whole.
#'
#' Each category's cells take that category's first row in the data, for the
#' aesthetics other than `fill` and `weight`.
#'
#' @param mapping Aesthetic mappings created by [ggplot2::aes()]. Requires
#'   `fill`; optionally `weight` (a per-row count) and `icon`.
#' @param data Data to display.
#' @param stat Statistical transformation. Default `"sketch_waffle"`.
#' @param position Position adjustment. Default `"identity"`.
#' @param n_rows Number of rows in the grid. Default 10.
#' @param cells Total number of cells (the grid resolution). Default 100, i.e. a
#'   percentage waffle.
#' @param flip Fill columns top-down instead of bottom-up? Default `FALSE`.
#' @param icon `NULL` (default) draws squares; an icon name, one of
#'   [sketch_icons()], draws every cell as that icon.
#' @param partial Draw shares exactly, cutting the cells that categories share?
#'   Default `FALSE` rounds them to whole cells.
#' @param width,height Cell size in grid units (gaps appear below 1). Default
#'   0.9. An icon fills the cell's shorter side.
#' @param colour Outline colour for each cell. `NULL` (default) uses the
#'   aesthetic mapping or the default `"grey35"`; set `NA` for outline-free
#'   cells.
#' @param fill_style Cell fill style: one of [sketch_fill_styles()] (including
#'   `"watercolor"`). `NULL` (default) hatches squares (`"hachure"`) and paints
#'   icons (`"solid"`), or map it per category with `aes(fill_style = )` and
#'   [scale_fill_style_discrete()].
#' @param roughness,bowing,n_passes,seed Sketch parameters. `roughness` is a
#'   mappable aesthetic (default `1` when unmapped).
#' @param na.rm Remove missing values silently? Default `FALSE`.
#' @param show.legend Logical; include in legend?
#' @param inherit.aes Override default aesthetics?
#' @param ... Other arguments passed on to the layer, such as
#'   `fill_roughness` and `fill_seed`, which set the fill's roughness and seed
#'   apart from the outline's (see [geom_sketch_polygon()]).
#' @return A `ggplot2` layer object.
#' @family sketch-geoms
#' @export
#' @examples
#' library(ggplot2)
#' df <- data.frame(grp = c("Rent", "Food", "Travel", "Other"),
#'                  spend = c(45, 25, 20, 10))
#' ggplot(df, aes(fill = grp, weight = spend)) +
#'   geom_sketch_waffle(seed = 1L) +
#'   coord_equal() +
#'   theme_sketch()
#'
#' # A pictogram, with shares drawn exactly
#' votes <- data.frame(answer = c("Yes", "No", "Unsure"),
#'                     n = c(46.5, 38.2, 15.3))
#' ggplot(votes, aes(fill = answer, weight = n)) +
#'   geom_sketch_waffle(icon = "person", partial = TRUE, cells = 20,
#'                      n_rows = 4, seed = 1L) +
#'   coord_equal() +
#'   theme_void()
geom_sketch_waffle <- function(mapping     = NULL,
                               data        = NULL,
                               stat        = "sketch_waffle",
                               position    = "identity",
                               ...,
                               n_rows      = 10L,
                               cells       = 100L,
                               flip        = FALSE,
                               icon        = NULL,
                               partial     = FALSE,
                               width       = 0.9,
                               height      = 0.9,
                               colour      = NULL,
                               fill_style  = NULL,
                               roughness   = NULL,
                               bowing      = 1,
                               n_passes    = 2L,
                               seed        = NULL,
                               na.rm       = FALSE,
                               show.legend = NA,
                               inherit.aes = TRUE) {
  n_rows <- check_positive_int(n_rows)
  cells  <- check_positive_int(cells)
  if (!is.null(icon)) {
    if (!is.character(icon) || length(icon) != 1L) {
      cli::cli_abort("{.arg icon} must be a single icon name.")
    }
    check_icon_names(icon)
  }
  if (!is.logical(partial) || length(partial) != 1L || is.na(partial)) {
    cli::cli_abort("{.arg partial} must be {.code TRUE} or {.code FALSE}.")
  }
  if (!is.null(fill_style)) check_fill_style(fill_style)
  # `colour` and `roughness` are aesthetics: push as constants only when
  # explicitly supplied so aes(colour = ...) / aes(roughness = ...) work,
  # falling back to GeomSketchWaffle$default_aes otherwise.
  params <- list(
    n_rows = n_rows, cells = cells, flip = flip,
    partial = partial, width = width, height = height,
    bowing = bowing, n_passes = as.integer(n_passes),
    seed = seed, na.rm = na.rm, ...
  )
  if (!is.null(colour)) params$colour <- colour
  if (!is.null(roughness)) params$roughness <- roughness
  if (!is.null(icon)) params$icon <- icon
  if (!is.null(fill_style)) params$fill_style <- fill_style
  ggplot2::layer(
    data = data, mapping = mapping, stat = stat, geom = GeomSketchWaffle,
    position = position, show.legend = show.legend, inherit.aes = inherit.aes,
    params = params
  )
}
