# Add your own icon

Registers an icon drawn from your own coordinates, so that
[`geom_sketch_icon()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_icon.md),
the pictogram waffle
([`geom_sketch_waffle()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_waffle.md))
and the icon scales
([`scale_icon_discrete()`](https://orijitghosh.github.io/ggsketch/reference/scale_icon_discrete.md))
can draw it by name, as they draw the built-in ones. It lasts for the
session.

## Usage

``` r
register_sketch_icon(name, fill = NULL, line = NULL, fit = TRUE)
```

## Arguments

- name:

  The icon's name, a single string. It can't be the name of a built-in
  icon (see
  [`sketch_icons()`](https://orijitghosh.github.io/ggsketch/reference/sketch_icons.md));
  registering a name again replaces that icon.

- fill, line:

  The shapes to fill and the strokes to draw. Each is a list of shapes,
  every one a data frame or list with `x` and `y` (or a two-column
  matrix); or a single data frame with `x`, `y` and a `group` column
  that names each shape. A fill shape needs at least three points and is
  closed for you; a line needs at least two and is left open. Give at
  least one of them.

- fit:

  Centre and scale the icon to fill its box? Default `TRUE`.

## Value

Invisibly, `name`.

## Details

An icon is made of closed `fill` shapes and `line` strokes, both
roughened when drawn. The fill shapes are filled together under the
even-odd rule, so a shape inside another cuts a hole in it (a window in
a house, an eye in a face). Give coordinates with y pointing up. With
`fit = TRUE` they can be in any units: the icon is centred and scaled so
its longer side spans its box, as the built-in icons are. With
`fit = FALSE` they are used as they are, in a box from -1 to 1 on both
axes, so an icon can stay smaller than its box (as `"child"` does).

## See also

Other sketch-icons:
[`icon_from_svg_path()`](https://orijitghosh.github.io/ggsketch/reference/icon_from_svg_path.md),
[`scale_icon_discrete()`](https://orijitghosh.github.io/ggsketch/reference/scale_icon_discrete.md),
[`sketch_icons()`](https://orijitghosh.github.io/ggsketch/reference/sketch_icons.md),
[`unregister_sketch_icon()`](https://orijitghosh.github.io/ggsketch/reference/unregister_sketch_icon.md)

## Examples

``` r
library(ggplot2)
# A kite with a tail
register_sketch_icon(
  "kite",
  fill = data.frame(x = c(0, 0.6, 0, -0.6), y = c(1, 0.2, -0.6, 0.2)),
  line = data.frame(x = c(0, 0.15, -0.15, 0), y = c(-0.6, -0.8, -1, -1.2))
)
ggplot(data.frame(x = 1:3, y = 1), aes(x, y)) +
  geom_sketch_icon(icon = "kite", size = 12, seed = 1L) +
  theme_sketch()
```
