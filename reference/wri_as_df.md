# Raster cells as a data.frame

Converts a raster to a plain table (one row per cell, one column per
layer) for ggplot2, modelling or export. Large rasters are thinned to a
regular grid of about \`max_cells\` cells first, so the result stays a
manageable size (and still maps correctly).

## Usage

``` r
wri_as_df(x, xy = TRUE, na.rm = TRUE, max_cells = 5e+05)
```

## Arguments

- x:

  A \`SpatRaster\`.

- xy:

  Logical; include cell-centre coordinates \`x\` and \`y\` (in the
  raster's CRS, EPSG:5070 for WRI layers).

- na.rm:

  Passed to \[terra::as.data.frame()\]: \`TRUE\` drops cells that are
  \`NA\` in any layer, \`NA\` drops cells that are \`NA\` in every
  layer, \`FALSE\` keeps all cells.

- max_cells:

  Maximum number of cells before regular sampling; \`Inf\` never
  samples.

## Value

A data.frame with columns \`x\`, \`y\` (if \`xy = TRUE\`) and one column
per layer, named exactly as the layers. Attribute \`sampled\` is
\`TRUE\` when the raster was thinned.

## See also

Other analysis:
[`wri_benchmarks()`](https://ignitr-package.github.io/firex/reference/wri_benchmarks.md),
[`wri_classify()`](https://ignitr-package.github.io/firex/reference/wri_classify.md),
[`wri_compare()`](https://ignitr-package.github.io/firex/reference/wri_compare.md),
[`wri_correlation()`](https://ignitr-package.github.io/firex/reference/wri_correlation.md),
[`wri_extract()`](https://ignitr-package.github.io/firex/reference/wri_extract.md),
[`wri_hotspots()`](https://ignitr-package.github.io/firex/reference/wri_hotspots.md),
[`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md),
[`wri_relative()`](https://ignitr-package.github.io/firex/reference/wri_relative.md),
[`wri_stats()`](https://ignitr-package.github.io/firex/reference/wri_stats.md)

## Examples

``` r
r <- terra::rast(nrows = 100, ncols = 100, xmin = 0, xmax = 9000,
                 ymin = 0, ymax = 9000, crs = "EPSG:5070",
                 vals = runif(1e4))
names(r) <- "water_status"
head(wri_as_df(r))
#>     x    y water_status
#> 1  45 8955  0.080750138
#> 2 135 8955  0.834333037
#> 3 225 8955  0.600760886
#> 4 315 8955  0.157208442
#> 5 405 8955  0.007399441
#> 6 495 8955  0.466393497
nrow(wri_as_df(r, max_cells = 1000))   # about 1,000 cells
#> [1] 1024
```
