# Values (or summaries) of layers for places

Summarises WRI layers over polygons (counties, parcels, watersheds ...)
or reads them at points (sites, addresses), and returns a tidy table:
one row per place and layer.

## Usage

``` r
wri_extract(
  x,
  places,
  fun = "mean",
  ids = NULL,
  ...,
  res = NULL,
  aoi_crs = NULL
)
```

## Arguments

- x:

  A \`SpatRaster\` whose layers are WRI layers, or \`NULL\` to fetch
  \`ids\` for each place.

- places:

  Places: names (e.g. \`"Butte County, CA"\`, see \[wri_place()\]), a
  \`SpatVector\` or \`sf\` object of polygons or points, a data.frame of
  \`lon\` / \`lat\` columns, or a vector file path.

- fun:

  Summary for polygons: \`"mean"\` (default), \`"median"\`, \`"min"\`,
  \`"max"\`, \`"sd"\`, \`"sum"\`, or a function taking a numeric vector
  of the non-missing cell values and returning one number. Ignored for
  points.

- ids:

  Layer ids: required when \`x\` is \`NULL\`; otherwise an optional
  subset of the layers of \`x\`.

- ...:

  Passed to \[terra::extract()\] (e.g. \`touches = TRUE\`).

- res:

  Resolution for fetching when \`x\` is \`NULL\` (see \[wri_get()\]):
  \`NULL\` = native 90 m, a number in metres, or \`"auto"\`.

- aoi_crs:

  CRS of \`places\` when it carries none (e.g. a data.frame of
  coordinates in another CRS).

## Value

A data.frame with columns \`place\`, \`layer\`, \`value\` and
\`n_cells\`, ordered by place (input order) then layer.

## Details

Two ways to use it: \* Give a raster \`x\` you already have (e.g. from
\[wri_get()\] over a larger area): values are extracted from it, which
is fast for many places. \* Give \`x = NULL\` and layer \`ids\`: each
place is fetched separately from the hosted COGs at resolution \`res\`
(good for a few places far apart).

For polygons, a cell belongs to a polygon when its centre is inside it
(pass \`touches = TRUE\` through \`...\` to count every touched cell,
useful for very small polygons); missing cells are ignored and
\`n_cells\` counts the cells with data. For points, \`value\` is the
value of the cell under the point and \`n_cells\` is 1 (0 when the cell
has no data).

## See also

Other analysis:
[`wri_as_df()`](https://ignitr-package.github.io/firex/reference/wri_as_df.md),
[`wri_benchmarks()`](https://ignitr-package.github.io/firex/reference/wri_benchmarks.md),
[`wri_classify()`](https://ignitr-package.github.io/firex/reference/wri_classify.md),
[`wri_compare()`](https://ignitr-package.github.io/firex/reference/wri_compare.md),
[`wri_correlation()`](https://ignitr-package.github.io/firex/reference/wri_correlation.md),
[`wri_hotspots()`](https://ignitr-package.github.io/firex/reference/wri_hotspots.md),
[`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md),
[`wri_relative()`](https://ignitr-package.github.io/firex/reference/wri_relative.md),
[`wri_stats()`](https://ignitr-package.github.io/firex/reference/wri_stats.md)

## Examples

``` r
# Synthetic raster on the WRI grid (EPSG:5070)
r <- terra::rast(nrows = 20, ncols = 20, xmin = -2e6, xmax = -2e6 + 1800,
                 ymin = 2e6, ymax = 2e6 + 1800, crs = "EPSG:5070",
                 vals = 1:400 / 4)
names(r) <- "WRI_score"
sq <- terra::vect(c(
  "POLYGON((-2e6 2e6, -1999100 2e6, -1999100 2000900, -2e6 2000900, -2e6 2e6))",
  paste("POLYGON((-1999100 2000900, -1998200 2000900, -1998200 2001800,",
        "-1999100 2001800, -1999100 2000900))")),
  crs = "EPSG:5070")
sq$name <- c("South-west", "North-east")
wri_extract(r, sq)
#>        place     layer  value n_cells
#> 1 South-west WRI_score 73.875     100
#> 2 North-east WRI_score 26.375     100
wri_extract(r, sq, fun = "median")
#>        place     layer  value n_cells
#> 1 South-west WRI_score 73.875     100
#> 2 North-east WRI_score 26.375     100

# \donttest{
if (interactive()) {
  wri_extract(NULL, c("Butte County, CA", "Boulder County, CO"),
              ids = c("WRI_score", "water_domain_score"), res = "auto")
}
# }
```
