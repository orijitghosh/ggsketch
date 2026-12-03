# Build a comic speech, thought, or shout bubble outline

Pure-geometry generator for three classic comic/Excalidraw bubble shapes
centred at `(cx, cy)` with nominal width `w` and height `h`:

## Usage

``` r
bubble_outline(
  cx,
  cy,
  w,
  h,
  tail_x = NA_real_,
  tail_y = NA_real_,
  kind = c("speech", "thought", "shout"),
  corner_radius = 0.35,
  tail_width = 0.22,
  n_scallops = 14L,
  n_spikes = 14L
)
```

## Arguments

- cx, cy:

  Bubble centre coordinates (e.g. device inches).

- w, h:

  Nominal bubble width and height (finite positive scalars).

- tail_x, tail_y:

  Optional target coordinates for the speech tail or thought-circle
  trail. `NA_real_` (default) omits the tail/trail.

- kind:

  Bubble style: `"speech"` (default), `"thought"`, or `"shout"`. Note
  that `"shout"` has no tail or trail and ignores `tail_x`/`tail_y`.

- corner_radius:

  Corner rounding as a fraction of `min(w, h) / 2` in `[0, 1]`. Default
  `0.35`.

- tail_width:

  Speech tail base width as a fraction of `min(w, h)`. Default `0.22`.

- n_scallops:

  Number of cloud bumps for `kind = "thought"`. Default `14L`.

- n_spikes:

  Number of outer peaks for `kind = "shout"`. Default `14L`.

## Value

A list with two elements:

- `ring`: `list(x = numeric(), y = numeric())`, a closed polygon ring.

- `trail`: a list of thought-trail circles (`list(cx, cy, r)`), empty
  for `"speech"`, `"shout"`, or a `"thought"` bubble without an external
  tail.

## Details

- `"speech"`: a rounded rectangle; when finite `(tail_x, tail_y)` lies
  outside the box, a clean triangular speech tail pointing to
  `(tail_x, tail_y)` is spliced directly into the perimeter so the
  bubble is one continuous closed polygon.

- `"thought"`: a scalloped cloud of `n_scallops` smooth outward circular
  bumps around the rounded box, plus (when `(tail_x, tail_y)` lies
  outside the cloud) a `trail` of three shrinking thought circles
  heading from the cloud rim toward `(tail_x, tail_y)`.

- `"shout"`: an alternating outer/inner-radius comic starburst polygon
  with `n_spikes` outer peaks.

Deterministic and seed-safe (does not touch `.Random.seed`). No `grid`
or `ggplot2` dependency.

## See also

Other sketch-core:
[`arrowhead()`](https://orijitghosh.github.io/ggsketch/reference/arrowhead.md),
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
bubble_outline(0, 0, w = 2, h = 1, tail_x = -0.6, tail_y = -1.2,
               kind = "speech")
#> $ring
#> $ring$x
#>  [1] -0.1368629  0.8250000  0.8639412  0.9009297  0.9341107  0.9618205
#>  [7]  0.9826696  0.9956124  1.0000000  1.0000000  0.9956124  0.9826696
#> [13]  0.9618205  0.9341107  0.9009297  0.8639412  0.8250000 -0.8250000
#> [19] -0.8639412 -0.9009297 -0.9341107 -0.9618205 -0.9826696 -0.9956124
#> [25] -1.0000000 -1.0000000 -0.9956124 -0.9826696 -0.9618205 -0.9341107
#> [31] -0.9009297 -0.8639412 -0.8250000 -0.3631371 -0.6000000 -0.1368629
#> 
#> $ring$y
#>  [1] -0.5000000 -0.5000000 -0.4956124 -0.4826696 -0.4618205 -0.4341107
#>  [7] -0.4009297 -0.3639412 -0.3250000  0.3250000  0.3639412  0.4009297
#> [13]  0.4341107  0.4618205  0.4826696  0.4956124  0.5000000  0.5000000
#> [19]  0.4956124  0.4826696  0.4618205  0.4341107  0.4009297  0.3639412
#> [25]  0.3250000 -0.3250000 -0.3639412 -0.4009297 -0.4341107 -0.4618205
#> [31] -0.4826696 -0.4956124 -0.5000000 -0.5000000 -1.2000000 -0.5000000
#> 
#> 
#> $trail
#> list()
#> 
bubble_outline(0, 0, w = 2, h = 1, tail_x = 1.5, tail_y = -1.1,
               kind = "thought")
#> $ring
#> $ring$x
#>  [1]  0.82500000  0.89548171  0.96440286  1.02092339  1.05615363  1.06455250
#>  [7]  1.04479900  1.00000000  1.07630083  1.13499191  1.16684219  1.16684219
#> [13]  1.13499191  1.07630083  1.00000000  1.03907250  1.05257627  1.03838741
#> [19]  0.99873756  0.93986294  0.87102348  0.80304639  0.77318021  0.71600363
#> [25]  0.64050949  0.55857168  0.48307755  0.42590097  0.39603479  0.36616861
#> [31]  0.30899203  0.23349790  0.15156009  0.07606595  0.01888937 -0.01097681
#> [37] -0.04084298 -0.09801956 -0.17351370 -0.25545151 -0.33094564 -0.38812223
#> [43] -0.41798840 -0.44785458 -0.50503116 -0.58052530 -0.66246311 -0.73795724
#> [49] -0.79513382 -0.82500000 -0.89548171 -0.96440286 -1.02092339 -1.05615363
#> [55] -1.06455250 -1.04479900 -1.00000000 -1.07630083 -1.13499191 -1.16684219
#> [61] -1.16684219 -1.13499191 -1.07630083 -1.00000000 -1.03907250 -1.05257627
#> [67] -1.03838741 -0.99873756 -0.93986294 -0.87102348 -0.80304639 -0.77318021
#> [73] -0.71600363 -0.64050949 -0.55857168 -0.48307755 -0.42590097 -0.39603479
#> [79] -0.36616861 -0.30899203 -0.23349790 -0.15156009 -0.07606595 -0.01888937
#> [85]  0.01097681  0.04084298  0.09801956  0.17351370  0.25545151  0.33094564
#> [91]  0.38812223  0.41798840  0.44785458  0.50503116  0.58052530  0.66246311
#> [97]  0.73795724  0.79513382  0.82500000
#> 
#> $ring$y
#>  [1] -0.50000000 -0.51024458 -0.49228636 -0.44894986 -0.38705113 -0.31632573
#>  [7] -0.24789751 -0.19252899 -0.16266282 -0.10548623 -0.02999210  0.05194571
#> [13]  0.12743985  0.18461643  0.21448260  0.27235574  0.34086565  0.40923696
#> [19]  0.46671609  0.50426259  0.51597107  0.50000000  0.57630083  0.63499191
#> [25]  0.66684219  0.66684219  0.63499191  0.57630083  0.50000000  0.57630083
#> [31]  0.63499191  0.66684219  0.66684219  0.63499191  0.57630083  0.50000000
#> [37]  0.57630083  0.63499191  0.66684219  0.66684219  0.63499191  0.57630083
#> [43]  0.50000000  0.57630083  0.63499191  0.66684219  0.66684219  0.63499191
#> [49]  0.57630083  0.50000000  0.51024458  0.49228636  0.44894986  0.38705113
#> [55]  0.31632573  0.24789751  0.19252899  0.16266282  0.10548623  0.02999210
#> [61] -0.05194571 -0.12743985 -0.18461643 -0.21448260 -0.27235574 -0.34086565
#> [67] -0.40923696 -0.46671609 -0.50426259 -0.51597107 -0.50000000 -0.57630083
#> [73] -0.63499191 -0.66684219 -0.66684219 -0.63499191 -0.57630083 -0.50000000
#> [79] -0.57630083 -0.63499191 -0.66684219 -0.66684219 -0.63499191 -0.57630083
#> [85] -0.50000000 -0.57630083 -0.63499191 -0.66684219 -0.66684219 -0.63499191
#> [91] -0.57630083 -0.50000000 -0.57630083 -0.63499191 -0.66684219 -0.66684219
#> [97] -0.63499191 -0.57630083 -0.50000000
#> 
#> 
#> $trail
#> $trail[[1]]
#> $trail[[1]]$cx
#> [1] 0.9684535
#> 
#> $trail[[1]]$cy
#> [1] -0.7101992
#> 
#> $trail[[1]]$r
#> [1] 0.13
#> 
#> 
#> $trail[[2]]
#> $trail[[2]]$cx
#> [1] 1.202334
#> 
#> $trail[[2]]$cy
#> [1] -0.8817116
#> 
#> $trail[[2]]$r
#> [1] 0.0884
#> 
#> 
#> $trail[[3]]
#> $trail[[3]]$cx
#> [1] 1.414953
#> 
#> $trail[[3]]$cy
#> [1] -1.037632
#> 
#> $trail[[3]]$r
#> [1] 0.0546
#> 
#> 
#> 
bubble_outline(0, 0, w = 2, h = 1, kind = "shout", n_spikes = 12L)
#> $ring
#> $ring$x
#>  [1]  1.180000e+00  7.920592e-01  1.021910e+00  5.798276e-01  5.900000e-01
#>  [6]  2.122316e-01  7.225416e-17 -2.122316e-01 -5.900000e-01 -5.798276e-01
#> [11] -1.021910e+00 -7.920592e-01 -1.180000e+00 -7.920592e-01 -1.021910e+00
#> [16] -5.798276e-01 -5.900000e-01 -2.122316e-01 -2.167625e-16  2.122316e-01
#> [21]  5.900000e-01  5.798276e-01  1.021910e+00  7.920592e-01  1.180000e+00
#> 
#> $ring$y
#>  [1]  0.000000e+00  1.061158e-01  2.950000e-01  2.899138e-01  5.109550e-01
#>  [6]  3.960296e-01  5.900000e-01  3.960296e-01  5.109550e-01  2.899138e-01
#> [11]  2.950000e-01  1.061158e-01  7.225416e-17 -1.061158e-01 -2.950000e-01
#> [16] -2.899138e-01 -5.109550e-01 -3.960296e-01 -5.900000e-01 -3.960296e-01
#> [21] -5.109550e-01 -2.899138e-01 -2.950000e-01 -1.061158e-01  0.000000e+00
#> 
#> 
#> $trail
#> list()
#> 
```
