# Route a diagram connector between two box borders

Computes exact departure and arrival anchors on the borders of source
box `(x0, y0, w0, h0)` and target box `(x1, y1, w1, h1)` and routes a
clean Excalidraw-style polyline between them (`"orthogonal"`, `"elbow"`,
`"curved"`, or `"straight"`), together with the exact arc-length
midpoint for edge labels. Pure geometry; no `grid` or `ggplot2`
dependency.

## Usage

``` r
connector_path(
  x0,
  y0,
  w0 = 0,
  h0 = 0,
  x1,
  y1,
  w1 = 0,
  h1 = 0,
  route = c("orthogonal", "elbow", "curved", "straight"),
  port_from = c("auto", "top", "bottom", "left", "right"),
  port_to = c("auto", "top", "bottom", "left", "right"),
  curvature = 0.25
)
```

## Arguments

- x0, y0:

  Source box centre coordinates.

- w0, h0:

  Source box width and height (default `0`, a point anchor).

- x1, y1:

  Target box centre coordinates.

- w1, h1:

  Target box width and height (default `0`, a point anchor).

- route:

  Routing style: `"orthogonal"` (default, 2-bend Z- or U-route leaving
  and entering ports perpendicularly), `"elbow"` (1-bend L-route),
  `"curved"` (24-point quadratic Bezier bowed by `curvature`), or
  `"straight"`.

- port_from, port_to:

  Departure and arrival box sides: `"auto"` (default, picks horizontal
  `"left"`/`"right"` when `|dx| >= |dy|` and vertical `"top"`/`"bottom"`
  otherwise; for `route = "elbow"`, `"auto"` picks a perpendicular
  arrival/departure pair so the L-route enters the target face cleanly,
  and runs straight between the facing sides when the source centre lies
  within the target's width or height), `"top"`, `"bottom"`, `"left"`,
  or `"right"`.

- curvature:

  Signed bow magnitude for `route = "curved"`. Default `0.25`.

## Value

A list with:

- `x`, `y`: numeric vectors of routed path vertices.

- `mid_x`, `mid_y`: exact arc-length midpoint along the path.

- `from`, `to`: length-2 numeric vectors `c(ax0, ay0)` and
  `c(ax1, ay1)`.

## See also

Other sketch-core:
[`arrowhead()`](https://orijitghosh.github.io/ggsketch/reference/arrowhead.md),
[`bubble_outline()`](https://orijitghosh.github.io/ggsketch/reference/bubble_outline.md),
[`curve_fill()`](https://orijitghosh.github.io/ggsketch/reference/curve_fill.md),
[`engrave_fill()`](https://orijitghosh.github.io/ggsketch/reference/engrave_fill.md),
[`engrave_ladder()`](https://orijitghosh.github.io/ggsketch/reference/engrave_ladder.md),
[`hachure_fill()`](https://orijitghosh.github.io/ggsketch/reference/hachure_fill.md),
[`hachure_fill_multi()`](https://orijitghosh.github.io/ggsketch/reference/hachure_fill_multi.md),
[`leader_path()`](https://orijitghosh.github.io/ggsketch/reference/leader_path.md),
[`repel_layout()`](https://orijitghosh.github.io/ggsketch/reference/repel_layout.md),
[`reveal_strokes()`](https://orijitghosh.github.io/ggsketch/reference/reveal_strokes.md),
[`rough_arc()`](https://orijitghosh.github.io/ggsketch/reference/rough_arc.md),
[`rough_bezier()`](https://orijitghosh.github.io/ggsketch/reference/rough_bezier.md),
[`rough_ellipse()`](https://orijitghosh.github.io/ggsketch/reference/rough_ellipse.md),
[`roughen_polyline()`](https://orijitghosh.github.io/ggsketch/reference/roughen_polyline.md),
[`sketch_arrowheads()`](https://orijitghosh.github.io/ggsketch/reference/sketch_arrowheads.md),
[`sketch_fill()`](https://orijitghosh.github.io/ggsketch/reference/sketch_fill.md),
[`sketch_fill_multi()`](https://orijitghosh.github.io/ggsketch/reference/sketch_fill_multi.md),
[`spray_scatter()`](https://orijitghosh.github.io/ggsketch/reference/spray_scatter.md),
[`stroke_profile()`](https://orijitghosh.github.io/ggsketch/reference/stroke_profile.md),
[`stroke_ribbon()`](https://orijitghosh.github.io/ggsketch/reference/stroke_ribbon.md),
[`treemap_layout()`](https://orijitghosh.github.io/ggsketch/reference/treemap_layout.md),
[`wash_bleed()`](https://orijitghosh.github.io/ggsketch/reference/wash_bleed.md),
[`watercolor_wash()`](https://orijitghosh.github.io/ggsketch/reference/watercolor_wash.md),
[`watercolor_wash_multi()`](https://orijitghosh.github.io/ggsketch/reference/watercolor_wash_multi.md)

## Examples

``` r
connector_path(0, 0, w0 = 1, h0 = 0.5, x1 = 3, y1 = 1.5, w1 = 1, h1 = 0.5,
               route = "orthogonal")
#> $x
#> [1] 0.5 1.5 1.5 2.5
#> 
#> $y
#> [1] 0.0 0.0 1.5 1.5
#> 
#> $mid_x
#> [1] 1.5
#> 
#> $mid_y
#> [1] 0.75
#> 
#> $from
#> [1] 0.5 0.0
#> 
#> $to
#> [1] 2.5 1.5
#> 
#> $from_dir
#> [1] -1  0
#> 
#> $to_dir
#> [1] 1 0
#> 
```
