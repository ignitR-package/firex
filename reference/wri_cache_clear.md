# Delete cached rasters

Delete cached rasters

## Usage

``` r
wri_cache_clear(ask = interactive(), ids = NULL)
```

## Arguments

- ask:

  Ask for confirmation first (default: only in interactive sessions).

- ids:

  Optional layer ids; only their cached files are removed. \`NULL\`
  (default) clears everything.

## Value

The deleted file paths, invisibly.

## See also

Other cache:
[`wri_cache_dir()`](https://ignitr-package.github.io/firex/reference/wri_cache_dir.md),
[`wri_cache_list()`](https://ignitr-package.github.io/firex/reference/wri_cache_list.md)

## Examples

``` r
# Clears nothing unless something was cached with cache = TRUE
wri_cache_clear(ask = FALSE, ids = "no_such_layer")
#> Nothing to delete: the firex cache (/home/runner/.cache/R/firex) has no files for those layers.
```
