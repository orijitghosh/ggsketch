# T-v2: geom_sketch_waffle() - part-to-whole square grid.

grob_classes <- function(g) {
  out <- class(g)
  if (!is.null(g$grobs))    out <- c(out, unlist(lapply(g$grobs, grob_classes)))
  if (!is.null(g$children)) out <- c(out, unlist(lapply(g$children, grob_classes)))
  out
}

waffle_df <- function() data.frame(
  grp   = c("Rent", "Food", "Travel", "Other"),
  spend = c(45, 25, 20, 10)
)

test_that("geom_sketch_waffle builds", {
  p <- ggplot2::ggplot(waffle_df(), ggplot2::aes(fill = grp, weight = spend)) +
    geom_sketch_waffle(seed = 1L)
  expect_no_error(ggplot2::ggplot_build(p))
  expect_s3_class(StatSketchWaffle, "Stat")
})

test_that("cells sum to `cells` and grid has n_rows rows", {
  d <- ggplot2::layer_data(
    ggplot2::ggplot(waffle_df(), ggplot2::aes(fill = grp, weight = spend)) +
      geom_sketch_waffle(n_rows = 10L, cells = 100L, seed = 1L)
  )
  expect_equal(nrow(d), 100L)
  expect_equal(length(unique(d$y)), 10L)
})

test_that("cell counts follow the weights (largest-remainder)", {
  d <- ggplot2::layer_data(
    ggplot2::ggplot(waffle_df(), ggplot2::aes(fill = grp, weight = spend)) +
      geom_sketch_waffle(cells = 100L, seed = 1L)
  )
  # 45/25/20/10 of 100 -> exactly those counts
  tab <- as.integer(table(d$fill))
  expect_setequal(tab, c(45L, 25L, 20L, 10L))
})

test_that("unweighted data counts one cell per row", {
  df <- data.frame(g = rep(c("a", "b"), c(3, 1)))
  d <- ggplot2::layer_data(
    ggplot2::ggplot(df, ggplot2::aes(fill = g)) +
      geom_sketch_waffle(cells = 100L, seed = 1L)
  )
  tab <- as.integer(table(d$fill))
  expect_setequal(tab, c(75L, 25L))   # 3:1
})

test_that("waffle draws sketch rects", {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  p <- ggplot2::ggplot(waffle_df(), ggplot2::aes(fill = grp, weight = spend)) +
    geom_sketch_waffle(seed = 1L)
  gt <- ggplot2::ggplotGrob(p)
  expect_true("SketchPolygonGrob" %in% grob_classes(gt))
  expect_no_error(grid::grid.draw(gt))
})

test_that("empty data builds without error", {
  df <- data.frame(g = character(0))
  p <- ggplot2::ggplot(df, ggplot2::aes(fill = g)) + geom_sketch_waffle(seed = 1L)
  expect_no_error(ggplot2::ggplot_build(p))
})

# ---- v2.1: each category's own rows, partial cells, pictograms ---------------

votes_df <- function() data.frame(
  answer = c("Yes", "No", "Unsure"),
  n      = c(46.5, 38.2, 15.3),
  tip    = c("said yes", "said no", "not sure")
)

test_that("each category's cells take that category's first row", {
  d <- ggplot2::layer_data(
    ggplot2::ggplot(votes_df(), ggplot2::aes(fill = answer, weight = n,
                                             colour = tip)) +
      geom_sketch_waffle(cells = 20L, seed = 1L, colour = NULL)
  )
  pairs <- unique(d[, c("group", "colour")])
  expect_equal(nrow(pairs), 3L)
  expect_false(anyDuplicated(pairs$colour) > 0L)
  expect_identical(d$cell, seq_len(20L))
})

test_that("partial cells draw shares exactly", {
  d <- ggplot2::layer_data(
    ggplot2::ggplot(votes_df(), ggplot2::aes(fill = answer, weight = n)) +
      geom_sketch_waffle(cells = 20L, n_rows = 4L, partial = TRUE, seed = 1L)
  )
  share <- tapply(d$part_to - d$part_from, d$group, sum)
  expect_equal(as.numeric(share), votes_df()$n / 100 * 20)
  expect_identical(sort(unique(d$cell)), seq_len(20L))
  # cell 10 is shared: 0.3 of it "Yes", the rest "No"
  ten <- d[d$cell == 10L, ]
  expect_equal(ten$part_from, c(0, 0.3))
  expect_equal(ten$part_to, c(0.3, 1))
  expect_identical(ten$group, 1:2)
  expect_identical(unique(ten$x), 3)
  # whole cells are whole
  whole <- d[!d$cell %in% d$cell[duplicated(d$cell)], ]
  expect_true(all(whole$part_from == 0 & whole$part_to == 1))
  expect_error(geom_sketch_waffle(partial = NA), "partial")
})

test_that("a shared square is drawn as narrower squares", {
  p <- ggplot2::ggplot(votes_df(), ggplot2::aes(fill = answer, weight = n)) +
    geom_sketch_waffle(cells = 20L, n_rows = 4L, partial = TRUE, seed = 1L)
  kids <- ggplot2::layer_grob(p)[[1L]]
  expect_length(kids, 22L)  # 20 cells, two of them cut in two
  expect_true(all(vapply(kids, inherits, logical(1L), "SketchPolygonGrob")))
})

test_that("icon draws the cells as icons, painted in their fill", {
  p <- ggplot2::ggplot(votes_df(), ggplot2::aes(fill = answer, weight = n)) +
    geom_sketch_waffle(icon = "person", cells = 20L, n_rows = 4L, seed = 1L)
  g <- ggplot2::layer_grob(p)[[1L]]
  expect_s3_class(g, "SketchIconGrob")
  expect_identical(unique(g$icon), "person")
  expect_identical(g$fill_style, "solid")
  expect_identical(g$seed_index, seq_len(20L))
  expect_equal(g$box$w, g$box$h, tolerance = 0.5)
  pg <- grid::makeContent(g)$children[[1L]]
  expect_identical(unique(pg$gp$col[!is.na(pg$gp$col)]), "#595959")  # grey35
  expect_error(geom_sketch_waffle(icon = "dragon"), "Unknown icon")
  expect_error(geom_sketch_waffle(icon = c("car", "bus")), "single icon")
  p2 <- ggplot2::ggplot(votes_df(), ggplot2::aes(fill = answer, weight = n)) +
    geom_sketch_waffle(icon = "star", fill_style = "hachure", seed = 1L)
  expect_identical(ggplot2::layer_grob(p2)[[1L]]$fill_style, "hachure")
})

test_that("the pieces of a split icon share their cell's strokes", {
  p <- ggplot2::ggplot(votes_df(), ggplot2::aes(fill = answer, weight = n)) +
    geom_sketch_waffle(icon = "person", cells = 20L, n_rows = 4L,
                       partial = TRUE, seed = 1L)
  g <- ggplot2::layer_grob(p)[[1L]]
  expect_identical(g$seed_index[10:11], c(10L, 10L))
  expect_equal(g$part_from[10:11], c(0, 0.3))
  expect_no_error(grid::makeContent(g))
})

test_that("a mapped icon, even from the plot, draws icons", {
  p <- ggplot2::ggplot(votes_df(), ggplot2::aes(fill = answer, weight = n,
                                                icon = answer)) +
    geom_sketch_waffle(cells = 20L, seed = 1L) +
    scale_icon_manual(values = c(Yes = "check", No = "cross",
                                 Unsure = "face"))
  g <- ggplot2::layer_grob(p)[[1L]]
  expect_s3_class(g, "SketchIconGrob")
  expect_setequal(unique(g$icon), c("check", "cross", "face"))
  expect_identical(ggplot2::get_guide_data(p, "icon")$icon,
                   c("cross", "face", "check"))
})

test_that("legend keys draw the icon, or a square without one", {
  key <- GeomSketchWaffle$draw_key(
    data.frame(fill = "red", colour = "black", linewidth = 0.5, alpha = NA,
               roughness = 1, icon = "person"),
    list(seed = 1L), 10
  )
  expect_s3_class(key, "SketchIconGrob")
  expect_identical(key$fill_style, "solid")
  key <- GeomSketchWaffle$draw_key(
    data.frame(fill = "red", colour = "black", linewidth = 0.5, alpha = NA,
               roughness = 1, icon = NA),
    list(seed = 1L), 10
  )
  expect_s3_class(key, "SketchPolygonGrob")
})

test_that("pictogram waffles look right", {
  skip_if_not_installed("vdiffr")
  p <- ggplot2::ggplot(votes_df(), ggplot2::aes(fill = answer, weight = n)) +
    geom_sketch_waffle(icon = "person", cells = 20L, n_rows = 4L,
                       partial = TRUE, seed = 1L) +
    ggplot2::theme_void() +
    ggplot2::theme(plot.background = ggplot2::element_blank())
  expect_doppelganger_sketch("waffle-pictogram", p)
  p <- ggplot2::ggplot(votes_df(), ggplot2::aes(fill = answer, weight = n)) +
    geom_sketch_waffle(cells = 20L, n_rows = 4L, partial = TRUE, seed = 1L) +
    ggplot2::theme_void() +
    ggplot2::theme(plot.background = ggplot2::element_blank())
  expect_doppelganger_sketch("waffle-partial", p)
})

test_that("geom_sketch_waffle validates n_rows and cells", {
  for (bad in list(0, -5, 2.5, NA, Inf, "10", c(2, 4))) {
    expect_error(geom_sketch_waffle(n_rows = bad), "n_rows")
    expect_error(geom_sketch_waffle(cells = bad), "cells")
  }
  df <- data.frame(fill = c("a", "b"), weight = c(1, 1))
  expect_error(StatSketchWaffle$compute_panel(df, list(), n_rows = 0L), "n_rows")
  expect_error(StatSketchWaffle$compute_panel(df, list(), cells = -1L), "cells")
})

test_that("StatSketchWaffle guards NA/non-finite and rejects negative weights", {
  df_na <- data.frame(grp = c("A", "B", "C"), w = c(60, NA, 40))
  p_na <- ggplot2::ggplot(df_na, ggplot2::aes(fill = grp, weight = w)) +
    geom_sketch_waffle(cells = 10L, n_rows = 2L, seed = 1L)
  expect_warning(d <- ggplot2::layer_data(p_na), "missing|non-finite")
  expect_equal(nrow(d), 10L)

  p_na_rm <- ggplot2::ggplot(df_na, ggplot2::aes(fill = grp, weight = w)) +
    geom_sketch_waffle(cells = 10L, n_rows = 2L, na.rm = TRUE, seed = 1L)
  expect_no_warning(d2 <- ggplot2::layer_data(p_na_rm))
  expect_equal(nrow(d2), 10L)

  df_neg <- data.frame(grp = c("A", "B"), w = c(60, -10))
  for (part in c(FALSE, TRUE)) {
    p_neg <- ggplot2::ggplot(df_neg, ggplot2::aes(fill = grp, weight = w)) +
      geom_sketch_waffle(cells = 10L, partial = part, seed = 1L)
    expect_error(ggplot2::ggplot_build(p_neg), "non-negative")
    expect_error(
      StatSketchWaffle$compute_panel(
        data.frame(fill = c("a", "b"), weight = c(10, -2)),
        list(), partial = part
      ),
      "non-negative"
    )
  }
})

test_that("geom_sketch_waffle allows mapping colour and roughness aesthetics", {
  df <- data.frame(
    grp = c("A", "B"),
    w = c(50, 50),
    col_g = c("g1", "g2"),
    r = c(0.2, 1.8)
  )
  # Mapped colour works without needing colour = NULL
  p_col <- ggplot2::ggplot(df, ggplot2::aes(fill = grp, weight = w, colour = col_g)) +
    geom_sketch_waffle(cells = 10L, n_rows = 2L, seed = 1L)
  d_col <- ggplot2::layer_data(p_col)
  expect_equal(length(unique(d_col$colour)), 2L)

  # Mapped roughness works
  p_r <- ggplot2::ggplot(df, ggplot2::aes(fill = grp, weight = w, roughness = I(r))) +
    geom_sketch_waffle(cells = 10L, n_rows = 2L, seed = 1L)
  d_r <- ggplot2::layer_data(p_r)
  expect_setequal(unique(as.numeric(d_r$roughness)), c(0.2, 1.8))

  # Default unmapped colour is grey35 (#595959) and colour = NA disables outlines
  p_def <- ggplot2::ggplot(df, ggplot2::aes(fill = grp, weight = w)) +
    geom_sketch_waffle(cells = 10L, n_rows = 2L, seed = 1L)
  expect_identical(unique(ggplot2::layer_data(p_def)$colour), "#595959")
  p_na <- ggplot2::ggplot(df, ggplot2::aes(fill = grp, weight = w)) +
    geom_sketch_waffle(cells = 10L, n_rows = 2L, colour = NA, seed = 1L)
  expect_true(all(is.na(ggplot2::layer_data(p_na)$colour)))
})
