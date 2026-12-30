# Package index

## Discover

What is in the index, and how it fits together.

- [`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md)
  : List the layers in the Wildfire Resilience Index
- [`print(`*`<wri_layers>`*`)`](https://ignitr-package.github.io/firex/reference/print.wri_layers.md)
  : Print a WRI layer listing
- [`wri_search()`](https://ignitr-package.github.io/firex/reference/wri_search.md)
  : Search the WRI layers by keyword
- [`wri_describe()`](https://ignitr-package.github.io/firex/reference/wri_describe.md)
  : Describe a WRI layer
- [`wri_tree()`](https://ignitr-package.github.io/firex/reference/wri_tree.md)
  : Print the structure of the Wildfire Resilience Index
- [`wri_domains()`](https://ignitr-package.github.io/firex/reference/wri_domains.md)
  : The eight WRI domains
- [`wri_children()`](https://ignitr-package.github.io/firex/reference/wri_children.md)
  [`wri_parent()`](https://ignitr-package.github.io/firex/reference/wri_children.md)
  : Navigate the WRI hierarchy
- [`wri_check_availability()`](https://ignitr-package.github.io/firex/reference/wri_check_availability.md)
  : Check that WRI layers are reachable on KNB

## Places

Turn place names or coordinates into areas of interest (bundled
boundaries, optional geocoding).

- [`wri_place()`](https://ignitr-package.github.io/firex/reference/wri_place.md)
  : Turn place names into polygons
- [`wri_point()`](https://ignitr-package.github.io/firex/reference/wri_point.md)
  : Buffered points from coordinates
- [`wri_place_names()`](https://ignitr-package.github.io/firex/reference/wri_place_names.md)
  : Browse the bundled place names
- [`wri_boundaries()`](https://ignitr-package.github.io/firex/reference/wri_boundaries.md)
  : Bundled state, province and county boundaries
- [`wri_study_area()`](https://ignitr-package.github.io/firex/reference/wri_study_area.md)
  : Outline of the WRI study area

## Retrieve

Stream layers from KNB at any resolution, cache them, or download whole
files.

- [`wri_get()`](https://ignitr-package.github.io/firex/reference/wri_get.md)
  : Fetch several WRI layers as one aligned raster stack
- [`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md)
  : Get a WRI raster layer
- [`wri_get_domain()`](https://ignitr-package.github.io/firex/reference/wri_get_domain.md)
  : Fetch all layers of a domain
- [`wri_download()`](https://ignitr-package.github.io/firex/reference/wri_download.md)
  : Download complete WRI layers
- [`wri_vsi_path()`](https://ignitr-package.github.io/firex/reference/wri_vsi_path.md)
  : GDAL virtual file system path for WRI layers
- [`wri_cache_dir()`](https://ignitr-package.github.io/firex/reference/wri_cache_dir.md)
  : Where firex caches retrieved rasters
- [`wri_cache_list()`](https://ignitr-package.github.io/firex/reference/wri_cache_list.md)
  : List cached rasters
- [`wri_cache_clear()`](https://ignitr-package.github.io/firex/reference/wri_cache_clear.md)
  : Delete cached rasters

## Analyze

Report cards, place summaries, statistics and West-wide benchmarks.

- [`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md)
  [`print(`*`<wri_profile>`*`)`](https://ignitr-package.github.io/firex/reference/wri_profile.md)
  [`plot(`*`<wri_profile>`*`)`](https://ignitr-package.github.io/firex/reference/wri_profile.md)
  [`as.data.frame(`*`<wri_profile>`*`)`](https://ignitr-package.github.io/firex/reference/wri_profile.md)
  : Profile of a place across all WRI domains (a "report card")
- [`wri_compare()`](https://ignitr-package.github.io/firex/reference/wri_compare.md)
  [`print(`*`<wri_comparison>`*`)`](https://ignitr-package.github.io/firex/reference/wri_compare.md)
  [`plot(`*`<wri_comparison>`*`)`](https://ignitr-package.github.io/firex/reference/wri_compare.md)
  [`as.data.frame(`*`<wri_comparison>`*`)`](https://ignitr-package.github.io/firex/reference/wri_compare.md)
  : Profiles of several places, side by side
- [`wri_extract()`](https://ignitr-package.github.io/firex/reference/wri_extract.md)
  : Values (or summaries) of layers for places
- [`wri_stats()`](https://ignitr-package.github.io/firex/reference/wri_stats.md)
  : Summary statistics for each layer
- [`wri_benchmarks()`](https://ignitr-package.github.io/firex/reference/wri_benchmarks.md)
  : West-wide benchmark statistics for every WRI layer
- [`wri_relative()`](https://ignitr-package.github.io/firex/reference/wri_relative.md)
  : Values relative to the West (or to the area itself)
- [`wri_classify()`](https://ignitr-package.github.io/firex/reference/wri_classify.md)
  : Classify scores into ordered classes
- [`wri_hotspots()`](https://ignitr-package.github.io/firex/reference/wri_hotspots.md)
  : Hotspots: the lowest (or highest) scoring share of an area
- [`wri_correlation()`](https://ignitr-package.github.io/firex/reference/wri_correlation.md)
  [`print(`*`<wri_correlation>`*`)`](https://ignitr-package.github.io/firex/reference/wri_correlation.md)
  [`plot(`*`<wri_correlation>`*`)`](https://ignitr-package.github.io/firex/reference/wri_correlation.md)
  : Correlation between layers
- [`wri_as_df()`](https://ignitr-package.github.io/firex/reference/wri_as_df.md)
  : Raster cells as a data.frame

## Visualize

Publication-ready static maps and charts (ggplot2), palettes and theme.

- [`wri_map()`](https://ignitr-package.github.io/firex/reference/wri_map.md)
  : Map a WRI layer
- [`wri_map_grid()`](https://ignitr-package.github.io/firex/reference/wri_map_grid.md)
  : Small-multiple maps of several WRI layers
- [`wri_map_domains()`](https://ignitr-package.github.io/firex/reference/wri_map_domains.md)
  : Map all WRI domain scores at once
- [`wri_map_bivariate()`](https://ignitr-package.github.io/firex/reference/wri_map_bivariate.md)
  : Bivariate map of two WRI layers
- [`wri_plot_profile()`](https://ignitr-package.github.io/firex/reference/wri_plot_profile.md)
  : Plot a place profile (report card) as a lollipop chart
- [`wri_plot_scorecard()`](https://ignitr-package.github.io/firex/reference/wri_plot_scorecard.md)
  : Scorecard heatmap of a place profile
- [`wri_plot_compare()`](https://ignitr-package.github.io/firex/reference/wri_plot_compare.md)
  : Compare places domain by domain
- [`wri_plot_distribution()`](https://ignitr-package.github.io/firex/reference/wri_plot_distribution.md)
  : Distribution of WRI values (histogram)
- [`wri_plot_correlation()`](https://ignitr-package.github.io/firex/reference/wri_plot_correlation.md)
  : Plot a correlation matrix as a lower-triangle heatmap
- [`wri_plot_structure()`](https://ignitr-package.github.io/firex/reference/wri_plot_structure.md)
  : The structure of the Wildfire Resilience Index (sunburst)
- [`wri_palette()`](https://ignitr-package.github.io/firex/reference/wri_palette.md)
  : WRI colour palettes
- [`theme_wri()`](https://ignitr-package.github.io/firex/reference/theme_wri.md)
  : The firex ggplot2 theme
- [`scale_fill_wri_c()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_c.md)
  : Continuous WRI fill scale
- [`scale_fill_wri_d()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_d.md)
  : Discrete (classified) WRI fill scale
- [`scale_fill_wri_diverging()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_diverging.md)
  : Diverging WRI fill scale
- [`scale_colour_wri_domain()`](https://ignitr-package.github.io/firex/reference/scale_colour_wri_domain.md)
  [`scale_color_wri_domain()`](https://ignitr-package.github.io/firex/reference/scale_colour_wri_domain.md)
  [`scale_fill_wri_domain()`](https://ignitr-package.github.io/firex/reference/scale_colour_wri_domain.md)
  : Domain colour scales

## Interactive

Leaflet maps and the point-and-click explorer app.

- [`wri_map_interactive()`](https://ignitr-package.github.io/firex/reference/wri_map_interactive.md)
  : Interactive web map of WRI layers
- [`wri_explorer()`](https://ignitr-package.github.io/firex/reference/wri_explorer.md)
  : Explore the WRI in your browser

## Formulas

The published WRI formulas, for rebuilding scores and what-if scenarios.

- [`wri_dimension_score()`](https://ignitr-package.github.io/firex/reference/wri_dimension_score.md)
  : Dimension score (status, resistance or recovery) from indicators
- [`wri_resilience()`](https://ignitr-package.github.io/firex/reference/wri_resilience.md)
  : Resilience from resistance and recovery
- [`wri_domain_score()`](https://ignitr-package.github.io/firex/reference/wri_domain_score.md)
  : Domain score from status and resilience
- [`wri_composite()`](https://ignitr-package.github.io/firex/reference/wri_composite.md)
  : WRI score (composite) from domain scores

## Legacy 0.1 API

The original STAC catalog functions, kept with unchanged arguments.

- [`wri_overview()`](https://ignitr-package.github.io/firex/reference/wri_overview.md)
  : Read the WRI STAC catalog
- [`print(`*`<wri_overview>`*`)`](https://ignitr-package.github.io/firex/reference/print.wri_overview.md)
  : Print a WRI overview summary
- [`wri_overview_df()`](https://ignitr-package.github.io/firex/reference/wri_overview_df.md)
  : Get the WRI STAC catalog as a data frame
- [`layer_info()`](https://ignitr-package.github.io/firex/reference/layer_info.md)
  : Get metadata for one WRI layer
- [`query_stac_flexible()`](https://ignitr-package.github.io/firex/reference/query_stac_flexible.md)
  : Query STAC items flexibly by any property
