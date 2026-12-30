# Fetch all layers of a domain

A shortcut for \[wri_get()\] over one domain (or sense-of-place
sub-domain).

## Usage

``` r
wri_get_domain(
  domain,
  aoi = NULL,
  ...,
  level = c("dimension", "indicator", "all")
)
```

## Arguments

- domain:

  Domain name or id, e.g. \`"water"\`, \`"Air quality"\`,
  \`"iconic_species"\`; several are allowed. See \[wri_domains()\].

- aoi:

  Area of interest; see \[get_layer()\].

- ...:

  Passed to \[wri_get()\]: \`aoi_crs\`, \`mask\`, \`res\`, \`cache\`,
  \`quiet\`.

- level:

  Which layers: \`"dimension"\` (default: the domain score plus the
  status / resistance / recovery / resilience aggregates),
  \`"indicator"\` (the underlying indicators) or \`"all"\`.

## Value

A multi-layer \[terra::SpatRaster\] named by layer id.

## See also

Other retrieve:
[`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md),
[`wri_download()`](https://ignitr-package.github.io/firex/reference/wri_download.md),
[`wri_get()`](https://ignitr-package.github.io/firex/reference/wri_get.md),
[`wri_vsi_path()`](https://ignitr-package.github.io/firex/reference/wri_vsi_path.md)

## Examples

``` r
# \donttest{
if (interactive()) {
  water <- wri_get_domain("water", aoi = "Lake County, OR", res = "auto")
  names(water)
}
# }
```
