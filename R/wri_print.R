# =============================================================================
# S3 method: printing wri_overview objects (summary view)
# =============================================================================

#' Print a WRI overview summary
#'
#' Prints a compact summary of the collections and layer metadata in a
#' `wri_overview` object.
#'
#' @param x A `wri_overview` object.
#' @param ... Additional arguments passed to the S3 method. Currently unused.
#'
#' @return `x`, invisibly (called for its side effect of printing).
#'
#' @examples
#' print(wri_overview(fresh = FALSE))
#'
#' @family legacy
#' @export
print.wri_overview <- function(x, ...) {
  values <- function(v) sort(unique(unname(unlist(v %||% character()))))
  line <- function(name, v) {
    cat(name, " (", length(v), "): ", paste(v, collapse = ", "), "\n", sep = "")
  }

  cat("WRI DATA SUMMARY\n")
  cat("-------------------\n")
  if (!is.null(x$built_at)) {
    cat("Read at: ", format(x$built_at), "\n", sep = "")
  }

  cols <- x$data$collections
  if (is.null(cols) || length(cols) == 0) {
    cat("Collections: 0\n")
    return(invisible(x))
  }

  cat("Layer ID naming convention: <domain>_<dimension>[_<indicator>]\n")
  line("Collections", names(cols))

  sums <- cols[[1]]$collection$summaries
  if (is.null(sums)) {
    cat("No collection summaries found.\n")
    return(invisible(x))
  }

  line("Unique wri_domain values", values(sums$wri_domain))
  line("Unique data_type values", values(sums$data_type))
  line("Unique wri_dimension values", values(sums$wri_dimension))
  cat("Total layers available: ", length(x$data$items), "\n", sep = "")
  cat("Browse them with wri_layers(); explain one with wri_describe(\"<id>\").\n")
  invisible(x)
}
