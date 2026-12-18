stopifnot(file.exists("explorer/app.R"))
if(dir.exists("local-library")) .libPaths(c(normalizePath("local-library"),.libPaths()))
shiny::runApp("explorer",launch.browser=interactive())
