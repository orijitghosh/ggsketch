# Getting started with ggsketch

`ggsketch` adds hand-drawn (“sketchy”) geoms to ggplot2. They are real
ggplot2 layers, so they compose with
[`aes()`](https://ggplot2.tidyverse.org/reference/aes.html), stats,
scales, facets, and coords, and they render on every graphics device —
no JavaScript, no browser.

``` r

library(ggplot2)
library(ggsketch)
```

## A first plot

[`geom_sketch_col()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_col.md)
draws bars with a roughened outline and a hachure (pencil-shading) fill:

``` r

df <- data.frame(product = c("Alpha", "Bravo", "Charlie", "Delta"),
                 units   = c(34, 51, 22, 47))

ggplot(df, aes(product, units)) +
  geom_sketch_col(fill = "#7BAFD4", seed = 1L) +
  labs(title = "Units sold") +
  theme_sketch()
```

![](ggsketch_files/figure-html/first-bar-1.png)

## Reproducible wobble

The sketch look is random, but **seeded** — a given `seed` always
produces the same drawing, so your figures are reproducible. Change the
seed for a fresh “hand”.

``` r

base <- ggplot(df, aes(product, units)) + theme_sketch()
base + geom_sketch_col(seed = 1L) + labs(subtitle = "seed = 1")
```

![](ggsketch_files/figure-html/seeds-1.png)

``` r

base + geom_sketch_col(seed = 7L) + labs(subtitle = "seed = 7")
```

![](ggsketch_files/figure-html/seeds-2.png)

Set a session-wide default with `options(ggsketch.seed = 1L)`.

## The roughness dial

`roughness` controls how far points are displaced (0 = ruler-straight):

``` r

x <- seq(0, 10, length.out = 40)
d <- data.frame(x = x, y = sin(x))

ggplot(d, aes(x, y)) +
  geom_sketch_line(aes(colour = "0.0"), roughness = 0,   seed = 2) +
  geom_sketch_line(aes(colour = "1.5"), roughness = 1.5, seed = 2) +
  geom_sketch_line(aes(colour = "4.0"), roughness = 4,   seed = 2) +
  scale_colour_brewer("roughness", palette = "Set1") +
  theme_sketch()
```

![](ggsketch_files/figure-html/roughness-1.png)

## Fill styles

Filled geoms
([`geom_sketch_col()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_col.md),
[`geom_sketch_rect()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_rect.md),
[`geom_sketch_polygon()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_polygon.md),
…) take a `fill_style`:

`fill_style` can be set as a constant or mapped as an aesthetic with
`aes(fill_style = )` and
[`scale_fill_style_discrete()`](https://orijitghosh.github.io/ggsketch/reference/scale_fill_style_discrete.md)
(ideal for colourblind-safe or black-and-white figures). Here is
`cross_hatch`:

``` r

bars <- data.frame(x = c("A", "B", "C"), y = c(4, 6, 3))
ggplot(bars, aes(x, y)) +
  geom_sketch_col(fill = "#E8A87C", fill_style = "cross_hatch", seed = 4) +
  labs(title = "cross_hatch") +
  theme_sketch()
```

![](ggsketch_files/figure-html/fill-one-1.png)

The available styles are `"hachure"`, `"cross_hatch"`, `"zigzag"`,
`"zigzag_line"`, `"scribble"`, `"dots"`, `"dashed"`, `"stipple"`,
`"pencil_shade"`, and `"solid"` — plus a painted `"watercolor"` wash.

## Composing like any ggplot2 layer

Sketch geoms respect facets, scales, and coords:

``` r

ggplot(mtcars, aes(wt, mpg)) +
  geom_sketch_point(size = 2.5, colour = "#34495E", seed = 9) +
  geom_sketch_smooth(method = "lm", formula = y ~ x, seed = 10) +
  facet_wrap(~am, labeller = label_both) +
  theme_sketch()
```

![](ggsketch_files/figure-html/compose-1.png)

## Annotations and a dark theme

``` r

ggplot(mtcars, aes(wt, mpg)) +
  geom_sketch_point(colour = "#E8E6DF", seed = 1L) +
  annotate_sketch("rect", xmin = 3, xmax = 4, ymin = 15, ymax = 22,
                  fill = NA, colour = "#FFD166", seed = 2L) +
  theme_sketch(dark = TRUE)
```

![](ggsketch_files/figure-html/annotate-1.png)

## Convert an existing ggplot with `sketchify()`

Already have a finished ggplot2 figure?
[`sketchify()`](https://orijitghosh.github.io/ggsketch/reference/sketchify.md)
clones its layers without mutating the original plot and converts
standard geoms, theme, and coordinates in one call:

``` r

p_plain <- ggplot(mtcars, aes(wt, mpg, colour = factor(cyl))) +
  geom_point(size = 2.5) +
  geom_smooth(method = "lm", formula = y ~ x, se = TRUE) +
  labs(title = "Converted with sketchify()", colour = "Cyl")

sketchify(p_plain, seed = 42L)
```

![](ggsketch_files/figure-html/sketchify-demo-1.png)

Layers the sketch geoms can’t draw stay as they are: horizontal bars,
boxplots and error bars (`orientation = "y"`),
[`geom_map()`](https://ggplot2.tidyverse.org/reference/geom_map.html)
and third-party geoms. Pass `warn_unsupported = TRUE` to list them.
Theme tweaks carry over, so
`theme_minimal() + theme(legend.position = "none")` still hides the
legend.

## Mappable `aes(fill_style = )`

`fill_style` can also be mapped to a discrete variable with
[`scale_fill_style_discrete()`](https://orijitghosh.github.io/ggsketch/reference/scale_fill_style_discrete.md)
— useful for monochrome print or colourblind-safe figures where texture
carries the grouping:

``` r

cats <- data.frame(group = c("Alpha", "Bravo", "Charlie", "Delta"),
                   score = c(34, 51, 28, 45))
ggplot(cats, aes(group, score, fill_style = group)) +
  geom_sketch_col(fill = "#3a3a3a", colour = "#111111", seed = 7L) +
  scale_fill_style_discrete(name = "Pattern") +
  theme_sketch()
```

![](ggsketch_files/figure-html/fill-style-mapped-1.png)

## Comic bubbles and box connectors

Add hand-drawn speech, thought, or shout bubbles with
[`annotate_sketch_bubble()`](https://orijitghosh.github.io/ggsketch/reference/annotate_sketch_bubble.md)
and connect labelled nodes cleanly with
[`geom_sketch_connector()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_connector.md):

``` r

ggplot() +
  geom_sketch_connector(
    data = data.frame(x = 1.8, y = 2, xend = 4.2, yend = 2, label = "feeds into"),
    aes(x = x, y = y, xend = xend, yend = yend, label = label),
    from_label = "Raw Data", to_label = "Model Idea?",
    route = "curved", arrow_head = "triangle_open", seed = 10L
  ) +
  annotate_sketch_bubble(
    x = 1.8, y = 2, label = "Raw Data", kind = "speech",
    xend = 1.2, yend = 1.2, fill = "#fdf7e3", seed = 1L
  ) +
  annotate_sketch_bubble(
    x = 4.2, y = 2, label = "Model Idea?", kind = "thought",
    xend = 4.8, yend = 1.2, fill = "#eef5fb", seed = 2L
  ) +
  coord_cartesian(xlim = c(0.5, 5.5), ylim = c(0.9, 2.8)) +
  theme_sketch(paper = "dotted")
```

![](ggsketch_files/figure-html/diagram-demo-1.png)

## Stroke-by-stroke animation

To animate a figure drawing itself stroke by stroke (outlines first,
fills second, keeping paper grounds intact), call
`animate_sketch(p, type = "draw_strokes")` (requires `magick` and
`gifski`), or slice raw Layer-1 stroke lists directly with
[`reveal_strokes()`](https://orijitghosh.github.io/ggsketch/reference/reveal_strokes.md):

``` r

strokes <- roughen_polyline(c(0, 1, 2), c(0, 1, 0), seed = 1L)
length(reveal_strokes(strokes, 0.5))
#> [1] 2
```

## Beyond the basics

ggsketch covers far more than bars and lines: distribution geoms
(violin, ridgeline, beeswarm, boxplot), part-to-whole charts (pie,
waffle, treemap), streamgraphs, calendar heatmaps, hand-drawn icons, an
engraving / tonal-shading family, and a content-aware annotation toolkit
(arrows, callouts, sticky notes, brackets, hull marks). The drawing look
extends too — pencil / ink / brush / charcoal **media**, **watercolour**
fills, textured **paper** grounds, hand-drawn **coords**, and an opt-in
**tremor** that makes long strokes drift and tire. Bars, points, lines,
areas, boxplots, labels and maps also come in interactive versions for
ggiraph, with tooltips and hover highlighting. The gallery shows every
geom; the other articles cover fill styles, theming, and the shared
sketch controls in depth.

## Where the look comes from

`ggsketch` is built in three layers: pure geometry (numbers → numbers),
grid grobs that roughen in device-inch space inside `makeContent()`, and
ggproto geoms. The algorithms are reimplemented in original R from the
published descriptions of the rough.js algorithms and the hachure
approach of Wood et al.; no rough.js source is included. See
`inst/NOTICE`.
