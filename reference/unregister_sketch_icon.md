# Remove custom icons

Unregisters custom icons previously added with
[`register_sketch_icon()`](https://orijitghosh.github.io/ggsketch/reference/register_sketch_icon.md).
Built-in icons cannot be removed.

## Usage

``` r
unregister_sketch_icon(name = NULL)
```

## Arguments

- name:

  Character vector of custom icon names to remove, or `NULL` (default)
  to remove all custom icons.

## Value

Invisibly, a character vector of the removed icon names.

## See also

Other sketch-icons:
[`icon_from_svg_path()`](https://orijitghosh.github.io/ggsketch/reference/icon_from_svg_path.md),
[`register_sketch_icon()`](https://orijitghosh.github.io/ggsketch/reference/register_sketch_icon.md),
[`scale_icon_discrete()`](https://orijitghosh.github.io/ggsketch/reference/scale_icon_discrete.md),
[`sketch_icons()`](https://orijitghosh.github.io/ggsketch/reference/sketch_icons.md)

## Examples

``` r
register_sketch_icon(
  "diamond_icon",
  fill = data.frame(x = c(0, 1, 0, -1), y = c(1, 0, -1, 0))
)
"diamond_icon" %in% sketch_icons()
#> [1] TRUE
unregister_sketch_icon("diamond_icon")
"diamond_icon" %in% sketch_icons()
#> [1] FALSE
```
