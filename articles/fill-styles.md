# Fill styles in depth

Every filled geom
([`geom_sketch_col()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_col.md),
[`geom_sketch_rect()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_rect.md),
[`geom_sketch_tile()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_rect.md),
[`geom_sketch_polygon()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_polygon.md),
[`geom_sketch_ribbon()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_ribbon.md),
[`geom_sketch_area()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_ribbon.md),
[`geom_sketch_density()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_density.md),
and the boxplot box) takes a `fill_style` — either as a constant
parameter or mapped as a discrete aesthetic via `aes(fill_style = )` and
[`scale_fill_style_discrete()`](https://orijitghosh.github.io/ggsketch/reference/scale_fill_style_discrete.md).
Under the hood, all of them are produced by a single Active-Edge-Table
scan-line filler
([`hachure_fill()`](https://orijitghosh.github.io/ggsketch/reference/hachure_fill.md)
and friends) that works on arbitrary — including concave — polygons.

## The ten stroked styles

``` r

styles <- c("hachure", "cross_hatch", "zigzag", "zigzag_line", "scribble",
            "dots", "dashed", "stipple", "pencil_shade", "solid")

bars <- do.call(rbind, lapply(styles, function(s) {
  data.frame(style = s, x = c("A", "B", "C"), y = c(4, 6, 3))
}))
bars$style <- factor(bars$style, levels = styles)

# Draw a small panel per style by faceting and re-drawing each with its style.
# (fill_style is a layer parameter, so we build one layer per facet.)
plots <- lapply(styles, function(s) {
  ggplot(subset(bars, style == s), aes(x, y)) +
    geom_sketch_col(fill = "#E8A87C", fill_style = s, seed = 4L) +
    labs(subtitle = s, x = NULL, y = NULL) +
    theme_sketch(base_size = 9)
})

# Show them individually:
for (p in plots) print(p)
```

![](fill-styles_files/figure-html/all-styles-1.png)![](fill-styles_files/figure-html/all-styles-2.png)![](fill-styles_files/figure-html/all-styles-3.png)![](fill-styles_files/figure-html/all-styles-4.png)![](fill-styles_files/figure-html/all-styles-5.png)![](fill-styles_files/figure-html/all-styles-6.png)![](fill-styles_files/figure-html/all-styles-7.png)![](fill-styles_files/figure-html/all-styles-8.png)![](fill-styles_files/figure-html/all-styles-9.png)![](fill-styles_files/figure-html/all-styles-10.png)

| Style | Look | Notes |
|----|----|----|
| `hachure` | Parallel diagonal strokes | The default; classic pencil shading. |
| `cross_hatch` | Hachure at `angle` **and** `angle + 90°` | Denser, “darker” shading. |
| `zigzag` | Hachure lines joined by diagonal connectors | A continuous scribble feel. |
| `zigzag_line` | Just the connectors, as one path | Lighter than `zigzag`. |
| `scribble` | One continuous winding stroke that overshoots the edge | Like scribbling to fill a shape. |
| `dots` | Tiny rough circles sampled along the lines | Regular dotted texture. |
| `dashed` | Hachure broken into dashes | Airy, sketchy texture. |
| `stipple` | Tiny rough dots scattered with blue-noise spacing | Denser than `dots`, engraving-like. |
| `pencil_shade` | Overlapping side-of-pencil strokes | Soft graphite tone. |
| `solid` | One flat swatch under the roughened outline | A plain fill that keeps the hand-drawn edge. |

## Mapping `fill_style` as an aesthetic

Instead of building one layer per pattern, map any discrete variable
directly to `aes(fill_style = )`.
[`scale_fill_style_discrete()`](https://orijitghosh.github.io/ggsketch/reference/scale_fill_style_discrete.md)
assigns visually distinct hatched styles automatically and draws each
pattern inside its legend key:

``` r

df_map <- data.frame(
  group = factor(c("Alpha", "Bravo", "Charlie", "Delta", "Echo"),
                 levels = c("Alpha", "Bravo", "Charlie", "Delta", "Echo")),
  value = c(35, 51, 28, 45, 39)
)
ggplot(df_map, aes(group, value, fill_style = group)) +
  geom_sketch_col(fill = "#3a3a3a", colour = "#111111", seed = 7L) +
  scale_fill_style_discrete(name = "Pattern") +
  theme_sketch()
```

![](fill-styles_files/figure-html/mapped-fill-style-1.png)

Use
[`scale_fill_style_manual()`](https://orijitghosh.github.io/ggsketch/reference/scale_fill_style_discrete.md)
to pair specific levels with specific styles (including `"watercolor"`),
or
[`scale_fill_style_identity()`](https://orijitghosh.github.io/ggsketch/reference/scale_fill_style_discrete.md)
when the data column already holds style names from
[`sketch_fill_styles()`](https://orijitghosh.github.io/ggsketch/reference/sketch_fill_styles.md).

## Watercolour washes

`fill_style = "watercolor"` is a different beast: instead of scan-line
strokes it lays down several translucent, slightly bled and scaled
copies of the shape, plus fine granulation specks — a painted wash
rather than a drawn hatch. It honours holes (so it works on
[`geom_sketch_contour_filled()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_contour_filled.md)
bands,
[`geom_sketch_sf()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_sf.md)
polygons, icons, and pie / donut slices), scales with the layer’s
`alpha`, and applies to every polygon-, ribbon-, ellipse-, wedge-, and
band-filled geom.

``` r

ang  <- seq(0, 2 * pi, length.out = 9)[-9]
hex  <- data.frame(x = cos(ang), y = sin(ang))
ggplot(hex, aes(x, y)) +
  geom_sketch_polygon(fill = "#2E86C1", fill_style = "watercolor", seed = 1L) +
  coord_equal() +
  labs(title = "fill_style = \"watercolor\"") +
  theme_sketch()
```

![](fill-styles_files/figure-html/watercolor-1.png)

Because it is a wash, the hachure-tuning parameters below
(`hachure_angle`, `hachure_gap`, `fill_weight`) do not apply to it.

## Tuning the hachure

A handful of parameters control the texture.

### `hachure_angle`

The angle (degrees) of the fill lines:

``` r

df <- data.frame(x = c("A", "B", "C"), y = c(4, 6, 3))
for (a in c(0, 45, 90, 135)) {
  print(
    ggplot(df, aes(x, y)) +
      geom_sketch_col(fill = "seagreen", hachure_angle = a, seed = 1L) +
      labs(subtitle = paste("hachure_angle =", a), x = NULL) +
      theme_sketch(base_size = 9)
  )
}
```

![](fill-styles_files/figure-html/angle-1.png)![](fill-styles_files/figure-html/angle-2.png)![](fill-styles_files/figure-html/angle-3.png)![](fill-styles_files/figure-html/angle-4.png)

### `hachure_gap`

Spacing between fill lines, in device inches — smaller means denser
shading. Left at `NULL` (the default), each shape gets 15% of its
smaller drawn side, clamped to 0.04–0.15 inches. Pie and donut slices,
circles and ellipses take the same default, but an explicit number there
is relative: a fraction of the panel’s smaller side for slices, of the
diameter for circles and ellipses.

``` r

for (g in c(0.05, 0.1, 0.2)) {
  print(
    ggplot(df, aes(x, y)) +
      geom_sketch_col(fill = "#5DADE2", hachure_gap = g, seed = 1L) +
      labs(subtitle = paste("hachure_gap =", g), x = NULL) +
      theme_sketch(base_size = 9)
  )
}
```

![](fill-styles_files/figure-html/gap-1.png)![](fill-styles_files/figure-html/gap-2.png)![](fill-styles_files/figure-html/gap-3.png)

A fill’s strokes multiply as the gap shrinks (dots and dashes with its
square), so each fill is capped at 20,000 strokes. A fill that would
draw more, from a very small `hachure_gap`, a poster-sized device or
thousands of hatched shapes, has all its gaps widened by one factor so
it thins evenly, and ggsketch warns. Change the cap for the session:

``` r

options(ggsketch.max_strokes = 1e5)   # allow denser fills
options(ggsketch.max_strokes = Inf)   # draw every stroke, however long it takes
```

### `fill_weight`

The stroke weight of the fill lines:

``` r

for (w in c(0.3, 0.8, 1.6)) {
  print(
    ggplot(df, aes(x, y)) +
      geom_sketch_col(fill = "#AF7AC5", fill_weight = w, seed = 1L) +
      labs(subtitle = paste("fill_weight =", w), x = NULL) +
      theme_sketch(base_size = 9)
  )
}
```

![](fill-styles_files/figure-html/weight-1.png)![](fill-styles_files/figure-html/weight-2.png)![](fill-styles_files/figure-html/weight-3.png)

### `fill_roughness` and `fill_seed`

The fill has its own roughness and seed. Left at `NULL`,
`fill_roughness` is half the outline’s `roughness` and `fill_seed`
follows `seed`. Set them to scribble the fill under a clean edge, or to
reshuffle the fill without moving the outline. Every filled geom takes
them, pies included:

``` r

slices <- data.frame(part = c("Sketch", "Ink", "Wash"), amount = c(5, 3, 2))
for (fr in c(0, 1)) {
  print(
    ggplot(slices, aes(amount = amount, fill = part)) +
      geom_sketch_pie(fill_style = "hachure", roughness = 0.3,
                      fill_roughness = fr, seed = 1L) +
      scale_fill_sketch() +
      coord_fixed() +
      labs(subtitle = paste("fill_roughness =", fr)) +
      theme_void(base_size = 9)
  )
}
```

![](fill-styles_files/figure-html/fill-rough-1.png)![](fill-styles_files/figure-html/fill-rough-2.png)

## Fills follow the shape

Because the filler is a true scan-line algorithm, the texture conforms
to any polygon outline, not just rectangles:

``` r

ang  <- seq(0, 2 * pi, length.out = 9)[-9]
hex  <- data.frame(x = cos(ang), y = sin(ang))
ggplot(hex, aes(x, y)) +
  geom_sketch_polygon(fill = "#E74C3C", fill_style = "cross_hatch",
                      hachure_angle = 30, seed = 1L) +
  coord_equal() +
  labs(title = "Cross-hatch on a hexagon") +
  theme_sketch()
```

![](fill-styles_files/figure-html/shapes-1.png)

``` r

td <- expand.grid(x = 1:5, y = 1:3)
td$z <- td$x
ggplot(td, aes(x, y, fill = z)) +
  geom_sketch_tile(fill_style = "dots", seed = 1L) +
  scale_fill_viridis_c() +
  labs(title = "Dotted tiles") +
  theme_sketch()
```

![](fill-styles_files/figure-html/tile-styles-1.png)

Filled point shapes (15-25) take every style except `"watercolor"`, at
sizes big enough to show the texture:

``` r

ggplot(mtcars, aes(wt, mpg, fill = factor(cyl))) +
  geom_sketch_point(shape = 24, size = 9, fill_style = "cross_hatch",
                    seed = 1L) +
  scale_fill_brewer("cylinders", palette = "Dark2") +
  labs(title = "Cross-hatched triangles") +
  theme_sketch()
```

![](fill-styles_files/figure-html/point-styles-1.png)

## Working directly with the filler

The fill geometry comes from pure Layer-1 functions you can call
yourself — useful for testing or custom grobs.
[`sketch_fill()`](https://orijitghosh.github.io/ggsketch/reference/sketch_fill.md)
dispatches to the styles and returns a list of line segments:

``` r

square_x <- c(0, 1, 1, 0)
square_y <- c(0, 0, 1, 1)
segs <- sketch_fill(square_x, square_y, fill_style = "hachure",
                    hachure_gap = 0.15, seed = 1L)
length(segs)      # number of fill segments
#> [1] 9
head(segs[[1]])   # each segment is a matrix of x/y points
#>              x            y
#> [1,] 0.8461772 0.0005054495
#> [2,] 0.9435210 0.0911208737
#> [3,] 1.0023154 0.1442933603
```
