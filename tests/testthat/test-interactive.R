# Interactive sketch geoms: ggiraph's tooltips and data ids on sketch strokes

skip_if_not_installed("ggiraph")

library(ggplot2)

# The shapes a plot draws on ggiraph's svg device, as svg element tags.
svg_elements <- function(p, width = 5, height = 4) {
  file <- withr::local_tempfile(fileext = ".svg")
  ggiraph::dsvg(file = file, width = width, height = height)
  print(p)
  grDevices::dev.off()
  svg <- paste(readLines(file, warn = FALSE), collapse = "\n")
  pattern <- "<(polyline|polygon|path|circle|line|text|rect)[^>]*>"
  regmatches(svg, gregexpr(pattern, svg))[[1L]]
}

attr_of <- function(els, name) {
  pattern <- paste0(" ", name, "='([^']*)'")
  ifelse(grepl(pattern, els), sub(paste0(".*", pattern, ".*"), "\\1", els),
         NA_character_)
}

present <- function(x) x[!is.na(x)]

# The invisible shapes laid under each filled shape and point.
is_hit <- function(els) grepl("fill-opacity='0'", els) & grepl(" title=", els)

# The drawing alone: hit areas, ggiraph's attributes and element ids removed.
drawing <- function(els) {
  els <- els[!is_hit(els)]
  els <- gsub(" (title|data-id|onclick|tooltip_fill)='[^']*'", "", els)
  gsub(" id='[^']*'", "", els)
}

df <- data.frame(item = c("pens", "paper", "ink"), sold = c(12, 30, 7))

test_that("the layers take ggiraph's aesthetics without warnings", {
  expect_no_warning(
    l <- geom_sketch_point_interactive(aes(tooltip = wt, colour = cyl),
                                       data_id = "car", size = 3)
  )
  expect_s3_class(l$geom, "GeomSketchPointInteractive")
  expect_true(all(c("tooltip", "colour") %in% names(l$mapping)))
  expect_identical(l$aes_params$data_id, "car")
  expect_identical(l$aes_params$size, 3)
  expect_null(l$geom_params$data_id)

  expect_s3_class(geom_sketch_col_interactive()$geom, "GeomSketchColInteractive")
  expect_s3_class(geom_sketch_bar_interactive()$geom, "GeomSketchColInteractive")
  expect_identical(geom_sketch_bar_interactive()$stat, ggplot2::StatCount)
  expect_s3_class(geom_sketch_polygon_interactive()$geom,
                  "GeomSketchPolygonInteractive")
})

test_that("every stroke of a bar carries its tooltip and data id", {
  p <- ggplot(df, aes(item, sold)) +
    geom_sketch_col_interactive(aes(tooltip = paste(item, sold), data_id = item),
                                seed = 1L)
  expect_no_warning(els <- svg_elements(p))
  tips <- attr_of(els, "title")
  ids  <- attr_of(els, "data-id")
  expect_setequal(present(tips), c("pens 12", "paper 30", "ink 7"))
  expect_identical(!is.na(tips), !is.na(ids))
  expect_identical(sub(" .*", "", present(tips)), present(ids))
  # Each bar is drawn in one run: its hit area, then its strokes.
  runs <- rle(present(tips))
  expect_length(runs$values, 3L)
  expect_equal(sum(is_hit(els)), 3L)
  expect_true(all(is_hit(els)[match(runs$values, tips)]))
})

test_that("bars count after the stat, with a tooltip from after_stat()", {
  p <- ggplot(mpg, aes(class)) +
    geom_sketch_bar_interactive(aes(tooltip = after_stat(count)), seed = 1L)
  els <- svg_elements(p)
  expect_setequal(present(attr_of(els, "title")),
                  as.character(table(mpg$class)))
})

test_that("each point's strokes take its own tooltip, for every kind of shape", {
  pts <- data.frame(x = 1:6, y = c(3, 1, 4, 1, 5, 9), name = paste0("p", 1:6))
  shapes <- list(open = 1, mapped = NULL, filled = 21, cross = 3, letter = "a")
  for (kind in names(shapes)) {
    args <- list(aes(tooltip = name), size = 4, seed = 1L)
    if (kind == "mapped") args[[1L]] <- aes(tooltip = name, shape = name)
    else args$shape <- shapes[[kind]]
    if (kind == "filled") args$fill <- "gold"
    p <- ggplot(pts, aes(x, y)) + do.call(geom_sketch_point_interactive, args)
    expect_no_warning(els <- svg_elements(p))
    tips <- attr_of(els, "title")
    # One hit area per point, in data order, then each point's strokes.
    expect_identical(tips[is_hit(els)], pts$name, info = kind)
    strokes <- tips[!is_hit(els) & !is.na(tips)]
    expect_identical(rle(strokes)$values, pts$name, info = kind)
  }
})

test_that("hatched points keep their hatching with their point", {
  pts <- data.frame(x = 1:4, y = 1:4, name = paste0("p", 1:4))
  p <- ggplot(pts, aes(x, y)) +
    geom_sketch_point_interactive(aes(tooltip = name), shape = 22, size = 8,
                                  fill = "steelblue", fill_style = "hachure",
                                  seed = 1L)
  els <- svg_elements(p)
  strokes <- attr_of(els, "title")[!is_hit(els)]
  expect_identical(rle(present(strokes))$values, pts$name)
})

test_that("a constant tooltip reaches every point", {
  p <- ggplot(mtcars[1:5, ], aes(wt, mpg)) +
    geom_sketch_point_interactive(tooltip = "car", data_id = "all", seed = 1L)
  els <- svg_elements(p)
  tips <- present(attr_of(els, "title"))
  expect_true(all(tips == "car"))
  expect_equal(sum(is_hit(els)), 5L)
})

test_that("each polygon group takes the tooltip of its first row", {
  poly <- data.frame(x = c(0, 1, 1, 0, 2, 3, 2.5), y = c(0, 0, 1, 1, 0, 0, 1),
                     g = c(1, 1, 1, 1, 2, 2, 2))
  p <- ggplot(poly, aes(x, y, group = g)) +
    geom_sketch_polygon_interactive(aes(tooltip = paste("group", g),
                                        data_id = g), seed = 1L)
  els <- svg_elements(p)
  tips <- attr_of(els, "title")
  expect_identical(rle(present(tips))$values, c("group 1", "group 2"))
  expect_equal(sum(is_hit(els)), 2L)
})

test_that("a shape with no fill gets no hit area", {
  p <- ggplot(df, aes(item, sold)) +
    geom_sketch_col_interactive(aes(tooltip = item), fill = NA, seed = 1L)
  els <- svg_elements(p)
  expect_equal(sum(is_hit(els)), 0L)
  expect_setequal(present(attr_of(els, "title")), df$item)
})

test_that("sf features take their own tooltips, points and lines included", {
  skip_if_not_installed("sf")
  nc <- sf::st_read(system.file("shape/nc.shp", package = "sf"), quiet = TRUE)
  nc <- nc[1:4, ]
  centres <- suppressWarnings(sf::st_centroid(sf::st_geometry(nc)))
  road <- sf::st_sfc(sf::st_linestring(rbind(c(-81.5, 36.2), c(-80, 36.4))),
                     crs = sf::st_crs(nc))
  map <- sf::st_sf(name = c(nc$NAME, paste0("pt", 1:4), "road"),
                   geometry = c(sf::st_geometry(nc), centres, road))
  p <- ggplot(map) +
    geom_sketch_sf_interactive(aes(tooltip = name, data_id = name), seed = 1L)
  expect_no_warning(els <- svg_elements(p))
  tips <- attr_of(els, "title")
  expect_setequal(present(tips), map$name)
  # The counties and points get hit areas, the road a band along it.
  expect_setequal(tips[is_hit(els)], map$name)
  band <- is_hit(els) & grepl("fill-rule='nonzero'", els)
  expect_identical(tips[band], "road")
  strokes <- tips[!is_hit(els) & !is.na(tips)]
  expect_identical(rle(strokes)$values, map$name)

  constant <- ggplot(map) +
    geom_sketch_sf_interactive(tooltip = "NC", tooltip_fill = "gold", seed = 1L)
  els <- svg_elements(constant)
  expect_true(all(present(attr_of(els, "title")) == "NC"))
  expect_true(all(present(attr_of(els, "tooltip_fill")) == "gold"))
})

test_that("geom_sketch_sf_interactive() returns its layer and a coord_sf()", {
  skip_if_not_installed("sf")
  out <- geom_sketch_sf_interactive(aes(tooltip = NAME))
  expect_s3_class(out[[1L]]$geom, "GeomSketchSfInteractive")
  expect_s3_class(out[[2L]], "CoordSf")
  expect_true("tooltip" %in% names(out[[1L]]$mapping))
})

test_that("on ggiraph's device the drawing is the sketch geom's", {
  pairs <- list(
    col = list(
      ggplot(df, aes(item, sold)) + geom_sketch_col(seed = 1L),
      ggplot(df, aes(item, sold)) +
        geom_sketch_col_interactive(aes(tooltip = item), seed = 1L)
    ),
    points = list(
      ggplot(mtcars, aes(wt, mpg, shape = factor(cyl))) +
        geom_sketch_point(size = 3, seed = 2L),
      ggplot(mtcars, aes(wt, mpg, shape = factor(cyl))) +
        geom_sketch_point_interactive(aes(tooltip = mpg), size = 3, seed = 2L)
    ),
    stacked = list(
      ggplot(mpg, aes(class, fill = drv)) + geom_sketch_bar(seed = 3L),
      ggplot(mpg, aes(class, fill = drv)) +
        geom_sketch_bar_interactive(aes(tooltip = after_stat(count)), seed = 3L)
    ),
    watercolor = list(
      ggplot(df, aes(item, sold)) +
        geom_sketch_col(fill_style = "watercolor", seed = 1L),
      ggplot(df, aes(item, sold)) +
        geom_sketch_col_interactive(aes(tooltip = item),
                                    fill_style = "watercolor", seed = 1L)
    )
  )
  for (kind in names(pairs)) {
    base <- drawing(svg_elements(pairs[[kind]][[1L]]))
    interactive <- drawing(svg_elements(pairs[[kind]][[2L]]))
    expect_identical(interactive, base, info = kind)
  }
})

test_that("off ggiraph's device an interactive grob draws as the sketch grob", {
  grob <- sketch_polygon_grob(
    x = c(0.1, 0.9, 0.9, 0.1), y = c(0.1, 0.1, 0.9, 0.9), seed = 1L,
    fill_gp = grid::gpar(col = "grey50")
  )
  tagged <- tag_interactive(grob, data.frame(tooltip = "a"))
  expect_s3_class(tagged, "SketchInteractive")
  grDevices::pdf(NULL)
  withr::defer(grDevices::dev.off())
  coords <- function(g) {
    unname(lapply(grid::makeContent(g)$children, function(k) {
      list(class(k), as.numeric(k$x), as.numeric(k$y))
    }))
  }
  expect_identical(coords(tagged), coords(grob))
})

test_that("only the drawn runs of a line keep their tooltips", {
  # One stroke has a single vertex (the svg device skips it) and one is broken
  # by a missing vertex (drawn as two): one value each would not line up.
  line <- grid::polylineGrob(
    x = c(0.1, 0.2, 0.3, 0.5, 0.6, NA, 0.7, 0.8),
    y = c(0.1, 0.2, 0.3, 0.5, 0.6, 0.6, 0.7, 0.8),
    id = c(1, 1, 2, 3, 3, 3, 3, 3),
    gp = grid::gpar(col = c("red", "green", "blue"))
  )
  line$owner <- c(1, 1, 2, 3, 3, 3, 3, 3)
  runs <- drawn_runs(line)
  expect_identical(runs$index, c(1L, 2L, 4L, 5L, 7L, 8L))
  expect_identical(runs$id, c(1L, 1L, 2L, 2L, 3L, 3L))
  expect_identical(runs$parent, c(1L, 3L, 3L))

  out <- interactive_child(line, list(tooltip = c("a", "b", "c")))
  expect_s3_class(out, "interactive_polyline_grob")
  expect_identical(out$gp$col, c("red", "blue", "blue"))

  file <- withr::local_tempfile(fileext = ".svg")
  ggiraph::dsvg(file = file)
  expect_no_warning(grid::grid.draw(out))
  grDevices::dev.off()
  svg <- paste(readLines(file, warn = FALSE), collapse = "\n")
  els <- regmatches(svg, gregexpr("<polyline[^>]*>", svg))[[1L]]
  expect_identical(attr_of(els, "title"), c("a", "c", "c"))
})

test_that("a sketch path keeps one tooltip per path element", {
  path <- grid::pathGrob(
    x = c(0.1, 0.9, 0.9, 0.1, 0.3, 0.6, 0.6, 0.3),
    y = c(0.1, 0.1, 0.9, 0.9, 0.3, 0.3, 0.6, 0.6),
    id = rep(1:2, each = 4), rule = "evenodd"
  )
  out <- interactive_child(path, list(tooltip = "ring"))
  file <- withr::local_tempfile(fileext = ".svg")
  ggiraph::dsvg(file = file)
  expect_no_warning(grid::grid.draw(out))
  grDevices::dev.off()
  svg <- paste(readLines(file, warn = FALSE), collapse = "\n")
  expect_match(svg, "<path[^>]*title='ring'")
})

test_that("every new layer takes its interactive ggproto", {
  layers <- list(
    GeomSketchColInteractive = geom_sketch_histogram_interactive(
      aes(tooltip = after_stat(count))
    ),
    GeomSketchRectInteractive = geom_sketch_rect_interactive(aes(tooltip = a)),
    GeomSketchTileInteractive = geom_sketch_tile_interactive(aes(tooltip = a)),
    GeomSketchAreaInteractive = geom_sketch_area_interactive(aes(tooltip = a)),
    GeomSketchRibbonInteractive = geom_sketch_ribbon_interactive(aes(tooltip = a)),
    GeomSketchLineInteractive = geom_sketch_line_interactive(aes(tooltip = a)),
    GeomSketchPathInteractive = geom_sketch_path_interactive(aes(tooltip = a)),
    GeomSketchStepInteractive = geom_sketch_step_interactive(aes(tooltip = a)),
    GeomSketchSegmentInteractive =
      geom_sketch_segment_interactive(aes(tooltip = a)),
    GeomSketchBoxplotInteractive =
      geom_sketch_boxplot_interactive(aes(tooltip = a)),
    GeomSketchTextInteractive = geom_sketch_text_interactive(aes(tooltip = a))
  )
  for (cls in names(layers)) {
    expect_s3_class(layers[[cls]]$geom, cls)
    expect_true("tooltip" %in% names(layers[[cls]]$mapping), info = cls)
  }
  expect_s3_class(layers$GeomSketchLineInteractive$geom, "GeomSketchLine")
  expect_s3_class(layers$GeomSketchTextInteractive$geom, "GeomText")
  expect_identical(geom_sketch_histogram_interactive()$stat, ggplot2::StatBin)

  # The sketch geoms' own parameters still reach the layer.
  expect_no_warning(l <- geom_sketch_line_interactive(medium = "chalk", seed = 4L))
  expect_identical(l$geom_params$medium, "chalk")
  expect_identical(l$geom_params$seed, 4L)
  expect_no_warning(geom_sketch_path_interactive(roughness = 2, data_id = "a"))
  expect_no_warning(geom_sketch_text_interactive(tooltip = "a", size = 5))
})

lines <- data.frame(x = rep(1:8, 2), y = c(sin(1:8), cos(1:8)),
                    name = rep(c("sin", "cos"), each = 8))

test_that("each line takes its group's tooltip, with a band to hover", {
  p <- ggplot(lines, aes(x, y, colour = name)) +
    geom_sketch_line_interactive(aes(tooltip = name, data_id = name),
                                 seed = 1L)
  expect_no_warning(els <- svg_elements(p))
  tips <- attr_of(els, "title")
  expect_identical(tips[is_hit(els)], c("cos", "sin"))
  expect_identical(rle(present(tips))$values, c("cos", "sin"))
  expect_identical(present(attr_of(els, "data-id")), present(tips))
  expect_true(all(grepl("^<path", els[is_hit(els)])))

  for (medium in c("chalk", "pen", "spray")) {
    p <- ggplot(lines, aes(x, y, group = name)) +
      geom_sketch_path_interactive(aes(tooltip = name), medium = medium,
                                   seed = 1L)
    expect_no_warning(els <- svg_elements(p))
    tips <- attr_of(els, "title")
    expect_setequal(tips[is_hit(els)], c("cos", "sin"))
    # Inside a chalk line's translucent strokes the band is still painted.
    unpainted <- grepl("fill='none'", els) & grepl("stroke='none'", els)
    expect_false(any(unpainted & !is.na(tips)), info = medium)
  }
})

test_that("a step line and each segment take their own tooltips", {
  steps <- ggplot(lines[1:8, ], aes(x, y)) +
    geom_sketch_step_interactive(aes(tooltip = "steps"), seed = 1L)
  els <- svg_elements(steps)
  expect_identical(attr_of(els, "title")[is_hit(els)], "steps")

  seg <- data.frame(x = 1:3, y = 1:3, xend = 2:4, yend = c(2, 1, 3),
                    name = c("a", "b", "c"))
  p <- ggplot(seg, aes(x, y, xend = xend, yend = yend)) +
    geom_sketch_segment_interactive(aes(tooltip = name), seed = 1L)
  els <- svg_elements(p)
  tips <- attr_of(els, "title")
  expect_identical(tips[is_hit(els)], seg$name)
  expect_identical(rle(present(tips))$values, seg$name)
})

test_that("the band around a line is an eighth of an inch wide", {
  grDevices::pdf(NULL, width = 4, height = 4)
  withr::defer(grDevices::dev.off())
  band <- line_hit_area(grid::unit(c(1, 2, 3), "inches"),
                        grid::unit(c(1, 1, 1), "inches"), NULL, grid::gpar())
  expect_length(band, 1L)
  x <- as.numeric(band[[1L]]$x)
  y <- as.numeric(band[[1L]]$y)
  expect_equal(range(x), c(1 - 1 / 16, 3 + 1 / 16))
  expect_equal(range(y), c(1 - 1 / 16, 1 + 1 / 16))
  expect_identical(band[[1L]]$rule, "winding")
  # One quad per segment, none across two strokes.
  split <- line_hit_area(c(0.1, 0.2, 0.5, 0.6), c(0.1, 0.2, 0.5, 0.6),
                         c(1, 1, 2, 2), grid::gpar())
  expect_length(split[[1L]]$x, 8L)
  expect_length(line_hit_area(0.5, 0.5, NULL, grid::gpar()), 0L)
})

test_that("the hit colour still paints under a translucent tree", {
  grDevices::pdf(NULL)
  withr::defer(grDevices::dev.off())
  expect_identical(hit_gpar()$fill, "#FFFFFF01")
  for (a in c(0.02, 0.1, 0.3, 0.7)) {
    grid::pushViewport(grid::viewport(gp = grid::gpar(alpha = a)))
    byte <- grDevices::col2rgb(hit_gpar()$fill, alpha = TRUE)[4L, 1L]
    expect_gte(floor(a * byte), 1, label = paste("alpha", a))
    expect_lte(floor(a * byte), 2, label = paste("alpha", a))
    grid::popViewport()
  }
})

test_that("rectangles and tiles each take their own tooltip", {
  rects <- data.frame(xmin = c(1, 3), xmax = c(2, 4), ymin = 0,
                      ymax = c(2, 3), name = c("r1", "r2"))
  p <- ggplot(rects, aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax)) +
    geom_sketch_rect_interactive(aes(tooltip = name), seed = 1L)
  els <- svg_elements(p)
  expect_identical(attr_of(els, "title")[is_hit(els)], rects$name)

  tiles <- expand.grid(x = 1:3, y = 1:2)
  tiles$name <- paste0("t", seq_len(nrow(tiles)))
  p <- ggplot(tiles, aes(x, y)) +
    geom_sketch_tile_interactive(aes(tooltip = name), fill = "grey80",
                                 seed = 1L)
  els <- svg_elements(p)
  tips <- attr_of(els, "title")
  expect_setequal(tips[is_hit(els)], tiles$name)
  expect_identical(rle(present(tips))$values, tips[is_hit(els)])
})

test_that("an unfilled box is hoverable inside, its outliers too", {
  box <- data.frame(g = rep(c("a", "b"), each = 6),
                    v = c(1:5, 20, 3:7, 5))
  p <- ggplot(box, aes(g, v)) +
    geom_sketch_boxplot_interactive(aes(tooltip = g, data_id = g), seed = 1L)
  expect_no_warning(els <- svg_elements(p))
  tips <- attr_of(els, "title")
  expect_identical(rle(present(tips))$values, c("a", "b"))
  # Each box gets an area inside it, its whiskers and median bands, and the
  # outlier of box "a" a circle.
  hit <- is_hit(els)
  expect_identical(tips[hit & grepl("^<polygon", els)], c("a", "b"))
  expect_identical(tips[hit & grepl("^<circle", els)], "a")
  expect_setequal(tips[hit & grepl("fill-rule='nonzero'", els)], c("a", "b"))
})

test_that("each label takes its own tooltip", {
  lab <- data.frame(x = 1:3, y = c(2, 1, 3), name = c("alpha", "beta", "gamma"))
  p <- ggplot(lab, aes(x, y, label = name)) +
    geom_sketch_text_interactive(aes(tooltip = toupper(name), data_id = name),
                                 family = "sans")
  expect_no_warning(els <- svg_elements(p))
  texts <- els[grepl("^<text", els) & !is.na(attr_of(els, "data-id"))]
  expect_identical(attr_of(texts, "title"), c("ALPHA", "BETA", "GAMMA"))
  expect_identical(attr_of(texts, "data-id"), lab$name)
  expect_equal(sum(is_hit(els)), 0L)
})

test_that("on ggiraph's device the new layers draw as their sketch geoms", {
  seg <- data.frame(x = 1:3, y = 1:3, xend = 2:4, yend = c(2, 1, 3))
  lab <- data.frame(x = 1:3, y = c(2, 1, 3), name = c("alpha", "beta", "gamma"))
  base <- list(
    line = ggplot(lines, aes(x, y, colour = name)) +
      geom_sketch_line(seed = 1L),
    chalk = ggplot(lines, aes(x, y, group = name)) +
      geom_sketch_path(medium = "chalk", seed = 1L),
    segment = ggplot(seg, aes(x, y, xend = xend, yend = yend)) +
      geom_sketch_segment(seed = 1L),
    boxplot = ggplot(mpg, aes(class, hwy)) + geom_sketch_boxplot(seed = 1L),
    area = ggplot(lines, aes(x, y + 2, fill = name)) +
      geom_sketch_area(seed = 1L),
    text = ggplot(lab, aes(x, y, label = name)) +
      geom_sketch_text(family = "sans")
  )
  interactive <- list(
    line = ggplot(lines, aes(x, y, colour = name)) +
      geom_sketch_line_interactive(aes(tooltip = name), seed = 1L),
    chalk = ggplot(lines, aes(x, y, group = name)) +
      geom_sketch_path_interactive(aes(tooltip = name), medium = "chalk",
                                   seed = 1L),
    segment = ggplot(seg, aes(x, y, xend = xend, yend = yend)) +
      geom_sketch_segment_interactive(aes(tooltip = x), seed = 1L),
    boxplot = ggplot(mpg, aes(class, hwy)) +
      geom_sketch_boxplot_interactive(aes(tooltip = class), seed = 1L),
    area = ggplot(lines, aes(x, y + 2, fill = name)) +
      geom_sketch_area_interactive(aes(tooltip = name), seed = 1L),
    text = ggplot(lab, aes(x, y, label = name)) +
      geom_sketch_text_interactive(aes(tooltip = name), family = "sans")
  )
  for (kind in names(base)) {
    expect_identical(drawing(svg_elements(interactive[[kind]])),
                     drawing(svg_elements(base[[kind]])), info = kind)
  }
})

test_that("off ggiraph's device the new layers draw byte for byte the same", {
  skip_if_not_installed("svglite")
  svg_text <- function(p) {
    file <- withr::local_tempfile(fileext = ".svg")
    svglite::svglite(file, width = 5, height = 4)
    print(p)
    grDevices::dev.off()
    readLines(file, warn = FALSE)
  }
  rects <- data.frame(xmin = c(1, 3), xmax = c(2, 4), ymin = 0, ymax = c(2, 3))
  pairs <- list(
    line = list(
      ggplot(lines, aes(x, y, colour = name)) + geom_sketch_line(seed = 1L),
      ggplot(lines, aes(x, y, colour = name)) +
        geom_sketch_line_interactive(aes(tooltip = name), seed = 1L)
    ),
    step = list(
      ggplot(lines, aes(x, y, colour = name)) + geom_sketch_step(seed = 1L),
      ggplot(lines, aes(x, y, colour = name)) +
        geom_sketch_step_interactive(aes(tooltip = name), seed = 1L)
    ),
    rect = list(
      ggplot(rects, aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax)) +
        geom_sketch_rect(seed = 1L),
      ggplot(rects, aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax)) +
        geom_sketch_rect_interactive(aes(tooltip = xmin), seed = 1L)
    ),
    boxplot = list(
      ggplot(mpg, aes(class, hwy)) + geom_sketch_boxplot(seed = 1L),
      ggplot(mpg, aes(class, hwy)) +
        geom_sketch_boxplot_interactive(aes(tooltip = class), seed = 1L)
    ),
    text = list(
      ggplot(mtcars[1:5, ], aes(wt, mpg, label = cyl)) +
        geom_sketch_text(family = "sans"),
      ggplot(mtcars[1:5, ], aes(wt, mpg, label = cyl)) +
        geom_sketch_text_interactive(aes(tooltip = cyl), family = "sans")
    )
  )
  for (kind in names(pairs)) {
    expect_identical(svg_text(pairs[[kind]][[2L]]), svg_text(pairs[[kind]][[1L]]),
                     info = kind)
  }
})

# ---- Icons and waffles --------------------------------------------------------

spots <- data.frame(x = 1:3, y = c(2, 1, 3), name = c("home", "work", "gym"),
                    icon = c("house", "car", "heart"))
votes <- data.frame(answer = c("Yes", "No", "Unsure"),
                    n = c(46.5, 38.2, 15.3))

test_that("icon and waffle layers take their interactive ggprotos", {
  expect_no_warning(
    l <- geom_sketch_icon_interactive(aes(tooltip = name), icon = "car",
                                      fill_style = "hachure", seed = 2L)
  )
  expect_s3_class(l$geom, "GeomSketchIconInteractive")
  expect_s3_class(l$geom, "GeomSketchIcon")
  expect_identical(l$aes_params$icon, "car")
  expect_identical(l$geom_params$fill_style, "hachure")
  expect_identical(l$geom_params$seed, 2L)
  expect_no_warning(
    l <- geom_sketch_waffle_interactive(aes(tooltip = answer), icon = "person",
                                        partial = TRUE, seed = 2L)
  )
  expect_s3_class(l$geom, "GeomSketchWaffleInteractive")
  expect_s3_class(l$geom, "GeomSketchWaffle")
  expect_true(l$stat_params$partial)
  expect_identical(l$aes_params$icon, "person")
  expect_identical(l$geom_params$seed, 2L)
  expect_error(geom_sketch_icon_interactive(icon = "dragon"), "Unknown icon")
})

test_that("each icon takes its own tooltip, with a box to hover", {
  p <- ggplot(spots, aes(x, y, icon = I(icon))) +
    geom_sketch_icon_interactive(aes(tooltip = name, data_id = name),
                                 size = 10, seed = 1L)
  expect_no_warning(els <- svg_elements(p))
  tips <- attr_of(els, "title")
  hit <- is_hit(els)
  expect_identical(tips[hit], spots$name)
  expect_true(all(grepl("^<polygon", els[hit])))
  # Each icon's fill and outline, in the rows' order.
  expect_identical(rle(tips[!hit & !is.na(tips)])$values, spots$name)
  expect_identical(rle(tips[!hit & !is.na(tips)])$lengths, c(2L, 2L, 2L))
  expect_identical(attr_of(els, "data-id")[hit], spots$name)
})

test_that("icons without an outline keep their tooltips in step", {
  p <- ggplot(spots, aes(x, y, icon = I(icon))) +
    geom_sketch_icon_interactive(aes(tooltip = name), colour = NA,
                                 fill = "tomato", size = 10, seed = 1L)
  els <- svg_elements(p)
  tips <- attr_of(els, "title")
  hit <- is_hit(els)
  expect_identical(tips[hit], spots$name)
  expect_identical(rle(tips[!hit & !is.na(tips)])$lengths, c(1L, 1L, 1L))
})

test_that("waffle cells take their category's tooltip", {
  p <- ggplot(votes, aes(fill = answer, weight = n)) +
    geom_sketch_waffle_interactive(aes(tooltip = answer), cells = 20L,
                                   n_rows = 4L, seed = 1L)
  els <- svg_elements(p)
  tips <- attr_of(els, "title")
  expect_identical(as.vector(table(tips[is_hit(els)])[votes$answer]),
                   c(9L, 8L, 3L))

  # A cut cell's two parts are hovered apart, square or icon.
  for (icon in list(NULL, "person")) {
    p <- ggplot(votes, aes(fill = answer, weight = n)) +
      geom_sketch_waffle_interactive(aes(tooltip = answer), icon = icon,
                                     partial = TRUE, cells = 20L,
                                     n_rows = 4L, seed = 1L)
    els <- svg_elements(p)
    tips <- attr_of(els, "title")
    expect_identical(as.vector(table(tips[is_hit(els)])[votes$answer]),
                     c(10L, 8L, 4L), info = icon)
    expect_identical(rle(present(tips[!is_hit(els)]))$values,
                     if (is.null(icon)) votes$answer else
                       rle(tips[is_hit(els)])$values,
                     info = icon)
  }
})

test_that("icons and waffles draw as their sketch geoms, on and off the device", {
  base <- list(
    icon = ggplot(spots, aes(x, y, icon = I(icon))) +
      geom_sketch_icon(size = 10, seed = 1L),
    waffle = ggplot(votes, aes(fill = answer, weight = n)) +
      geom_sketch_waffle(cells = 20L, n_rows = 4L, partial = TRUE, seed = 1L),
    pictogram = ggplot(votes, aes(fill = answer, weight = n)) +
      geom_sketch_waffle(icon = "person", cells = 20L, n_rows = 4L,
                         partial = TRUE, seed = 1L)
  )
  interactive <- list(
    icon = ggplot(spots, aes(x, y, icon = I(icon))) +
      geom_sketch_icon_interactive(aes(tooltip = name), size = 10, seed = 1L),
    waffle = ggplot(votes, aes(fill = answer, weight = n)) +
      geom_sketch_waffle_interactive(aes(tooltip = answer), cells = 20L,
                                     n_rows = 4L, partial = TRUE, seed = 1L),
    pictogram = ggplot(votes, aes(fill = answer, weight = n)) +
      geom_sketch_waffle_interactive(aes(tooltip = answer), icon = "person",
                                     cells = 20L, n_rows = 4L,
                                     partial = TRUE, seed = 1L)
  )
  for (kind in names(base)) {
    expect_identical(drawing(svg_elements(interactive[[kind]])),
                     drawing(svg_elements(base[[kind]])), info = kind)
  }
  skip_if_not_installed("svglite")
  svg_text <- function(p) {
    file <- withr::local_tempfile(fileext = ".svg")
    svglite::svglite(file, width = 5, height = 4)
    print(p)
    grDevices::dev.off()
    readLines(file, warn = FALSE)
  }
  for (kind in names(base)) {
    expect_identical(svg_text(interactive[[kind]]), svg_text(base[[kind]]),
                     info = kind)
  }
})

# ---- Bug fixes (P0-10, P1-11, P1-1, P2-7) -----------------------------------

test_that("hit_gpar() handles NA, zero and vector alphas without crashing", {
  grDevices::pdf(NULL)
  withr::defer(grDevices::dev.off())

  testthat::with_mocked_bindings(
    get.gpar = function(...) list(alpha = NA_real_),
    .package = "grid",
    {
      expect_no_error(gp_na <- hit_gpar())
      expect_identical(gp_na$fill, "#FFFFFF01")
    }
  )

  testthat::with_mocked_bindings(
    get.gpar = function(...) list(alpha = c(NA_real_, 0.1)),
    .package = "grid",
    {
      gp_mix <- hit_gpar()
      byte_mix <- grDevices::col2rgb(gp_mix$fill, alpha = TRUE)[4L, 1L]
      expect_gte(floor(0.1 * byte_mix), 1)
    }
  )

  grid::pushViewport(grid::viewport(gp = grid::gpar(alpha = c(0.05, 0.8))))
  gp_vec <- hit_gpar()
  byte_vec <- grDevices::col2rgb(gp_vec$fill, alpha = TRUE)[4L, 1L]
  expect_gte(floor(0.05 * byte_vec), 1)
  grid::popViewport()

  grid::pushViewport(grid::viewport(gp = grid::gpar(alpha = 0)))
  gp_zero <- hit_gpar()
  expect_identical(unname(grDevices::col2rgb(gp_zero$fill, alpha = TRUE)[4L, 1L]), 255L)
  grid::popViewport()
})

test_that("GeomSketchRibbonInteractive sorts by x before picking the first row", {
  rib <- data.frame(
    x    = c(3, 1, 2),
    ymin = c(1, 0, 0.5),
    ymax = c(3, 2, 2.5),
    tip  = c("third", "first", "second")
  )
  p <- ggplot(rib, aes(x, ymin = ymin, ymax = ymax, group = 1)) +
    geom_sketch_ribbon_interactive(aes(tooltip = tip, data_id = tip),
                                   fill = "plum", seed = 1L)
  expect_no_warning(els <- svg_elements(p))
  tips <- attr_of(els, "title")
  expect_identical(unique(present(tips)), "first")
  expect_identical(unique(present(attr_of(els, "data-id"))), "first")
  expect_equal(sum(is_hit(els)), 1L)
})

test_that("GeomSketchPointInteractive uses draw_panel for unique per-point seeds", {
  expect_true(exists("draw_panel", envir = GeomSketchPointInteractive,
                     inherits = FALSE))

  # Even with unique discrete tooltip/data_id per row, points keep their
  # panel-batched seeds/wobble identical to static geom_sketch_point().
  pts <- mtcars[1:12, ]
  pts$car <- rownames(pts)
  base <- ggplot(pts, aes(wt, mpg)) +
    geom_sketch_point(size = 3, seed = 2L)
  inter <- ggplot(pts, aes(wt, mpg)) +
    geom_sketch_point_interactive(aes(tooltip = car, data_id = car),
                                  size = 3, seed = 2L)
  expect_identical(drawing(svg_elements(inter)), drawing(svg_elements(base)))

  els <- svg_elements(inter)
  tips <- attr_of(els, "title")
  expect_identical(tips[is_hit(els)], pts$car)
  expect_identical(attr_of(els, "data-id")[is_hit(els)], pts$car)

  # Empty data renders cleanly.
  empty <- pts[0, ]
  p_empty <- ggplot(empty, aes(wt, mpg)) +
    geom_sketch_point_interactive(aes(tooltip = car), seed = 1L)
  expect_no_warning(els_empty <- svg_elements(p_empty))
  expect_equal(sum(is_hit(els_empty)), 0L)

  # NA tooltips do not crash or misalign the non-NA rows.
  na_pts <- data.frame(x = 1:4, y = 1:4, tip = c("p1", NA, "p3", "p4"))
  p_na <- ggplot(na_pts, aes(x, y)) +
    geom_sketch_point_interactive(aes(tooltip = tip, data_id = paste0("id", x)),
                                  shape = 21, fill = "gold", size = 4,
                                  seed = 1L)
  expect_no_warning(els_na <- svg_elements(p_na))
  hit_na <- grepl("fill-opacity='0'", els_na) & !is.na(attr_of(els_na, "data-id"))
  expect_identical(attr_of(els_na[hit_na], "data-id"), paste0("id", 1:4))
  expect_identical(attr_of(els_na[hit_na], "title")[c(1L, 3L, 4L)],
                   c("p1", "p3", "p4"))

  # Static device rendering works for filled/hatched shapes without warning.
  p_hatch <- ggplot(na_pts, aes(x, y)) +
    geom_sketch_point_interactive(aes(tooltip = tip), shape = 22, size = 6,
                                  fill = "steelblue", fill_style = "hachure",
                                  seed = 1L)
  grDevices::pdf(NULL)
  withr::defer(grDevices::dev.off())
  expect_no_warning(print(p_hatch))
})

test_that("hit_areas() skips empty solid/watercolor fill_gp and deduplicates chalk bands", {
  grDevices::pdf(NULL)
  withr::defer(grDevices::dev.off())

  sq_x <- c(0.2, 0.8, 0.8, 0.2)
  sq_y <- c(0.2, 0.2, 0.8, 0.8)

  # Solid / watercolor with empty fill_gp (col = NULL) or col = NA draw no fill.
  g_solid_empty <- sketch_polygon_grob(sq_x, sq_y, fill_style = "solid",
                                       fill_gp = grid::gpar(), seed = 1L)
  g_solid_na    <- sketch_polygon_grob(sq_x, sq_y, fill_style = "solid",
                                       fill_gp = grid::gpar(col = NA), seed = 1L)
  g_water_empty <- sketch_polygon_grob(sq_x, sq_y, fill_style = "watercolor",
                                       fill_gp = grid::gpar(), seed = 1L)
  g_solid_col   <- sketch_polygon_grob(sq_x, sq_y, fill_style = "solid",
                                       fill_gp = grid::gpar(col = "tomato"),
                                       seed = 1L)
  g_hatch_empty <- sketch_polygon_grob(sq_x, sq_y, fill_style = "hachure",
                                       fill_gp = grid::gpar(), seed = 1L)

  expect_length(hit_areas(g_solid_empty), 0L)
  expect_length(hit_areas(g_solid_na), 0L)
  expect_length(hit_areas(g_water_empty), 0L)
  expect_length(hit_areas(g_solid_col), 1L)
  expect_length(hit_areas(g_hatch_empty), 1L)

  # Chalk wraps dust + core SketchStrokeGrobs; only ONE hit band per line.
  p_chalk <- ggplot(lines, aes(x, y, group = name)) +
    geom_sketch_path_interactive(aes(tooltip = name, data_id = name),
                                 medium = "chalk", seed = 1L)
  expect_no_warning(els_chalk <- svg_elements(p_chalk))
  expect_equal(sum(is_hit(els_chalk)), 2L)
  expect_setequal(attr_of(els_chalk, "title")[is_hit(els_chalk)],
                  c("cos", "sin"))
})

# ---- Tier 1 interactive geoms (8 new geoms) ---------------------------------

test_that("all 8 new interactive layers construct their interactive ggprotos cleanly", {
  layers <- list(
    GeomSketchLabelInteractive = geom_sketch_label_interactive(
      aes(tooltip = a), family = "sans", nudge_x = 0.2
    ),
    GeomSketchViolinInteractive = geom_sketch_violin_interactive(
      aes(tooltip = a), trim = FALSE
    ),
    GeomSketchDensityInteractive = geom_sketch_density_interactive(
      aes(tooltip = a)
    ),
    GeomSketchPieInteractive = geom_sketch_pie_interactive(
      aes(tooltip = a), r = 0.4
    ),
    GeomSketchChickletInteractive = geom_sketch_chicklet_interactive(
      aes(tooltip = a), segment_gap = 0.03
    ),
    GeomSketchSmoothInteractive = geom_sketch_smooth_interactive(
      aes(tooltip = a), method = "lm", formula = y ~ x, se = FALSE
    ),
    GeomSketchCircleInteractive = geom_sketch_circle_interactive(
      aes(tooltip = a), fill_style = "solid"
    )
  )
  for (cls in names(layers)) {
    expect_s3_class(layers[[cls]]$geom, cls)
    expect_true("tooltip" %in% names(layers[[cls]]$mapping), info = cls)
  }
  expect_s3_class(layers$GeomSketchLabelInteractive$geom, "GeomLabel")
  expect_s3_class(layers$GeomSketchDensityInteractive$geom,
                  "GeomSketchAreaInteractive")
  expect_identical(layers$GeomSketchDensityInteractive$stat,
                   ggplot2::StatDensity)
  expect_identical(layers$GeomSketchChickletInteractive$geom_params$segment_gap,
                   0.03)
  expect_false(layers$GeomSketchSmoothInteractive$geom_params$se)

  expect_no_warning(
    donut <- geom_sketch_donut_interactive(aes(tooltip = a), data_id = "d")
  )
  expect_s3_class(donut$geom, "GeomSketchPieInteractive")
  expect_identical(donut$geom_params$r0, 0.25)
  expect_identical(donut$aes_params$data_id, "d")
})

test_that("geom_sketch_label_interactive tags each label box and text", {
  lab <- data.frame(x = 1:3, y = c(2, 1, 3), name = c("alpha", "beta", "gamma"))
  p <- ggplot(lab, aes(x, y, label = name)) +
    geom_sketch_label_interactive(
      aes(tooltip = toupper(name), data_id = name),
      family = "sans"
    )
  expect_no_warning(els <- svg_elements(p))
  texts <- els[grepl("^<text", els) & !is.na(attr_of(els, "data-id"))]
  boxes <- els[!grepl("^<text", els) & !is.na(attr_of(els, "data-id"))]
  expect_identical(attr_of(texts, "title"), c("ALPHA", "BETA", "GAMMA"))
  expect_identical(attr_of(texts, "data-id"), lab$name)
  expect_identical(attr_of(boxes, "title"), c("ALPHA", "BETA", "GAMMA"))
  expect_identical(attr_of(boxes, "data-id"), lab$name)

  # Empty data renders cleanly.
  p_empty <- ggplot(lab[0, ], aes(x, y, label = name)) +
    geom_sketch_label_interactive(aes(tooltip = name), family = "sans")
  expect_no_warning(svg_elements(p_empty))
})

test_that("geom_sketch_violin_interactive tags each violin and its hit area", {
  vdf <- data.frame(
    g = rep(c("A", "B"), each = 20),
    y = c(seq(1, 5, length.out = 20), seq(3, 8, length.out = 20))
  )
  p <- ggplot(vdf, aes(g, y)) +
    geom_sketch_violin_interactive(
      aes(tooltip = paste("group", g), data_id = g),
      fill = "#A3D9A5", seed = 1L
    )
  expect_no_warning(els <- svg_elements(p))
  tips <- attr_of(els, "title")
  expect_identical(tips[is_hit(els)], c("group A", "group B"))
  expect_identical(rle(present(tips))$values, c("group A", "group B"))
  expect_identical(unique(present(attr_of(els, "data-id"))), c("A", "B"))
})

test_that("geom_sketch_density_interactive tags each density curve and hit area", {
  ddf <- data.frame(
    val = c(seq(0, 4, length.out = 25), seq(2, 6, length.out = 25)),
    grp = rep(c("low", "high"), each = 25)
  )
  p <- ggplot(ddf, aes(val, fill = grp)) +
    geom_sketch_density_interactive(
      aes(tooltip = grp, data_id = grp),
      seed = 1L
    )
  expect_no_warning(els <- svg_elements(p))
  tips <- attr_of(els, "title")
  expect_setequal(tips[is_hit(els)], c("low", "high"))
  expect_equal(sum(is_hit(els)), 2L)
  expect_setequal(present(attr_of(els, "data-id")), c("low", "high"))
})

test_that("geom_sketch_pie_interactive and geom_sketch_donut_interactive tag each slice", {
  pie_df <- data.frame(
    group  = c("A", "B", "C"),
    amount = c(50, 30, 20)
  )
  for (style in c("solid", "hachure")) {
    p_pie <- ggplot(pie_df, aes(amount = amount, fill = group)) +
      geom_sketch_pie_interactive(
        aes(tooltip = paste0(group, ": ", amount), data_id = group),
        fill_style = style, seed = 1L
      )
    expect_no_warning(els <- svg_elements(p_pie))
    tips <- attr_of(els, "title")
    expect_identical(tips[is_hit(els)], c("A: 50", "B: 30", "C: 20"),
                     info = style)
    expect_identical(rle(present(tips))$values, c("A: 50", "B: 30", "C: 20"),
                     info = style)
    expect_identical(attr_of(els, "data-id")[is_hit(els)], pie_df$group,
                     info = style)
  }

  p_donut <- ggplot(pie_df, aes(amount = amount, fill = group)) +
    geom_sketch_donut_interactive(
      aes(tooltip = group, data_id = group),
      seed = 2L
    )
  expect_no_warning(els_d <- svg_elements(p_donut))
  expect_identical(attr_of(els_d, "title")[is_hit(els_d)], pie_df$group)
  expect_equal(sum(is_hit(els_d)), 3L)

  # Single 100% donut slice uses an evenodd path hit area so the hole stays open.
  one_df <- data.frame(group = "only", amount = 100)
  p_one <- ggplot(one_df, aes(amount = amount, fill = group)) +
    geom_sketch_donut_interactive(aes(tooltip = group), seed = 1L)
  expect_no_warning(els_one <- svg_elements(p_one))
  expect_equal(sum(is_hit(els_one)), 1L)
  expect_true(grepl("fill-rule='evenodd'", els_one[is_hit(els_one)]))
})

test_that("geom_sketch_chicklet_interactive tags each stacked segment", {
  cdf <- data.frame(
    week = factor(c(1, 1, 2, 2)),
    team = c("A", "B", "A", "B"),
    pct  = c(4, 3, 5, 2)
  )
  cdf$tip <- paste(cdf$week, cdf$team, cdf$pct, sep = "-")
  p <- ggplot(cdf, aes(week, pct, fill = team)) +
    geom_sketch_chicklet_interactive(
      aes(tooltip = tip, data_id = tip),
      seed = 1L
    )
  expect_no_warning(els <- svg_elements(p))
  tips <- attr_of(els, "title")
  expect_setequal(tips[is_hit(els)], cdf$tip)
  expect_equal(sum(is_hit(els)), nrow(cdf))
  expect_setequal(present(attr_of(els, "data-id")), cdf$tip)
})

test_that("geom_sketch_smooth_interactive tags fitted line and optional SE ribbon", {
  sdf <- data.frame(
    x = rep(1:10, 2),
    y = c((1:10) + c(0.1, -0.2, 0.3, -0.1, 0.2, -0.3, 0.1, -0.1, 0.2, -0.2),
          (10:1) + c(-0.2, 0.1, -0.1, 0.2, -0.2, 0.1, -0.1, 0.2, -0.1, 0.1)),
    grp = rep(c("up", "down"), each = 10)
  )
  # With SE ribbon: both ribbon polygon hit area and line path hit band.
  p_se <- ggplot(sdf, aes(x, y, colour = grp, fill = grp)) +
    geom_sketch_smooth_interactive(
      aes(tooltip = grp, data_id = grp),
      method = "lm", formula = y ~ x, se = TRUE, seed = 1L
    )
  expect_no_warning(els_se <- svg_elements(p_se))
  hit_se <- is_hit(els_se)
  expect_setequal(attr_of(els_se, "title")[hit_se & grepl("^<polygon", els_se)],
                  c("down", "up"))
  expect_setequal(attr_of(els_se, "title")[hit_se & grepl("^<path", els_se)],
                  c("down", "up"))
  expect_setequal(present(attr_of(els_se, "data-id")), c("down", "up"))

  # Without SE ribbon: only line path hit band.
  p_nose <- ggplot(sdf, aes(x, y, colour = grp)) +
    geom_sketch_smooth_interactive(
      aes(tooltip = grp, data_id = grp),
      method = "lm", formula = y ~ x, se = FALSE, seed = 1L
    )
  expect_no_warning(els_nose <- svg_elements(p_nose))
  hit_nose <- is_hit(els_nose)
  expect_equal(sum(hit_nose & grepl("^<polygon", els_nose)), 0L)
  expect_setequal(attr_of(els_nose, "title")[hit_nose & grepl("^<path", els_nose)],
                  c("down", "up"))
})

test_that("geom_sketch_circle_interactive tags filled and unfilled circles", {
  circ <- data.frame(x = c(1, 3), y = c(1, 2), r = c(0.5, 0.8),
                     name = c("small", "big"))

  # Filled circles get interior polygon hit areas.
  p_fill <- ggplot(circ, aes(x, y, r = r)) +
    geom_sketch_circle_interactive(
      aes(tooltip = name, data_id = name),
      fill = "gold", seed = 1L
    )
  expect_no_warning(els_f <- svg_elements(p_fill))
  hit_f <- is_hit(els_f)
  expect_identical(attr_of(els_f, "title")[hit_f], circ$name)
  expect_true(all(grepl("^<polygon", els_f[hit_f])))
  expect_identical(attr_of(els_f, "data-id")[hit_f], circ$name)
  expect_identical(rle(present(attr_of(els_f, "title")))$values, circ$name)

  # Unfilled circles (default fill = NA) get perimeter band hit areas.
  p_open <- ggplot(circ, aes(x, y, r = r)) +
    geom_sketch_circle_interactive(
      aes(tooltip = name, data_id = name),
      seed = 1L
    )
  expect_no_warning(els_o <- svg_elements(p_open))
  hit_o <- is_hit(els_o)
  expect_identical(attr_of(els_o, "title")[hit_o], circ$name)
  expect_true(all(grepl("^<path", els_o[hit_o])))
  expect_identical(attr_of(els_o, "data-id")[hit_o], circ$name)
})

test_that("all 8 new interactive geoms work inside ggiraph::girafe() and on static devices", {
  lab  <- data.frame(x = 1:2, y = 1:2, name = c("a", "b"))
  vdf  <- data.frame(g = rep(c("A", "B"), each = 10), y = c(1:10, 5:14))
  ddf  <- data.frame(v = c(1:15, 6:20), g = rep(c("x", "y"), each = 15))
  pie  <- data.frame(g = c("A", "B"), amt = c(60, 40))
  chk  <- data.frame(w = factor(c(1, 1)), t = c("A", "B"), v = c(3, 5))
  smdf <- data.frame(x = 1:10, y = (1:10) + sin(1:10))
  cir  <- data.frame(x = c(1, 3), y = c(1, 2), r = c(0.4, 0.6), id = c("c1", "c2"))

  base <- list(
    label    = ggplot(lab, aes(x, y, label = name)) +
      geom_sketch_label(family = "sans"),
    violin   = ggplot(vdf, aes(g, y)) +
      geom_sketch_violin(seed = 1L),
    density  = ggplot(ddf, aes(v, fill = g)) +
      geom_sketch_density(seed = 1L),
    pie      = ggplot(pie, aes(amount = amt, fill = g)) +
      geom_sketch_pie(seed = 1L),
    donut    = ggplot(pie, aes(amount = amt, fill = g)) +
      geom_sketch_donut(seed = 1L),
    chicklet = ggplot(chk, aes(w, v, fill = t)) +
      geom_sketch_chicklet(seed = 1L),
    smooth   = ggplot(smdf, aes(x, y)) +
      geom_sketch_smooth(method = "lm", formula = y ~ x, seed = 1L),
    circle   = ggplot(cir, aes(x, y, r = r)) +
      geom_sketch_circle(fill = "gold", seed = 1L)
  )
  inter <- list(
    label    = ggplot(lab, aes(x, y, label = name)) +
      geom_sketch_label_interactive(aes(tooltip = name, data_id = name),
                                    family = "sans"),
    violin   = ggplot(vdf, aes(g, y)) +
      geom_sketch_violin_interactive(aes(tooltip = g, data_id = g), seed = 1L),
    density  = ggplot(ddf, aes(v, fill = g)) +
      geom_sketch_density_interactive(aes(tooltip = g, data_id = g), seed = 1L),
    pie      = ggplot(pie, aes(amount = amt, fill = g)) +
      geom_sketch_pie_interactive(aes(tooltip = g, data_id = g), seed = 1L),
    donut    = ggplot(pie, aes(amount = amt, fill = g)) +
      geom_sketch_donut_interactive(aes(tooltip = g, data_id = g), seed = 1L),
    chicklet = ggplot(chk, aes(w, v, fill = t)) +
      geom_sketch_chicklet_interactive(aes(tooltip = t, data_id = t), seed = 1L),
    smooth   = ggplot(smdf, aes(x, y)) +
      geom_sketch_smooth_interactive(tooltip = "fit", data_id = "fit",
                                     method = "lm", formula = y ~ x, seed = 1L),
    circle   = ggplot(cir, aes(x, y, r = r)) +
      geom_sketch_circle_interactive(aes(tooltip = id, data_id = id),
                                     fill = "gold", seed = 1L)
  )

  # Identical drawing on ggiraph's dsvg device and valid girafe() widgets.
  for (kind in names(base)) {
    expect_identical(drawing(svg_elements(inter[[kind]])),
                     drawing(svg_elements(base[[kind]])), info = kind)
    w <- ggiraph::girafe(ggobj = inter[[kind]])
    expect_s3_class(w, "girafe")
    expect_match(w$x$html, "title='", info = kind)
    expect_match(w$x$html, "data-id='", info = kind)
  }

  # Static pdf(NULL) renders every new interactive geom cleanly.
  grDevices::pdf(NULL)
  withr::defer(grDevices::dev.off())
  for (kind in names(inter)) {
    expect_no_warning(print(inter[[kind]]))
  }
})
