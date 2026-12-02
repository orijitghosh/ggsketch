# Icons for sketch plots

The names of the hand-drawn icons that
[`geom_sketch_icon()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_icon.md)
and the pictogram waffle
([`geom_sketch_waffle()`](https://orijitghosh.github.io/ggsketch/reference/geom_sketch_waffle.md)
with `icon`) can draw: the built-in set, then any added with
[`register_sketch_icon()`](https://orijitghosh.github.io/ggsketch/reference/register_sketch_icon.md).

## Usage

``` r
sketch_icons()
```

## Value

A character vector of icon names.

## Details

The built-in icons come in four groups, plus two plain shapes:

- people: `"person"`, `"child"`, `"people"`, `"hand"`, `"face"`;

- nature and weather: `"tree"`, `"leaf"`, `"sun"`, `"cloud"`, `"drop"`,
  `"flame"`, `"bolt"`;

- transport: `"car"`, `"bus"`, `"bike"`, `"plane"`, `"boat"`;

- objects and marks: `"house"`, `"heart"`, `"star"`, `"book"`, `"cup"`,
  `"bulb"`, `"flag"`, `"pin"`, `"check"`, `"cross"`;

- shapes: `"square"`, `"circle"`.

Each fills its box, except `"child"`, which stands two-thirds the height
of a `"person"` on the same ground, so the two compare in one chart.

## See also

Other sketch-icons:
[`icon_from_svg_path()`](https://orijitghosh.github.io/ggsketch/reference/icon_from_svg_path.md),
[`register_sketch_icon()`](https://orijitghosh.github.io/ggsketch/reference/register_sketch_icon.md),
[`scale_icon_discrete()`](https://orijitghosh.github.io/ggsketch/reference/scale_icon_discrete.md),
[`unregister_sketch_icon()`](https://orijitghosh.github.io/ggsketch/reference/unregister_sketch_icon.md)

## Examples

``` r
sketch_icons()
#>  [1] "person" "child"  "people" "hand"   "face"   "tree"   "leaf"   "sun"   
#>  [9] "cloud"  "drop"   "flame"  "bolt"   "car"    "bus"    "bike"   "plane" 
#> [17] "boat"   "house"  "heart"  "star"   "book"   "cup"    "bulb"   "flag"  
#> [25] "pin"    "check"  "cross"  "square" "circle" "kite"  
```
