# Sourcing this file only defines a function. Supply the intended account and server explicitly.
publish_explorer <- function(account,server,app_name="bloomr-explorer",
                             app_visibility="public") {
  if(!requireNamespace("rsconnect",quietly=TRUE)) stop("Install rsconnect first.")
  files <- c("app.R",unlist(lapply(c("cache","modules","packages","www","data"),function(x)
    file.path(x,list.files(file.path("explorer",x),recursive=TRUE)))))
  stopifnot(sum(grepl("[.]zip$",files))==32L,sum(grepl("[.]tar.gz$",files))==2L,
            all(file.exists(file.path("explorer",files))))
  rsconnect::deployApp(appDir="explorer",appFiles=files,appPrimaryDoc="app.R",
                       appName=app_name,account=account,server=server,
                       appVisibility=app_visibility,launch.browser=FALSE)
}
