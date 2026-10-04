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
  # The four counties and four points get hit areas; the road does not.
  expect_setequal(tips[is_hit(els)], map$name[1:8])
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
