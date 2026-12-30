# Profile of a place across all WRI domains (a "report card")

Summarises the WRI score and every domain for one area: the mean, median
and interquartile range of each layer inside the area, next to the
West-wide median (from \[wri_benchmarks()\]) and how far above or below
it the area is. Printing gives a compact text scorecard; \`plot()\`
draws it (\[wri_plot_profile()\] or \[wri_plot_scorecard()\]).

## Usage

``` r
wri_profile(
  place,
  res = "auto",
  include = c("domain_score", "status", "resistance", "resilience"),
  aoi_crs = NULL,
  quiet = FALSE,
  raster = NULL,
  name = NULL
)

# S3 method for class 'wri_profile'
print(x, digits = 1, width = 20, ...)

# S3 method for class 'wri_profile'
plot(x, type = c("lollipop", "scorecard"), ...)

# S3 method for class 'wri_profile'
as.data.frame(x, row.names = NULL, optional = FALSE, ...)
```

## Arguments

- place:

  The area: a place name (e.g. \`"Butte County, CA"\`, \`"Oregon"\`, see
  \[wri_place()\]), a \`SpatVector\` / \`sf\` polygon, or a vector file
  path. Several features are combined into one area. \`NULL\` profiles
  the whole index area (requires \`raster\` or a coarse \`res\`).

- res:

  Resolution passed to \[wri_get()\]: \`"auto"\` (default), \`NULL\`
  (native 90 m) or metres.

- include:

  Dimensions to include, any of \`"domain_score"\`, \`"status"\`,
  \`"resistance"\`, \`"recovery"\`, \`"resilience"\`. The WRI score is
  always included. The WRI publishes recovery only as indicators (no
  domain-level recovery layers), so \`"recovery"\` adds no rows and
  gives a warning.

- aoi_crs:

  CRS of \`place\` when it carries none.

- quiet:

  Logical; suppress progress messages.

- raster:

  Optional \`SpatRaster\` you already fetched (layer names = WRI ids,
  e.g. from \[wri_get()\] over a larger area). It is masked to \`place\`
  and summarised instead of downloading.

- name:

  Optional display name for the place (default: from the place name or
  the \`name\` column of the polygon).

- x:

  A \`wri_profile\`.

- digits:

  Decimals shown.

- width:

  Width of the bars in characters.

- ...:

  Passed to the plotting function (e.g. \`show_west\`, \`title\`);
  ignored by \`as.data.frame()\`.

- type:

  Plot type: \`"lollipop"\` (\[wri_plot_profile()\], default) or
  \`"scorecard"\` (\[wri_plot_scorecard()\]).

- row.names, optional:

  Ignored (for compatibility with the generic).

## Value

A data.frame of class \`wri_profile\`, one row per layer, with columns:
\* \`place\`, \`domain\` (\`"wri"\` for the WRI score),
\`domain_label\`, \`subdomain\` (sense of place only), \`dimension\`,
\`id\`, \`label\`; \* \`mean\`, \`median\`, \`q25\`, \`q75\`: the layer
inside the area (0-100); \* \`west_median\`: West-wide median (0-100);
\`diff_vs_west\` = \`mean\` - \`west_median\`; \`west_percentile\`:
approximate share (0-100) of the West scoring below the area's mean; \*
\`n_cells\`: cells with data in the area (at the fetched resolution); \*
\`units\`, \`scale\`, \`computed\` (see Details).

Attribute \`res\` holds the cell size (m) the profile was computed at.
\`as.data.frame()\` drops the class.

## Details

\*\*All values are on 0-100.\*\* Domain scores and the WRI score already
are; 0-1 dimensions (status, resistance, recovery, resilience) are
multiplied by 100 so every row can be read and compared on one scale.
Column \`scale\` records the multiplier (1 or 100) and \`units\` the
layer's native units; divide by \`scale\` to get native values back.

Sense of place has two sub-domains, iconic places and iconic species,
each reported in its own rows (\`subdomain\`). The profile also has a
combined "Sense of place" domain-score row (\`computed = TRUE\`, \`id\`
= \`NA\`): the cell-by-cell mean of the two sub-domain scores, which is
the sense-of-place value that enters the WRI score. There is no
published West-wide benchmark for it.

By default layers are fetched with \`res = "auto"\`: the finest
resolution that keeps the download small (see \[wri_get()\]). Use \`res
= NULL\` for native 90 m (slow for large areas) or a number of metres.

## See also

Other analysis:
[`wri_as_df()`](https://ignitr-package.github.io/firex/reference/wri_as_df.md),
[`wri_benchmarks()`](https://ignitr-package.github.io/firex/reference/wri_benchmarks.md),
[`wri_classify()`](https://ignitr-package.github.io/firex/reference/wri_classify.md),
[`wri_compare()`](https://ignitr-package.github.io/firex/reference/wri_compare.md),
[`wri_correlation()`](https://ignitr-package.github.io/firex/reference/wri_correlation.md),
[`wri_extract()`](https://ignitr-package.github.io/firex/reference/wri_extract.md),
[`wri_hotspots()`](https://ignitr-package.github.io/firex/reference/wri_hotspots.md),
[`wri_relative()`](https://ignitr-package.github.io/firex/reference/wri_relative.md),
[`wri_stats()`](https://ignitr-package.github.io/firex/reference/wri_stats.md)

## Examples

``` r
# Offline: a profile from a raster you already have (synthetic here)
ids <- c("WRI_score", "water_domain_score", "species_domain_score",
         "water_status", "water_resilience")
r <- terra::rast(nrows = 20, ncols = 20, nlyrs = length(ids),
                 xmin = -2e6, xmax = -2e6 + 1800, ymin = 2e6,
                 ymax = 2e6 + 1800, crs = "EPSG:5070")
terra::values(r) <- cbind(runif(400, 60, 80), runif(400, 55, 85),
                          runif(400, 70, 90), runif(400), runif(400))
names(r) <- ids
p <- wri_profile(NULL, raster = r, name = "Example area")
p
#> WRI profile · Example area
#> 400 cells · at 90 m · scores 0-100 (0-1 dimensions x 100)
#> 
#> Domain score     Mean                        West  vs West
#>   WRI score      70.2 ██████████████░░░░░░   73.2  ▼ -3.0
#>   Species        79.6 ████████████████░░░░   85.5  ▼ -5.9
#>   Water          70.3 ██████████████░░░░░░   58.9  ▲ +11.4
#> 
#> Status           Mean                        West  vs West
#>   Water          49.4 ██████████░░░░░░░░░░   83.3  ▼ -33.9
#> 
#> Resilience       Mean                        West  vs West
#>   Water          49.4 ██████████░░░░░░░░░░   35.2  ▲ +14.2
#> 
#> West = West-wide median; ▲/▼ = at least 0.5 points above/below it.
if (requireNamespace("ggplot2", quietly = TRUE)) plot(p)


# \donttest{
if (interactive()) {
  butte <- wri_profile("Butte County, CA")
  butte
  plot(butte)
  plot(butte, type = "scorecard")
}
# }
```
