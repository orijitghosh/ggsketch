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
