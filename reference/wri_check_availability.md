# Check that WRI layers are reachable on KNB

Sends a lightweight HTTP \`HEAD\` request for each layer's
Cloud-Optimized GeoTIFF (nothing is downloaded) and reports whether it
is available, its size on the server and when it was last modified.
Useful before a long analysis, or to diagnose a failed \[wri_get()\].
Needs an internet connection.

## Usage

``` r
wri_check_availability(ids = NULL, timeout = 10, quiet = FALSE)
```

## Arguments

- ids:

  Layer ids (character vector or a \[wri_layers()\] table). \`NULL\`
  (default) checks every layer.

- timeout:

  Seconds to wait for each server response.

- quiet:

  Logical. Suppress the one-line summary message.

## Value

A data frame with columns \`id\`, \`url\`, \`available\` (logical),
\`status_code\` (integer HTTP status, \`NA\` if the request failed),
\`size_mb_remote\` (numeric, MB = 10^6 bytes) and \`last_modified\`
(POSIXct, UTC).

## See also

Other discover:
[`print.wri_layers()`](https://ignitr-package.github.io/firex/reference/print.wri_layers.md),
[`wri_children()`](https://ignitr-package.github.io/firex/reference/wri_children.md),
[`wri_describe()`](https://ignitr-package.github.io/firex/reference/wri_describe.md),
[`wri_domains()`](https://ignitr-package.github.io/firex/reference/wri_domains.md),
[`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md),
[`wri_search()`](https://ignitr-package.github.io/firex/reference/wri_search.md),
[`wri_tree()`](https://ignitr-package.github.io/firex/reference/wri_tree.md)

## Examples

``` r
# \donttest{
if (interactive()) {
  wri_check_availability("WRI_score")
  wri_check_availability(wri_layers(domain = "water"))
}
# }
```
