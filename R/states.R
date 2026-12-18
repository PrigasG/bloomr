# Census state FIPS codes for the tested cartographic boundary release.
.bloom_fips <- c(
  al = "01", az = "04", ar = "05", ca = "06", co = "08", de = "10",
  fl = "12", ga = "13", id = "16", il = "17", "in" = "18", ia = "19",
  ks = "20", ky = "21", me = "23", md = "24", ma = "25", mi = "26",
  mn = "27", ms = "28", mo = "29", nv = "32", nh = "33", ny = "36",
  nc = "37", oh = "39", or = "41", pa = "42", wa = "53", wi = "55"
)

.bloom_state <- function(x) {
  if (is.character(x) && length(x) == 1L && !is.na(x)) {
    code <- tolower(trimws(x))
    index <- match(code, tolower(datasets::state.name))
    if (!is.na(index)) code <- tolower(datasets::state.abb[index])
    if (code %in% c("nj", "tx", names(.bloom_fips))) return(code)
  }
  stop("Unsupported geography. Choose a state from bloom_states().", call. = FALSE)
}

#' List available state maps
#'
#' @return A data frame of codes, state names, sources and local levels.
#' @examples
#' bloom_states()
#' @export
bloom_states <- function() {
  code <- sort(c("nj", "tx", names(.bloom_fips)))
  data.frame(code = code,
             name = datasets::state.name[match(toupper(code), datasets::state.abb)],
             source = ifelse(code %in% c("nj", "tx"), "bundled", "Census 2024"),
             local = ifelse(code == "nj", "municipalities", "county subdivisions"))
}

# Cache only complete, readable files. Use a session directory unless the
# user explicitly chooses a persistent cache.
.bloom_layer <- function(layer) {
  if (!requireNamespace("sf", quietly = TRUE)) {
    stop("Install 'sf' to load Census geography. NJ and TX are bundled.", call. = FALSE)
  }
  dir <- getOption("bloomr.cache_dir", file.path(tempdir(), "bloomr"))
  if (!dir.exists(dir)) dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  if (!dir.exists(dir)) stop("Cannot create the bloomr cache directory.", call. = FALSE)
  stem <- paste0("cb_2024_", layer, "_500k")
  path <- file.path(dir, paste0(stem, ".zip"))
  read_layer <- function(file) {
    dsn <- paste0("/vsizip/", normalizePath(file, winslash = "/"), "/", stem, ".shp")
    x <- sf::st_read(dsn, quiet = TRUE)
    if (!nrow(x) || !all(c("GEOID", "STATEFP", "NAME", if (layer != "us_state") "NAMELSAD") %in% names(x)) ||
        anyDuplicated(x$GEOID) || anyNA(x$GEOID)) stop("Invalid Census layer.")
    x
  }
  if (file.exists(path)) {
    cached <- tryCatch(read_layer(path), error = function(e) NULL)
    if (!is.null(cached)) return(cached)
  }
  url <- paste0("https://www2.census.gov/geo/tiger/GENZ2024/shp/", basename(path))
  tmp <- tempfile(tmpdir = dir, fileext = ".zip")
  on.exit(unlink(tmp), add = TRUE)
  x <- tryCatch({
    if (utils::download.file(url, tmp, mode = "wb", quiet = TRUE) != 0L) stop("Download failed.")
    read_layer(tmp)
  }, error = function(e) {
    stop("Cannot load Census geography from ", url, ". Check your connection or prefill ",
         dir, ". ", conditionMessage(e), call. = FALSE)
  })
  if (!file.rename(tmp, path)) warning("Could not cache ", basename(path), call. = FALSE)
  x
}

.bloom_counties <- function(code) {
  x <- .bloom_layer("us_county")
  x <- x[x$STATEFP == .bloom_fips[[code]], ]
  # Keep independent cities distinct from counties with the same name.
  id <- gsub("[^a-z0-9]+", "-", tolower(sub(" County$", "", x$NAMELSAD)))
  if (!nrow(x) || anyDuplicated(id)) stop("Invalid county identifiers for ", code)
  sf::st_sf(id = id, geoid = x$GEOID, name = x$NAMELSAD, geometry = sf::st_geometry(x))
}

#' Find county IDs and GEOIDs for a state
#'
#' @param geography State code or name from bloom_states().
#' @return A data frame with id, geoid and name. Census states require sf
#'   and download the national county file on first use.
#' @examples
#' head(bloom_counties("nj"))
#' @export
bloom_counties <- function(geography) {
  code <- .bloom_state(geography)
  if (code %in% names(.bloom_fips)) {
    x <- sf::st_drop_geometry(.bloom_counties(code))
  } else {
    base <- system.file("htmlwidgets", "lib", "bloomr-geo", "data", package = "bloomr")
    file <- if (code == "tx") "tx/counties.geojson" else "nj_counties.geojson"
    x <- jsonlite::read_json(file.path(base, file), simplifyVector = TRUE)$features$properties
    x <- x[c("id", "geoid", "name")]
  }
  x[order(x$name), , drop = FALSE]
}

.bloom_subdivisions <- function(code) {
  x <- .bloom_layer(paste0(.bloom_fips[[code]], "_cousub"))
  sf::st_sf(id = x$GEOID, geoid = x$GEOID, name = x$NAMELSAD,
            geometry = sf::st_geometry(x))
}

.bloom_census <- function(code, view, county) {
  counties <- .bloom_counties(code)
  if (view == "county_local") {
    counties <- counties[counties$id == county | counties$geoid == county, ]
    if (nrow(counties) != 1L) stop("County not found in ", toupper(code), ". See bloom_counties().")
    root <- counties
    level <- "subdivisions"
  } else {
    states <- .bloom_layer("us_state")
    root <- states[states$STATEFP == .bloom_fips[[code]], "NAME", drop = FALSE]
    names(root)[names(root) == "NAME"] <- "name"
    level <- "counties"
  }
  local <- list()
  allowed <- c(counties$id, counties$geoid)
  if (view != "state_county") {
    children <- .bloom_subdivisions(code)
    groups <- split(seq_len(nrow(children)), substr(children$geoid, 1, 5))
    if (!all(counties$geoid %in% names(groups))) stop("Missing subdivisions in ", code)
    if (view == "county_local") {
      counties <- children[groups[[counties$geoid]], ]
      allowed <- counties$geoid
    } else {
      allowed <- c(allowed, children$geoid)
      local <- stats::setNames(lapply(counties$geoid, function(g) {
        .bloom_geojson(children[groups[[g]], ])
      }), counties$id)
    }
  }
  list(geometry = list(state = .bloom_geojson(root), counties = .bloom_geojson(counties),
                       local = local),
       ids = allowed, overview = c(counties$id, counties$geoid),
       meta = list(name = root$name, countyLabel = level, localLabel = "subdivisions",
                   root = "", state = "", counties = ""))
}
