# Report cards for places

A **profile** summarizes the Wildfire Resilience Index for one place,
across every domain and dimension. It sets each value next to the same
layer’s West-wide median. This article covers building profiles, reading
them, plotting them and comparing places.

``` r

library(firex)
```

## Choose the place

[`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md)
accepts anything
[`wri_place()`](https://ignitr-package.github.io/firex/reference/wri_place.md)
understands, or a polygon:

``` r

wri_place("Butte County, CA")          # a county (bundled, offline)
wri_place("Montana")                   # a state; also "MT"
wri_place("British Columbia")          # a province; also "BC"
wri_place("Paradise, CA")              # not bundled: OpenStreetMap Nominatim
wri_point(-121.6, 39.76, buffer_km = 5, name = "Paradise")   # a circle
wri_place_names("^San ", type = "county")                    # browse names
```

A county name that exists in several states, such as `"Lake County"`, is
an error that lists the candidates. Add the state to pick one. You can
also pass an `sf` or `SpatVector` polygon (several features are combined
into one area) or a path to a vector file.

## Build a profile: `wri_profile()`

``` r

butte <- wri_profile("Butte County, CA")       # ~18 s, 35 layers
#> Profiling Butte County, CA: fetching 35 layers (res = auto) ...
#> Fetching 35 WRI layers at native 90 m.
#>   [ 1/35] WRI_score (1.1 s)
#>   ...
butte
#> WRI profile · Butte County, CA
#> 535,657 cells · at 90 m · scores 0-100 (0-1 dimensions x 100)
#>
#> Domain score       Mean                        West  vs West
#>   WRI score        75.3 ███████████████░░░░░   73.2  ▲ +2.1
#>   Air quality      77.0 ███████████████░░░░░   75.3  ▲ +1.6
#>   Communities      81.7 ████████████████░░░░   74.9  ▲ +6.8
#>   Infrastructure   69.6 ██████████████░░░░░░   57.3  ▲ +12.3
#>   Livelihoods      75.0 ███████████████░░░░░   79.2  ▼ -4.2
#>   Natural habitats 71.4 ██████████████░░░░░░   72.6  ▼ -1.2
#>   Sense of place   72.2 ██████████████░░░░░░      —    (mean of sub-domains)
#>     Iconic places  53.5 ███████████░░░░░░░░░   84.3  ▼ -30.9
#>     Iconic species 72.2 ██████████████░░░░░░   79.1  ▼ -6.9
#>   Species          84.3 █████████████████░░░   85.5  ▼ -1.2
#>   Water            70.2 ██████████████░░░░░░   58.9  ▲ +11.2
#>
#> Status             Mean                        West  vs West
#>   Air quality      99.9 ████████████████████   99.8  = +0.2
#>   Infrastructure  100.0 ████████████████████  100.0  = +0.0
#>   Livelihoods      52.8 ███████████░░░░░░░░░   64.8  ▼ -11.9
#>   Natural habitats 74.1 ███████████████░░░░░   62.9  ▲ +11.2
#>   Iconic species   81.0 ████████████████░░░░   97.8  ▼ -16.7
#>   Species          95.1 ███████████████████░   95.3  = -0.3
#>   Water            94.4 ███████████████████░   83.3  ▲ +11.0
#>
#> Resistance         Mean                        West  vs West
#>   Air quality      54.0 ███████████░░░░░░░░░   52.1  ▲ +1.8
#>   Communities      67.0 █████████████░░░░░░░   53.7  ▲ +13.4
#>   Infrastructure   49.8 ██████████░░░░░░░░░░   32.7  ▲ +17.1
#>   ...
#>
#> Resilience         Mean                        West  vs West
#>   Air quality      54.0 ███████████░░░░░░░░░   52.1  ▲ +1.8
#>   Communities      81.7 ████████████████░░░░   74.9  ▲ +6.8
#>   ...
#>
#> West = West-wide median; ▲/▼ = at least 0.5 points above/below it.
```

Useful arguments:

- `res`: `"auto"` (default) picks the finest resolution that keeps the
  download small. That is native 90 m for a county and coarser for a
  state. `NULL` forces native cells, and a number sets metres.
- `include`: which dimensions to report. The default is
  `c("domain_score", "status", "resistance", "resilience")`, and the WRI
  score is always included. `include = "domain_score"` gives a quick
  10-layer card. The WRI publishes recovery only as indicators, so
  `"recovery"` adds no rows and warns.
- `raster`: a raster you already fetched over a larger area. It is
  masked to the place and summarized, with no new downloads.
- `name`: the display name.

## How to read the numbers

**Everything is on 0–100.** Domain scores and the WRI score are already
on that scale. The 0–1 dimensions (status, resistance, resilience) are
multiplied by 100 so every row reads on one scale. Column `scale`
records the multiplier and `units` the native units. Divide by `scale`
to get native values back.

**“West” is the West-wide median** of the same layer, from the bundled
[`wri_benchmarks()`](https://ignitr-package.github.io/firex/reference/wri_benchmarks.md).
These benchmarks were estimated at native 90 m resolution from a seeded
sample of about 12.6 million cells across the study area. `diff_vs_west`
is the place’s mean minus that median. `west_percentile` is the
approximate share of the West that scores below the place’s mean.

``` r

wri_benchmarks(c("WRI_score", "water_domain_score"))
#>                   id        n     mean       sd      min      q10      q25
#> 1          WRI_score 12582912 72.50929  4.09193 58.05558 67.66447 69.94120
#> 2 water_domain_score 12582912 53.53122 14.58585 15.56770 36.31841 39.17393
#>     median      q75      q90      max native_valid_rel
#> 1 73.21169 75.09444 77.11240 84.45233                1
#> 2 58.93113 66.13886 68.48087 79.66010                1
```

**Sense of place** has two sub-domains, iconic places and iconic
species. Each has its own rows. The combined “Sense of place” row
(`computed = TRUE`) is the cell-by-cell mean of the two sub-domain
scores, which is the value that enters the WRI score. It has no
published benchmark.

**Check coverage with `n_cells`.** The domains do not all cover every
cell. In Butte County, the WRI score has data in 535,657 cells. Air
quality, communities, infrastructure and livelihoods cover about half of
those, and iconic places covers just 54 cells. A domain mean describes
only the cells where that domain exists. Where cells are missing, the
WRI score averages the domains that are present. That is why “Sense of
place” equals iconic species almost everywhere in Butte.

``` r

as.data.frame(butte)[1:11, c("domain_label", "mean", "west_median",
                             "west_percentile", "n_cells")]
#>        domain_label mean west_median west_percentile n_cells
#> 1         WRI score 75.3        73.2           76.40  535657
#> 2       Air quality 77.0        75.3           74.27  273652
#> 3       Communities 81.7        74.9           81.04  273652
#> 4    Infrastructure 69.6        57.3           86.29  273652
#> 5       Livelihoods 75.0        79.2           33.34  273652
#> 6  Natural habitats 71.4        72.6           44.74  342951
#> 7    Sense of place 72.2          NA              NA  535657
#> 8     Iconic places 53.5        84.3            7.96      54
#> 9    Iconic species 72.2        79.1            9.51  535657
#> 10          Species 84.3        85.5           12.27  535657
#> 11            Water 70.2        58.9           91.51  535657
```

The full table has these columns: `place`, `domain`, `domain_label`,
`subdomain`, `dimension`, `id`, `label`, `mean`, `median`, `q25`, `q75`,
`west_median`, `diff_vs_west`, `west_percentile`, `n_cells`, `units`,
`scale` and `computed`.
[`as.data.frame()`](https://rspatial.github.io/terra/reference/as.data.frame.html)
drops the class, for export with
[`write.csv()`](https://rdrr.io/r/utils/write.table.html).

## Plot a profile

``` r

plot(butte)                         # lollipop chart (wri_plot_profile)
plot(butte, type = "scorecard")     # tile heatmap (wri_plot_scorecard)
```

![Lollipop chart of Butte County: one row per domain sorted by score,
dots for the county mean and gray ticks for the West-wide median, in
panels by dimension.](gallery-profile.png)

In the lollipop chart, each dot is the place’s mean, the gray tick is
the West-wide median, and the stem shows the gap between them. The dark
vertical line is the place’s WRI score. Several dimensions become
side-by-side panels. Options:

``` r

wri_plot_profile(butte, full_scale = TRUE)   # full 0-100 axis, stems from 0
wri_plot_profile(butte, show_west = FALSE, title = "Butte County, CA")
wri_plot_scorecard(butte, show_west = TRUE)  # difference from West under each score
```

Both functions also accept a plain data frame with at least `domain`,
`dimension` and `mean` columns. You can use them for your own numbers.

## Compare places: `wri_compare()`

[`wri_compare()`](https://ignitr-package.github.io/firex/reference/wri_compare.md)
profiles several places and stacks the results. All names are resolved
before anything is downloaded, so a typo fails fast:

``` r

cmp <- wri_compare(c("Butte County, CA", "Boulder County, CO"),
                   include = "domain_score")
cmp
#> WRI comparison · 2 places · scores 0-100 (0-1 dimensions x 100)
#>
#> Domain score    Butte County, CA Boulder Count...   West
#> WRI score                   75.3             76.0   73.2
#> Air quality                 77.0             79.7   75.3
#> Communities                 81.7             84.9   74.9
#> Infrastructure              69.6             66.9   57.3
#> Livelihoods                 75.0             82.9   79.2
#> Natural habitats            71.4             74.2   72.6
#> Sense of place              72.2             73.9      -
#>   Iconic places             53.5             76.8   84.3
#>   Iconic species            72.2             73.8   79.1
#> Species                     84.3             84.2   85.5
#> Water                       70.2             65.5   58.9
#>
#> Highest WRI score: Boulder County, CO (76.0).

plot(cmp)                            # Cleveland dot plot (wri_plot_compare)

# With the default `include`, any dimension can be compared
cmp_all <- wri_compare(c("Butte County, CA", "Boulder County, CO"))
plot(cmp_all, dimension = "resistance")
```

![Dot plot of domain scores for Butte County CA, Boulder County CO and
Missoula County MT, with gray ticks at the West-wide
medians.](gallery-compare.png)

Up to three places share one panel and are labelled directly. More
places become small multiples. `places` can also be an `sf` or
`SpatVector`, with one place per feature named by its `name` column, or
a list of areas.

**Many places in one region.** Fetch the region once and pass it as
`raster`. Every place is then cut from it instead of downloaded
separately:

``` r

ids <- c("WRI_score", wri_layers(level = "domain")$id)
mt <- wri_get(ids, aoi = "Montana", res = 270)
counties <- wri_boundaries("county", states = "MT")
cmp_mt <- wri_compare(counties[1:6, ], raster = mt, include = "domain_score")
```

For a table of one or two layers over dozens or hundreds of places,
[`wri_extract()`](https://ignitr-package.github.io/firex/reference/wri_extract.md)
is lighter than full profiles. See
[`vignette("analysis-recipes", package = "firex")`](https://ignitr-package.github.io/firex/articles/analysis-recipes.md).

## Offline example

Profiles also work on any raster whose layers are named by WRI id. This
is handy for testing, or for rasters you saved earlier:

``` r

ids <- c("WRI_score", "water_domain_score", "species_domain_score")
r <- terra::rast(nrows = 20, ncols = 20, nlyrs = 3,
                 xmin = -2e6, xmax = -2e6 + 1800,
                 ymin = 2e6, ymax = 2e6 + 1800, crs = "EPSG:5070")
terra::values(r) <- runif(1200, 50, 90)
names(r) <- ids
p <- wri_profile(NULL, raster = r, name = "Example area")
p
```
