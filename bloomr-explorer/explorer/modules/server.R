`%||%` <- function(x,y) if(is.null(x)) y else x
server <- function(input,output,session) {
  active <- glassTabsServer("sections",bookmark=FALSE)
  mode <- glassTabsServer("display",bookmark=FALSE)
  section <- reactive(pick(active(),c("explore","appearance","data","custom","examples")))
  state <- reactive(pick(input$state,states$code))
  view <- reactive(pick(input$view,views))
  county <- reactive({
    a <- index[[state()]]$counties
    pick(input$county,a$id)
  })
  output$countyUI <- renderUI({
    a <- index[[state()]]$counties
    sel("county","County",setNames(a$id,a$name))
  })
  areas <- reactive({
    if(view()=="county_local"){
      x <- index[[state()]]$local[[county()]]
      setNames(x$geoid,x$name)[order(x$name)]
    } else {
      x <- index[[state()]]$counties
      setNames(x$id,x$name)
    }
  })
  output$areaUI <- renderUI(many("areas",if(view()=="county_local") if(state()=="nj") "Municipalities" else "Local areas" else "Counties",areas()))
  selected <- reactive(intersect(as.character(input$areas),unname(areas())))
  inkKeys <- reactive({
    ids <- selected()
    if(view()=="county_local") ids else {
      d <- index[[state()]]$counties
      d$geoid[match(ids,d$id)]
    }
  })
  inkDefaults <- c("#F97316","#087E78","#6255B8","#CB435B","#2879BC","#BC8300")
  inkId <- function(i) paste0("ink_",inkKeys()[i])
  inkDefault <- function(i) inkDefaults[(i-1) %% length(inkDefaults)+1]
  output$paintHint <- renderText({
    if(!isTRUE(input$individual)) return("For municipalities, choose County to local first.")
    if(!length(selected())) return("Select one or more areas above to choose their colors.")
    "Click Bloom once. Change each color live without moving the map."
  })
  output$inks <- renderUI({
    req(isTRUE(input$individual),length(selected())>0)
    labels <- names(areas())[match(selected(),areas())]
    div(class="fields inks",lapply(seq_along(labels),function(i){
      key <- inkId(i)
      paint(key,labels[i],isolate(input[[key]]) %||% inkDefault(i))
    }))
  })
  output$labelUI <- renderUI(many("chosen","Label areas",areas(),"Choose areas"))
  observeEvent(input$preset,{
    p <- input$preset
    updateGlassSelect(session,"theme",selected=if(p=="Dark")"dark" else "light")
    updateGlassSelect(session,"labels",selected=if(p=="Publication")"all" else "none")
    updateCheckboxInput(session,"dots",value=p!="Minimal")
    updateCheckboxInput(session,"connectors",value=p!="Minimal")
    updateCheckboxInput(session,"usefill",value=p=="Highlight")
    updateCheckboxInput(session,"frame",value=p=="Publication")
  },ignoreInit=TRUE)
  observeEvent(input$defaults,session$reload(),ignoreInit=TRUE)
  observeEvent(input$back,bloom_reset(bloomProxy("map",session)))
  observeEvent(input$expand,bloom_expand(bloomProxy("map",session)))
  metric <- reactive(pick(input$metric,metrics))
  output$report <- renderText({
    r <- bloom_check_data(nj,value=metric(),geography="nj")
    paste(r$matched,"of",r$rows,"IDs matched ·",r$missing_values,"missing values",
          if(metric() %in% c("visits","score"))"· Synthetic data" else "")
  })
  polygons <- reactive({
    if(identical(input$source,"zones")) return(zones)
    if(identical(input$source,"schools")) return(schools)
    if(!identical(input$source,"upload")) return(sample_map)
    req(input$file)
    tryCatch(read_polygons(input$file),error=function(e)
      validate(need(FALSE,"Cannot read these boundaries. Check the file size, companion files, polygon count and CRS.")))
  })
  output$canDownload <- reactive({
    if(!identical(input$source,"upload")) return(TRUE)
    tryCatch({polygons();TRUE},error=function(e) FALSE)
  })
  outputOptions(output,"canDownload",suspendWhenHidden=FALSE)
  output$columns <- renderUI({
    x <- sf::st_drop_geometry(polygons())
    keys <- names(x)
    choices <- function(preferred,fallback) if(preferred %in% keys) preferred else keys[fallback]
    num <- names(x)[vapply(x,is.numeric,logical(1))]
    rowbox(conditionalPanel("!input.flat",sel("parent","Parent",keys,choices("district",1))),
      conditionalPanel("!input.flat && input.namedParents",sel("parentName","Parent name",keys,choices("district",1))),
      sel("child","Unique ID",keys,choices("area_id",2)),
      sel("label","Display name",keys,choices("area_name",2)),
      sel("value","Indicator",c("None"="__none__",setNames(num,num)),if("rate" %in% num)"rate" else "__none__"))
  })
  custom_spec <- reactive({
    x <- polygons()
    keys <- names(sf::st_drop_geometry(x))
    req(all(c(input$parent,input$child,input$label) %in% keys),input$parent,input$child,input$label)
    val <- if(length(input$value) && input$value %in% keys && is.numeric(x[[input$value]])) input$value else NULL
    if(!isTRUE(input$flat)) validate(need(length(unique(x[[input$parent]]))<=100,"Choose a parent with 100 groups or fewer."))
    demo <- identical(input$source,"sample")
    two <- !isTRUE(input$flat)
    named <- two && isTRUE(input$namedParents)
    if(named) req(input$parentName %in% keys)
    spec(x,parent=if(two)input$parent,parent_label=if(named)input$parentName,
         id=input$child,label=input$label,value=val,kind=if(demo)"demo" else "upload")
  })
  output$customReport <- renderText({
    a <- arguments(custom_spec())
    if(is.null(a$value)) return(paste(nrow(a$geography),"polygons"))
    r <- tryCatch(bloom_check_data(sf::st_drop_geometry(a$geography),key=a$id,value=a$value,
                    geography=a$geography,parent=a$parent,id=a$id,label=a$label),error=function(e) NULL)
    if(is.null(r)) return("Check parent and child identifiers.")
    paste(r$matched,"of",r$rows,"IDs matched ·",r$missing_values,"missing values")
  })
  example_id <- reactive(as.integer(pick(input$example,as.character(seq_along(examples)))))
  observeEvent(list(section(),example_id()),{
    if(section()=="examples") updateCheckboxInput(session,"frame",value=example_id()==12L)
  })
  color <- function(k) {
    v <- input[[k]]
    validate(need(is.character(v)&&length(v)==1 && grepl("^#[A-Fa-f0-9]{6}$",v),"Enter a six-digit hex color."),errorClass="pendingColor")
    v
  }
  current <- reactive({
    page <- section()
    s <- switch(page,
      examples=examples[[example_id()]],
      custom=custom_spec(),
      data=data_spec(metric(),isTRUE(input$legend),isTRUE(input$tips)),
      spec(state(),view=if(view()!="full")view(),county=if(view()=="county_local")county()))
    a <- arguments(s)
    if(page=="data"){
      a$colors <- scale_args(input,color)
      if(isTRUE(input$highlight)){
        a$bloom_color <- color("accent")
        ids <- intersect(as.character(input$highIDs), index$nj$counties$id)
        if(length(ids)) a$bloom_areas <- ids
        if(identical(input$colorMode,"override")) a$color_mode <- "override"
      }
    }
    if(page %in% c("explore","appearance")){
      ids <- intersect(as.character(input$areas),unname(areas()))
      if(length(ids)) a$bloom_areas <- ids
      if(isTRUE(input$individual) && length(ids)){
        hues <- vapply(seq_along(ids),function(i){
          k <- inkId(i)
          if(is.null(input[[k]])) inkDefault(i) else color(k)
        },character(1))
        if(length(unique(hues))==1L) a$bloom_color <- hues[1] else {
          a$data <- data.frame(geoid=inkKeys(),group=match(hues,unique(hues)))
          a$value <- "group"
          a$value_label <- "Color group"
          a$colors <- list(palette=unique(hues),limits=c(1,length(unique(hues))),na_color="#DCE5EE")
          a$show_legend <- FALSE
        }
      } else if(isTRUE(input$usefill)) a$bloom_color <- color("fill")
      if(length(input$theme) && input$theme %in% c("dark","auto")) a$theme <- input$theme
      if(length(input$labels) && input$labels %in% c("selected","all","custom")) a$labels <- input$labels
      if(identical(input$labels,"custom")) a$label_areas <- intersect(as.character(input$chosen),unname(areas()))
      if(!isTRUE(input$dots)) a$dots <- FALSE
      if(!isTRUE(input$connectors)) a$connectors <- FALSE
    }
    a$appearance <- if(isTRUE(input$frame)) "card" else NULL
    if(page!="examples"){
      if(isTRUE(input$opened)) a$initial_state <- "expanded"
      defaults <- list(duration=470,map_zoom=1,bloom_scale=1,bloom_spread=1,controls=FALSE,draggable=TRUE,
                       overview_boundaries=TRUE,local_boundaries=TRUE,local_origin="expanded",portable=FALSE)
      keys <- c("duration","zoom","scale","spread","controls","drag","overview","local","origin","portable")
      for(i in seq_along(keys)){
        v <- input[[keys[i]]]
        if(!is.null(v) && !identical(v,defaults[[i]]) && !isTRUE(all.equal(v,defaults[[i]]))) a[[names(defaults)[i]]] <- v
      }
      style <- list()
      if(length(input$pattern) && input$pattern %in% c("dashed","solid")) style$connector_pattern <- input$pattern
      lines <- c("parent_outline","bloom_outline","selected_outline","reference")
      cols <- c(if(isTRUE(input$styleLines)) paste0(lines,"_color"),if(isTRUE(input$styleLinks)) c("dot_color","connector_color"))
      nums <- c(if(isTRUE(input$styleLines)) paste0(lines,"_width"),if(isTRUE(input$styleLinks)) c("connector_width","connector_opacity","dot_size"))
      for(k in cols) style[[k]] <- color(k)
      for(k in nums) style[[k]] <- input[[k]]
      if(length(style)) a$style <- style
      if(!is.null(a$duration)){
        a$animation <- list(duration=a$duration)
        a$duration <- NULL
      }
    }
    s$args <- a
    s
  })
  observe({
    session$sendCustomMessage("displayMode",list(mode=pick(mode(),c("split","preview","code")),
       page=section(),theme=tryCatch(current()$args$theme %||% "light",shiny.silent.error=function(e)"light")))
  })
  output$title <- renderText(switch(section(),data="New Jersey",custom="Custom geography",
     examples=unname(sub("^[0-9]+ +","",names(examples)[example_id()])),
     if(view()=="county_local") names(whichCounty())[1] else states$name[match(state(),states$code)]))
  whichCounty <- reactive({
    a <- index[[state()]]$counties
    setNames(county(),a$name[match(county(),a$id)])
  })
  output$hint <- renderText({
    if(section()=="custom" && isTRUE(input$flat)) return("Click a polygon to bloom. Double-click to return.")
    if(section()=="custom") return("Click to separate regions, then double-click a region for its areas.")
    if(section()=="examples") return("Use Code to copy the complete example.")
    if(section()=="data") return("Bloom the counties and hover to inspect values.")
    level <- if(state()=="nj") "municipalities" else "Census subdivisions"
    switch(view(),full=paste("Click the map to bloom counties. Double-click a county for",paste0(level,".")),
      state_county="Click the map to separate counties. Drag to reposition them.",
      county_local=paste("Click to bloom",length(areas()),paste0(level,".")))
  })
  output$lesson <- renderText(if(example_id()>20) lessons[example_id()-20] else switch(as.character(example_id()),
    "16"="Check the ID match report before mapping.",
    "18"="Run the script to launch a small Shiny app.",
    "19"="Bloom the map, then adjust spread without rebuilding it.",
    "20"="Run the script with Pandoc installed to save a standalone HTML map.",
    "Explore the map, then open Code to see how it was made."))
  # Only the layer and chosen example require a fresh widget.
  base <- reactive({
    x <- current()
    x$args$appearance <- NULL
    if(section()=="examples"){
      x$example <- example_id()
      return(x)
    }
    x$args <- x$args[intersect(names(x$args),c("geography","view","county",
        "parent","parent_label","id","label"))]
    x
  })
  stable <- reactiveVal(NULL)
  observe({
    key <- tryCatch(base(),shiny.silent.error=function(e){
      # Preserve the last valid map while a hex value is being typed.
      if(inherits(e,"pendingColor") || section()=="data") return(isolate(stable()))
      NULL
    })
    if(!identical(key,isolate(stable()))){
      stable(key)
      return()
    }
    if(is.null(key)) return()
    a <- tryCatch(build_args(current()),error=function(e) NULL)
    if(is.null(a)) return()
    msg <- list(appearance=a$appearance %||% "seamless")
    if(section()!="examples"){
      msg$options <- list(initialState=a$initial_state %||% "collapsed",theme=a$theme %||% "light",labels=a$labels %||% "none",
        labelAreas=as.list(a$label_areas),dots=a$dots %||% TRUE,connectors=a$connectors %||% TRUE,
        controls=a$controls %||% FALSE,draggable=a$draggable %||% TRUE,
        duration=input$duration %||% 470,mapZoom=a$map_zoom %||% 1,
        overviewBoundaries=a$overview_boundaries %||% TRUE,localBoundaries=a$local_boundaries %||% TRUE,
        localOrigin=a$local_origin %||% "expanded")
      msg$style <- unclass(a$style %||% list())
      if(section()=="custom" && !is.null(a$value)){
        a$data <- data.frame(geoid=trimws(as.character(a$geography[[a$id]])),reading=a$geography[[a$value]])
        a$value_label <- a$value
        a$value <- "reading"
      }
      msg$areas <- as.list(a$bloom_areas)
      msg$config <- list(bloomColor=a$bloom_color,colorMode=a$color_mode %||% "data",
                         palette=if(!is.null(a$colors)) unclass(a$colors),
                         showLegend=a$show_legend %||% TRUE,valueSuffix=a$value_suffix %||% "",
                         valueLabel=a$value_label %||% a$value %||% "Indicator value")
      msg$rows <- lapply(seq_len(NROW(a$data)),function(i)
        list(id=a$data$geoid[i],value=if(is.finite(a$data[[a$value]][i])) a$data[[a$value]][i] else NULL))
      msg$tooltipRows <- if(length(a$tooltip_fields)) lapply(seq_len(nrow(a$data)),function(i)
        list(id=a$data$geoid[i],fields=list(list(label="County",value=a$data$county[i])))) else list()
    }
    session$sendCustomMessage("explorerSettings",msg)
  },priority=10)
  output$map <- renderBloom({
    validate(need(!is.null(stable()),"Complete the settings above to preview the map."))
    a <- isolate(build_args(current()))
    if(stable()$kind=="proxy") a$bloom_spread <- isolate(input$proxy)
    tryCatch({
      widget <- do.call(preview_map,a)
      if(stable()$kind=="queue") widget <- htmlwidgets::onRender(widget,"function(el){Shiny.setInputValue('queue_ready',el.id,{priority:'event'})}")
      widget
    },error=function(e) {
      if(stable()$kind=="upload") validate(need(FALSE,"Check polygon validity and use unique child IDs distinct from parent IDs."))
      validate(need(FALSE,conditionMessage(e)))
    })
  })
  observeEvent(list(input$spread,input$scale,input$proxy),{
    if(section()!="examples" && !is.null(input$spread) && !is.null(input$scale))
      bloom_update_bloom(bloomProxy("map",session),bloom_scale=input$scale,bloom_spread=input$spread)
    if(section()=="examples" && example_id()==19 && !is.null(input$proxy))
      bloom_update_bloom(bloomProxy("map",session),bloom_spread=input$proxy)
  },ignoreInit=TRUE)
  output$feedback <- renderText({
    tryCatch({current(); ""},shiny.silent.error=function(e) conditionMessage(e))
  })
  sequence_bergen <- function(){
    p <- bloomProxy("map",session)
    bloom_reset(p)
    bloom_expand(p)
    bloom_select(p,"bergen")
    bloom_expand(p,"local")
  }
  observeEvent(input$queue_ready,{
    if(identical(stable()$kind,"queue")) sequence_bergen()
  },priority=-10)
  observeEvent(input$replay,{req(stable()$kind=="queue"); sequence_bergen()})
  observeEvent(input$values,{
    req(stable()$kind=="live")
    d <- stable()$args$data
    d$score <- d$score/2
    bloom_update_data(bloomProxy("map",session),d,value="score")
  })
  observeEvent(input$limits,{
    req(stable()$kind=="live")
    bloom_update_data(bloomProxy("map",session),stable()$args$data,value="score",
                      colors=bloom_palette("plasma",limits=c(0,120)))
  })
  output$snippet <- renderText(code_for(current()))
  output$script <- downloadHandler("bloom-example.R",function(path) writeLines(code_for(current()),path,useBytes=TRUE))
  output$csv <- downloadHandler("nj-counties.csv",function(path) file.copy("data/nj-counties.csv",path))
  output$geo <- downloadHandler("areas.geojson",function(path) sf::st_write(polygons(),path,driver="GeoJSON",layer="areas",quiet=TRUE))
  output$package <- downloadHandler("bloomr_0.2.0.tar.gz",function(path) file.copy("packages/bloomr_0.2.0.tar.gz",path))
  for (id in c("snippet","map","script","package")) outputOptions(output,id,suspendWhenHidden=FALSE)
}
