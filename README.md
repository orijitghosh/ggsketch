# ggsketch <img src="man/figures/logo.png" alt="ggsketch hex logo" align="right" height="139"/>

<!-- badges: start -->

[![CRAN status](https://www.r-pkg.org/badges/version/ggsketch)](https://CRAN.R-project.org/package=ggsketch) [![CRAN downloads](https://cranlogs.r-pkg.org/badges/grand-total/ggsketch)](https://cran.r-project.org/package=ggsketch) [![R-CMD-check](https://github.com/orijitghosh/ggsketch/actions/workflows/check.yaml/badge.svg)](https://github.com/orijitghosh/ggsketch/actions/workflows/check.yaml) [![Lifecycle: stable](https://img.shields.io/badge/lifecycle-stable-brightgreen.svg)](https://lifecycle.r-lib.org/articles/stages.html#stable) [![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://opensource.org/licenses/MIT) [![pkgdown site](https://img.shields.io/badge/docs-pkgdown-blue.svg)](https://orijitghosh.github.io/ggsketch/)

<!-- badges: end -->

> Grammar-native, hand-drawn geoms for **ggplot2** - the rough.js sketch aesthetic in **pure R**, with no JavaScript and no browser.

<p align="center">

<img src="https://raw.githubusercontent.com/orijitghosh/ggsketch/main/man/figures/README-hero.png" alt="Sketchy hachure-filled violin plots of highway mpg by vehicle class, with a handwriting-font title" width="90%"/>

</p>

`ggsketch` gives you ggplot2 geoms (`geom_sketch_col()`, `geom_sketch_line()`, `geom_sketch_point()`, …) that render with a wobbly, hand-drawn look: roughened double-stroke outlines and hachure / cross-hatch / zigzag / dots / dashed fills. It even shades by **tonal engraving** — continuous tone built from hatch-line density, the way an etcher or banknote engraver works (`geom_sketch_engrave()`), something the fill-pattern packages can't do because they tile a motif rather than compute tone. Because the geoms are real grid grobs wrapped in `ggproto`, they compose with `aes()`, stats, scales, facets, and coords, and draw correctly on **every** R graphics device — screen, PNG, PDF, and SVG.

## Why another sketch package?

|   | ggsketch | [ggrough](https://github.com/xvrdm/ggrough) |
|----|----|----|
| Approach | **Native ggplot2 geoms** (grid grobs) | Post-hoc convert a finished plot to SVG, redraw in HTML Canvas |
| Output | Any device: screen / PNG / **PDF** / SVG, plus interactive SVG through ggiraph | HTML widget only (breaks static PDF/PNG) |
| Composes with `aes()` / stats / scales / facets | Yes | No (operates on the rendered plot) |
| JavaScript / browser | None | Requires rough.js in a browser |
| Status | Active | Maintainer marks it dormant ("doesn't work with recent releases of ggplot2") |

The `ggrough` maintainer himself notes that "a nice way to create sketchy visualisations would be a neat addition to the {ggplot2} ecosystem." `ggsketch` fills that gap with native geoms.

## Installation

``` r
install.packages("ggsketch")
```

Development version from GitHub:

``` r
# install.packages("pak")
pak::pak("orijitghosh/ggsketch")
```

`ggsketch` is pure R (`NeedsCompilation: no`); its only hard dependencies are ggplot2, grid, rlang, scales, cli, and withr.

Full documentation and a gallery of every geom: <https://orijitghosh.github.io/ggsketch/>.

## Quick start

``` r
library(ggplot2)
library(ggsketch)

df <- data.frame(product = c("Alpha","Bravo","Charlie","Delta"),
                 units   = c(34, 51, 22, 47))

ggplot(df, aes(product, units)) +
  geom_sketch_col(fill = "#7BAFD4", seed = 1L) +
  labs(title = "Units sold") +
  theme_sketch()
```

Every randomized routine is seeded, so a given `seed` always produces the same wobble — your plots are reproducible. Set a session-wide default with `options(ggsketch.seed = 1L)`.

## Showcase

Discrete fills map straight through `aes(fill = …)`, and any geom accepts a stat - roughened columns coloured by a Brewer palette, and an Old Faithful histogram:

<p align="center">

<img src="https://raw.githubusercontent.com/orijitghosh/ggsketch/main/man/figures/README-mapped-fill.png" alt="Hand-drawn bar chart with bars coloured by a discrete fill scale" width="48%"/> <img src="https://raw.githubusercontent.com/orijitghosh/ggsketch/main/man/figures/README-histogram.png" alt="Sketchy histogram of Old Faithful eruption times" width="48%"/>

</p>

Points, a marginal rug, and a hand-drawn linear fit compose like any other layers; `geom_sketch_bracket()` adds significance brackets for pairwise comparisons:

<p align="center">

<img src="https://raw.githubusercontent.com/orijitghosh/ggsketch/main/man/figures/README-rug.png" alt="Sketchy scatter of weight vs mpg with a marginal rug and a roughened linear fit" width="48%"/> <img src="https://raw.githubusercontent.com/orijitghosh/ggsketch/main/man/figures/README-brackets.png" alt="Sketchy boxplots by drivetrain annotated with hand-drawn significance brackets" width="48%"/>

</p>

Every fill style works on every filled geom - here `fill_style = "hachure"` boxplots across vehicle classes:

<p align="center">

<img src="https://raw.githubusercontent.com/orijitghosh/ggsketch/main/man/figures/README-boxplot.png" alt="Hachure-filled sketch boxplots of highway mpg by vehicle class" width="100%"/>

</p>

The 2.0 line adds whole chart families that compose with `+` — here a hierarchy as a hand-drawn sunburst, and weighted flows as a chord diagram:

<p align="center">

<img src="https://raw.githubusercontent.com/orijitghosh/ggsketch/main/man/figures/README-sunburst.png" alt="Hand-drawn sunburst chart of headcount nested by region, department and team" width="48%"/> <img src="https://raw.githubusercontent.com/orijitghosh/ggsketch/main/man/figures/README-chord.png" alt="Hand-drawn chord diagram of trade flows between continents" width="48%"/>

</p>

It also simulates the *medium*, not just the line. The `"watercolor"` fill paints translucent washes that bleed wet-on-wet where regions overlap — mingling into new colours — and feather along the paper tooth set by `theme_sketch(paper = )`:

<p align="center">

<img src="https://raw.githubusercontent.com/orijitghosh/ggsketch/main/man/figures/README-watercolor.png" alt="Overlapping translucent watercolour petals that blend into new colours where they meet, feathered against an aged-paper ground" width="60%"/>

</p>

## The geoms

| Family | Geoms |
|----|----|
| Lines & points | `geom_sketch_line()`, `geom_sketch_path()`, `geom_sketch_point()` (all 26 point shapes, solid or hatched) |
| Icons | `geom_sketch_icon()` (29 hand-drawn icons, mapped by name like `shape`), `scale_icon_discrete()` / `scale_icon_manual()`, `register_sketch_icon()` / `unregister_sketch_icon()` / `icon_from_svg_path()` (icons of your own), pictogram waffles with `geom_sketch_waffle(icon = )` |
| Bars & tiles | `geom_sketch_col()`, `geom_sketch_bar()`, `geom_sketch_chicklet()`, `geom_sketch_rect()`, `geom_sketch_tile()`, `geom_sketch_lollipop()` |
| Areas & curves | `geom_sketch_polygon()`, `geom_sketch_ribbon()`, `geom_sketch_area()`, `geom_sketch_density()`, `geom_sketch_smooth()` |
| Distributions | `geom_sketch_histogram()`, `geom_sketch_violin()`, `geom_sketch_boxplot()`, `geom_sketch_beeswarm()`, `geom_sketch_ridgeline()`, `geom_sketch_dotplot()`, `geom_sketch_ecdf()` |
| Comparisons & change | `geom_sketch_dumbbell()`, `geom_sketch_slope()`, `geom_sketch_bump()`, `geom_sketch_waterfall()`, `geom_sketch_funnel()`, `geom_sketch_pyramid()` |
| Circular & composed | `geom_sketch_circle()`, `geom_sketch_ellipse()`, `geom_sketch_segment()`, `geom_sketch_step()` |
| Engraving & tone | `geom_sketch_engrave()` (shade an `x`/`y`/`z` surface by hatch-line density), `geom_sketch_shade()` (`aes(tone = …)` value → density), `scale_engrave()` |
| Charts & diagrams | `geom_sketch_pie()`, `geom_sketch_waffle()`, `geom_sketch_treemap()`, `geom_sketch_sunburst()`, `geom_sketch_radar()`, `geom_sketch_chord()`, `geom_sketch_arc_diagram()`, `geom_sketch_alluvial()`, `geom_sketch_parallel()`, `geom_sketch_mosaic()`, `geom_sketch_marimekko()`, `geom_sketch_rose()`, `geom_sketch_calendar()`, `geom_sketch_gantt()`, `geom_sketch_dendrogram()` |
| Networks & maps | `geom_sketch_edge()` / `sketch_graph()` (force-directed layout, no graph dep), `geom_sketch_sf()` (hand-drawn simple-features maps) |
| Motion | `animate_sketch()` (boiling-line shimmer, draw-on wipe, or stroke-by-stroke `type = "draw_strokes"` → GIF), `boil_gganimate()` (boiling lines on gganimate data transitions) |
| Interactive | `geom_sketch_point_interactive()`, `geom_sketch_circle_interactive()`, `geom_sketch_col_interactive()` / `geom_sketch_bar_interactive()` / `geom_sketch_chicklet_interactive()` / `geom_sketch_histogram_interactive()`, `geom_sketch_rect_interactive()` / `geom_sketch_tile_interactive()`, `geom_sketch_polygon_interactive()` / `geom_sketch_area_interactive()` / `geom_sketch_density_interactive()` / `geom_sketch_ribbon_interactive()`, `geom_sketch_line_interactive()` / `geom_sketch_path_interactive()` / `geom_sketch_step_interactive()` / `geom_sketch_segment_interactive()` / `geom_sketch_smooth_interactive()`, `geom_sketch_boxplot_interactive()` / `geom_sketch_violin_interactive()`, `geom_sketch_pie_interactive()` / `geom_sketch_donut_interactive()`, `geom_sketch_text_interactive()` / `geom_sketch_label_interactive()`, `geom_sketch_icon_interactive()` / `geom_sketch_waffle_interactive()`, `geom_sketch_sf_interactive()` (tooltips and hover highlighting in `ggiraph::girafe()`) |
| Helpers & annotation | `sketchify()` (convert any existing `ggplot` in one call), `annotate_sketch()`, `geom_sketch_bracket()` (significance brackets), `annotate_sketch_arrow()` / `annotate_sketch_callout()` (content-aware pointers), `annotate_sketch_bubble()` (speech/thought/shout bubbles), `annotate_sketch_connector()` (box-to-box flowchart arrows), `annotate_sketch_note()` / `annotate_sketch_tape()` (sticky notes and tape), `annotate_sketch_highlight()` / `annotate_sketch_underline()` (marker emphasis), `geom_sketch_text_repel()` (non-overlapping labels), `theme_sketch()`, `sketch_style()` (one-call style presets), `ggsketch_save()` |
| Frame & scales | `element_sketch_line()`, `element_sketch_rect()` (via `theme_sketch(rough_frame = TRUE)`), `coord_sketch()` / `coord_sketch_polar()` / `coord_sketch_sf()`, `scale_colour_sketch()`, `scale_fill_sketch()`, `scale_fill_style_discrete()` (mappable fill patterns), `scale_medium_discrete()` (mappable drawing media), `sketch_tremor()` (opt-in drift and fatigue in the drawing hand), `register_sketch_font()` / `sketch_font()` (the handwriting face in use) |

### Shared sketch parameters

| Parameter | Meaning |
|------------------------------------|------------------------------------|
| `roughness` | How far points are jittered (0 = ruler-straight, \~1 default, \>3 loose) |
| `bowing` | How much segments bow outward |
| `n_passes` | Overlaid strokes (2 = the classic "double stroke") |
| `seed` | Integer for reproducible wobble |
| `fill_style` | `"hachure"`, `"cross_hatch"`, `"zigzag"`, `"zigzag_line"`, `"scribble"`, `"dots"`, `"dashed"`, `"stipple"`, `"pencil_shade"`, `"solid"`, `"watercolor"` |
| `hachure_angle`, `hachure_gap`, `fill_weight` | Fill line angle, spacing, and weight (a fill is thinned past `options(ggsketch.max_strokes)` strokes, 20,000 by default) |

## How it works

Three layers, kept strictly separate:

1.  **Layer 1 — pure geometry** (`R/core-*.R`): numbers → numbers. Seeded roughening, ellipse/Bézier sampling, and an Active-Edge-Table scan-line hachure filler that handles **concave** polygons. No grid, no ggplot2.
2.  **Layer 2 — grid grobs** (`R/grob-*.R`): `makeContent()` converts to device inches and re-roughens at the real render size, so resizing re-draws cleanly.
3.  **Layer 3 — ggproto geoms** (`R/geom-*.R`): standard ggplot2 extension API.

Roughening always happens in **inch space**, so the look is consistent across aspect ratios and devices.

## Credits & non-affiliation

The algorithms are reimplemented in original R from the **published descriptions** of the [rough.js](https://github.com/rough-stuff/rough) algorithms ([Preet Shihn, 2020](https://shihn.ca/posts/2020/roughjs-algorithms/)) and the hachure approach of Wood et al. **No rough.js source is vendored, copied, or translated, and no JavaScript ships in this package.** See [`inst/NOTICE`](inst/NOTICE).

> **ggsketch is an independent R package reimplementing the hand-drawn sketch aesthetic from first principles. It is not affiliated with, derived from, or endorsed by the rough.js project, ggrough, or any related JavaScript libraries.**

rough.js is © Preet Shihn and licensed MIT. ggsketch is licensed MIT.
