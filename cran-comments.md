## Submission

This is a minor release, 2.1.0. It adds interactive versions of 26 sketch
geoms (through the suggested 'ggiraph'), rebuilds `geom_sketch_sf()` on
`stat_sf()` and `coord_sketch_sf()`, draws R's point shapes, adds hand-drawn
icons (with `unregister_sketch_icon()` and `icon_from_svg_path()`) and
pictogram/partial waffles, extends drawing media (`medium`) across the stroke
geoms, brings full 10-style parity to multi-ring fills (and watercolour to pies
and donuts), and fixes theme merging on ggplot2 4.0, paper ground rendering,
default fill spacing, and theme ink colours. See NEWS.md for details.

## R CMD check results

0 errors | 0 warnings | 1 note

* checking for future file timestamps ... NOTE: unable to verify current time.
  This comes from the local machine, which cannot reach the time service the
  check uses; it is not about the package.
* One run also listed the README's licence badge link,
  <https://opensource.org/licenses/MIT>, as 403 Forbidden. Re-running the
  incoming checks found no URL problems; the site sometimes refuses automated
  requests.

## Test environments

* Local: Windows 11, R 4.4.3. `R CMD check --as-cran` with ggplot2 4.0.3; the
  full test suite with ggplot2 4.0.3 (and ggiraph 0.9.6) and with ggplot2 3.5.2
  (and ggiraph 0.9.0).
* GitHub Actions (see `.github/workflows/check.yaml`): Linux / macOS / Windows,
  R release, `R CMD check --as-cran` against ggplot2 3.5.2 and ggplot2 4.0.x.

## Notes

* `NeedsCompilation: no` — the package is pure R.
* The hand-drawn algorithms are reimplemented in original R from published
  algorithm descriptions; no third-party (rough.js) source code is included.
  See `inst/NOTICE` and the README for attribution and the non-affiliation
  statement.
* Image-based (vdiffr) snapshot tests are skipped on CRAN and on platforms whose
  rendering toolchain differs from the reference; the primary regression gate is
  deterministic numeric geometry snapshots.
* The examples of `animate_sketch()`, `boil_gganimate()` and `ggsketch_save()`
  are wrapped in `\donttest{}` because they render animation frames or write
  image files, which is slow; `boil_gganimate()`'s example also needs the
  suggested 'gganimate' and 'gifski' and is guarded with
  `@examplesIf requireNamespace(...)`. No `\dontrun{}` is used anywhere in the
  package.

## Reverse dependencies

There is one reverse dependency, glydraw 0.9.0, which suggests ggsketch. I ran
R CMD check on the CRAN glydraw tarball once against CRAN ggsketch 2.0.0 and
once against this version. The results are identical, so there are no new
problems. Its examples run and its tests pass (763 pass, 0 fail, 19 skipped)
under both versions. Both runs end with the same 1 ERROR and 2 NOTEs, all
because the Bioconductor package 'ComplexHeatmap' (suggested by glydraw) is not
installed on the checking machine: one glydraw vignette loads it
unconditionally.
