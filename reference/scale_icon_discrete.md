# Scales for the `icon` aesthetic

Map a discrete variable to icons (see
[`sketch_icons()`](https://orijitghosh.github.io/ggsketch/reference/sketch_icons.md))
with `aes(icon = )` in
[`geom_sketch_icon()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_icon.md)
or
[`geom_sketch_waffle()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_waffle.md).
`scale_icon_discrete()` is used automatically: when every value of the
variable is an icon name, such as `"car"` or `"bike"`, it draws those
icons; otherwise it hands icons out in turn. Pass `icons` to choose
them, or use `scale_icon_manual()` to pair each value with an icon, and
`scale_icon_identity()` to draw the values as icon names without a
legend.

## Usage

``` r
scale_icon_discrete(..., icons = NULL)

scale_icon_manual(..., values, breaks = ggplot2::waiver(), na.value = NA)

scale_icon_identity(..., guide = "none")

scale_icon_continuous(...)
```

## Arguments

- ...:

  Passed to
  [`ggplot2::discrete_scale()`](https://ggplot2.tidyverse.org/reference/discrete_scale.html)
  (e.g. `name`, `labels`, `guide`).

- icons:

  Icons to hand out, in order, each one of
  [`sketch_icons()`](https://orijitghosh.github.io/ggsketch/reference/sketch_icons.md).
  `NULL` (default) draws values that are icon names as themselves, and
  otherwise starts with icons that are easy to tell apart.

- values:

  Icons for `scale_icon_manual()`: a character vector of icon names,
  named by the values they draw or matched to `breaks` in order.

- breaks, na.value:

  See
  [`ggplot2::scale_discrete_manual()`](https://ggplot2.tidyverse.org/reference/scale_manual.html).

- guide:

  As for
  [`ggplot2::scale_discrete_identity()`](https://ggplot2.tidyverse.org/reference/scale_identity.html):
  `"none"` (default) draws no legend; `"legend"` draws one.

## Value

A `ggplot2` scale object.

## See also

Other sketch-icons:
[`icon_from_svg_path()`](https://orijitghosh.github.io/ggsketch/reference/icon_from_svg_path.md),
[`register_sketch_icon()`](https://orijitghosh.github.io/ggsketch/reference/register_sketch_icon.md),
[`sketch_icons()`](https://orijitghosh.github.io/ggsketch/reference/sketch_icons.md),
[`unregister_sketch_icon()`](https://orijitghosh.github.io/ggsketch/reference/unregister_sketch_icon.md)

## Examples

``` r
library(ggplot2)
pets <- data.frame(
  x = 1:4, y = c(3, 1, 4, 2),
  kind = c("cat", "dog", "fish", "bird")
)
ggplot(pets, aes(x, y, icon = kind)) +
  geom_sketch_icon(size = 10, seed = 1L) +
  scale_icon_discrete(icons = c("heart", "star", "drop", "leaf")) +
  theme_sketch()


ggplot(pets, aes(x, y, icon = kind, colour = kind)) +
  geom_sketch_icon(size = 10, seed = 1L) +
  scale_icon_manual(values = c(cat = "face", dog = "hand",
                               fish = "boat", bird = "plane")) +
  theme_sketch()
```
