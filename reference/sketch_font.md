# The handwriting font sketch text is drawn in

Returns the font family that
[`geom_sketch_text()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_text.md)
and
[`geom_sketch_label()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_text.md)
use when no `family` is given, and that
`theme_sketch(base_family = "auto")` uses: the first installed
handwriting face from the list
[`ggsketch_check_fonts()`](https://orijitghosh.github.io/ggsketch/reference/ggsketch_check_fonts.md)
checks. Pass it to your own text layers, theme elements or grid text so
they match the sketch layers.

## Usage

``` r
sketch_font()
```

## Value

A single font family name, or `""` (the device default) when no
handwriting font is installed or systemfonts is not available. It never
errors.

## Details

Some installed faces (notably variable fonts such as Caveat) can't be
drawn by name on ragg or svglite, so ggsketch registers a drawable copy
with systemfonts under the family name plus `" (ggsketch)"` and returns
that name instead. Either way the family needs a font-aware device
(ragg, svglite or cairo); the base
[`pdf()`](https://rdrr.io/r/grDevices/pdf.html) and
[`postscript()`](https://rdrr.io/r/grDevices/postscript.html) devices
can't draw it.

## See also

Other sketch-theme:
[`CoordSketch`](https://orijitghosh.github.io/ggsketch/reference/coord_sketch.md),
[`CoordSketchPolar`](https://orijitghosh.github.io/ggsketch/reference/coord_sketch_polar.md),
[`CoordSketchSf`](https://orijitghosh.github.io/ggsketch/reference/coord_sketch_sf.md),
[`element_sketch_line()`](https://orijitghosh.github.io/ggsketch/reference/element_sketch_line.md),
[`ggsketch_check_fonts()`](https://orijitghosh.github.io/ggsketch/reference/ggsketch_check_fonts.md),
[`ggsketch_save()`](https://orijitghosh.github.io/ggsketch/reference/ggsketch_save.md),
[`register_sketch_font()`](https://orijitghosh.github.io/ggsketch/reference/register_sketch_font.md),
[`scale_pressure_continuous()`](https://orijitghosh.github.io/ggsketch/reference/scale_pressure_continuous.md),
[`scale_roughness_continuous()`](https://orijitghosh.github.io/ggsketch/reference/scale_roughness_continuous.md),
[`scale_sketch`](https://orijitghosh.github.io/ggsketch/reference/scale_sketch.md),
[`scale_tone_continuous()`](https://orijitghosh.github.io/ggsketch/reference/scale_tone_continuous.md),
[`sketch_palette()`](https://orijitghosh.github.io/ggsketch/reference/sketch_palette.md),
[`theme_sketch()`](https://orijitghosh.github.io/ggsketch/reference/theme_sketch.md)

## Examples

``` r
sketch_font()
#> [1] ""

# Match your own text to the sketch layers:
library(ggplot2)
p <- ggplot(mtcars, aes(wt, mpg)) +
  geom_sketch_point(seed = 1L) +
  annotate("text", x = 4.5, y = 30, label = "a note in the same hand",
           family = sketch_font()) +
  theme_sketch()
# Draw `p` on a font-aware device, such as ragg::agg_png() or
# svglite::svglite().
```
