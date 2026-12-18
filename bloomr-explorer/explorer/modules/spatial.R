# Only read whitelisted files from a private temporary directory.
read_polygons <- function(upload) {
  stopifnot(nrow(upload)==1L,file.size(upload$datapath)<=5*1024^2)
  ext <- tolower(tools::file_ext(upload$name))
  stopifnot(ext %in% c("geojson","gpkg","zip"))
  dir <- tempfile("polygons-")
  dir.create(dir, mode="0700")
  on.exit(unlink(dir, recursive=TRUE))
  file <- file.path(dir,paste0("layer.",ext))
  stopifnot(file.copy(upload$datapath,file))
  driver <- switch(ext,geojson="GeoJSON",gpkg="GPKG",zip="ESRI Shapefile")
  if(ext=="zip"){
    z <- zip::zip_list(file)
    files <- z$filename
    parts <- tolower(tools::file_ext(files))
    stopifnot(length(files)<=6L, all(grepl("^[a-zA-Z0-9 _-]+[.][A-Za-z]+$",files)),
              length(unique(tools::file_path_sans_ext(files)))==1L,
              !anyDuplicated(parts),all(c("shp","shx","dbf","prj") %in% parts),
              all(parts %in% c("shp","shx","dbf","prj","cpg","qix")),
              sum(z$uncompressed_size)<=12*1024^2)
    for(i in seq_along(files)){
      con <- unz(file,files[i],open="rb")
      buf <- tryCatch(readBin(con,"raw",n=z$uncompressed_size[i]+1L),finally=close(con))
      stopifnot(length(buf)==z$uncompressed_size[i])
      writeBin(buf,file.path(dir,paste0("layer.",parts[i])))
    }
    file <- file.path(dir,"layer.shp")
  }
  x <- sf::st_read(file,quiet=TRUE,drivers=driver,stringsAsFactors=FALSE)
  stopifnot(nrow(x)>0,nrow(x)<=1500,ncol(x)<=80,!is.na(sf::st_crs(x)),
            all(as.character(sf::st_geometry_type(x)) %in% c("POLYGON","MULTIPOLYGON")),
            !any(sf::st_is_empty(x)),nrow(sf::st_coordinates(x))<=160000)
  x <- sf::st_transform(x,4326)
  ok <- vapply(sf::st_drop_geometry(x),function(v) is.character(v)||is.numeric(v),logical(1))
  stopifnot(sum(ok)>=2)
  x[,names(ok)[ok],drop=FALSE]
}
