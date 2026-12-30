# Correlation between layers

How strongly WRI layers move together across an area, computed on a
regular sample of cells. Spearman (rank) correlation is the default
because WRI layers are bounded and often skewed.

## Usage

``` r
wri_correlation(
  x,
  method = c("spearman", "pearson", "kendall"),
  sample = 1e+05
)

# S3 method for class 'wri_correlation'
print(x, digits = 2, ...)

# S3 method for class 'wri_correlation'
plot(x, ...)
```

## Arguments

- x:

  A \`SpatRaster\` with at least two layers (e.g. from \[wri_get()\]),
  or a data.frame / matrix of numeric columns.

- method:

  \`"spearman"\` (default), \`"pearson"\` or \`"kendall"\`. Kendall is
  slow on large samples and is limited to 5,000 cells.

- sample:

  Number of cells to sample (regular grid) from a raster.

- digits:

  Number of decimals to print.

- ...:

  Passed to \[wri_plot_correlation()\] (e.g. \`title\`).

## Value

A square correlation matrix of class \`wri_correlation\` (pairwise
complete observations), with attributes \`method\` and \`n\` (cells with
data in every layer). It has \`print()\` and \`plot()\` methods
(\[wri_plot_correlation()\]).

## See also

Other analysis:
[`wri_as_df()`](https://ignitr-package.github.io/firex/reference/wri_as_df.md),
[`wri_benchmarks()`](https://ignitr-package.github.io/firex/reference/wri_benchmarks.md),
[`wri_classify()`](https://ignitr-package.github.io/firex/reference/wri_classify.md),
[`wri_compare()`](https://ignitr-package.github.io/firex/reference/wri_compare.md),
[`wri_extract()`](https://ignitr-package.github.io/firex/reference/wri_extract.md),
[`wri_hotspots()`](https://ignitr-package.github.io/firex/reference/wri_hotspots.md),
[`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md),
[`wri_relative()`](https://ignitr-package.github.io/firex/reference/wri_relative.md),
[`wri_stats()`](https://ignitr-package.github.io/firex/reference/wri_stats.md)

## Examples

``` r
a <- terra::rast(nrows = 30, ncols = 30, vals = runif(900))
b <- terra::rast(nrows = 30, ncols = 30, vals = runif(900))
r <- c(a, a * 0.6 + b * 0.4, b)
names(r) <- c("water_status", "water_resistance", "species_status")
cm <- wri_correlation(r)
cm
#> <wri_correlation> Spearman correlation of 3 layers (900 cells with data in every layer)
#>                       [1]  [2]  [3]
#> [1] water_status     1.00          
#> [2] water_resistance 0.84 1.00     
#> [3] species_status   0.00 0.53 1.00
if (requireNamespace("ggplot2", quietly = TRUE)) plot(cm)
```
