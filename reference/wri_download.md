# Download complete WRI layers

Saves whole cloud-optimized GeoTIFFs to a folder - for offline work,
other software, or repeated full-resolution analysis. Most analyses do
not need this: \[get_layer()\] and \[wri_get()\] stream only the cells
you need. The full index is about 32 GB; individual layers range from a
few MB to several GB.

## Usage

``` r
wri_download(ids, dest_dir, overwrite = FALSE, quiet = FALSE, timeout = 3600)
```

## Arguments

- ids:

  Layer ids, or a \[wri_layers()\] data frame.

- dest_dir:

  Folder to save the files in (created if needed). Required: firex never
  picks a download location for you.

- overwrite:

  Re-download files that already exist in \`dest_dir\`.

- quiet:

  Suppress progress messages and download progress bars.

- timeout:

  Seconds allowed per file (large layers take a while); the session's
  \`options(timeout)\` is restored afterwards.

## Value

The local file paths, invisibly, named by layer id (\`NA\` for files
that failed to download, with a warning).

## See also

Other retrieve:
[`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md),
[`wri_get()`](https://ignitr-package.github.io/firex/reference/wri_get.md),
[`wri_get_domain()`](https://ignitr-package.github.io/firex/reference/wri_get_domain.md),
[`wri_vsi_path()`](https://ignitr-package.github.io/firex/reference/wri_vsi_path.md)

## Examples

``` r
# \donttest{
if (interactive()) {
  paths <- wri_download("WRI_score", dest_dir = tempdir())
  terra::rast(paths)
}
# }
```
