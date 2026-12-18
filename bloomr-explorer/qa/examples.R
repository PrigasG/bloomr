library(bloomr)
library(shiny)
library(glasstabs)
source("modules/model.R")
for(i in seq_along(examples)){
 s <- examples[[i]]
 expected <- do.call(bloom_map,build_args(s))
 src <- code_for(s)
 stopifnot(identical(readLines(file.path("../examples",paste0(gsub("[^A-Za-z0-9]+","-",names(examples)[i]),".R"))),strsplit(src,"\n",fixed=TRUE)[[1]]))
 cat(i,names(examples)[i],"\n")
 expr <- parse(text=src)
 if(s$kind=="html") expr <- expr[-length(expr)]
 actual <- eval(expr,new.env())
 if(s$kind %in% c("shiny","proxy","live","queue")) stopifnot(inherits(actual,"shiny.appobj")) else {
   for(field in c("palette","colorMode","initialState","duration","localOrigin","style","bloomSpread","bloomScale","valueLabel")) stopifnot(identical(actual$x[[field]],expected$x[[field]]))
   stopifnot(identical(actual$x$geography,expected$x$geography),
             identical(actual$x$data,expected$x$data),
             identical(actual$x$bloomAreas,expected$x$bloomAreas))
 }
}
