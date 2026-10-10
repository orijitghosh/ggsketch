# A hand-drawn coordinate system for sf maps

The sf companion to
[`coord_sketch()`](https://orijitghosh.github.io/ggsketch/reference/coord_sketch.md):
a drop-in replacement for
[`ggplot2::coord_sf()`](https://ggplot2.tidyverse.org/reference/ggsf.html)
that draws the graticule (the lines of longitude and latitude) and the
axis ticks hand-drawn, under any theme. It projects and lays out the map
exactly as
[`coord_sf()`](https://ggplot2.tidyverse.org/reference/ggsf.html) does
and only swaps how those lines are drawn.

## Usage

``` r
coord_sketch_sf(
  ...,
  roughness = 0.5,
  bowing = 0.5,
  n_passes = 2L,
  seed = NULL,
  rough_grid = TRUE,
  rough_ticks = TRUE
)
```

## Arguments

- ...:

  Arguments passed on to
  [`ggplot2::coord_sf()`](https://ggplot2.tidyverse.org/reference/ggsf.html),
  such as `crs`, `xlim`, `ylim`, `expand`, `datum`, `label_graticule`,
  `label_axes`, `default` and `clip`.

- roughness, bowing, n_passes:

  Sketch parameters for the graticule and ticks. Gentle defaults suited
  to gridlines (`0.5`, `0.5`, `2`).

- seed:

  Integer seed for reproducible wobble. `NULL` uses
  `getOption("ggsketch.seed", 1L)`.

- rough_grid, rough_ticks:

  Roughen the graticule / axis ticks under any theme? Both default
  `TRUE`. With `FALSE`, they are drawn as the theme draws its grid lines
  and ticks: hand-drawn when those are
  [`element_sketch_line()`](https://orijitghosh.github.io/ggsketch/reference/element_sketch_line.md)s,
  crisp otherwise.

## Value

A `ggproto` Coord object to add to a plot.

## Details

[`geom_sketch_sf()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_sf.md)
adds one of these by default, with `rough_grid` and `rough_ticks` off:
the graticule is then drawn hand-drawn only when the theme's major grid
lines are
[`element_sketch_line()`](https://orijitghosh.github.io/ggsketch/reference/element_sketch_line.md)s,
as under `theme_sketch(rough_frame = TRUE)`, and crisp otherwise, as
with [`coord_sf()`](https://ggplot2.tidyverse.org/reference/ggsf.html).
A [`coord_sf()`](https://ggplot2.tidyverse.org/reference/ggsf.html)
added to the plot replaces it, and draws a crisp graticule under any
theme; add `coord_sketch_sf()` instead to pick a projection and keep the
graticule hand-drawn.

## See also

Other sketch-theme:
[`CoordSketch`](https://orijitghosh.github.io/ggsketch/reference/coord_sketch.md),
[`CoordSketchPolar`](https://orijitghosh.github.io/ggsketch/reference/coord_sketch_polar.md),
[`element_sketch_line()`](https://orijitghosh.github.io/ggsketch/reference/element_sketch_line.md),
[`ggsketch_check_fonts()`](https://orijitghosh.github.io/ggsketch/reference/ggsketch_check_fonts.md),
[`ggsketch_save()`](https://orijitghosh.github.io/ggsketch/reference/ggsketch_save.md),
[`register_sketch_font()`](https://orijitghosh.github.io/ggsketch/reference/register_sketch_font.md),
[`scale_pressure_continuous()`](https://orijitghosh.github.io/ggsketch/reference/scale_pressure_continuous.md),
[`scale_roughness_continuous()`](https://orijitghosh.github.io/ggsketch/reference/scale_roughness_continuous.md),
[`scale_sketch`](https://orijitghosh.github.io/ggsketch/reference/scale_sketch.md),
[`scale_tone_continuous()`](https://orijitghosh.github.io/ggsketch/reference/scale_tone_continuous.md),
[`sketch_font()`](https://orijitghosh.github.io/ggsketch/reference/sketch_font.md),
[`sketch_palette()`](https://orijitghosh.github.io/ggsketch/reference/sketch_palette.md),
[`theme_sketch()`](https://orijitghosh.github.io/ggsketch/reference/theme_sketch.md)

## Examples

``` r
library(ggplot2)
nc <- sf::st_read(system.file("shape/nc.shp", package = "sf"), quiet = TRUE)
ggplot(nc) +
  geom_sketch_sf(fill = "grey85", seed = 1L) +
  coord_sketch_sf(crs = 32119, seed = 1L)


# Under theme_sketch(rough_frame = TRUE) geom_sketch_sf()'s own coord
# draws the graticule hand-drawn too.
ggplot(nc) +
  geom_sketch_sf(fill = "grey85", seed = 1L) +
  theme_sketch(rough_frame = TRUE)
```
