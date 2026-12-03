# Roughen a polyline (multiple connected segments)

Converts a multi-vertex polyline into `n_passes` roughened stroke paths.
Each path is a matrix with columns `x` and `y` (inch coordinates). Uses
a seeded local RNG so the user's `.Random.seed` is never mutated
(T-CORE-06).

## Usage

``` r
roughen_polyline(
  x,
  y,
  roughness = 1,
  bowing = 1,
  n_passes = 2L,
  seed = NULL,
  tremor = getOption("ggsketch.tremor")
)
```

## Arguments

- x, y:

  Numeric vectors of polyline vertices in inch space. Must have the same
  length \>= 2.

- roughness:

  Non-negative roughness radius (inches at scale). Default 1.

- bowing:

  Non-negative bowing multiplier. Default 1.

- n_passes:

  Positive integer number of stroke passes (default 2).

- seed:

  Integer seed for reproducibility (ADR-0004).

- tremor:

  Drift and fatigue to add to every pass, a
  [`sketch_tremor()`](https://orijitghosh.github.io/ggsketch/reference/sketch_tremor.md),
  or `NULL` for none. Defaults to `getOption("ggsketch.tremor")`, which
  is unset.

## Value

A list of `n_passes` matrices (columns `x`, `y`), one per pass.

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
