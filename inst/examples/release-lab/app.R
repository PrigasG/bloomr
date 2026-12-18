library(shiny)
library(glasstabs)

if (!requireNamespace("bloomr", quietly = TRUE) ||
    !exists("bloom_states", envir = asNamespace("bloomr"), inherits = FALSE)) {
  stop("This app needs the patched bloomr. Install this checkout with pak::local_install('.') or R CMD INSTALL ., restart R, then run the app.", call. = FALSE)
}
library(bloomr)

state_catalog <- bloom_states()
state_choices <- setNames(state_catalog$code,
  paste0(state_catalog$name, " (", toupper(state_catalog$code), ") · ", state_catalog$local))

format_ms <- function(x) if (length(x) == 1L && is.finite(x)) sprintf("%.0f ms", x) else "—"
metric_rows <- function(counties) {
  # Deterministic demonstration values. These are not Census indicators.
  id <- as.character(counties$geoid)
  seed <- suppressWarnings(as.numeric(substr(id, nchar(id) - 2L, nchar(id))))
  data.frame(geoid = id, index = (seed * 37) %% 101,
             comparison = (seed * 19 + 23) %% 101,
             source = "Illustrative test value", stringsAsFactors = FALSE)
}

ui <- fluidPage(
  glasstabs::useGlassTabs(),
  tags$head(tags$style(HTML("
    body { background:#f4f7fb; color:#172235; }
    .lab-head { margin:18px 0 14px; }
    .lab-head h2 { margin:0 0 6px; font-weight:700; }
    .lab-card { background:white; border:1px solid #dbe3ed; border-radius:14px;
                padding:16px; margin-bottom:14px; box-shadow:0 2px 9px #1d35510a; }
    .lab-note { color:#526174; line-height:1.45; }
    .lab-grid { display:grid; grid-template-columns:repeat(auto-fit,minmax(220px,1fr)); gap:12px; }
    .lab-kpi { padding:12px; background:#f4f7fb; border-radius:9px; }
    .lab-kpi strong { display:block; font-size:20px; }
    .lab-map { min-height:680px; }
    #lab_tabs-wrap .gt-tab-wrap { background:transparent; border:0; box-shadow:none; min-height:0; }
    #lab_tabs-wrap .gt-tab-pane { padding:0; }
    .lab-card .gt-gs-field, .lab-card .gt-gs-wrap, .lab-card .gt-gs-trigger {
      width:100%; max-width:100%; }
    .lab-compare-grid { display:grid; grid-template-columns:repeat(2,minmax(0,1fr)); gap:16px; }
    .lab-compare-map { min-width:0; }
    .lab-compare-map h4 { margin:0 0 12px; }
    .lab-actions .btn { margin:0 6px 8px 0; }
    .lab-checks label { display:block; margin-bottom:8px; font-weight:400; }
    @media(max-width:1100px) { .lab-compare-grid { grid-template-columns:1fr; } }
    @media(max-width:900px) { .lab-map { min-height:520px; } }
  "))),
  div(class = "lab-head", h2("Bloom release lab"),
      p(class = "lab-note", "Exercise the patched state maps, Shiny proxy actions, visual options, and loading time. Double-click a map shape to bloom or return one level; gaps do not change the bloom. Census county subdivisions are not consistently incorporated municipalities; California uses statistical divisions.")),
  fluidRow(
    column(3,
      div(class = "lab-card lab-controls",
        glasstabs::glassSelect("state", state_choices, selected = "ca",
                               label = "State", theme = "light", shape = "rounded", width="100%"),
        glasstabs::glassSelect("view", c("State → county → local" = "full",
          "State → county" = "state_county", "One county → local" = "county_local"),
          selected = "state_county", label = "View", theme = "light", shape = "rounded", width="100%"),
        uiOutput("county_control"),
        glasstabs::glassSelect("metric", c("Illustrative index" = "index",
          "Illustrative comparison" = "comparison", "No indicator" = "none"),
          selected = "index", label = "Indicator", theme = "light", shape = "rounded", width="100%"),
        checkboxInput("selective", "Bloom only the selected county/area", FALSE),
        textInput("local_id", "Local GEOID for selective local bloom", ""),
        p(class = "lab-note", "For county views, the selected county is used. For one-county local view, enter a local GEOID from the map selection or local-area table."),
        actionButton("apply", "Apply map settings", class = "btn-primary"),
        actionButton("reload", "Reload same map"),
        p(class = "lab-note", "First load can download Census boundaries. Repeat the same map to compare warm-cache time.")),
      div(class = "lab-card", h4("Load status"), uiOutput("load_status"),
          p(class = "lab-note", "Server construction includes boundary reading and serialization. Browser callback is reported separately. Use Chrome/Edge Performance tools for frame rate and memory."))
    ),
    column(9,
       glasstabs::glassTabsUI("lab_tabs", selected = "map", style = "segmented",
         shape = "rounded", tab_align = "left", theme = "light",
        glasstabs::glassTabPanel("map", "Map",
          div(class = "lab-card lab-map",
            div(class = "lab-actions",
              actionButton("expand_counties", "Bloom counties"),
              actionButton("select_county", "Select county"),
              actionButton("expand_local", "Explore local areas"),
              actionButton("reset", "Reset")),
            bloomOutput("map", height = "600px"))),
        glasstabs::glassTabPanel("compare", "Compare locations",
          div(class="lab-card lab-compare-controls",
            h4("Second location"),
            p(class="lab-note", "The left map uses the Map tab settings. Choose an independent state, view, and county for the right map."),
            fluidRow(
              column(4, glasstabs::glassSelect("compare_state", state_choices,
                selected="nj", label="State", theme="light", shape="rounded", width="100%")),
              column(4, glasstabs::glassSelect("compare_view",
                c("State → county → local"="full", "State → county"="state_county",
                  "One county → local"="county_local"), selected="state_county",
                label="View", theme="light", shape="rounded", width="100%")),
              column(4, uiOutput("compare_county_control"))),
            actionButton("compare_apply", "Load second location", class="btn-primary"),
            span(style="margin-left:12px", textOutput("compare_status", inline=TRUE))),
          div(class="lab-compare-grid",
            div(class="lab-card lab-compare-map", h4("Location A"),
              textOutput("compare_a_label"), bloomOutput("compare_a", height="500px")),
            div(class="lab-card lab-compare-map", h4("Location B"),
              textOutput("compare_b_label"), bloomOutput("compare_b", height="500px")))),
        glasstabs::glassTabPanel("appearance", "Appearance",
          div(class = "lab-card",
            fluidRow(
              column(4,
                glasstabs::glassSelect("theme", c("Light"="light", "Dark"="dark", "Auto"="auto"), "light", "Theme", theme="light"),
                glasstabs::glassSelect("preset", c("Dashboard"="dashboard", "Viewer"="viewer", "Studio"="studio"), "dashboard", "Preset", theme="light"),
                glasstabs::glassSelect("appearance", c("Seamless"="seamless", "Card"="card"), "seamless", "Appearance", theme="light"),
                glasstabs::glassSelect("labels", c("None"="none", "Selected"="selected", "All"="all"), "none", "Labels", theme="light")),
              column(4,
                checkboxInput("controls", "Full toolbar", TRUE),
                checkboxInput("dots", "Origin dots", TRUE),
                checkboxInput("connectors", "Connectors", TRUE),
                checkboxInput("overview_boundaries", "County outlines", TRUE),
                checkboxInput("local_boundaries", "Local outlines", TRUE),
                checkboxInput("draggable", "Drag shapes", TRUE),
                checkboxInput("legend", "Numeric legend", TRUE)),
              column(4,
                glasstabs::glassSelect("local_origin", c("Expanded parent"="expanded", "Original"="original"), "expanded", "Local origin", theme="light"),
                sliderInput("zoom", "Map zoom", 0.65, 3.5, 1, step=.05),
                sliderInput("duration", "Animation (ms)", 0, 1200, 470, step=50),
                checkboxInput("highlight", "Orange highlight on chosen area", FALSE),
                checkboxInput("custom_style", "Blue outlines and magenta connectors", FALSE))),
            p(class="lab-note", "Click Apply map settings after changing these options. Drag, zoom, switch the Display menu, use keyboard navigation, and export SVG through the toolbar."))),
        glasstabs::glassTabPanel("data", "Data and proxy",
          div(class="lab-card",
            p("Indicator values are deterministic test values, not population or other Census data."),
            div(class="lab-actions",
              actionButton("proxy_index", "Proxy: index"),
              actionButton("proxy_comparison", "Proxy: comparison"),
              actionButton("proxy_scale", "Proxy: change scale/spacing")),
            sliderInput("scale", "Bloom scale", 1, 1.6, 1.2, step=.05),
            sliderInput("spread", "Bloom spread", .5, 1.5, 1.1, step=.05),
            h4("Selected map feature"), verbatimTextOutput("selection"),
            h4("County data preview"), tableOutput("data_preview"),
            h4("Local areas in the selected county"), tableOutput("local_preview"),
            h4("Data ID check"), verbatimTextOutput("id_check"))),
        glasstabs::glassTabPanel("checklist", "Review checklist",
          div(class="lab-card lab-checks",
            h4("Manual interaction pass"),
            checkboxGroupInput("checks", NULL, choices = c(
              "Cold and warm loads feel acceptable"="load",
              "County bloom, selection, local exploration, and Back work"="navigate",
              "Drag, zoom, Fit, and Reset work"="motion",
              "Origin dots toggle off and on without hiding shapes; connectors, outlines, labels, and tooltips are correct"="visual",
              "Keyboard focus and Enter/Space navigation work"="keyboard",
              "Proxy indicator and size updates preserve the map position"="proxy",
              "Light/dark, card/seamless, and toolbar layouts work"="appearance",
              "California subdivisions are labeled accurately"="wording",
              "SVG export looks correct"="export")),
            textAreaInput("notes", "Issues and observations", rows=8, width="100%"),
            downloadButton("download_review", "Download review notes"),
            p(class="lab-note", "The checklist is local to this browser session. Download it before closing the app."))))
    )
  )
)

server <- function(input, output, session) {
  state_counties <- reactive({
    req(input$state)
    tryCatch(bloom_counties(input$state), error = function(e) {
      showNotification(conditionMessage(e), type="error", duration=NULL)
      NULL
    })
  })
  output$county_control <- renderUI({
    x <- state_counties(); req(x)
    choices <- setNames(as.character(x$geoid), paste0(x$name, " (", x$geoid, ")"))
    glasstabs::glassSelect("county", choices, selected=choices[[1]],
      label="County", theme="light", shape="rounded", width="100%")
  })
  compare_counties <- reactive({
    req(input$compare_state)
    tryCatch(bloom_counties(input$compare_state), error=function(e) {
      showNotification(conditionMessage(e), type="error", duration=NULL)
      NULL
    })
  })
  output$compare_county_control <- renderUI({
    x <- compare_counties(); req(x)
    choices <- setNames(as.character(x$geoid), paste0(x$name, " (", x$geoid, ")"))
    glasstabs::glassSelect("compare_county", choices, selected=choices[[1]],
      label="County", theme="light", shape="rounded", width="100%")
  })
  observeEvent(input$view, {
    updateActionButton(session, "expand_counties",
      label=if (identical(input$view, "county_local")) "Bloom subdivisions" else "Bloom counties")
  })
  rows <- reactive({ x <- state_counties(); req(x); metric_rows(x) })
  output$data_preview <- renderTable(head(rows(), 12), striped=TRUE)
  output$local_preview <- renderTable({
    req(active_view() == "county_local", load_result())
    raw <- getElement(getElement(load_result(), "x"), "inlineGeometry")$counties
    features <- jsonlite::fromJSON(raw, simplifyVector=FALSE)$features
    head(data.frame(
      geoid=vapply(features, function(f) as.character(f$properties$geoid), character(1)),
      name=vapply(features, function(f) as.character(f$properties$name), character(1))), 25)
  }, striped=TRUE)
  output$id_check <- renderPrint({
    req(input$state, rows())
    print(bloom_check_data(rows(), key="geoid", value="index", geography=input$state))
  })

  load_result <- reactiveVal(NULL)
  load_error <- reactiveVal(NULL)
  load_seq <- reactiveVal(0L)
  browser_time <- reactiveVal(NA_real_)
  build_time <- reactiveVal(NA_real_)
  geometry_size <- reactiveVal(NA_real_)
  active_rows <- reactiveVal(NULL)
  active_view <- reactiveVal(NULL)

  load_primary <- function() {
    req(input$state, input$view, input$county)
    started <- proc.time()[["elapsed"]]
    load_error(NULL); browser_time(NA_real_)
    result <- tryCatch({
      selected_area <- if (isTRUE(input$selective)) {
        if (identical(input$view, "county_local")) {
          id <- trimws(input$local_id)
          if (!nzchar(id)) stop("Enter a local GEOID for selective local bloom.")
          id
        } else input$county
      } else NULL
      data <- if (identical(input$metric, "none") || identical(input$view, "county_local")) NULL else rows()
      style <- if (isTRUE(input$custom_style)) list(bloom_outline_color="#1769aa",
        connector_color="#bc2d85", connector_pattern="dashed", dot_color="#bc2d85") else NULL
      widget <- bloom_map(input$state, view=input$view,
        county=if (identical(input$view,"county_local")) input$county else NULL,
        bloom_areas=selected_area,
        bloom_color=if (isTRUE(input$highlight) && !is.null(selected_area)) "#F97316" else NULL,
        data=data, key="geoid", value=if (is.null(data)) NULL else input$metric,
        tooltip_fields=if (is.null(data)) NULL else c("Source"="source"),
        value_label=if (is.null(data)) NULL else paste("Illustrative", input$metric),
        theme=input$theme, preset=input$preset, appearance=input$appearance,
        controls=isTRUE(input$controls), dots=isTRUE(input$dots),
        connectors=isTRUE(input$connectors), overview_boundaries=isTRUE(input$overview_boundaries),
        local_boundaries=isTRUE(input$local_boundaries), draggable=isTRUE(input$draggable),
        labels=input$labels, local_origin=input$local_origin, show_legend=isTRUE(input$legend),
        map_zoom=input$zoom, duration=input$duration, style=style,
        bloom_scale=input$scale, bloom_spread=input$spread)
      list(widget=widget, rows=rows(), view=input$view)
    }, error=function(e) { load_error(conditionMessage(e)); NULL })
    build_time((proc.time()[["elapsed"]]-started)*1000)
    if (!is.null(result)) {
      active_rows(result$rows); active_view(result$view)
      geometry_size(as.numeric(utils::object.size(result$widget$x$inlineGeometry)) / 1024^2)
      load_result(result$widget); load_seq(load_seq()+1L)
    }
  }
  observeEvent(input$county, { if (load_seq() == 0L) load_primary() }, once=TRUE)
  observeEvent(list(input$apply, input$reload), load_primary(), ignoreInit=TRUE)

  output$map <- renderBloom({
    req(load_result())
    htmlwidgets::onRender(load_result(),
      "function(el, x) { if (window.Shiny) Shiny.setInputValue('map_rendered', {at: performance.now(), nonce: Math.random()}, {priority: 'event'}); }")
  })
  output$compare_a <- renderBloom({ req(load_result()); load_result() })
  output$compare_a_label <- renderText({
    widget <- load_result(); req(widget)
    meta <- widget$x$customMeta
    if (identical(active_view(), "county_local")) meta$name
    else state_catalog$name[match(widget$x$geography, state_catalog$code)]
  })
  compare_result <- reactiveVal(NULL)
  compare_active_view <- reactiveVal(NULL)
  compare_error <- reactiveVal(NULL)
  compare_build <- reactiveVal(NA_real_)
  load_comparison <- function() {
    req(input$compare_state, input$compare_view, input$compare_county)
    started <- proc.time()[["elapsed"]]
    compare_error(NULL)
    widget <- tryCatch({
      data <- if (identical(input$compare_view, "county_local")) NULL else metric_rows(compare_counties())
      bloom_map(input$compare_state, view=input$compare_view,
        county=if (identical(input$compare_view, "county_local")) input$compare_county else NULL,
        data=data, key="geoid", value=if (is.null(data)) NULL else "index",
        value_label=if (is.null(data)) NULL else "Illustrative index",
        controls=TRUE, theme="light", duration=470)
    }, error=function(e) { compare_error(conditionMessage(e)); NULL })
    compare_build((proc.time()[["elapsed"]]-started)*1000)
    if (!is.null(widget)) { compare_active_view(input$compare_view); compare_result(widget) }
  }
  observeEvent(input$compare_county, load_comparison(), once=TRUE)
  observeEvent(input$compare_apply, load_comparison(), ignoreInit=TRUE)
  output$compare_b <- renderBloom({ req(compare_result()); compare_result() })
  output$compare_b_label <- renderText({
    widget <- compare_result(); req(widget)
    meta <- widget$x$customMeta
    if (identical(compare_active_view(), "county_local")) meta$name
    else state_catalog$name[match(widget$x$geography, state_catalog$code)]
  })
  output$compare_status <- renderText({
    if (!is.null(compare_error())) paste("Error:", compare_error())
    else if (is.finite(compare_build())) paste("Built in", format_ms(compare_build()))
    else "Choose a second location."
  })
  observeEvent(input$map_rendered, { browser_time(input$map_rendered$at) })
  output$load_status <- renderUI({
    if (!is.null(load_error())) return(div(class="text-danger", strong("Error: "), load_error()))
    tagList(
      div(class="lab-grid",
        div(class="lab-kpi", "R map build", strong(format_ms(build_time()))),
        div(class="lab-kpi", "Embedded geometry", strong(if (is.finite(geometry_size())) sprintf("%.1f MB", geometry_size()) else "—")),
        div(class="lab-kpi", "Browser callbacks", strong(if (is.finite(browser_time())) "Rendered" else "Waiting")),
        div(class="lab-kpi", "Successful loads", strong(load_seq()))),
      p(class="lab-note", "Compare first load with Reload same map. Browser callback confirms widget render, not frame rate or interactivity."))
  })

  observeEvent(input$expand_counties, bloom_expand(bloomProxy("map"), "county"))
  observeEvent(input$select_county, { req(input$county); bloom_select(bloomProxy("map"), input$county) })
  observeEvent(input$expand_local, {
    if (identical(active_view(), "county_local")) {
      showNotification("This view already displays the county's local areas.", type="message")
    } else bloom_expand(bloomProxy("map"), "local")
  })
  observeEvent(input$reset, bloom_reset(bloomProxy("map")))
  observeEvent(input$proxy_scale, bloom_update_bloom(bloomProxy("map"),
    bloom_scale=input$scale, bloom_spread=input$spread))
  proxy_metric <- function(metric) {
    req(active_rows()); validate(need(active_view() != "county_local", "County values are not shown in a local-only view."))
    bloom_update_data(bloomProxy("map"), active_rows(), key="geoid", value=metric,
      tooltip_fields=c("Source"="source"), value_label=paste("Illustrative", metric))
  }
  observeEvent(input$proxy_index, proxy_metric("index"))
  observeEvent(input$proxy_comparison, proxy_metric("comparison"))
  output$selection <- renderPrint({
    if (is.null(input$map_selected)) cat("Nothing selected yet.") else str(input$map_selected)
  })
  output$download_review <- downloadHandler(
    filename=function() paste0("bloomr-release-review-", Sys.Date(), ".txt"),
    content=function(file) writeLines(c(
      paste("State:", input$state), paste("View:", input$view),
      paste("County:", input$county), paste("R build:", format_ms(build_time())),
      paste("Checks:", paste(input$checks, collapse=", ")),
      "", "Notes:", input$notes), file)
  )
}

shinyApp(ui, server)
