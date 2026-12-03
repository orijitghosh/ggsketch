# Progressively reveal a list of sketch strokes by arc length

Truncates a list of 2-column stroke matrices (such as those returned by
[`roughen_polyline()`](https://orijitghosh.github.io/ggsketch/reference/roughen_polyline.md),
[`hachure_fill()`](https://orijitghosh.github.io/ggsketch/reference/hachure_fill.md),
or
[`sketch_fill()`](https://orijitghosh.github.io/ggsketch/reference/sketch_fill.md))
to the first fraction `t` of their combined arc length. Completed
strokes are kept intact and the frontier stroke is linearly interpolated
along its active segment so the pen tip advances smoothly with `t`.

## Usage

``` r
reveal_strokes(strokes, t)
```

## Arguments

- strokes:

  A list of 2-column numeric matrices (or 2-column numeric data frames)
  with `x` and `y` coordinates.

- t:

  Reveal fraction in `[0, 1]`. Values `<= 0` return an empty list;
  values `>= 1` return all strokes normalized to `c("x", "y")` matrices.

## Value

A list of 2-column numeric matrices with column names `c("x", "y")`.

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
strokes <- roughen_polyline(c(0, 1, 2), c(0, 1, 0), seed = 1L)
reveal_strokes(strokes, 0.5)
#> [[1]]
#>                 x           y
#>  [1,] -0.01208118 0.002597418
#>  [2,]  0.10504600 0.093487679
#>  [3,]  0.21350587 0.181953799
#>  [4,]  0.31377351 0.267744807
#>  [5,]  0.40632397 0.350609732
#>  [6,]  0.49163232 0.430297605
#>  [7,]  0.57017362 0.506557454
#>  [8,]  0.64242295 0.579138308
#>  [9,]  0.70885536 0.647789198
#> [10,]  0.76994593 0.712259152
#> [11,]  0.82616972 0.772297200
#> [12,]  0.87800180 0.827652371
#> [13,]  0.92591723 0.878073695
#> [14,]  0.97039107 0.923310200
#> [15,]  1.01189840 0.963110917
#> [16,]  1.11123606 0.860696074
#> [17,]  1.20403753 0.767540259
#> [18,]  1.29077974 0.682727622
#> [19,]  1.37193962 0.605342311
#> [20,]  1.44799408 0.534468476
#> [21,]  1.51942004 0.469190265
#> [22,]  1.58669445 0.408591828
#> [23,]  1.65029420 0.351757313
#> [24,]  1.71069624 0.297770869
#> [25,]  1.76837749 0.245716646
#> [26,]  1.82381486 0.194678792
#> [27,]  1.87748528 0.143741456
#> [28,]  1.92986567 0.091988787
#> [29,]  1.98143297 0.038504935
#> 
#> [[2]]
#>                x           y
#> [1,] -0.01208118 0.002597418
#> [2,] -0.01091274 0.003913435
#> 
```
