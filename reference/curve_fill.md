# Flatten a closed Bezier boundary to a polygon, then fill

For area/ribbon/density geoms: converts a curved boundary (list of
Bezier control-point sets) into a polygon approximation, then applies
`sketch_fill`.

## Usage

``` r
curve_fill(bezier_list, tol = 0.001, rdp_eps = 1e-04, ...)
```

## Arguments

- bezier_list:

  List of 4-element lists, each with `P0`, `P1`, `P2`, `P3` (each a
  length-2 c(x,y) vector in inch space). The list describes a closed
  path.

- tol:

  Flatness tolerance for flattening. Default 1e-3.

- rdp_eps:

  RDP epsilon. Default 1e-4.

- ...:

  Passed to `sketch_fill`.

## Value

List of fill-line segments (same structure as `sketch_fill`).

## See also

Other sketch-core:
[`arrowhead()`](https://orijitghosh.github.io/ggsketch/reference/arrowhead.md),
[`bubble_outline()`](https://orijitghosh.github.io/ggsketch/reference/bubble_outline.md),
[`connector_path()`](https://orijitghosh.github.io/ggsketch/reference/connector_path.md),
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
