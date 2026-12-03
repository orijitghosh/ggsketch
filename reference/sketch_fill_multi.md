# Dispatch fill-style for a multi-ring (hole-aware) region

The band counterpart of
[`sketch_fill()`](https://orijitghosh.github.io/ggsketch/reference/sketch_fill.md):
fills a region described by several rings (outer pieces and holes) with
one shared scan-line so holes are excluded. Supports every stroked fill
style (`"hachure"`, `"cross_hatch"`, `"zigzag"`, `"zigzag_line"`,
`"scribble"`, `"dots"`, `"dashed"`, `"stipple"`, and `"pencil_shade"`);
`"solid"` returns `NULL` (painted by an even-odd polygon fill in the
grob) and `"watercolor"` returns an empty list (painted by
[`watercolor_wash_multi()`](https://orijitghosh.github.io/ggsketch/reference/watercolor_wash_multi.md)
in the grob).

## Usage

``` r
sketch_fill_multi(
  rings,
  fill_style = "hachure",
  hachure_gap = 0.1,
  hachure_angle = 45,
  fill_weight = 1,
  roughness = 0.5,
  bowing = 0,
  seed = NULL
)
```

## Arguments

- rings:

  A list of rings (see
  [`hachure_fill_multi()`](https://orijitghosh.github.io/ggsketch/reference/hachure_fill_multi.md)).

- fill_style:

  Character: one of `"hachure"`, `"cross_hatch"`, `"zigzag"`,
  `"zigzag_line"`, `"dots"`, `"dashed"`, `"solid"`.

- hachure_gap:

  Gap between fill lines (inches). Default 0.1.

- hachure_angle:

  Base fill angle (degrees). Default 45.

- fill_weight:

  Thickness weight (passed to caller for gpar). Default 1.

- roughness, bowing:

  Sketch params for fill lines. Defaults 0.5, 0.

- seed:

  Integer seed.

## Value

List of fill-line segments, or `NULL` for `"solid"`.

## See also

Other sketch-core:
[`arrowhead()`](https://orijitghosh.github.io/ggsketch/reference/arrowhead.md),
[`bubble_outline()`](https://orijitghosh.github.io/ggsketch/reference/bubble_outline.md),
[`connector_path()`](https://orijitghosh.github.io/ggsketch/reference/connector_path.md),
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
[`spray_scatter()`](https://orijitghosh.github.io/ggsketch/reference/spray_scatter.md),
[`stroke_profile()`](https://orijitghosh.github.io/ggsketch/reference/stroke_profile.md),
[`stroke_ribbon()`](https://orijitghosh.github.io/ggsketch/reference/stroke_ribbon.md),
[`treemap_layout()`](https://orijitghosh.github.io/ggsketch/reference/treemap_layout.md),
[`wash_bleed()`](https://orijitghosh.github.io/ggsketch/reference/wash_bleed.md),
[`watercolor_wash()`](https://orijitghosh.github.io/ggsketch/reference/watercolor_wash.md),
[`watercolor_wash_multi()`](https://orijitghosh.github.io/ggsketch/reference/watercolor_wash_multi.md)
