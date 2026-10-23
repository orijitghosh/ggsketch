# v2.1: hand-drawn icons, geom_sketch_icon() and the icon scales.

forget_icon <- function(name, env = parent.frame()) {
  withr::defer(
    rm(list = intersect(name, ls(icon_registry)), envir = icon_registry),
    envir = env
  )
}

# ---- Layer 1: the icon set ---------------------------------------------------

test_that("every built-in icon is well formed and fills its box", {
  expect_identical(sketch_icons()[seq_along(icon_library)], names(icon_library))
  expect_length(icon_library, 29L)
  for (nm in names(icon_library)) {
    icon <- icon_library[[nm]]
    expect_length(icon$closed, length(icon$line))
    expect_true(all(lengths(lapply(icon$fill, `[[`, "x")) >= 3L), label = nm)
    expect_true(all(lengths(lapply(icon$line, `[[`, "x")) >= 2L), label = nm)
    xy <- icon_flat(icon)
    expect_true(all(abs(c(xy$x, xy$y)) <= 1 + 1e-9), label = nm)
    span <- max(diff(range(xy$x)), diff(range(xy$y)))
    if (nm != "child") expect_equal(span, 2, tolerance = 1e-6, label = nm)
  }
  # a child stands on a person's ground, two-thirds as tall
  kid <- icon_flat(icon_library$child)
  expect_equal(min(kid$y), -1, tolerance = 1e-6)
  expect_lt(max(kid$y), 0.5)
})

test_that("the default icon palette hands out every built-in icon once", {
  expect_setequal(icon_palette, names(icon_library))
  expect_false(anyDuplicated(icon_palette) > 0L)
})

test_that("register_sketch_icon() adds an icon by name", {
  forget_icon(c("kite", "frame"))
  expect_identical(
    register_sketch_icon(
      "kite",
      fill = data.frame(x = c(0, 3, 0, -3), y = c(5, 1, -3, 1)),
      line = list(cbind(c(0, 1), c(-3, -5)))
    ),
    "kite"
  )
  expect_identical(utils::tail(sketch_icons(), 1L), "kite")
  kite <- icon_flat(icon_def("kite"))
  expect_identical(kite$kind, c("fill", "line"))
  expect_equal(range(kite$y), c(-1, 1))        # fitted to the box
  expect_equal(mean(range(kite$x)), 0)

  # one data frame with a group column, kept as given
  register_sketch_icon(
    "frame",
    fill = data.frame(x = c(-1, 1, 1, -1, -0.5, 0.5, 0.5, -0.5),
                      y = c(-1, -1, 1, 1, -0.5, -0.5, 0.5, 0.5),
                      group = rep(c("outer", "hole"), each = 4)),
    fit = FALSE
  )
  expect_length(icon_def("frame")$fill, 2L)
  expect_identical(sketch_icons()[-seq_along(icon_library)],
                   c("frame", "kite"))
  expect_no_error(check_icon_names(c("frame", "kite", "car")))
})

test_that("register_sketch_icon() checks its input", {
  sq <- data.frame(x = c(0, 1, 1), y = c(0, 0, 1))
  expect_error(register_sketch_icon(1, fill = sq), "single string")
  expect_error(register_sketch_icon("car", fill = sq), "built-in")
  expect_error(register_sketch_icon("x", fill = sq, fit = NA), "TRUE")
  expect_error(register_sketch_icon("x"), "at least one")
  expect_error(register_sketch_icon("x", fill = sq[1:2, ]), "at least 3 points")
  expect_error(register_sketch_icon("x", line = list(list(x = 1, y = 1))),
               "at least 2 points")
  expect_error(register_sketch_icon("x", fill = list("a")), "list of shapes")
  expect_error(register_sketch_icon("x", fill = data.frame(x = c(1, NA, 2),
                                                           y = 1:3)),
               "finite")
  expect_error(register_sketch_icon("x", fill = sq * 3, fit = FALSE),
               "between -1 and 1")
  expect_false("x" %in% sketch_icons())
})

test_that("unknown icon names are refused, missing ones let through", {
  expect_error(check_icon_names(c("car", "dragon")), "Unknown icon")
  expect_error(check_icon_names(c("car", "dragon")), "sketch_icons")
  expect_no_error(check_icon_names(c("car", NA)))
})

# ---- Layer 1: roughening -----------------------------------------------------

test_that("icons are reproducible and leave the global RNG alone", {
  set.seed(99)
  before <- .Random.seed
  a <- rough_icons(1:3, 1, 0.3, c("person", "bike", "house"), seed = 5L)
  b <- rough_icons(1:3, 1, 0.3, c("person", "bike", "house"), seed = 5L)
  expect_identical(a, b)
  expect_identical(.Random.seed, before)
  c <- rough_icons(1:3, 1, 0.3, c("person", "bike", "house"), seed = 6L)
  expect_false(identical(a$x, c$x))
  # each icon's strokes depend on its own seed only
  one <- rough_icons(2, 1, 0.3, "bike", seed = 5L)
  expect_equal(one$x, a$x[a$id %in% which(a$item[a$stroke] == 2L)])
})

test_that("icons are drawn stroke by stroke, pass by pass", {
  g <- rough_icons(c(0, 1), 0, 0.5, c("sun", "person"), n_passes = 2L,
                   seed = 1L)
  sun <- icon_flat(icon_library$sun)
  person <- icon_flat(icon_library$person)
  expect_identical(g$kind, c(sun$kind, person$kind))
  expect_identical(g$item, rep(1:2, c(length(sun$n), length(person$n))))
  expect_identical(g$stroke, rep(seq_along(g$item), each = 2L))
  expect_identical(g$pass, rep(1:2, length(g$item)))
  expect_identical(unique(g$id), seq_along(g$stroke))
  # fill outlines come from closed strokes only
  expect_true(all(g$closed[unique(g$bound$id)]))
  expect_setequal(unique(g$bound$id), which(g$kind == "fill"))
})

test_that("icons are placed, sized and turned", {
  g <- rough_icons(1, 2, 0.5, "car", roughness = 0, n_passes = 1L, seed = 1L)
  expect_equal(range(g$plain$x), c(0.75, 1.25))
  expect_equal(range(g$x), range(g$plain$x))
  wide <- diff(range(g$plain$x)) / diff(range(g$plain$y))
  turned <- rough_icons(1, 2, 0.5, "car", angle = 90, roughness = 0,
                        n_passes = 1L, seed = 1L)
  tall <- diff(range(turned$plain$y)) / diff(range(turned$plain$x))
  expect_equal(tall, wide)
  expect_gt(wide, 1.5)
})

test_that("roughness wobbles an icon in proportion to its size", {
  wobble <- function(rough, size) {
    g <- rough_icons(0, 0, size, "square", roughness = rough, n_passes = 1L,
                     seed = 2L)
    max(abs(c(g$x, g$y))) / (size / 2) - 1
  }
  expect_equal(wobble(0, 0.3), 0)
  expect_gt(wobble(1, 0.3), 0)
  expect_equal(wobble(1, 0.3), wobble(1, 1), tolerance = 0.1)
  expect_gt(wobble(2, 0.3), wobble(1, 0.3))
})

test_that("no icons, or no passes, draw nothing", {
  for (g in list(rough_icons(numeric(0), numeric(0), 0.3, character(0)),
                 rough_icons(0, 0, 0.3, "car", n_passes = 0L))) {
    expect_length(g$x, 0L)
    expect_length(g$item, 0L)
    expect_length(g$bound$x, 0L)
  }
})

test_that("paths and rings are cut to a strip", {
  p <- clip_path_x(c(0, 1), c(0, 1), 0.25, 0.5)
  expect_length(p, 1L)
  expect_equal(p[[1L]][, "x"], c(0.25, 0.5))
  expect_equal(p[[1L]][, "y"], c(0.25, 0.5))
  zig <- clip_path_x(c(0, 1, 0, 1), c(0, 1, 2, 3), 0.6, 2)
  expect_length(zig, 2L)
  expect_true(all(unlist(lapply(zig, function(m) m[, "x"])) >= 0.6 - 1e-9))
  expect_length(clip_path_x(c(0, 1), c(0, 0), 2, 3), 0L)

  area <- function(r) {
    j <- c(seq_along(r$x)[-1L], 1L)
    abs(sum(r$x * r$y[j] - r$x[j] * r$y)) / 2
  }
  sq <- list(x = c(0, 1, 1, 0), y = c(0, 0, 1, 1))
  expect_equal(area(clip_ring_x(sq$x, sq$y, 0.2, 0.7)), 0.5)
  expect_equal(area(clip_ring_x(sq$x, sq$y, -1, 2)), 1)
  expect_null(clip_ring_x(sq$x, sq$y, 2, 3))
})

# ---- Layer 2: the icon grob --------------------------------------------------

icon_paths <- function(...) {
  g <- grid::makeContent(sketch_icon_grob(..., seed = 1L))
  g$children[[1L]]
}

test_that("each icon draws its fill, then its strokes, in one path", {
  pg <- icon_paths(c(0.3, 0.7), 0.5, c("person", "sun"), size = 0.5,
                   paint = c("red", "blue"),
                   gp = grid::gpar(col = c("black", "grey"), lwd = 2))
  expect_s3_class(pg, "pathgrob")
  expect_identical(pg$gp$fill, c("red", NA, "blue", NA))
  expect_identical(pg$gp$col, c(NA, "black", NA, "grey"))
  expect_identical(unique(pg$pathId), 1:4)
  expect_identical(pg$rule, "evenodd")
  expect_length(pg$owner, length(pg$x))
  expect_identical(unique(pg$owner), 1:2)
})

test_that("outline icons draw no fill; hatching draws in the fill colour", {
  pg <- icon_paths(0.5, 0.5, "house", size = 0.5, paint = NA,
                   gp = grid::gpar(col = "black"))
  expect_identical(pg$gp$fill, NA_character_)
  hatched <- icon_paths(0.5, 0.5, "house", size = 1, paint = "gold",
                        fill_style = "hachure", fill_weight = 1,
                        gp = grid::gpar(col = "black", lwd = 1))
  expect_identical(hatched$gp$col, c("gold", "black"))
  expect_identical(hatched$gp$fill, c(NA_character_, NA_character_))
  expect_equal(hatched$gp$lwd[1L], ggplot2::.pt)
  wash <- icon_paths(0.5, 0.5, "house", size = 1, paint = "steelblue",
                     fill_style = "watercolor",
                     gp = grid::gpar(col = "black"))
  expect_length(wash$gp$fill, 7L)  # six washes, then the strokes
  expect_true(all(substr(wash$gp$fill[1:6], 8L, 9L) == "21"))  # alpha 0.13
})

test_that("a part of an icon is cut out of its drawn width", {
  whole <- icon_paths(0.5, 0.5, "square", size = 1, paint = "red",
                      gp = grid::gpar(col = "black"))
  left <- icon_paths(0.5, 0.5, "square", size = 1, paint = "red",
                     part_from = 0, part_to = 0.25,
                     gp = grid::gpar(col = "black"))
  x <- grid::convertX(whole$x, "inches", valueOnly = TRUE)
  xl <- grid::convertX(left$x, "inches", valueOnly = TRUE)
  expect_equal(min(xl), min(x), tolerance = 0.02)
  expect_lt(max(xl), min(x) + 0.3 * diff(range(x)))
  # each piece of a split cell is drawn from the same strokes
  right <- icon_paths(0.5, 0.5, "square", size = 1, paint = "blue",
                      part_from = 0.25, part_to = 1,
                      gp = grid::gpar(col = "black"))
  xr <- grid::convertX(right$x, "inches", valueOnly = TRUE)
  expect_equal(min(xr), max(xl), tolerance = 1e-6)
})

# ---- Layer 3: geom_sketch_icon() ---------------------------------------------

hex <- function(col) ifelse(is.na(col), NA, toupper(substr(col, 1L, 7L)))

icon_layer <- function(p) {
  g <- ggplot2::layer_grob(p)[[1L]]
  grid::makeContent(g)
}

trips <- function() data.frame(
  mode = c("car", "bus", "bike", "plane"),
  km = c(42, 18, 9, 610), cost = c(12, 4, 1, 95)
)

test_that("geom_sketch_icon() draws a filled person by default", {
  p <- ggplot2::ggplot(trips(), ggplot2::aes(km, cost)) +
    geom_sketch_icon(seed = 1L)
  d <- ggplot2::layer_data(p)
  expect_identical(unique(d$icon), "person")
  expect_identical(unique(d$size), 6)
  g <- icon_layer(p)
  expect_s3_class(g, "SketchIconGrob")
  expect_equal(g$size, rep(6 / 25.4, 4))
  pg <- g$children[[1L]]
  expect_identical(hex(pg$gp$fill), rep(c("#000000", NA), 4))
})

test_that("fill, filled and roughness reach the grob", {
  base <- ggplot2::ggplot(trips(), ggplot2::aes(km, cost))
  g <- icon_layer(base + geom_sketch_icon(fill = "gold", colour = "navy",
                                          seed = 1L))
  expect_identical(hex(g$children[[1L]]$gp$fill), rep(c("#FFD700", NA), 4))
  expect_identical(hex(g$children[[1L]]$gp$col), rep(c(NA, "#000080"), 4))
  g <- icon_layer(base + geom_sketch_icon(filled = FALSE, seed = 1L))
  expect_true(all(is.na(g$children[[1L]]$gp$fill)))
  g <- icon_layer(base + geom_sketch_icon(roughness = 2, seed = 1L))
  expect_identical(g$roughness, rep(2, 4))
  g <- icon_layer(base + geom_sketch_icon(ggplot2::aes(roughness = I(cost)),
                                          seed = 1L))
  expect_equal(as.numeric(g$roughness), trips()$cost)
  expect_error(geom_sketch_icon(filled = "yes"), "filled")
  expect_error(geom_sketch_icon(fill_style = "crayon"), "fill_style")
})

test_that("values that are icon names are drawn as those icons", {
  p <- ggplot2::ggplot(trips(), ggplot2::aes(km, cost, icon = mode)) +
    geom_sketch_icon(seed = 1L)
  expect_identical(ggplot2::layer_data(p)$icon, trips()$mode)
})

test_that("other values get icons in turn, or the ones asked for", {
  d <- data.frame(x = 1:3, y = 1, g = c("b", "a", "c"))
  p <- ggplot2::ggplot(d, ggplot2::aes(x, y, icon = g)) +
    geom_sketch_icon(seed = 1L)
  expect_identical(ggplot2::layer_data(p)$icon, c("house", "person", "car"))
  p2 <- p + scale_icon_discrete(icons = c("star", "drop", "leaf"))
  expect_identical(ggplot2::layer_data(p2)$icon, c("drop", "star", "leaf"))
  # icon names as values can be remapped too
  p3 <- ggplot2::ggplot(trips(), ggplot2::aes(km, cost, icon = mode)) +
    geom_sketch_icon(seed = 1L) +
    scale_icon_discrete(icons = sketch_icons()[1:4])
  expect_identical(ggplot2::layer_data(p3)$icon,
                   c("people", "child", "person", "hand"))
  p4 <- p + scale_icon_discrete(icons = c("star", "drop"))
  expect_error(ggplot2::layer_data(p4), "only 2")
  expect_error(scale_icon_discrete(icons = "dragon"), "Unknown icon")
})

test_that("manual, identity and continuous icon scales", {
  d <- data.frame(x = 1:3, y = 1, g = c("b", "a", "c"),
                  ic = c("cup", "bulb", "book"))
  p <- ggplot2::ggplot(d, ggplot2::aes(x, y, icon = g)) +
    geom_sketch_icon(seed = 1L) +
    scale_icon_manual(values = c(a = "sun", b = "cloud", c = "bolt"))
  expect_identical(ggplot2::layer_data(p)$icon, c("cloud", "sun", "bolt"))
  expect_error(scale_icon_manual(values = c("sun", "dragon")), "dragon")
  p <- ggplot2::ggplot(d, ggplot2::aes(x, y, icon = ic)) +
    geom_sketch_icon(seed = 1L) + scale_icon_identity()
  expect_identical(ggplot2::layer_data(p)$icon, d$ic)
  p <- ggplot2::ggplot(d, ggplot2::aes(x, y, icon = x)) + geom_sketch_icon()
  expect_error(ggplot2::layer_data(p), "continuous variable")
})

test_that("missing icons are dropped, unknown ones refused", {
  d <- data.frame(x = 1:3, y = 1, ic = c("car", NA, "bus"))
  p <- ggplot2::ggplot(d, ggplot2::aes(x, y, icon = I(ic))) +
    geom_sketch_icon(seed = 1L)
  expect_warning(g <- icon_layer(p), "missing values")
  expect_identical(as.character(g$icon), c("car", "bus"))
  expect_error(geom_sketch_icon(icon = "dragon"), "Unknown icon")
  p <- ggplot2::ggplot(d, ggplot2::aes(x, y)) +
    geom_sketch_icon(ggplot2::aes(icon = I(c("car", "dragon", "bus"))))
  expect_error(ggplot2::ggplotGrob(p), "dragon")
})

test_that("an empty layer draws nothing", {
  p <- ggplot2::ggplot(trips()[0, ], ggplot2::aes(km, cost)) +
    geom_sketch_icon()
  expect_no_error(ggplot2::ggplotGrob(p))
})

test_that("legend keys draw the icon, sized to fit", {
  key <- draw_key_sketch_icon(
    data.frame(icon = "bike", colour = "red", fill = NA, alpha = NA,
               size = 10, stroke = 0.5, angle = 0, roughness = 1),
    list(seed = 1L), 10
  )
  expect_s3_class(key, "SketchIconGrob")
  expect_equal(key$size, 10 / 25.4)
  pg <- grid::makeContent(key)$children[[1L]]
  expect_identical(hex(pg$gp$fill), c("#FF0000", NA))
  key <- draw_key_sketch_icon(
    data.frame(icon = "bike", colour = "red", fill = NA, size = 10),
    list(seed = 1L, filled = FALSE), 10
  )
  expect_true(all(is.na(grid::makeContent(key)$children[[1L]]$gp$fill)))
  p <- ggplot2::ggplot(trips(), ggplot2::aes(km, cost, icon = mode)) +
    geom_sketch_icon(size = 10, seed = 1L)
  expect_no_error(ggplot2::ggplotGrob(p))
})

test_that("icons look right", {
  skip_if_not_installed("vdiffr")
  d <- data.frame(icon = names(icon_library))
  d$x <- (seq_len(nrow(d)) - 1) %% 8
  d$y <- -((seq_len(nrow(d)) - 1) %/% 8)
  p <- ggplot2::ggplot(d, ggplot2::aes(x, y, icon = I(icon))) +
    geom_sketch_icon(size = 9, colour = "grey20", fill = "skyblue",
                     seed = 1L) +
    ggplot2::theme_void() +
    ggplot2::theme(plot.background = ggplot2::element_blank())
  expect_doppelganger_sketch("icon-set", p)
  p <- ggplot2::ggplot(trips(), ggplot2::aes(km, cost, icon = mode,
                                             colour = mode)) +
    geom_sketch_icon(size = 8, seed = 1L) +
    theme_sketch()
  expect_doppelganger_sketch("icon-legend", p)
})
