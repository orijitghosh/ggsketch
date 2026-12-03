# Create a sketchy comic bubble grob (speech, thought, or shout)

Draws a handwriting label inside a hand-drawn speech bubble (with
optional spliced triangular tail), thought cloud (with optional
shrinking trail of three thought circles), or comic starburst shout
bubble. The bubble sizes itself to `label` in device inches inside
`makeContent()`, adding extra radial padding for `"thought"` and
`"shout"` so text never collides with scallops or spikes.

## Usage

``` r
sketch_bubble_grob(
  x,
  y,
  label,
  xend = NA_real_,
  yend = NA_real_,
  kind = c("speech", "thought", "shout"),
  padding = 0.1,
  corner_radius = 0.35,
  tail_width = 0.22,
  fill_style = "solid",
  hachure_angle = 45,
  hachure_gap = NULL,
  fill_weight = 0.5,
  fill_roughness = NULL,
  fill_seed = NULL,
  roughness = 1,
  bowing = 0.7,
  n_passes = 2L,
  seed = NULL,
  text_gp = gpar(),
  box_gp = gpar(),
  name = NULL,
  vp = NULL
)
```

## Arguments

- x, y:

  Bubble centre in npc \[0,1\] (scalars).

- label:

  Label text; `"\n"` breaks lines.

- xend, yend:

  Optional target point in npc for the speech tail or thought trail.
  `NA_real_` (default) draws a bubble without a tail/trail.

- kind:

  Bubble style: `"speech"` (default), `"thought"`, or `"shout"`. Note
  that `"shout"` has no tail or trail and ignores `xend`/`yend`.

- padding:

  Box padding around the measured label, in inches. Default `0.10`.

- corner_radius:

  Corner rounding fraction of `min(w, h) / 2`. Default `0.35`.

- tail_width:

  Speech tail base width as a fraction of `min(w, h)`. Default `0.22`.

- fill_style:

  Fill texture: `"solid"` (default), `"watercolor"`, `"hachure"`,
  `"cross_hatch"`, or any other fill style supported by
  [`sketch_fill()`](https://orijitghosh.github.io/ggsketch/reference/sketch_fill.md).

- hachure_angle, hachure_gap, fill_weight, fill_roughness, fill_seed:

  Fill controls passed to
  [`sketch_fill()`](https://orijitghosh.github.io/ggsketch/reference/sketch_fill.md)
  /
  [`watercolor_wash()`](https://orijitghosh.github.io/ggsketch/reference/watercolor_wash.md).

- roughness, bowing, n_passes, seed:

  Sketch parameters for the outline.

- text_gp, box_gp:

  [`grid::gpar()`](https://rdrr.io/r/grid/gpar.html) objects for the
  label and bubble box (`box_gp$fill` sets the fill colour; `box_gp$col`
  sets the outline colour).

- name, vp:

  Passed to [`grid::gTree()`](https://rdrr.io/r/grid/grid.grob.html).

## Value

A `SketchBubbleGrob` grob subclass.

## See also

Other grob-layer:
[`sketch_arrow_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_arrow_grob.md),
[`sketch_band_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_band_grob.md),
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
