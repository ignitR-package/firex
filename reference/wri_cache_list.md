# List cached rasters

Only files firex wrote to \[wri_cache_dir()\] are listed (and removed by
\[wri_cache_clear()\]): other files in that folder are left alone.

## Usage

``` r
wri_cache_list()
```

## Value

A data frame with one row per cached raster: \`id\`, \`res_m\` (cell
size in metres), \`masked\`, \`aoi\` (\`"whole layer"\` or \`"custom
area"\`), \`size_mb\`, \`created\` and \`file\`. Zero rows when the
cache is empty.

## See also

Other cache:
[`wri_cache_clear()`](https://ignitr-package.github.io/firex/reference/wri_cache_clear.md),
[`wri_cache_dir()`](https://ignitr-package.github.io/firex/reference/wri_cache_dir.md)

## Examples

``` r
wri_cache_list()
#> [1] id      res_m   masked  aoi     size_mb created file   
#> <0 rows> (or 0-length row.names)
```
