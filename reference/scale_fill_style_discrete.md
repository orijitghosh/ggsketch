# Scales for the `fill_style` aesthetic

Map a discrete variable to sketch fill textures (see
[`sketch_fill_styles()`](https://orijitghosh.github.io/ggsketch/reference/sketch_fill_styles.md))
with `aes(fill_style = )` on filled sketch geoms.
`scale_fill_style_discrete()` is picked up automatically by ggplot2:
when every non-missing value of the mapped variable is already a fill
style name (such as `"hachure"`, `"dots"`, or `"cross_hatch"`), it draws
those styles directly; otherwise it assigns distinct styles in order
from `setdiff(sketch_fill_styles(), "watercolor")` (or from `styles`),
recycling with a warning if there are more levels than styles.
`"watercolor"` is excluded from the automatic discrete palette because
not all geoms (such as
[`geom_sketch_point()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_point.md))
support watercolour washes; select it explicitly via
`scale_fill_style_manual()`, `scale_fill_style_identity()`, or
`scale_fill_style_discrete(styles = )`.

## Usage

``` r
scale_fill_style_discrete(..., styles = NULL)

scale_fill_style_manual(
  ...,
  values,
  breaks = ggplot2::waiver(),
  na.value = "hachure"
)

scale_fill_style_identity(..., guide = "none")

scale_fill_style_continuous(...)
```

## Arguments

- ...:

  Passed to
  [`ggplot2::discrete_scale()`](https://ggplot2.tidyverse.org/reference/discrete_scale.html)
  (e.g. `name`, `labels`, `guide`).

- styles:

  Optional character vector of fill styles (each one of
  [`sketch_fill_styles()`](https://orijitghosh.github.io/ggsketch/reference/sketch_fill_styles.md))
  to hand out in order. `NULL` (default) uses mapped values directly
  when every level is a valid style name, and otherwise assigns from
  [`sketch_fill_styles()`](https://orijitghosh.github.io/ggsketch/reference/sketch_fill_styles.md)
  excluding `"watercolor"`.

- values:

  Fill styles for `scale_fill_style_manual()`: a character vector of
  fill style names, named by the levels they represent or matched to
  `breaks` in order.

- breaks, na.value:

  See
  [`ggplot2::scale_discrete_manual()`](https://ggplot2.tidyverse.org/reference/scale_manual.html).

- guide:

  As for
  [`ggplot2::scale_discrete_identity()`](https://ggplot2.tidyverse.org/reference/scale_identity.html):
  `"none"` (default) draws no legend; `"legend"` draws one.

## Value

A `ggplot2` scale object.

## Details

Use `scale_fill_style_manual()` to pair specific levels with specific
fill styles, and `scale_fill_style_identity()` to use fill style names
directly without a legend.

## See also

Other sketch-scales:
[`sketch_fill_styles()`](https://orijitghosh.github.io/ggsketch/reference/sketch_fill_styles.md)

## Examples

``` r
library(ggplot2)
df <- data.frame(
  x = c("A", "B", "C"),
  y = c(3, 5, 4)
)
ggplot(df, aes(x, y, fill = x, fill_style = x)) +
  geom_sketch_col(seed = 1L) +
  scale_fill_style_manual(
    values = c(A = "hachure", B = "cross_hatch", C = "dots")
  ) +
  theme_sketch()
```
