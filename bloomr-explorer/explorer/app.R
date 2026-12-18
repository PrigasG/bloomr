library(shiny)
library(htmltools)
# Declare the public repository dependencies for rsconnect discovery.
invisible(lapply(list(sf::st_read, htmlwidgets::createWidget, jsonlite::fromJSON,
                      cli::cli_abort, zip::zip_list), is.function))
options(shiny.maxRequestSize = 6 * 1024^2, shiny.sanitize.errors = TRUE,
        bloomr.cache_dir = normalizePath("cache"))

# Use pinned versions from the local source archives when needed.
load_release <- function(name, version) {
  path <- find.package(name, quiet = TRUE)
  if (!length(path) || as.character(packageVersion(name)) != version) {
    lib <- file.path(tempdir(), "explorer-lib")
    dir.create(lib, showWarnings = FALSE)
    .libPaths(c(lib, .libPaths()))
    archive <- file.path("packages", paste0(name, "_", version, ".tar.gz"))
    utils::install.packages(archive, repos = NULL, lib = lib, type = "source",
                            INSTALL_opts = c("--no-docs", "--no-help", "--no-demo"))
  }
  library(name, character.only = TRUE)
  stopifnot(as.character(getNamespaceVersion(name)) == version)
}
load_release("glasstabs", "0.4.2")
load_release("bloomr", "0.2.0")
for (file in c("model", "spatial", "ui", "server"))
  source(file.path("modules", paste0(file, ".R")), local = TRUE, encoding = "UTF-8")
shinyApp(ui, server)
