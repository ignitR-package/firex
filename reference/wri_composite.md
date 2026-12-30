# WRI score (composite) from domain scores

Combines domain scores into the overall Wildfire Resilience Index
exactly as the WRI pipeline does: the unweighted mean of the 8 domain
scores, ignoring missing domains cell by cell. The two sense-of-place
sub-domains are averaged first (\`sense_of_place = mean(iconic_places,
iconic_species)\`), so they count as one domain.

## Usage

``` r
wri_composite(..., na.rm = TRUE, weights = NULL)
```

## Arguments

- ...:

  Domain scores on 0-100, named by domain: numerics, single-layer
  \`SpatRaster\`s, a named list of them, or one multi-layer
  \`SpatRaster\` whose layer names are domain-score ids. A \`WRI_score\`
  layer, if present, is ignored.

- na.rm:

  Logical. \`TRUE\` (default, as in the pipeline) averages the available
  domains; \`FALSE\` gives \`NA\` wherever any domain is missing.

- weights:

  Optional named numeric vector of domain weights (names = domain ids,
  e.g. \`c(water = 2)\`); unnamed domains get weight 1. Weights are
  normalised over the domains available in each cell. \`NULL\` (default)
  = the published, unweighted index.

## Value

A numeric vector or single-layer \`SpatRaster\` named \`"WRI_score"\` on
0-100.

## Details

Inputs are matched by name, so any order works and labels or layer ids
are fine: \`water\`, \`"Air quality"\`, \`water_domain_score\`,
\`sense_of_place_iconic_places_domain_score\`. The easiest call is
\`wri_composite(wri_get(\<domain score ids\>, aoi = ...))\`.

Supplying fewer than 8 domains is allowed (e.g. to see the index without
one domain) but gives a warning, because the result is then not the
published WRI score. Use \`weights\` for a custom, weighted index.

## See also

Other formulas:
[`wri_dimension_score()`](https://ignitr-package.github.io/firex/reference/wri_dimension_score.md),
[`wri_domain_score()`](https://ignitr-package.github.io/firex/reference/wri_domain_score.md),
[`wri_resilience()`](https://ignitr-package.github.io/firex/reference/wri_resilience.md)

## Examples

``` r
scores <- c(air_quality = 75, communities = 60, infrastructure = 70,
            livelihoods = 65, natural_habitats = 80, iconic_places = 84,
            iconic_species = 78, species = 77, water = 69)
wri_composite(as.list(scores))
#> [1] 72.125

# Same thing, by hand: sense of place is the mean of its two sub-domains
mean(c(75, 60, 70, 65, 80, mean(c(84, 78)), 77, 69))
#> [1] 72.125

# A what-if index that doubles the weight of water
wri_composite(as.list(scores), weights = c(water = 2))
#> [1] 71.77778

# \donttest{
if (interactive()) {
  ids <- wri_layers(level = "domain")$id
  r <- wri_get(ids, aoi = "Butte County, CA", res = "auto")
  wri_composite(r)
}
# }
```
