# Parse an SVG path string into icon shapes

Converts an SVG `<path d="...">` string into `fill` (closed) and `line`
(open) coordinate lists suitable for
[`register_sketch_icon()`](https://orijitghosh.github.io/ggsketch/reference/register_sketch_icon.md).
Supports absolute and relative moveto (`M`/`m`), lineto (`L`/`l`,
`H`/`h`, `V`/`v`), cubic Bezier (`C`/`c`, `S`/`s`), quadratic Bezier
(`Q`/`q`, `T`/`t`), and closepath (`Z`/`z`) commands. SVG's y-down
coordinate system is flipped to R's y-up (`-y`).

## Usage

``` r
icon_from_svg_path(d, samples = 12L)
```

## Arguments

- d:

  A single character string containing an SVG path `d` attribute.

- samples:

  Positive integer giving the number of line segments used to
  approximate each Bezier curve segment. Default `12L`.

## Value

A list with components `fill` (a list of data frames with `x` and `y`
columns for each closed subpath) and `line` (a list of data frames with
`x` and `y` columns for each open subpath), ready to pass to
`register_sketch_icon(name, fill = res$fill, line = res$line)`.

## See also

Other sketch-icons:
[`register_sketch_icon()`](https://orijitghosh.github.io/ggsketch/reference/register_sketch_icon.md),
[`scale_icon_discrete()`](https://orijitghosh.github.io/ggsketch/reference/scale_icon_discrete.md),
[`sketch_icons()`](https://orijitghosh.github.io/ggsketch/reference/sketch_icons.md),
[`unregister_sketch_icon()`](https://orijitghosh.github.io/ggsketch/reference/unregister_sketch_icon.md)

## Examples

``` r
star <- icon_from_svg_path(
  "M 0 -10 L 3 -3 L 10 -3 L 4 2 L 6 10 L 0 5 L -6 10 L -4 2 L -10 -3 L -3 -3 Z"
)
register_sketch_icon("svg_star", fill = star$fill, line = star$line)
unregister_sketch_icon("svg_star")
```
