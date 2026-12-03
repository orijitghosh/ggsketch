# Available fill styles for sketch geoms

Returns the fill styles supported by
[`sketch_fill()`](https://orijitghosh.github.io/ggsketch/reference/sketch_fill.md)
and the filled sketch geoms, ordered with visually distinct hatch and
texture styles first so
[`scale_fill_style_discrete()`](https://orijitghosh.github.io/ggsketch/reference/scale_fill_style_discrete.md)
assigns easy-to-distinguish patterns to the first few discrete levels.

## Usage

``` r
sketch_fill_styles()
```

## Value

A character vector of fill style names.

## See also

Other sketch-scales:
[`scale_fill_style_discrete()`](https://orijitghosh.github.io/ggsketch/reference/scale_fill_style_discrete.md)

## Examples

``` r
sketch_fill_styles()
#>  [1] "hachure"      "cross_hatch"  "dots"         "dashed"       "zigzag"      
#>  [6] "stipple"      "pencil_shade" "scribble"     "zigzag_line"  "solid"       
#> [11] "watercolor"  
```
