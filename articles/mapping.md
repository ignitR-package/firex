# Mapping the WRI

firex draws maps with ggplot2 (static, for papers and reports) and
leaflet (interactive, for exploring). Every static map function returns
a ggplot object. You can print it, add layers with `+`, or save it with
[`ggplot2::ggsave()`](https://ggplot2.tidyverse.org/reference/ggsave.html).

``` r

library(firex)
```

Every map uses the same colour rules:

- **Scores** use one sequential blue ramp. Light is low resilience and
  dark is high resilience.
- **Compared with the West** uses a diverging ramp. Red is below the
  West-wide median, gray is about the same, and blue is above.
- **Domains** have fixed identity colours (`wri_palette("domains")`).
  They are used only in charts, never on maps.

## One layer: `wri_map()`

Give
[`wri_map()`](https://ignitr-package.github.io/firex/reference/wri_map.md)
a layer id and, optionally, an area. The layer is fetched with
`res = "auto"`, the finest resolution that keeps the map within
`getOption("firex.max_cells", 4e6)` cells (see
[`?get_layer`](https://ignitr-package.github.io/firex/reference/get_layer.md)
for how coarse cells are computed):

``` r

wri_map("WRI_score")                                    # whole West, ~2.5 s
wri_map("WRI_score", aoi = "Butte County, CA")          # native 90 m, ~3 s
wri_map("water_domain_score", aoi = "Colorado")
wri_map("WRI_score", aoi = c(-123, 38, -121, 40), aoi_crs = 4326)  # a bbox
```

![WRI score across the West: state outlines over a blue raster, darker
where resilience is higher.](gallery-west.png)

The map shows state lines, plus county lines for areas under about 900
km across. It draws the outline of your area, a horizontal legend, and a
caption that names the layer. Common adjustments:

``` r

wri_map("WRI_score", aoi = "Oregon",
        title = "Wildfire resilience in Oregon",
        subtitle = NA,                 # NA drops the automatic subtitle
        legend_title = "WRI score",
        boundaries = "county",         # "auto", "state", "county" or "none"
        limits = "full",               # whole 0-100 range instead of a stretch
        palette = "viridis")           # or "mako", "inferno"
```

By default the colours stretch over the 2nd–98th percentile of the
values shown, so differences inside the area are visible. Use
`limits = "full"` or two numbers when several maps must share a scale.

You can also give
[`wri_map()`](https://ignitr-package.github.io/firex/reference/wri_map.md)
a raster you already have. Only its first layer is mapped:

``` r

x <- wri_get("water_domain_score", aoi = "Butte County, CA")
wri_map(x)
```

## Compared with the West: `relative = TRUE`

A relative map subtracts the West-wide median of the layer (see
[`wri_benchmarks()`](https://ignitr-package.github.io/firex/reference/wri_benchmarks.md)).
Each cell then reads as “how much above or below a typical place in the
West”:

``` r

wri_map("water_domain_score", aoi = "Colorado", relative = TRUE)
```

The limits are symmetric around zero, so the two arms of the ramp are
comparable.
[`wri_relative()`](https://ignitr-package.github.io/firex/reference/wri_relative.md)
gives you the same difference as a raster. `benchmark = "aoi"` compares
each cell with the area’s own median instead.

## Classified maps: `classify`

`classify = TRUE` (or `"west"`) cuts values into five classes, from
“Lowest fifth” to “Highest fifth” of the West, using the West-wide
distribution firex ships for every layer. A class therefore says how a
cell ranks against the whole study area, not just against your area.
`classify = "absolute"` uses fixed 20-point bands (“Very low” to “Very
high”; 0.2 bands on 0–1 layers), and a numeric vector sets your own
breaks:

``` r

wri_map("WRI_score", aoi = "Montana", classify = TRUE)
wri_map("WRI_score", aoi = "Montana", classify = c(0, 65, 70, 75, 80, 100))
```

Most of the West scores between about 65 and 80 on the WRI score, so
fixed 20-point bands put most cells in one or two classes; that is why
West fifths are the default. For quantile classes of your own area, use
`wri_classify(x, breaks = 5)` (see the analysis recipes).

## Small multiples: `wri_map_grid()` and `wri_map_domains()`

[`wri_map_grid()`](https://ignitr-package.github.io/firex/reference/wri_map_grid.md)
draws one panel per layer with one shared legend:

``` r

wri_map_grid(c("water_status", "water_resistance", "water_resilience"),
             aoi = "Oregon")

# Each panel on its own colour stretch, with custom panel labels
wri_map_grid(c("water_status", "species_status"), aoi = "Oregon",
             shared_scale = FALSE, labels = c("Water", "Species"), ncol = 2)
```

[`wri_map_domains()`](https://ignitr-package.github.io/firex/reference/wri_map_domains.md)
fetches the domain scores and the WRI score for an area. It draws them
in the fixed domain order. Sense of place is the mean of its two
sub-domains, as in the WRI formula:

``` r

wri_map_domains("Sonoma County, CA")    # 9 panels, ~13 s
```

![Nine small maps of Sonoma County: the eight domain scores and the WRI
score on one shared colour scale.](gallery-domains.png)

## Two layers at once: `wri_map_bivariate()`

A bivariate map colours each cell by its class on two layers. For
example, it can show where natural-habitat status is high but resilience
is low. Each layer is cut into terciles (`n = 3`) within the mapped
area, and the 3×3 key is drawn beside the map:

``` r

x <- wri_get(c("natural_habitats_status", "natural_habitats_resilience"),
             aoi = "Shasta County, CA", res = 270)
wri_map_bivariate(x[[1]], x[[2]], labels = c("Status", "Resilience"))

# Or give ids and an area directly
wri_map_bivariate("communities_domain_score", "natural_habitats_domain_score",
                  aoi = "California")
```

![Bivariate map of Shasta County coloured by natural habitat status and
resilience terciles, with a 3 by 3 colour key.](gallery-bivariate.png)

The default palette `"BlueOr"` was chosen to stay distinguishable with
colour-vision deficiency. `palette = "DkBlue"` gives Joshua Stevens’
pink × blue scheme. `n = 2` and `n = 4` are also available (4 only with
`"BlueOr"`).

## Your own ggplot

The building blocks are exported, so you can make any map or chart match
the house style.
[`wri_as_df()`](https://ignitr-package.github.io/firex/reference/wri_as_df.md)
turns a raster into a data frame and thins it to about `max_cells`
cells:

``` r

library(ggplot2)
x <- wri_get("WRI_score", aoi = "Butte County, CA", res = 270)
ggplot(wri_as_df(x), aes(x, y, fill = WRI_score)) +
  geom_raster() +
  scale_fill_wri_c(limits = c(60, 85)) +
  coord_equal(expand = FALSE) +
  labs(title = "WRI score, Butte County",
       caption = "Data: Wildfire Resilience Index (NCEAS), layer WRI_score") +
  theme_wri(map = TRUE)
```

- [`wri_palette()`](https://ignitr-package.github.io/firex/reference/wri_palette.md)
  gives hex colours: `"wri"`, `"diverging"`, `"domains"`, `"classes"`,
  `"bivariate"`, `"viridis"`, `"mako"` and `"inferno"`.
- The scales are
  [`scale_fill_wri_c()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_c.md)
  (continuous),
  [`scale_fill_wri_d()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_d.md)
  (classes),
  [`scale_fill_wri_diverging()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_diverging.md),
  [`scale_fill_wri_domain()`](https://ignitr-package.github.io/firex/reference/scale_colour_wri_domain.md)
  and
  [`scale_colour_wri_domain()`](https://ignitr-package.github.io/firex/reference/scale_colour_wri_domain.md).
- [`theme_wri()`](https://ignitr-package.github.io/firex/reference/theme_wri.md)
  is a quiet theme. `theme_wri(map = TRUE)` drops the axes and the grid.

Save a map at print size with
`ggplot2::ggsave("map.png", wri_map("WRI_score"), width = 8, height = 7.2, dpi = 300)`.

## Interactive maps: `wri_map_interactive()`

[`wri_map_interactive()`](https://ignitr-package.github.io/firex/reference/wri_map_interactive.md)
draws layers on a zoomable leaflet map. It needs the leaflet package.
The map includes a legend, a scale bar, the outline of your area and,
for several layers, a layer switcher:

``` r

wri_map_interactive("WRI_score", aoi = "Butte County, CA")

# Several layers and a basemap switcher (a named vector sets the labels)
wri_map_interactive(c("water_domain_score", "species_domain_score"),
                    aoi = "Oregon",
                    basemap = c(Light = "Esri.WorldGrayCanvas",
                                Satellite = "Esri.WorldImagery"))

# Above or below the West, on a diverging palette
wri_map_interactive("WRI_score", relative = TRUE)
```

The default basemap is `"Esri.WorldGrayCanvas"`. CARTO basemaps
(`"CartoDB.*"`) now need an API key. Rasters are resampled to Web
Mercator and reduced to about `max_mb` megabytes per layer (3 by
default), which keeps the map fast and small enough to save with
[`htmlwidgets::saveWidget()`](https://rdrr.io/pkg/htmlwidgets/man/saveWidget.html).
Use the original raster for analysis, not the map. Colours stretch over
the values in view. `limits = "fixed"` uses the layer’s full valid
range.

## The explorer app: `wri_explorer()`

``` r

wri_explorer()
wri_explorer(layer = "water_domain_score", place = "Butte County, CA")
```

The explorer is a Shiny app with all of the above behind a sidebar. You
can pick a domain and a layer, type a place, and choose a resolution.
The Map tab shows the leaflet map, the Profile tab shows the place
report card, and the Layer info tab shows
[`wri_describe()`](https://ignitr-package.github.io/firex/reference/wri_describe.md).
It needs shiny and leaflet, plus bslib for the nicer layout, and an
internet connection.
