# Create a sketchy filled-band grob (hole-aware region)

Draws one filled region made of several rings (outer pieces and holes) -
the building block for filled contour / 2-D density bands. The whole
region is filled with a single hole-aware scan-line (so holes stay
empty), and every ring is stroked with a roughened outline. A `"solid"`
fill paints the rings with an even-odd rule.

## Usage

``` r
sketch_band_grob(
  rings,
  roughness = 0.7,
  bowing = 0.5,
  n_passes = 2L,
  seed = NULL,
  fill_style = "solid",
  hachure_angle = 45,
  hachure_gap = 0.05,
  fill_weight = 0.5,
  fill_roughness = NULL,
  fill_seed = NULL,
  fill_col = NA,
  outline_gp = gpar(),
  name = NULL,
  vp = NULL
)
```

## Arguments

- rings:

  A list of rings, each a list with npc \[0,1\] `x` and `y` vertex
  vectors. The even-odd arrangement of outer pieces and holes is
  honoured.

- roughness, bowing, n_passes, seed:

  Sketch parameters for the outlines.

- fill_style:

  `"solid"` (default), `"hachure"`, `"cross_hatch"`, or `"watercolor"`
  (hole-aware translucent washes).

- hachure_angle, hachure_gap, fill_weight:

  Fill parameters (`hachure_gap` in device inches; `NULL` picks 15% of
  the region's smaller drawn extent, clamped to \[0.04, 0.15\] inches).

- fill_roughness:

  Roughness of the fill strokes. `NULL` (default) ties it to the outline
  as `roughness * 0.5`.

- fill_seed:

  Seed for the fill (hatching or washes). `NULL` (default) derives it
  from `seed`; set an integer to vary the fill pattern without moving
  the outline.

- fill_col:

  Fill colour (`NA` leaves the region empty).

- outline_gp:

  `gpar()` for the roughened ring outlines.

- name, vp:

  Passed to [`grid::gTree()`](https://rdrr.io/r/grid/grid.grob.html).

## Value

A `SketchBandGrob` grob subclass.

## See also

Other grob-layer:
[`sketch_arrow_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_arrow_grob.md),
[`sketch_bubble_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_bubble_grob.md),
[`sketch_callout_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_callout_grob.md),
[`sketch_connector_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_connector_grob.md),
[`sketch_dotplot_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_dotplot_grob.md),
[`sketch_ellipse_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_ellipse_grob.md),
[`sketch_engrave_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_engrave_grob.md),
[`sketch_note_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_note_grob.md),
[`sketch_path_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_path_grob.md),
[`sketch_polygon_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_polygon_grob.md),
[`sketch_repel_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_repel_grob.md),
[`sketch_spray_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_spray_grob.md),
[`sketch_stroke_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_stroke_grob.md),
[`sketch_tape_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_tape_grob.md),
[`sketch_wedge_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_wedge_grob.md)
