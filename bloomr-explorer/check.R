# Run in a fresh session from the extracted folder after setup.R
local({
  if(dir.exists("local-library")) .libPaths(c(normalizePath("local-library"),.libPaths()))
  old <- setwd("explorer")
  on.exit(setwd(old))
  options(bloomr.cache_dir=normalizePath("cache"))
  source("../qa/examples.R",local=TRUE)
  source("../qa/uploads.R",local=TRUE)
  stopifnot(length(index)==32,length(examples)==38)
  for(code in names(index)){
    z <- index[[code]]
    stopifnot(setequal(z$counties$id,names(z$local)),!anyDuplicated(z$counties$id))
  }
  for(v in c("state_county","county_local","full")){
    a <- list(geography="ca",view=v)
    if(v=="county_local") a$county <- "los-angeles"
    x <- do.call(preview_map,a)
    y <- do.call(preview_map,a)
    stopifnot(identical(x$x,y$x))
  }
  message("Examples, uploads, geography index and cached California views passed.")
})
