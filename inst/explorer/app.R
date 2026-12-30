# =============================================================================
# WRI Explorer: a Shiny app shipped with firex
#
# Launch with firex::wri_explorer(). It can also be run directly with
# shiny::runApp(system.file("explorer", package = "firex")).
#
# Everything here uses exported firex functions, so the app doubles as a
# worked example of the package API:
#   wri_layers() / wri_domains()  -> the domain and layer pickers
#   wri_place()                    -> the place box
#   wri_map_interactive()          -> the Map tab
#   wri_profile()                  -> the Profile tab
#   wri_describe()                 -> the Layer info tab
# Optional start-up choices come from options(firex.explorer.layer,
# firex.explorer.place), set (and restored) by wri_explorer().
# =============================================================================

if (!requireNamespace("firex", quietly = TRUE)) {
  stop("The WRI Explorer needs the firex package: install.packages(\"firex\").",
       call. = FALSE)
}

# ---- Static choices ---------------------------------------------------------

layers <- as.data.frame(firex::wri_layers())
domains <- tryCatch(firex::wri_domains(), error = function(e) NULL)
if (is.null(domains)) {
  ids <- unique(stats::na.omit(layers$domain))
  domains <- data.frame(domain = ids, label = ids, description = "")
}

domain_choices <- c("All domains" = "all",
                    stats::setNames(domains$domain, domains$label))

level_groups <- c(index = "Index", domain = "Domain score",
                  dimension = "Dimensions", indicator = "Indicators")

# Layer choices for a domain, as an option-grouped list (label -> id).
layer_choices <- function(domain) {
  d <- if (identical(domain, "all")) layers else
    layers[layers$domain %in% domain, , drop = FALSE]
  if (identical(domain, "all")) {
    grp <- ifelse(is.na(d$domain), "Index",
                  domains$label[match(d$domain, domains$domain)])
  } else {
    grp <- unname(level_groups[d$level])
  }
  out <- lapply(split(seq_len(nrow(d)), factor(grp, unique(grp))),
                function(i) stats::setNames(as.list(d$id[i]), d$label[i]))
  out[lengths(out) > 0]
}

res_choices <- c("Auto (fast)" = "auto", "1 km" = "1000", "500 m" = "500",
                 "Native 90 m" = "native")
res_value <- function(x) {
  switch(x, auto = "auto", native = NULL, as.numeric(x))
}
res_text <- function(x) {
  switch(x, auto = "\"auto\"", native = "NULL", x)
}
# Finer-than-auto reads are limited to places small enough to read quickly:
# at most this many cells per layer (a ~1,000 km2 county at 90 m is ~0.12 M;
# California at 90 m would be ~52 M per layer, times ~33 for a profile).
max_fine_cells <- 2e7
fine_cells <- function(v, x) {
  cell_m <- if (identical(x, "native")) 90 else as.numeric(x)
  area_m2 <- tryCatch(sum(terra::expanse(v, unit = "m")),
                      error = function(e) NA_real_)
  area_m2 / cell_m^2
}

basemaps <- c("Light gray" = "Esri.WorldGrayCanvas",
              "Satellite" = "Esri.WorldImagery",
              "Terrain" = "Esri.WorldTopoMap",
              "Streets" = "OpenStreetMap")

start_layer <- getOption("firex.explorer.layer", "WRI_score")
if (!start_layer %in% layers$id) start_layer <- "WRI_score"
start_place <- getOption("firex.explorer.place", "")
if (is.null(start_place)) start_place <- ""

title <- "WRI Explorer \u2014 firex"
use_bslib <- requireNamespace("bslib", quietly = TRUE)

# ---- UI ---------------------------------------------------------------------

controls <- list(
  shiny::selectInput("domain", "Domain", choices = domain_choices,
                     selected = "all"),
  shiny::uiOutput("domain_note"),
  shiny::selectInput("layer", "Layer", choices = layer_choices("all"),
                     selected = start_layer),
  shiny::textInput(
    "place", "Place", value = start_place,
    placeholder = "e.g. Butte County, CA \u00b7 Oregon \u00b7 Boise"
  ),
  shiny::actionButton("go", "Go", class = "btn-primary"),
  shiny::helpText("A state, county, city or any place OpenStreetMap knows.",
                  "Leave empty and press Go for the whole West."),
  shiny::selectInput("res", "Resolution", choices = res_choices,
                     selected = "auto"),
  shiny::checkboxInput(
    "relative", "Compare with the West (difference from its median)",
    value = FALSE
  ),
  shiny::actionButton("profile", "Profile this place",
                      icon = shiny::icon("chart-bar")),
  # Pressing Enter in the place box clicks Go
  shiny::tags$script(shiny::HTML(
    "$(document).on('keyup', '#place', function(e) {
       if (e.key === 'Enter') { $('#go').click(); }
     });"
  ))
)

map_tab <- list(
  shiny::uiOutput("map_title"),
  leaflet::leafletOutput("map", height = "68vh"),
  shiny::tags$details(
    shiny::tags$summary("R code for this map"),
    shiny::verbatimTextOutput("map_code")
  )
)

profile_tab <- list(
  shiny::uiOutput("profile_note"),
  shiny::plotOutput("profile_plot", height = "520px"),
  shiny::downloadButton("profile_csv", "Download table (CSV)"),
  shiny::tableOutput("profile_table")
)

info_tab <- list(shiny::verbatimTextOutput("layer_info"))

about_tab <- shiny::div(
  style = "max-width: 760px;",
  shiny::h4("The Wildfire Resilience Index"),
  shiny::p(
    "The Wildfire Resilience Index (WRI) measures how well people and",
    "nature across the western United States, British Columbia and Yukon",
    "can withstand and recover from wildfire. It combines eight domains",
    "(air quality, communities, infrastructure, livelihoods, natural",
    "habitats, sense of place, species and water) into one score from 0",
    "to 100, mapped on a 90 m grid. Higher always means more resilient."
  ),
  shiny::p(
    "Learn more at ",
    shiny::a("wildfireindex.org", href = "https://www.wildfireindex.org",
             target = "_blank"), "."
  ),
  shiny::h4("Credits"),
  shiny::tags$ul(
    shiny::tags$li("The index was developed at the National Center for",
                   "Ecological Analysis and Synthesis (NCEAS), UC Santa",
                   "Barbara."),
    shiny::tags$li("Data are hosted as Cloud-Optimized GeoTIFFs by the",
                   shiny::a("Knowledge Network for Biocomplexity (KNB)",
                            href = "https://knb.ecoinformatics.org",
                            target = "_blank"), "."),
    shiny::tags$li("Supported by the Gordon and Betty Moore Foundation."),
    shiny::tags$li("Place search beyond the bundled states and counties",
                   "uses OpenStreetMap Nominatim; basemaps by Esri and",
                   "OpenStreetMap contributors.")
  ),
  shiny::h4("Do more in R"),
  shiny::p("This app is built with the firex package. The same views in code:"),
  shiny::pre(paste(
    "library(firex)",
    "wri_layers(domain = \"water\")              # what is in the index",
    "butte <- wri_place(\"Butte County, CA\")    # a place",
    "wri_map_interactive(\"WRI_score\", aoi = butte)",
    "wri_profile(butte)                         # report card",
    "wri_map(\"water_domain_score\", aoi = butte) # publication map",
    sep = "\n"
  )),
  shiny::p(shiny::tags$small("firex version ",
                             as.character(utils::packageVersion("firex"))))
)

if (use_bslib) {
  ui <- bslib::page_sidebar(
    title = title,
    window_title = title,
    theme = bslib::bs_theme(version = 5, primary = "#0e3d7e"),
    sidebar = do.call(bslib::sidebar, c(list(width = 320), controls)),
    bslib::navset_card_underline(
      id = "tabs",
      bslib::nav_panel("Map", map_tab),
      bslib::nav_panel("Profile", profile_tab),
      bslib::nav_panel("Layer info", info_tab),
      bslib::nav_panel("About", about_tab)
    )
  )
} else {
  ui <- shiny::fluidPage(
    shiny::titlePanel(title, windowTitle = title),
    shiny::sidebarLayout(
      do.call(shiny::sidebarPanel, c(list(width = 3), controls)),
      shiny::mainPanel(
        width = 9,
        shiny::tabsetPanel(
          id = "tabs",
          shiny::tabPanel("Map", map_tab),
          shiny::tabPanel("Profile", profile_tab),
          shiny::tabPanel("Layer info", info_tab),
          shiny::tabPanel("About", about_tab)
        )
      )
    )
  )
}

# ---- Server -----------------------------------------------------------------

server <- function(input, output, session) {
  place <- shiny::reactiveVal(NULL)    # SpatVector or NULL (whole West)
  profile <- shiny::reactiveVal(NULL)  # last wri_profile()
  maps <- new.env(parent = emptyenv())  # widget cache: layer|place|res

  notify <- function(msg, type = "error") {
    shiny::showNotification(msg, type = type, duration = 8)
  }

  look_up <- function(txt) {
    txt <- trimws(txt)
    if (!nzchar(txt)) {
      place(NULL)
      return(invisible(NULL))
    }
    v <- tryCatch(firex::wri_place(txt, quiet = TRUE),
                  error = function(e) {
                    notify(conditionMessage(e))
                    NULL
                  })
    if (!is.null(v)) place(v)
    invisible(v)
  }
  if (nzchar(start_place)) look_up(start_place)
  shiny::observeEvent(input$go, look_up(input$place))

  place_label <- shiny::reactive({
    v <- place()
    if (is.null(v)) "the whole West" else paste(v$name, collapse = ", ")
  })

  # Keep the layer when it belongs to the new domain, else its domain score
  shiny::observeEvent(input$domain, {
    ch <- layer_choices(input$domain)
    ids <- unlist(ch, use.names = FALSE)
    keep <- if (isTRUE(input$layer %in% ids)) input$layer else ids[1]
    shiny::updateSelectInput(session, "layer", choices = ch, selected = keep)
  }, ignoreInit = TRUE)

  output$domain_note <- shiny::renderUI({
    if (identical(input$domain, "all")) return(NULL)
    txt <- domains$description[match(input$domain, domains$domain)]
    if (is.na(txt) || !nzchar(txt)) return(NULL)
    shiny::helpText(txt)
  })

  # Resolution actually used: finer than auto needs a place that is small
  # enough (a whole state at 90 m would stream gigabytes and hang the app)
  res_used <- shiny::reactive({
    if (input$res == "auto") return("auto")
    v <- place()
    if (is.null(v)) return("auto")
    n <- fine_cells(v, input$res)
    if (is.finite(n) && n > max_fine_cells) "auto" else input$res
  })
  shiny::observeEvent(list(input$res, place()), {
    if (input$res == "auto") return()
    if (is.null(place())) {
      notify(paste("Finer resolutions need a place: the whole West is",
                   "shown at Auto. Type a place and press Go."),
             type = "warning")
    } else if (!identical(res_used(), input$res)) {
      notify(paste(place_label(), "is too large to read at this",
                   "resolution in the app, so it is shown at Auto.",
                   "Use firex::wri_get() in R for full-resolution data."),
             type = "warning")
    }
  }, ignoreInit = TRUE)

  output$map_title <- shiny::renderUI({
    shiny::req(input$layer)
    lab <- layers$label[match(input$layer, layers$id)]
    shiny::tags$p(shiny::strong(lab), " \u00b7 ", place_label(),
                  if (isTRUE(input$relative)) " \u00b7 vs the West")
  })

  output$map <- leaflet::renderLeaflet({
    id <- shiny::req(input$layer)
    res <- res_used()
    rel <- isTRUE(input$relative)
    key <- paste(id, place_label(), res, rel, sep = "|")
    if (!is.null(maps[[key]])) return(maps[[key]])
    m <- shiny::withProgress(
      message = "Fetching the layer from KNB",
      detail = "whole-West maps take a few seconds",
      value = 0.3,
      tryCatch(
        firex::wri_map_interactive(id, aoi = place(), res = res_value(res),
                                   relative = rel, basemap = basemaps,
                                   quiet = TRUE),
        error = function(e) {
          notify(conditionMessage(e))
          NULL
        }
      )
    )
    if (is.null(m)) {
      return(leaflet::setView(
        leaflet::addProviderTiles(leaflet::leaflet(), basemaps[[1]]),
        lng = -120, lat = 50, zoom = 3
      ))
    }
    if (length(ls(maps)) >= 12L) rm(list = ls(maps), envir = maps)
    maps[[key]] <- m
    m
  })

  output$map_code <- shiny::renderText({
    shiny::req(input$layer)
    v <- place()
    # encodeString() escapes quotes/backslashes so the code is valid R
    aoi <- if (is.null(v)) "NULL" else
      paste(encodeString(as.character(v$name), quote = "\""),
            collapse = ", ")
    if (!is.null(v) && length(v$name) > 1L) aoi <- paste0("c(", aoi, ")")
    paste0("firex::wri_map_interactive(\"", input$layer, "\", aoi = ", aoi,
           ", res = ", res_text(res_used()),
           if (isTRUE(input$relative)) ", relative = TRUE", ")")
  })

  # ---- Profile --------------------------------------------------------------

  shiny::observeEvent(input$profile, {
    v <- place()
    if (is.null(v)) {
      notify("Type a place and press Go first, then profile it.",
             type = "warning")
      return()
    }
    p <- shiny::withProgress(
      message = paste("Profiling", place_label()),
      detail = "fetching the domain layers",
      value = 0.3,
      tryCatch(
        firex::wri_profile(v, res = res_value(res_used()), quiet = TRUE),
        error = function(e) {
          notify(conditionMessage(e))
          NULL
        }
      )
    )
    if (!is.null(p)) {
      profile(p)
      shiny::updateTabsetPanel(session, "tabs", selected = "Profile")
    }
  })

  output$profile_note <- shiny::renderUI({
    if (is.null(profile())) {
      shiny::helpText("Choose a place, press Go, then", shiny::strong(
        "Profile this place"), "to see its report card across all domains.")
    }
  })

  output$profile_plot <- shiny::renderPlot({
    p <- shiny::req(profile())
    print(plot(p))
  }, res = 96)

  profile_df <- shiny::reactive({
    p <- as.data.frame(shiny::req(profile()))
    cols <- intersect(c("place", "domain_label", "dimension", "mean",
                        "median", "west_median", "diff_vs_west", "n_cells"),
                      names(p))
    p[, cols, drop = FALSE]
  })

  output$profile_table <- shiny::renderTable({
    d <- profile_df()
    nice <- c(place = "Place", domain_label = "Domain",
              dimension = "Dimension", mean = "Mean", median = "Median",
              west_median = "West median", diff_vs_west = "vs West",
              n_cells = "Cells")
    names(d) <- nice[names(d)]
    d
  }, digits = 2, striped = TRUE, hover = TRUE, spacing = "s")

  output$profile_csv <- shiny::downloadHandler(
    filename = function() {
      nm <- gsub("[^A-Za-z0-9]+", "_", place_label())
      paste0("wri_profile_", nm, ".csv")
    },
    content = function(file) {
      utils::write.csv(profile_df(), file, row.names = FALSE)
    }
  )

  # ---- Layer info -----------------------------------------------------------

  output$layer_info <- shiny::renderText({
    id <- shiny::req(input$layer)
    paste(utils::capture.output(firex::wri_describe(id)), collapse = "\n")
  })
}

shiny::shinyApp(ui, server)
