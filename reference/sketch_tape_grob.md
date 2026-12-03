# Create a sketchy tape-strip grob

Draws a strip of translucent tape with torn ends along the line from
`(x, y)` to `(xend, yend)`, the building block of
[`annotate_sketch_tape()`](https://orijitghosh.github.io/ggsketch/reference/annotate_sketch_note.md).

## Usage

``` r
sketch_tape_grob(
  x,
  y,
  xend,
  yend,
  width = 0.18,
  seed = NULL,
  gp = gpar(fill = "#E3D6AFB3"),
  name = NULL,
  vp = NULL
)
```

## Arguments

- x, y, xend, yend:

  The strip's ends in npc \[0,1\] (scalars).

- width:

  The strip's width in inches. Default 0.18.

- seed:

  Integer seed for the torn ends.

- gp:

  A `gpar()`; its `fill` colours the tape.

- name, vp:

  Passed to [`grid::gTree()`](https://rdrr.io/r/grid/grid.grob.html).

## Value

A `SketchTapeGrob` grob subclass.

## See also

Other grob-layer:
[`sketch_arrow_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_arrow_grob.md),
[`sketch_band_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_band_grob.md),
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
[`sketch_wedge_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_wedge_grob.md)
