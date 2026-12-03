# Create a sketchy auto-anchored box connector grob

Routes a hand-drawn connector between source box `(x, y)` and target box
`(xend, yend)` in device inches inside `makeContent()`, anchoring
cleanly to box borders (sized explicitly via
`from_width`/`from_height`/`to_width`/ `to_height` or auto-measured from
`from_label`/`to_label` + `2 * padding`). Supports all four
[`connector_path()`](https://orijitghosh.github.io/ggsketch/reference/connector_path.md)
routing styles, all
[`sketch_media()`](https://orijitghosh.github.io/ggsketch/reference/sketch_media.md)
drawing media, all
[`sketch_arrowheads()`](https://orijitghosh.github.io/ggsketch/reference/sketch_arrowheads.md)
head styles at either or both ends, and an optional rounded pill label
centred at the exact arc-length midpoint.

## Usage

``` r
sketch_connector_grob(
  x,
  y,
  xend,
  yend,
  label = NULL,
  from_width = 0,
  from_height = 0,
  to_width = 0,
  to_height = 0,
  from_label = NULL,
  to_label = NULL,
  padding = 0.06,
  route = c("orthogonal", "elbow", "curved", "straight"),
  port_from = "auto",
  port_to = "auto",
  curvature = 0.25,
  arrow_head = "triangle_open",
  ends = c("last", "first", "both", "none"),
  arrow_length = NULL,
  arrow_angle = 25,
  medium = "pen",
  roughness = 0.8,
  bowing = 0.6,
  n_passes = 2L,
  seed = NULL,
  gp = gpar(),
  label_gp = gpar(),
  box_label_gp = NULL,
  label_bg = "white",
  name = NULL,
  vp = NULL
)
```

## Arguments

- x, y:

  Source box centre in npc \[0,1\] (scalars).

- xend, yend:

  Target box centre in npc \[0,1\] (scalars).

- label:

  Optional edge label drawn in a rounded pill at the path's arc-length
  midpoint.

- from_width, from_height, to_width, to_height:

  Explicit source/target box dimensions in **device inches** (not data
  units). Default `0` (a point anchor unless `from_label`/`to_label` is
  provided).

- from_label, to_label:

  Optional source/target label strings; when an explicit dimension is
  `0`, the corresponding box extent is measured from the text (using
  `box_label_gp`, or `label_gp` if `NULL`) plus `2 * padding`.

- padding:

  Box padding in inches when measuring `from_label`/`to_label`. Default
  `0.06` (matching
  [`sketch_callout_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_callout_grob.md)).

- route:

  Connector routing: `"orthogonal"` (default), `"elbow"`, `"curved"`, or
  `"straight"`.

- port_from, port_to:

  Box ports: `"auto"` (default), `"top"`, `"bottom"`, `"left"`, or
  `"right"`.

- curvature:

  Signed bow magnitude for `route = "curved"`. Default `0.25`.

- arrow_head:

  Arrowhead style, one of
  [`sketch_arrowheads()`](https://orijitghosh.github.io/ggsketch/reference/sketch_arrowheads.md).
  Default `"triangle_open"`.

- ends:

  Which end(s) receive an arrowhead: `"last"` (default), `"first"`,
  `"both"`, or `"none"`.

- arrow_length:

  Arrowhead length in inches; `NULL` adapts to shaft length.

- arrow_angle:

  Half-angle of the arrowhead in degrees. Default `25`.

- medium:

  Drawing medium for the shaft, one of
  [`sketch_media()`](https://orijitghosh.github.io/ggsketch/reference/sketch_media.md).
  Default `"pen"`.

- roughness, bowing, n_passes, seed:

  Sketch parameters.

- gp:

  [`grid::gpar()`](https://rdrr.io/r/grid/gpar.html) for the connector
  shaft and arrowheads.

- label_gp:

  [`grid::gpar()`](https://rdrr.io/r/grid/gpar.html) for the midpoint
  pill label (and fallback for measuring `from_label`/`to_label` when
  `box_label_gp` is `NULL`).

- box_label_gp:

  Optional [`grid::gpar()`](https://rdrr.io/r/grid/gpar.html) used when
  auto-measuring `from_label`/`to_label` boxes; `NULL` (default) falls
  back to `label_gp`.

- label_bg:

  Background fill colour of the midpoint label pill. Default `"white"`;
  pass `NA` for a transparent pill.

- name, vp:

  Passed to [`grid::gTree()`](https://rdrr.io/r/grid/grid.grob.html).

## Value

A `SketchConnectorGrob` grob subclass.

## See also

Other grob-layer:
[`sketch_arrow_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_arrow_grob.md),
[`sketch_band_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_band_grob.md),
[`sketch_bubble_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_bubble_grob.md),
[`sketch_callout_grob()`](https://orijitghosh.github.io/ggsketch/reference/sketch_callout_grob.md),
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
