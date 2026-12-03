# Convert an existing ggplot2 plot into a hand-drawn sketch

`sketchify()` takes any existing
[`ggplot2::ggplot()`](https://ggplot2.tidyverse.org/reference/ggplot.html)
object and converts its layers, coordinate system, and theme into
hand-drawn `ggsketch` equivalents in a single call. The original plot
object is never modified.

## Usage

``` r
sketchify(
  plot,
  roughness = 1,
  bowing = 1,
  n_passes = 2L,
  seed = NULL,
  fill_style = NULL,
  hachure_angle = 45,
  hachure_gap = NULL,
  fill_weight = 0.5,
  medium = NULL,
  theme = TRUE,
  rough_frame = FALSE,
  paper = "none",
  style = NULL,
  coord = TRUE,
  warn_unsupported = FALSE
)
```

## Arguments

- plot:

  A
  [`ggplot2::ggplot()`](https://ggplot2.tidyverse.org/reference/ggplot.html)
  object to convert.

- roughness:

  Non-negative numeric roughness passed to converted layers (default
  `1`; `0` draws straight lines).

- bowing:

  Non-negative numeric line bowing passed to converted layers (default
  `1`).

- n_passes:

  Positive integer number of ink passes (default `2L`).

- seed:

  Optional integer seed for reproducible wobble. `NULL` uses
  `getOption("ggsketch.seed", 1L)`. Multi-layer plots receive staggered
  per-layer seeds derived from `seed` so layers do not share identical
  wobble.

- fill_style:

  Optional fill pattern override for filled layers, one of `"hachure"`,
  `"cross_hatch"`, `"zigzag"`, `"zigzag_line"`, `"scribble"`, `"dots"`,
  `"dashed"`, `"stipple"`, `"pencil_shade"`, `"solid"`, or
  `"watercolor"`. `NULL` (default) preserves each target sketch geom's
  own default fill style; supplying a character string overrides the
  fill style on filled layers where `fill_style` is not already mapped.

- hachure_angle:

  Angle of hachure fill lines in degrees (default `45`).

- hachure_gap:

  Optional spacing between hachure lines; `NULL` (default) chooses an
  automatic gap.

- fill_weight:

  Stroke weight multiplier for fill patterns (default `0.5`).

- medium:

  Optional drawing medium from
  [`sketch_media()`](https://orijitghosh.github.io/ggsketch/reference/sketch_media.md)
  (e.g. `"pencil"`, `"chalk"`, `"brush"`, `"marker"`) applied to layers
  that support drawing media. `NULL` (default) keeps each geom's default
  `"pen"`.

- theme:

  Logical. If `TRUE` (default) and `style` is `NULL`, apply
  [`theme_sketch()`](https://orijitghosh.github.io/ggsketch/reference/theme_sketch.md)
  with `rough_frame`, `paper`, and `seed`. Ignored when `style` is
  supplied.

- rough_frame:

  Logical. If `TRUE`, draw gridlines, panel border, axis ticks, and
  facet strips hand-drawn via `theme_sketch(rough_frame = TRUE)` or
  `sketch_style(..., rough_frame = TRUE)`. Default `FALSE`.

- paper:

  Paper ground from
  [`sketch_papers()`](https://orijitghosh.github.io/ggsketch/reference/sketch_papers.md)
  (default `"none"`), passed to
  [`theme_sketch()`](https://orijitghosh.github.io/ggsketch/reference/theme_sketch.md)
  when `theme = TRUE` and `style = NULL`.

- style:

  Optional style preset from
  [`sketch_styles()`](https://orijitghosh.github.io/ggsketch/reference/sketch_styles.md)
  (e.g. `"chalkboard"`, `"notebook"`, `"blueprint"`, `"field_notes"`,
  `"graphite"`, `"whiteboard"`). Applied with `palette = FALSE` so any
  existing colour or fill scales on `plot` are preserved.

- coord:

  Logical. If `TRUE` (default), convert plain Cartesian, polar, and `sf`
  coordinate systems to
  [`coord_sketch()`](https://orijitghosh.github.io/ggsketch/reference/coord_sketch.md),
  [`coord_sketch_polar()`](https://orijitghosh.github.io/ggsketch/reference/coord_sketch_polar.md),
  and
  [`coord_sketch_sf()`](https://orijitghosh.github.io/ggsketch/reference/coord_sketch_sf.md)
  respectively. Fixed-ratio, flipped, transformed, radial, and
  already-sketch coordinate systems are left unchanged.

- warn_unsupported:

  Logical. If `TRUE`, emit an informational message for each layer whose
  geom has no `ggsketch` counterpart, is horizontally oriented, or drops
  unsupported source parameters. Default `FALSE`.

## Value

A new
[`ggplot2::ggplot()`](https://ggplot2.tidyverse.org/reference/ggplot.html)
object with sketch layers, coordinate system, and theme applied.

## Details

All standard `ggplot2` geoms with a `ggsketch` counterpart (bars,
columns, histograms, tiles, rectangles, points, lines, steps, paths,
segments, curves, spokes, rugs, densities, areas, ribbons, polygons,
filled contours, hex bins, boxplots, violins, dotplots, smooths,
errorbars, crossbars, lineranges, pointranges, reference lines, `sf`
maps, and text/labels) as well as interactive ggiraph layers
(`geom_*_interactive()`) are converted automatically. Layers that
already use a `ggsketch` geom are left unchanged, so calling
`sketchify()` twice is idempotent. Unknown or third-party geoms pass
through untouched. Horizontal layers (`orientation = "y"`, such as
`geom_bar(aes(y = class))`, `geom_boxplot(aes(hwy, class))` or
horizontal error bars and point ranges) also stay as they are, because
the sketch geoms draw vertically only.

The theme is replaced by
[`theme_sketch()`](https://orijitghosh.github.io/ggsketch/reference/theme_sketch.md)
(or the `style` preset). Tweaks added with
[`ggplot2::theme()`](https://ggplot2.tidyverse.org/reference/theme.html)
alone are re-applied on top. When the plot uses a complete theme such as
[`ggplot2::theme_minimal()`](https://ggplot2.tidyverse.org/reference/ggtheme.html),
only its base font size and its layout settings carry over: legend
position, direction and justification, title and caption position,
aspect ratio, hidden titles or axis labels, and the angle and
justification of axis labels.

## See also

Other sketch-style:
[`sketch_style()`](https://orijitghosh.github.io/ggsketch/reference/sketch_style.md),
[`sketch_styles()`](https://orijitghosh.github.io/ggsketch/reference/sketch_styles.md)

## Examples

``` r
library(ggplot2)

p <- ggplot(mtcars, aes(wt, mpg, colour = factor(cyl))) +
  geom_point(size = 2.5) +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE)

sketchify(p, seed = 1L)


# Combine with a style preset, rough frame, and pencil medium:
sketchify(p, style = "field_notes", medium = "pencil",
          rough_frame = TRUE, seed = 1L)
```
