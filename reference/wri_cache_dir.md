# Where firex caches retrieved rasters

The cache is \*\*opt-in\*\*: firex only writes here when you call
\[get_layer()\] / \[wri_get()\] with \`cache = TRUE\`, or set
\`options(firex.cache = TRUE)\`. Cached requests are re-used instantly
in later sessions. The location is \`tools::R_user_dir("firex",
"cache")\` unless you set \`options(firex.cache_dir = "\<folder\>")\`.

## Usage

``` r
wri_cache_dir()
```

## Value

The cache directory path (character). It may not exist yet.

## See also

Other cache:
[`wri_cache_clear()`](https://ignitr-package.github.io/firex/reference/wri_cache_clear.md),
[`wri_cache_list()`](https://ignitr-package.github.io/firex/reference/wri_cache_list.md)

## Examples

``` r
wri_cache_dir()
#> [1] "/home/runner/.cache/R/firex"
```
