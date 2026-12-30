# Profiles of several places, side by side

Runs \[wri_profile()\] for each place and stacks the results, so places
can be compared domain by domain. Printing gives a table of places by
domain; \`plot()\` draws a dot plot (\[wri_plot_compare()\]).

## Usage

``` r
wri_compare(places, ..., aoi_crs = NULL, quiet = FALSE)

# S3 method for class 'wri_comparison'
print(x, digits = 1, ...)

# S3 method for class 'wri_comparison'
plot(x, dimension = "domain_score", ...)

# S3 method for class 'wri_comparison'
as.data.frame(x, row.names = NULL, optional = FALSE, ...)
```

## Arguments

- places:

  Places to compare: a character vector of place names, a \`SpatVector\`
  / \`sf\` object (one place per feature, named by its \`name\` column),
  or a list of any area inputs accepted by \[wri_profile()\].

- ...:

  Passed to \[wri_plot_compare()\] (e.g. \`show_west\`); ignored by
  \`as.data.frame()\`.

- aoi_crs:

  CRS of \`places\` when it carries none.

- quiet:

  Logical; suppress progress messages.

- x:

  A \`wri_comparison\`.

- digits:

  Decimals shown.

- dimension:

  Dimension to plot (default \`"domain_score"\`).

- row.names, optional:

  Ignored (for compatibility with the generic).

## Value

A data.frame of class \`wri_comparison\`: the rows of every profile
(same columns as \[wri_profile()\]), places in input order.

## Details

All place names are resolved before any data is downloaded, so a typo
fails fast. To compare many places in one region, fetch the region once
and pass it as \`raster\` (through \`...\`): every place is then cut
from it instead of downloaded separately.

## See also

Other analysis:
[`wri_as_df()`](https://ignitr-package.github.io/firex/reference/wri_as_df.md),
[`wri_benchmarks()`](https://ignitr-package.github.io/firex/reference/wri_benchmarks.md),
[`wri_classify()`](https://ignitr-package.github.io/firex/reference/wri_classify.md),
[`wri_correlation()`](https://ignitr-package.github.io/firex/reference/wri_correlation.md),
[`wri_extract()`](https://ignitr-package.github.io/firex/reference/wri_extract.md),
[`wri_hotspots()`](https://ignitr-package.github.io/firex/reference/wri_hotspots.md),
[`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md),
[`wri_relative()`](https://ignitr-package.github.io/firex/reference/wri_relative.md),
[`wri_stats()`](https://ignitr-package.github.io/firex/reference/wri_stats.md)

## Examples

``` r
ids <- c("WRI_score", "water_domain_score", "species_domain_score")
r <- terra::rast(nrows = 20, ncols = 20, nlyrs = 3, xmin = 0,
                 xmax = 1800, ymin = 0, ymax = 1800, crs = "EPSG:5070")
terra::values(r) <- runif(1200, 50, 90)
names(r) <- ids
halves <- terra::vect(c("POLYGON((0 0, 900 0, 900 1800, 0 1800, 0 0))",
                        "POLYGON((900 0, 1800 0, 1800 1800, 900 1800, 900 0))"),
                      crs = "EPSG:5070")
halves$name <- c("West half", "East half")
cmp <- wri_compare(halves, raster = r, quiet = TRUE)
cmp
#> WRI comparison · 2 places · scores 0-100 (0-1 dimensions x 100)
#> 
#> Domain score  West half East half   West
#> WRI score          69.6      70.7   73.2
#> Species            68.9      69.3   85.5
#> Water              72.3      68.8   58.9
#> 
#> Highest WRI score: East half (70.7).
if (requireNamespace("ggplot2", quietly = TRUE)) plot(cmp)


# \donttest{
if (interactive()) {
  cmp <- wri_compare(c("Butte County, CA", "Boulder County, CO",
                       "Missoula County, MT"))
  plot(cmp)
}
# }
```
