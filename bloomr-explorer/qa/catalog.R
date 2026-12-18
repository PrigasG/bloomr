library(bloomr)
options(bloomr.cache_dir=normalizePath("cache"))
codes <- bloom_states()$code
county <- getFromNamespace(".bloom_layer","bloomr")("us_county")
idx <- setNames(lapply(codes,function(code){
 if(code %in% c("tx","nj")){
   a <- bloom_counties(code)
   b <- getFromNamespace(".bloom_builtin_geometry","bloomr")(code)$local
   children <- lapply(b,function(raw){
     fs <- jsonlite::fromJSON(raw,simplifyVector=FALSE)$features
     do.call(rbind,lapply(fs,function(f) data.frame(name=as.character(c(f$properties$name,f$properties$MUN_LABEL,f$properties$NAME,f$properties$geoid)[1]),geoid=as.character(c(f$properties$geoid,f$properties$id)[1]))))
   })
 } else {
   x <- sf::st_drop_geometry(county[county$STUSPS==toupper(code),])
   a <- data.frame(id=gsub("[^a-z0-9]+","-",tolower(sub(" County$","",x$NAMELSAD))),name=x$NAMELSAD,geoid=x$GEOID)
   local <- sf::st_drop_geometry(getFromNamespace(".bloom_subdivisions","bloomr")(code))
   children <- split(local[c("name","geoid")],a$id[match(substr(local$geoid,1,5),a$geoid)])
 }
 stopifnot(setequal(a$id,names(children)))
 list(counties=a[order(a$name),],local=children)
}),codes)
saveRDS(idx,"data/index.rds",version=3)
