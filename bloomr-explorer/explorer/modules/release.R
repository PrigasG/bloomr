# Shared inputs for the live demonstrations and the downloadable scripts.
palettes <- c("default","blues","teal","greens","oranges","viridis","cividis",
              "plasma","magma","rdbu","brbg","piyg","custom")
# Deliberately include both outliers and a missing observation.
nj$score <- c(0,10,20,30,40,50,60,70,80,90,100,105,-5,NA,12,25,38,55,67,82,98)
metrics <- c(metrics,"Scale test (synthetic)"="score")
sample_map$district_code <- sprintf("D%02d",match(sample_map$district,sort(unique(sample_map$district))))
for_demo <- function(...) {
  x <- data_spec("score")
  x$args <- utils::modifyList(x$args,list(initial_state="expanded"))
  x$args[names(list(...))] <- list(...)
  x
}
sample_layer <- function(flat=FALSE){
  spec(sample_map,id="area_id",label="area_name",value="rate",
       parent=if(!flat)"district_code",parent_label=if(!flat)"district",
       initial_state="expanded",kind="demo")
}
examples <- c(examples,list(
 "21   Open expanded"=spec("nj",initial_state="expanded"),
 "22   Origin after dragging"=spec("nj",initial_state="expanded",local_origin="expanded"),
 "23   Original position"=spec("nj",initial_state="expanded",local_origin="original"),
 "24   Fixed scale and missing data"=for_demo(colors=list(palette="viridis",limits=c(0,100),na_color="#B6BCCD",na_label="Missing")),
 "25   Asymmetric midpoint"=spec(data=data.frame(geoid=nj$geoid,change=seq(-10,30,2)),value="change",
          value_label="Synthetic change",colors=list(palette="rdbu",limits=c(-10,30),midpoint=0),initial_state="expanded"),
 "26   Labeled bands"=for_demo(colors=list(palette="teal",breaks=c(0,30,70,100),labels=c("Low","Medium","High"))),
 "27   Outliers as missing"=for_demo(colors=list(palette="cividis",limits=c(0,100),oob="na",na_label="Missing or outside range")),
 "28   Outline over data"=for_demo(bloom_areas="bergen",bloom_color="#F97316"),
 "29   Solid highlight"=for_demo(bloom_areas="bergen",bloom_color="#F97316",color_mode="override"),
 "30   Override every fill"=for_demo(bloom_color="#F97316",color_mode="override"),
 "31   Custom outline wins"=for_demo(bloom_areas="bergen",bloom_color="#F97316",style=list(bloom_outline_color="#9728C4",bloom_outline_width=4)),
 "32   One polygon layer"=sample_layer(TRUE),
 "33   Parent codes and names"=sample_layer(),
 "34   Animation precedence"=spec(animation=list(duration=1200,scale=1.15,spread=1.1),duration=470),
 "35   Queue a Bergen drill-down"=spec(kind="queue"),
 "36   Keep or replace limits"=within(for_demo(colors=list(palette="viridis",limits=c(0,100))),kind<-"live"),
 "37   Automatic bins"=for_demo(colors=list(palette="plasma",n_breaks=5L)),
 "38   Custom palette"=for_demo(colors=list(palette=c("#713B98","#F5F3ED","#007666"),limits=c(0,100),midpoint=50))
))
lessons <- c(
 "All 21 NJ counties should separate on load.",
 "Drag a county, then double-click it. Local areas start at the moved position.",
 "Drag a county, then double-click it. Compare its starting point with example 22.",
 "Values outside 0 to 100 use the nearest endpoint. Look for the missing-value key.",
 "Zero should sit one quarter of the way from -10 to 30.",
 "The legend should have Low, Medium and High bands.",
 "Both outliers and the missing value use the same swatch.",
 "Bergen keeps its data fill with an orange outline.",
 "Only Bergen uses a solid orange fill. Check the legend.",
 "All counties turn orange. The numeric ramp should disappear.",
 "The purple outline should win over orange.",
 "All 24 polygons bloom directly. Double-click to return.",
 "Four named districts use stable codes. Double-click a district to explore.",
 "Click Bloom. The explicit 470 ms duration wins over 1,200 ms.",
 "Wait for 70 municipalities. Replay sends reset, expand, select and local expand in order.",
 "Change values, then change limits. Watch the legend endpoints and map positions.",
 "The range is divided into five bands.",
 "The neutral color falls at 50.")
helper_names <- c(style="bloom_style",animation="bloom_animation",colors="bloom_palette")
build_args <- function(s) {
  a <- arguments(s)
  for(k in intersect(names(a),names(helper_names)))
    a[[k]] <- do.call(get(helper_names[[k]],asNamespace("bloomr")),a[[k]])
  a
}
helper_code <- function(k,v){
  if(!k %in% names(helper_names)) return(literal(v))
  args <- vapply(names(v),function(n) paste0(n," = ",literal(v[[n]])),character(1))
  paste0(helper_names[[k]],"(\n    ",paste(args,collapse=",\n    "),"\n  )")
}
proxy_code <- function(kind,call) {
  queued <- kind=="queue"
  buttons <- if(queued) '  actionButton("replay", "Replay"),' else
    '  actionButton("values", "Change values"),\n  actionButton("limits", "Change limits"),'
  body <- if(queued) c('  observeEvent(input$replay, {','    bloom_reset(p)','    bloom_expand(p)',
      '    bloom_select(p, "bergen")','    bloom_expand(p, "local")','  }, ignoreNULL = FALSE)') else
    c('  observeEvent(input$values, {','    d <- indicators','    d$score <- d$score / 2',
      '    bloom_update_data(p, d, value = "score")','  })',
      '  observeEvent(input$limits, {','    bloom_update_data(p, indicators, value = "score",',
      '      colors = bloom_palette("plasma", limits = c(0, 120)))','  })')
  paste(c("library(shiny)","ui <- fluidPage(",buttons,'  bloomOutput("map")',")",
          "server <- function(input, output, session) {",'  p <- bloomProxy("map", session)',
          paste0('  output$map <- renderBloom(',call,')'),body,"}","shinyApp(ui, server)"),collapse="\n")
}

scale_args <- function(input, color) {
  type <- pick(input$scaleType,c("continuous","bins","cuts"))
  pal <- pick(input$palette,palettes)
  if(pal=="custom"){
    pal <- trimws(strsplit(input$stops,",",fixed=TRUE)[[1]])
    validate(need(length(pal)>=2 && length(pal)<=12 && all(grepl("^#[[:xdigit:]]{6}$",pal)),
                  "Enter 2 to 12 six-digit hex colors separated by commas."))
  }
  opts <- list(palette=pal)
  if(type=="cuts"){
    cuts <- suppressWarnings(as.numeric(strsplit(input$cuts,",",fixed=TRUE)[[1]]))
    validate(need(length(cuts)>=3 && length(cuts)<=10 && all(is.finite(cuts)) && all(diff(cuts)>0),
                  "Use 3 to 10 increasing break points."))
    opts$breaks <- cuts
    if(nzchar(trimws(input$bands))) {
      opts$labels <- trimws(strsplit(input$bands,",",fixed=TRUE)[[1]])
      validate(need(length(opts$labels)==length(cuts)-1 && all(nzchar(opts$labels)),"Enter one label per interval."))
    }
  } else {
    if(isTRUE(input$fixed)){
      opts$limits <- c(input$lo,input$hi)
      validate(need(length(opts$limits)==2 && all(is.finite(opts$limits)) && input$lo<input$hi,"Minimum must be below maximum."))
    }
    if(type=="bins") opts$n_breaks <- as.integer(input$binCount)
    if(type=="continuous" && isTRUE(input$center)) {
      validate(need(is.finite(input$mid) && (is.null(opts$limits) || (input$mid>input$lo && input$mid<input$hi)),
                    "Choose a midpoint inside the scale limits."))
      opts$midpoint <- input$mid
    }
  }
  if(identical(input$outliers,"na")) opts$oob <- "na"
  if(isTRUE(input$missingStyle)){
    opts$na_color <- color("missingColor")
    opts$na_label <- trimws(input$missingText)
    validate(need(nzchar(opts$na_label),"Give missing values a label."))
  }
  if(!identical(opts,list(palette="default"))) opts else NULL
}
