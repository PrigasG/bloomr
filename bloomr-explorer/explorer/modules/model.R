states <- bloom_states()
index <- readRDS("data/index.rds")
stopifnot(identical(names(index),states$code), length(list.files("cache",pattern="zip$")) == 32)
nj <- read.csv("data/nj-counties.csv", colClasses = c(geoid="character"))
sample_path <- "data/demo-service-areas.geojson"
sample_map <- sf::st_read(sample_path,quiet=TRUE)
# Small fictional grids with different parent groupings for the upload tutorial.
grid_sample <- function(n,school=FALSE){
  geom <- sf::st_make_grid(sf::st_as_sfc(sf::st_bbox(c(xmin=-75,ymin=40,xmax=-74,ymax=40.75),crs=sf::st_crs(4326))),n=c(n,4))
  i <- seq_along(geom)
  group <- if(school) ((i-1)%%n)%/%2 else (i-1)%/%n
  sf::st_sf(area_id=sprintf("A%02d",i),area_name=paste(if(school)"School" else "Zone",i),
            district=paste("District",LETTERS[group+1]),rate=(i*13)%%37,geometry=geom)
}
zones <- grid_sample(5)
schools <- grid_sample(8,TRUE)
metrics <- c("Population (2023)"="population","Growth (2020 to 2023)"="change",
             "Births (2023)"="births","Deaths (2023)"="deaths","Clinic visits (synthetic)"="visits")
themes <- c("Light"="light","Dark"="dark","Follow device"="auto")
views <- c("Full hierarchy"="full","State to county"="state_county","County to local"="county_local")
pick <- function(x, choices) if (length(x)==1 && x %in% choices) x else unname(choices[1])
spec <- function(geo="nj", ..., kind="map") list(args=c(list(geography=geo),list(...)),kind=kind)
data_spec <- function(metric,legend=TRUE,tips=TRUE) {
  d <- nj[c("geoid","county",metric)]
  spec(data=d,value=metric,value_label=names(metrics)[match(metric,metrics)],
       value_suffix=if(metric=="change") "%" else NULL,
       show_legend=if(!legend) FALSE else NULL,
       tooltip_fields=if(tips) c(County="county") else NULL,kind="data")
}
demo_spec <- function() spec(sample_map,parent="district",id="area_id",label="area_name",
                             value="rate",kind="demo")
examples <- list(
 "01   First map"=spec(),
 "02   Change state"=spec("ca"),
 "03   State to counties"=spec("tx",view="state_county"),
 "04   County to municipalities"=spec(view="county_local",county="bergen"),
 "05   Highlight one county"=spec(bloom_areas="bergen",bloom_color="#E76F37"),
 "06   Highlight several counties"=spec(bloom_areas=c("bergen","essex","hudson"),bloom_color="#008875"),
 "07   Change bloom color"=spec("ny",bloom_color="#7556B5"),
 "08   Enlarge areas"=spec(bloom_scale=1.35),
 "09   Increase spread"=spec("co",bloom_spread=1.4),
 "10   Style connectors"=spec(style=list(connector_pattern="dashed",connector_color="#08796D")),
 "11   Label selected areas"=spec(labels="custom",label_areas=c("bergen","essex")),
 "12   Frame the canvas"=spec(appearance="card",overview_boundaries=FALSE),
 "13   Dark theme"=spec("pa",theme="dark"),
 "14   Map population"=data_spec("population",tips=FALSE),
 "15   Add tooltip details"=data_spec("change"),
 "16   Check geographic IDs"=within(data_spec("births"),kind<-"check"),
 "17   Custom polygons"=demo_spec(),
 "18   Embed in Shiny"=spec(controls=TRUE,kind="shiny"),
 "19   Update with a proxy"=spec(kind="proxy"),
 "20   Save portable HTML"=spec(portable=TRUE,kind="html"))
source("modules/release.R",local=TRUE)
# Produce R literals only. No visitor code is parsed or evaluated.
literal <- function(x) paste(deparse(x,width.cutoff=62L,control=c("keepNA","keepInteger","niceNames","showAttributes")),collapse="\n")
arguments <- function(s) Filter(Negate(is.null),s$args)
code_for <- function(s) {
  a <- arguments(s)
  lead <- c("# Requires bloomr 0.2.0 (Explorer build)","library(bloomr)")
  first <- if(is.character(a$geography)) literal(a$geography) else "areas"
  if(s$kind=="demo") lead <- c(lead,'areas <- sf::st_read(system.file("extdata", "demo-service-areas.geojson", package = "bloomr"), quiet = TRUE)')
  if(s$kind=="upload") lead <- c(lead,"# Choose the GeoJSON downloaded from Explorer.", "areas <- sf::st_read(file.choose(), quiet = TRUE)")
  if(!is.null(a$data)){
    fields <- vapply(names(a$data),function(k) paste0("  ",k," = ",literal(a$data[[k]])),character(1))
    lead <- c(lead,"", "indicators <- data.frame(",paste(fields,collapse=",\n"),")")
    if(s$kind=="check") lead <- c(lead,'print(bloom_check_data(indicators, value = "births", geography = "nj"))')
  }
  rest <- vapply(setdiff(names(a),"geography"),function(k)
    paste0(k," = ",if(k=="data") "indicators" else helper_code(k,a[[k]])),character(1))
  call <- if(!length(rest)) paste0("bloom_map(",first,")") else
    paste0("bloom_map(\n  ",paste(c(first,rest),collapse=",\n  "),"\n)")
  if(s$kind %in% c("queue","live")) call <- proxy_code(s$kind,call)
  if(s$kind=="demo" && "district_code" %in% c(a$parent,a$id,a$label,a$parent_label)) lead <- c(lead,'areas$district_code <- sprintf("D%02d", match(areas$district, sort(unique(areas$district))))')
  if(s$kind=="html") call <- paste0("map <- ",call,'\nhtmlwidgets::saveWidget(map, "bloom.html", selfcontained = TRUE)')
  if(s$kind %in% c("shiny","proxy")){
    proxy <- s$kind=="proxy"
    call <- paste(c("library(shiny)","ui <- fluidPage(",
       if(proxy) '  sliderInput("spread", "Spread", 0.5, 1.5, 1, step = 0.05),',
       '  bloomOutput("map")',")","server <- function(input, output, session) {",
       paste0("  output$map <- renderBloom(",gsub("\n","\n  ",call),")"),
       if(proxy) '  observeEvent(input$spread, {\n    bloom_update_bloom(bloomProxy("map", session), bloom_spread = input$spread)\n  })',
       "}","shinyApp(ui, server)"),collapse="\n")
  }
  paste(c(lead,"",call),collapse="\n")
}

# Keep at most four public layers per worker. The closure belongs to this
# copy of bloom_map only. It never caches user uploads, values or widgets.
preview_map <- local({
  fun <- bloom_map
  env <- new.env(parent=environment(fun))
  load_layer <- getFromNamespace(".bloom_census","bloomr")
  layers <- list()
  env$.bloom_census <- function(code,view,county) {
    key <- paste(code,view,county,sep="/")
    if(is.null(layers[[key]])){
      layer <- load_layer(code,view,county)
      if(length(layers)>=4L) layers <<- layers[-1L]
      layers[[key]] <<- layer
    }
    layers[[key]]
  }
  environment(fun) <- env
  fun
})
