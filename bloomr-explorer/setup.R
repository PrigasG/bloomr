# Run in a fresh R session with the extracted bundle as working directory.
stopifnot(file.exists("explorer/app.R"),getRversion()>="4.1")
deps <- c("shiny","sf","htmlwidgets","htmltools","jsonlite","zip","cli")
missing <- setdiff(deps,rownames(installed.packages()))
if(length(missing)) install.packages(missing,repos="https://cloud.r-project.org")
stopifnot(all(vapply(deps,requireNamespace,logical(1),quietly=TRUE)))
dir.create("local-library",showWarnings=FALSE)
.libPaths(c(normalizePath("local-library"),.libPaths()))
for(file in list.files("explorer/packages",pattern="tar.gz$",full.names=TRUE)){
  install.packages(file,lib=.libPaths()[1],repos=NULL,type="source")
}
stopifnot(as.character(packageVersion("bloomr"))=="0.2.0",
          as.character(packageVersion("glasstabs"))=="0.4.2")
options(bloomr.cache_dir=normalizePath("explorer/cache"))
message("Ready. Run source('run.R') to start Explorer.")
