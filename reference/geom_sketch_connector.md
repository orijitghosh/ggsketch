# Sketchy auto-anchored box connectors (Excalidraw-style flowchart edges)

Draws hand-drawn connectors between boxes centred at `(x, y)` and
`(xend, yend)` with exact border anchoring, Excalidraw-style routing
(`"orthogonal"`, `"elbow"`, `"curved"`, `"straight"`), arrowheads at
either or both ends, optional drawing media (`"pen"`, `"marker"`,
`"chalk"`, ...), and an optional rounded pill `label` centred at the
connector's exact arc-length midpoint.

## Usage

``` r
GeomSketchConnector

geom_sketch_connector(
  mapping = NULL,
  data = NULL,
  stat = "identity",
  position = "identity",
  ...,
  from_width = 0,
  from_height = 0,
  to_width = 0,
  to_height = 0,
  from_label = NULL,
  to_label = NULL,
  padding = 0.06,
  box_size = 3.88,
  route = "orthogonal",
  port_from = "auto",
  port_to = "auto",
  curvature = 0.25,
  arrow_head = "triangle_open",
  ends = c("last", "first", "both", "none"),
  arrow_length = NULL,
  arrow_angle = 25,
  medium = NULL,
  roughness = 0.8,
  bowing = 0.6,
  n_passes = 2L,
  seed = NULL,
  family = NULL,
  label_bg = NULL,
  na.rm = FALSE,
  show.legend = FALSE,
  inherit.aes = TRUE
)
```

## Arguments

- mapping:

  Aesthetic mappings created by
  [`ggplot2::aes()`](https://ggplot2.tidyverse.org/reference/aes.html).
  Requires `x`, `y`, `xend`, and `yend`; optionally map `label`
  (midpoint pill text), `fill` (midpoint pill background), or `medium`.

- data:

  Data with one row per connector.

- stat:

  Statistical transformation. Default `"identity"`.

- position:

  Position adjustment. Default `"identity"`.

- ...:

  Other arguments passed on to the layer.

- from_width, from_height, to_width, to_height:

  Explicit source/target box dimensions in **device inches** (not data
  units). Default `0` (a point anchor unless `from_label`/`to_label` is
  provided). Recycled across rows.

- from_label, to_label:

  Optional source/target box label strings used to auto-measure box
  widths/heights (measured at `box_size` plus `2 * padding`) when
  explicit extents are `0`.

- padding:

  Box padding in inches used with `from_label`/`to_label`. Default
  `0.06` (matching
  [`geom_sketch_callout()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_callout.md)).

- box_size:

  Font size (in ggplot2 mm units) used when auto-measuring
  `from_label`/`to_label` anchor boxes. Default `3.88` matches
  [`geom_sketch_callout()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_callout.md)
  while keeping the connector's own midpoint pill label at the `size`
  aesthetic default (`3.2`).

- route:

  Connector routing: `"orthogonal"` (default), `"elbow"`, `"curved"`, or
  `"straight"`.

- port_from, port_to:

  Departure and arrival box ports: `"auto"` (default), `"top"`,
  `"bottom"`, `"left"`, or `"right"`.

- curvature:

  Signed bow magnitude for `route = "curved"`. Default `0.25`.

- arrow_head:

  Arrowhead style, one of
  [`sketch_arrowheads()`](https://orijitghosh.github.io/ggsketch/reference/sketch_arrowheads.md).
  Default `"triangle_open"`.

- ends:

  Which end(s) carry an arrowhead: `"last"` (default), `"first"`,
  `"both"`, or `"none"`.

- arrow_length:

  Arrowhead length in inches; `NULL` adapts to shaft length.

- arrow_angle:

  Half-angle of the arrowhead in degrees. Default `25`.

- medium:

  Drawing medium for the shaft: one of
  [`sketch_media()`](https://orijitghosh.github.io/ggsketch/reference/sketch_media.md).
  `NULL` (default) uses `"pen"`, or honours a mapped `aes(medium = )`.

- roughness:

  Non-negative roughness (0 = clean). Default `0.8`.

- bowing:

  Non-negative bowing multiplier. Default `0.6`.

- n_passes:

  Number of stroke passes. Default `2L`.

- seed:

  Integer seed. `NULL` uses `getOption("ggsketch.seed", 1L)`.

- family:

  Font family for midpoint labels. Defaults to the same family as
  [`theme_sketch()`](https://orijitghosh.github.io/ggsketch/reference/theme_sketch.md)
  (`getOption("ggsketch.base_family", "")`).

- label_bg:

  Optional override for the midpoint label pill background colour;
  `NULL` (default) uses the `fill` aesthetic (`"white"` by default).

- na.rm:

  Remove missing values silently? Default `FALSE`.

- show.legend:

  Logical; include in legend? Default `FALSE`.

- inherit.aes:

  Inherit aesthetics from the plot? Default `TRUE`.

## Value

A `ggplot2` layer object.

## Details

Pairs naturally with
[`geom_sketch_callout()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_callout.md),
[`geom_sketch_note()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_note.md),
and
[`geom_sketch_bubble()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_bubble.md)
for hand-drawn flowcharts and architecture diagrams. For one-off edges,
[`annotate_sketch_connector()`](https://orijitghosh.github.io/ggsketch/reference/annotate_sketch_connector.md)
is the easiest entry point.

## See also

Other sketch-geoms:
[`GeomSketchAbline`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_abline.md),
[`GeomSketchArrow`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_arrow.md),
[`GeomSketchBoxplot`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_boxplot.md),
[`GeomSketchBracket`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_bracket.md),
[`GeomSketchBubble`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_bubble.md),
[`GeomSketchCallout`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_callout.md),
[`GeomSketchChicklet`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_chicklet.md),
[`GeomSketchCol`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_col.md),
[`GeomSketchContourFilled`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_contour_filled.md),
[`GeomSketchCurve`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_curve.md),
[`GeomSketchDensity`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_density.md),
[`GeomSketchDotplot`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_dotplot.md),
[`GeomSketchDumbbell`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_dumbbell.md),
[`GeomSketchEdge`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_edge.md),
[`GeomSketchEllipse`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_circle.md),
[`GeomSketchEngrave`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_engrave.md),
[`GeomSketchGantt`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_gantt.md),
[`GeomSketchHex`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_hex.md),
[`GeomSketchIcon`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_icon.md),
[`GeomSketchLine`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_line.md),
[`GeomSketchLinerange`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_linerange.md),
[`GeomSketchLollipop`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_lollipop.md),
[`GeomSketchMarkCircle`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_mark_circle.md),
[`GeomSketchMarkHull`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_mark_hull.md),
[`GeomSketchNote`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_note.md),
[`GeomSketchPath`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_path.md),
[`GeomSketchPoint`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_point.md),
[`GeomSketchPolygon`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_polygon.md),
[`GeomSketchRect`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_rect.md),
[`GeomSketchRibbon`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_ribbon.md),
[`GeomSketchRug`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_rug.md),
[`GeomSketchSegment`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_segment.md),
[`GeomSketchSfPolygon`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_sf.md),
[`GeomSketchSlope`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_slope.md),
[`GeomSketchSmooth`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_smooth.md),
[`GeomSketchSpoke`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_spoke.md),
[`GeomSketchTextRepel`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_text_repel.md),
[`GeomSketchViolin`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_violin.md),
[`StatSketchBeeswarm`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_beeswarm.md),
[`StatSketchCalendar`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_calendar.md),
[`StatSketchDensityRidges`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_ridgeline.md),
[`StatSketchFunnel`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_funnel.md),
[`StatSketchPie`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_pie.md),
[`StatSketchPyramid`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_pyramid.md),
[`StatSketchRadar`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_radar.md),
[`StatSketchStream`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_streamgraph.md),
[`StatSketchTreemap`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_treemap.md),
[`StatSketchWaffle`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_waffle.md),
[`StatSketchWaterfall`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_waterfall.md),
[`annotate_sketch()`](https://orijitghosh.github.io/ggsketch/reference/annotate_sketch.md),
[`annotate_sketch_arrow()`](https://orijitghosh.github.io/ggsketch/reference/annotate_sketch_arrow.md),
[`annotate_sketch_bubble()`](https://orijitghosh.github.io/ggsketch/reference/annotate_sketch_bubble.md),
[`annotate_sketch_callout()`](https://orijitghosh.github.io/ggsketch/reference/annotate_sketch_callout.md),
[`annotate_sketch_connector()`](https://orijitghosh.github.io/ggsketch/reference/annotate_sketch_connector.md),
[`annotate_sketch_highlight()`](https://orijitghosh.github.io/ggsketch/reference/annotate_sketch_highlight.md),
[`annotate_sketch_note()`](https://orijitghosh.github.io/ggsketch/reference/annotate_sketch_note.md),
[`geom_sketch_alluvial()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_alluvial.md),
[`geom_sketch_arc_diagram()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_arc_diagram.md),
[`geom_sketch_bin2d()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_bin2d.md),
[`geom_sketch_bump()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_bump.md),
[`geom_sketch_chord()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_chord.md),
[`geom_sketch_contour()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_contour.md),
[`geom_sketch_count()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_count.md),
[`geom_sketch_dendrogram()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_dendrogram.md),
[`geom_sketch_density2d()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_density2d.md),
[`geom_sketch_ecdf()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_ecdf.md),
[`geom_sketch_function()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_function.md),
[`geom_sketch_histogram()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_histogram.md),
[`geom_sketch_jitter()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_jitter.md),
[`geom_sketch_marimekko()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_marimekko.md),
[`geom_sketch_mosaic()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_mosaic.md),
[`geom_sketch_parallel()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_parallel.md),
[`geom_sketch_point_interactive()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_point_interactive.md),
[`geom_sketch_qq()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_qq.md),
[`geom_sketch_quantile()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_quantile.md),
[`geom_sketch_rose()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_rose.md),
[`geom_sketch_sunburst()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_sunburst.md),
[`geom_sketch_text()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_text.md),
[`sketch_graph()`](https://orijitghosh.github.io/ggsketch/reference/sketch_graph.md)

## Examples

``` r
library(ggplot2)
nodes <- data.frame(x = c(1, 3), y = c(1, 2), label = c("Input", "Model"))
edges <- data.frame(x = 1, y = 1, xend = 3, yend = 2, label = "fit")
ggplot() +
  geom_sketch_connector(
    aes(x, y, xend = xend, yend = yend, label = label),
    data = edges, from_label = "Input", to_label = "Model",
    route = "orthogonal", seed = 1L
  ) +
  geom_sketch_callout(aes(x, y, label = label), data = nodes, seed = 2L) +
  xlim(0, 4) + ylim(0, 3) +
  theme_sketch()
```
