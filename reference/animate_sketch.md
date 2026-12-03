# Animate a sketch plot by boiling, wiping, or drawing strokes

Renders a ggplot built with ggsketch geoms `nframes` times with one of
three motion styles:

## Usage

``` r
animate_sketch(
  plot,
  nframes = 12L,
  fps = 10,
  type = c("boil", "draw_on", "draw_strokes"),
  direction = c("lr", "rl", "bt", "tb", "diag", "radial"),
  easing = c("linear", "ease_in", "ease_out", "ease_in_out"),
  file = NULL,
  width = 7,
  height = 5,
  units = "in",
  res = 120,
  background = "white",
  device = NULL,
  seed = NULL,
  renderer = c("auto", "gifski", "magick", "none"),
  loop = TRUE
)
```

## Arguments

- plot:

  A ggplot object using ggsketch geoms.

- nframes:

  Number of frames. Default 12.

- fps:

  Frames per second in the output GIF. Default 10.

- type:

  Motion type: `"boil"` (re-seed the wobble each frame so the whole
  drawing shimmers), `"draw_on"` (progressively reveal the finished
  drawing behind a moving wipe), or `"draw_strokes"` (progressively draw
  each sketch stroke along its arc length).

- direction:

  For `type = "draw_on"`, how the drawing is revealed: a straight wipe
  `"lr"` (left-to-right, default), `"rl"`, `"bt"` (bottom-to-top) or
  `"tb"`; a diagonal wipe `"diag"` (top-left to bottom-right); or
  `"radial"` (a circular iris opening from the centre). Ignored (with a
  warning if supplied) when `type` is `"boil"` or `"draw_strokes"`.

- easing:

  For `type = "draw_on"` and `type = "draw_strokes"`, the pacing of the
  reveal across frames: `"linear"` (constant speed, default),
  `"ease_in"` (start slow), `"ease_out"` (end slow), or `"ease_in_out"`
  (slow at both ends).

- file:

  Output GIF path. If `NULL` (default), no GIF is written and the frame
  paths are returned invisibly.

- width, height, units, res:

  Frame size and resolution, passed to the graphics device (`units` one
  of `"in"`, `"cm"`, `"mm"`, `"px"`).

- background:

  Frame background colour. Default `"white"`.

- device:

  Graphics device: `"ragg"` (default when installed) or `"png"`.

- seed:

  Optional integer seed shifting the animation's roughening sequence
  (`NULL`, the default, keeps the reference frame identical to the
  static render; `seed = 1L` also matches the static render, while other
  values shift all resolved seeds deterministically for `"boil"`,
  `"draw_on"`, and `"draw_strokes"`).

- renderer:

  GIF backend: `"auto"` (default), `"gifski"`, `"magick"`, or `"none"`
  (always return frame paths).

- loop:

  Loop the GIF forever? Default `TRUE`.

## Value

Invisibly, the GIF path (when written) or a character vector of frame
image paths.

## Details

- `"boil"`: shifts every roughening seed by a per-frame amount so the
  whole drawing shimmers and re-draws itself like a hand-animated cel
  (the classic "boiling line" effect). Because the shift is added to
  *every* resolved seed – whether a layer set its own `seed` or
  inherited the global one – a plot boils without any change to its
  code. Frame 1 reproduces the static plot exactly.

- `"draw_on"`: progressively reveals the finished drawing behind a
  moving wipe (`"lr"`, `"rl"`, `"bt"`, `"tb"`, `"diag"`, or `"radial"`).

- `"draw_strokes"`: draws each sketch stroke along its arc length,
  sketching outlines before hatching fills while keeping paper grounds
  and transparent backgrounds intact from frame 1. Frame `nframes`
  reproduces the static render exactly.

Frames are stitched into a GIF when gifski or magick is installed
(neither is a hard dependency); otherwise the frame image paths are
returned so you can assemble them yourself. Everything is reproducible:
the same `seed` yields the same animation.

## Examples

``` r
# \donttest{
library(ggplot2)
p <- ggplot(mpg, aes(class)) +
  geom_sketch_bar(fill = "#7BAFD4", seed = 1L) +
  theme_sketch()
# Write a GIF if gifski/magick is available, else get frame paths back:
gif <- animate_sketch(p, nframes = 8, file = tempfile(fileext = ".gif"))
# }
```
