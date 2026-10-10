# Theming & fonts

The sketchiness of the *marks* comes from the geoms.
[`theme_sketch()`](https://orijitghosh.github.io/ggsketch/reference/theme_sketch.md)
styles the surrounding frame — typography, gridlines, background — with
a muted palette to match.

## Light and dark presets

``` r

sales <- data.frame(product = c("Alpha", "Bravo", "Charlie", "Delta"),
                    units   = c(34, 51, 22, 47))

ggplot(sales, aes(product, units, fill = product)) +
  geom_sketch_col(seed = 1L, show.legend = FALSE) +
  scale_fill_brewer(palette = "Set2") +
  labs(title = "Light (paper) preset", x = NULL) +
  theme_sketch()
```

![](theming_files/figure-html/light-1.png)

``` r

ggplot(sales, aes(product, units, fill = product)) +
  geom_sketch_col(seed = 1L, show.legend = FALSE) +
  scale_fill_brewer(palette = "Set2") +
  labs(title = "Dark (chalkboard) preset", x = NULL) +
  theme_sketch(dark = TRUE)
```

![](theming_files/figure-html/dark-1.png)

With ggplot2 4.0 or later, any colour you don’t set or map follows the
theme’s ink, so the outlines above turn light on the dark ground by
themselves, just as ggplot2’s own geoms do.
`theme(geom = element_geom(ink = ))` restyles them the same way. On
ggplot2 3.5, give the geoms a light outline `colour` (e.g. `"grey85"`)
so the rough strokes read clearly.

## The sketch palette

[`scale_colour_sketch()`](https://orijitghosh.github.io/ggsketch/reference/scale_sketch.md)
/
[`scale_fill_sketch()`](https://orijitghosh.github.io/ggsketch/reference/scale_sketch.md)
apply a muted qualitative palette
([`sketch_palette()`](https://orijitghosh.github.io/ggsketch/reference/sketch_palette.md))
tuned for the hand-drawn look; the `*_sketch_c()` variants give a
continuous ink-on-paper gradient.

``` r

ggplot(mpg, aes(displ, hwy, colour = drv)) +
  geom_sketch_point(size = 2.5, seed = 1L) +
  scale_colour_sketch() +
  labs(title = "scale_colour_sketch()") +
  theme_sketch()
```

![](theming_files/figure-html/palette-1.png)

``` r

ggplot(faithful, aes(eruptions, waiting, colour = waiting)) +
  geom_sketch_point(size = 2.5, seed = 1L) +
  scale_colour_sketch_c() +
  labs(title = "scale_colour_sketch_c()") +
  theme_sketch()
```

![](theming_files/figure-html/palette-c-1.png)

## Textured paper

`theme_sketch(paper = )` draws the panel on a textured ground.
[`sketch_papers()`](https://orijitghosh.github.io/ggsketch/reference/sketch_papers.md)
lists them; dark grounds (blueprint, chalkboard) flip the text and grid
to a light ink automatically, and on ggplot2 4.0 or later the geoms’
default ink too.

``` r

sketch_papers()
#>  [1] "none"       "notebook"   "graph"      "dotted"     "aged"      
#>  [6] "blueprint"  "chalkboard" "kraft"      "legal_pad"  "index_card"
#> [11] "whiteboard"
```

``` r

ggplot(sales, aes(product, units, fill = product)) +
  geom_sketch_col(seed = 1L, show.legend = FALSE) +
  scale_fill_sketch() +
  labs(title = "paper = \"notebook\"", x = NULL) +
  theme_sketch(paper = "notebook")
```

![](theming_files/figure-html/paper-notebook-1.png)

``` r

ggplot(mtcars, aes(wt, mpg)) +
  geom_sketch_point(seed = 1L) +
  labs(title = "paper = \"blueprint\"") +
  theme_sketch(paper = "blueprint")
```

![](theming_files/figure-html/paper-blueprint-1.png)

A yellow legal pad, with its double red margin, and a ruled index card,
whose blue rules start below a red header rule:

``` r

ggplot(sales, aes(product, units)) +
  geom_sketch_col(fill = "#7BAFD4", seed = 1L) +
  labs(title = "paper = \"legal_pad\"", x = NULL) +
  theme_sketch(paper = "legal_pad")
```

![](theming_files/figure-html/paper-legal-pad-1.png)

``` r

ggplot(mtcars, aes(wt, mpg)) +
  geom_sketch_point(seed = 1L) +
  labs(title = "paper = \"index_card\"") +
  theme_sketch(paper = "index_card")
```

![](theming_files/figure-html/paper-index-card-1.png)

The whiteboard has no ruling, so the theme keeps a faint grid; its faint
grey streaks are where earlier marker was wiped off.

``` r

ggplot(sales, aes(product, units)) +
  geom_sketch_col(fill = "#E07B1A", seed = 1L) +
  labs(title = "paper = \"whiteboard\"", x = NULL) +
  theme_sketch(paper = "whiteboard")
```

![](theming_files/figure-html/paper-whiteboard-1.png)

## Style presets

[`sketch_style()`](https://orijitghosh.github.io/ggsketch/reference/sketch_style.md)
adds a paper, a palette that suits it and the default ink in one go.
[`sketch_styles()`](https://orijitghosh.github.io/ggsketch/reference/sketch_styles.md)
lists the presets: notebook, chalkboard, blueprint, field notes,
graphite and whiteboard. Line geoms look best with the medium that
matches the surface, such as chalk on the chalkboard or marker on the
whiteboard.

``` r

temps <- data.frame(
  month = rep(1:12, 3),
  city  = rep(c("Oslo", "Rome", "Cairo"), each = 12),
  temp  = c(-4, -4, 0, 5, 11, 15, 17, 16, 11, 6, 1, -3,
            8, 9, 11, 14, 18, 22, 25, 25, 21, 17, 12, 9,
            14, 15, 18, 22, 25, 27, 28, 28, 26, 23, 19, 15)
)
ggplot(temps, aes(month, temp, colour = city)) +
  geom_sketch_line(medium = "marker", seed = 1L) +
  scale_x_continuous(breaks = c(1, 4, 7, 10)) +
  labs(title = "sketch_style(\"whiteboard\")", y = "Temperature (C)") +
  sketch_style("whiteboard")
```

![](theming_files/figure-html/style-whiteboard-1.png)

``` r

ggplot(temps, aes(month, temp, colour = city)) +
  geom_sketch_line(medium = "chalk", seed = 1L) +
  scale_x_continuous(breaks = c(1, 4, 7, 10)) +
  labs(title = "sketch_style(\"chalkboard\")", y = "Temperature (C)") +
  sketch_style("chalkboard")
```

![](theming_files/figure-html/style-chalkboard-1.png)

For finer control, drop a paper onto any single theme element with
[`element_sketch_paper()`](https://orijitghosh.github.io/ggsketch/reference/element_sketch_paper.md):

``` r

ggplot(faithful, aes(eruptions, waiting)) +
  geom_sketch_point(colour = "#1F618D", seed = 1L) +
  theme_sketch() +
  theme(panel.background = element_sketch_paper("graph"))
```

![](theming_files/figure-html/paper-element-1.png)

## A hand-drawn frame

By default the gridlines, panel border, and ticks stay crisp.
`rough_frame = TRUE` roughens them to match the marks:

``` r

ggplot(sales, aes(product, units)) +
  geom_sketch_col(fill = "#7BAFD4", seed = 1L) +
  labs(title = "rough_frame = TRUE", x = NULL) +
  theme_sketch(rough_frame = TRUE, seed = 1L)
```

![](theming_files/figure-html/rough-frame-1.png)

Those are real theme elements —
[`element_sketch_line()`](https://orijitghosh.github.io/ggsketch/reference/element_sketch_line.md)
and
[`element_sketch_rect()`](https://orijitghosh.github.io/ggsketch/reference/element_sketch_line.md)
— so you can roughen individual elements and tune their `roughness`,
`bowing`, and `seed`:

``` r

ggplot(mtcars, aes(wt, mpg)) +
  geom_sketch_point(seed = 1L) +
  theme_sketch() +
  theme(
    panel.grid.major = element_sketch_line(roughness = 0.8, seed = 7L),
    axis.ticks       = element_sketch_line(roughness = 0.6, seed = 8L)
  )
```

![](theming_files/figure-html/element-sketch-1.png)

[`coord_sketch()`](https://orijitghosh.github.io/ggsketch/reference/coord_sketch.md)
roughens the frame under *any* theme — even a non-sketch one — and
[`coord_sketch_polar()`](https://orijitghosh.github.io/ggsketch/reference/coord_sketch_polar.md)
does the same for circular plots:

``` r

ggplot(mtcars, aes(wt, mpg)) +
  geom_sketch_point(seed = 1L) +
  labs(title = "coord_sketch() under theme_bw()") +
  coord_sketch(seed = 1L) +
  theme_bw()
```

![](theming_files/figure-html/coord-sketch-1.png)

``` r

rose <- data.frame(g = c("a", "b", "c", "d", "e", "f"), v = c(3, 5, 2, 4, 6, 3))
ggplot(rose, aes(g, v, fill = g)) +
  geom_sketch_col(seed = 1L, show.legend = FALSE) +
  scale_fill_sketch() +
  coord_sketch_polar(seed = 1L) +
  labs(title = "coord_sketch_polar()", x = NULL, y = NULL) +
  theme_sketch()
```

![](theming_files/figure-html/coord-polar-1.png)

For sf maps,
[`coord_sketch_sf()`](https://orijitghosh.github.io/ggsketch/reference/coord_sketch_sf.md)
projects like
[`coord_sf()`](https://ggplot2.tidyverse.org/reference/ggsf.html) and
draws the graticule hand-drawn.
[`geom_sketch_sf()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_sf.md)’s
own default coord follows the theme, so under
`theme_sketch(rough_frame = TRUE)` a map’s graticule is hand-drawn
without it.

``` r

nc <- sf::st_read(system.file("shape/nc.shp", package = "sf"), quiet = TRUE)
ggplot(nc) +
  geom_sketch_sf(fill = "grey92", seed = 1L) +
  coord_sketch_sf(crs = 32119, seed = 1L) +
  labs(title = "coord_sketch_sf() under theme_bw()") +
  theme_bw()
```

![](theming_files/figure-html/coord-sf-1.png)

## Base size and the rest of the grammar

[`theme_sketch()`](https://orijitghosh.github.io/ggsketch/reference/theme_sketch.md)
is a normal ggplot2 theme — combine and override freely.

``` r

ggplot(mtcars, aes(wt, mpg)) +
  geom_sketch_point(size = 3, seed = 1L) +
  labs(title = "Bigger base text", subtitle = "theme_sketch(base_size = 15)") +
  theme_sketch(base_size = 15) +
  theme(panel.grid.minor = element_blank())
```

![](theming_files/figure-html/size-1.png)

## Handwriting fonts (optional)

The look does **not** depend on fonts, but a handwriting face for the
text adds to it. Pass a family name to `base_family`, or use `"auto"` to
pick the first installed handwriting font (falling back to the device
default if none are found).

### What they look like

A few handwriting faces that pair well with the geoms — Google Fonts
like [Caveat](https://fonts.google.com/specimen/Caveat), [Permanent
Marker](https://fonts.google.com/specimen/Permanent+Marker), and [Indie
Flower](https://fonts.google.com/specimen/Indie+Flower), plus the
handwriting fonts that ship with Windows and macOS (Segoe Print, Ink
Free, Bradley Hand, Chalkboard, Comic Sans MS). The specimen below
renders whichever of those are installed on the build machine.

*No handwriting fonts were found on the build machine, so the specimen
is skipped. Install one of the faces above (or register one — see below)
to see it here.*

### Using one

Pass `base_family = "auto"` to style the whole theme with the first
installed handwriting font;
[`geom_sketch_text()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_text.md)
picks it up the same way.

``` r

ggplot(sales, aes(product, units)) +
  geom_sketch_col(fill = "#7BAFD4", seed = 1L) +
  geom_sketch_text(aes(label = units), nudge_y = 2.5, size = 6) +
  labs(title = "base_family = \"auto\"", x = NULL) +
  theme_sketch(base_family = "auto")
```

To set the same face on text ggsketch doesn’t draw, such as a plain
[`annotate()`](https://ggplot2.tidyverse.org/reference/annotate.html) or
a [`theme()`](https://ggplot2.tidyverse.org/reference/theme.html)
element, ask for it with
[`sketch_font()`](https://orijitghosh.github.io/ggsketch/reference/sketch_font.md).
It returns the family the sketch text uses, or `""` (the device default)
when no handwriting font is installed:

``` r

sketch_font()

ggplot(sales, aes(product, units)) +
  geom_sketch_col(fill = "#7BAFD4", seed = 1L) +
  annotate("text", x = "Charlie", y = 45, label = "a slow quarter",
           family = sketch_font(), size = 6) +
  labs(title = "Only the note is handwritten", x = NULL) +
  theme_sketch()
```

Check what is available on your machine:

``` r

ggsketch_check_fonts()
#> ✔ Available handwriting fonts:
#> • Caveat
#> ℹ Sketch text uses "Caveat (ggsketch)".
```

### Reproducible fonts

To get the *same* face on any machine or CI runner — without relying on
a system install — download a font once (e.g. Caveat from Google Fonts)
and register it with
[`register_sketch_font()`](https://orijitghosh.github.io/ggsketch/reference/register_sketch_font.md),
then render with a font-aware device (ragg, svglite, cairo):

``` r

register_sketch_font("Caveat", "~/fonts/Caveat-Regular.ttf")

ggplot(sales, aes(product, units)) +
  geom_sketch_col(fill = "#7BAFD4", seed = 1L) +
  geom_sketch_text(aes(label = units), family = "Caveat", nudge_y = 2.5, size = 6) +
  labs(title = "Registered font", x = NULL) +
  theme_sketch(base_family = "Caveat")
```

[`ggsketch_check_fonts()`](https://orijitghosh.github.io/ggsketch/reference/ggsketch_check_fonts.md)
and
[`register_sketch_font()`](https://orijitghosh.github.io/ggsketch/reference/register_sketch_font.md)
need the optional `systemfonts` package; without it (or without any
handwriting font), everything still renders with the device default —
ggsketch never makes fonts a hard dependency.
