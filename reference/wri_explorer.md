# Explore the WRI in your browser

Opens the \*\*WRI Explorer\*\*, a point-and-click Shiny app for browsing
the Wildfire Resilience Index without writing code:

## Usage

``` r
wri_explorer(
  launch.browser = interactive(),
  layer = "WRI_score",
  place = NULL,
  port = NULL,
  ...
)
```

## Arguments

- launch.browser:

  Open the app in a web browser (default: in interactive sessions).
  Passed to \[shiny::runApp()\].

- layer:

  Layer id selected at start (default \`"WRI_score"\`).

- place:

  Optional place name shown at start, e.g. \`"Butte County, CA"\`.

- port:

  Port to serve the app on; \`NULL\` picks a free one.

- ...:

  Further arguments to \[shiny::runApp()\], e.g. \`host\`.

## Value

Called for its side effect of running the app; returns the value the app
was stopped with, invisibly.

## Details

\* \*\*Map\*\*: pick a domain and a layer, type a place (a state, a
county such as "Butte County, CA", a city, or any place OpenStreetMap
knows) and see the scores on an interactive map
(\[wri_map_interactive()\]), with light, satellite and terrain basemaps.
\* \*\*Profile\*\*: a report card for the place across all eight domains
(\[wri_profile()\]) with a chart and a table, compared with the West. \*
\*\*Layer info\*\*: what the selected layer measures, how it is
computed, its source and download link (\[wri_describe()\]). \*
\*\*About\*\*: the index and its credits.

Data are streamed from KNB as you go, so the explorer needs an internet
connection. Whole-West maps use coarse overviews and take a few seconds;
finer resolutions are available once a place is chosen.

## See also

Other interactive:
[`wri_map_interactive()`](https://ignitr-package.github.io/firex/reference/wri_map_interactive.md)

## Examples

``` r
# \donttest{
if (interactive()) {
  wri_explorer()
  wri_explorer(layer = "water_domain_score", place = "Butte County, CA")
}
# }
```
