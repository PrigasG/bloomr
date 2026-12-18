# Convert user-supplied polygon boundaries into the small internal GeoJSON
# contract. Only sf is needed for this optional path, not for built-in maps.

.bloom_extract_polygons <- function(geom, context = "polygon boundaries") {
  types <- as.character(sf::st_geometry_type(geom))
  if (all(types %in% c("POLYGON", "MULTIPOLYGON"))) {
    return(geom)
  }
  extracted <- lapply(seq_along(geom), function(i) {
    g <- geom[i]
    t <- as.character(sf::st_geometry_type(g))
    if (t %in% c("POLYGON", "MULTIPOLYGON")) return(g[[1L]])
    if (t == "GEOMETRYCOLLECTION") {
      polys <- tryCatch(sf::st_collection_extract(g, "POLYGON"), error = function(e) NULL)
      if (!is.null(polys) && length(polys) && !all(sf::st_is_empty(polys))) {
        combined <- sf::st_combine(polys)
        if (!sf::st_is_empty(combined)) return(combined[[1L]])
      }
    }
    stop("Some ", context, " could not be repaired into valid polygons. Clean those geometries in sf first.",
         call. = FALSE)
  })
  sf::st_sfc(extracted, crs = sf::st_crs(geom))
}

.bloom_repair_sf <- function(features, context = "polygon boundaries") {
  is_bad <- function(x) !all(sf::st_is_valid(x) %in% TRUE)
  if (!is_bad(features)) return(features)

  features <- sf::st_make_valid(features)
  if (is_bad(features) && isTRUE(sf::sf_use_s2())) {
    # s2 spherical repair can leave planar self-intersections unresolved in
    # EPSG:4326; fall back to planar GEOS repair and restore the user setting.
    old_s2 <- suppressMessages(sf::sf_use_s2(FALSE))
    on.exit(suppressMessages(sf::sf_use_s2(old_s2)), add = TRUE)
    features <- sf::st_make_valid(features)
  }
  sf::st_geometry(features) <- .bloom_extract_polygons(sf::st_geometry(features), context)
  if (any(sf::st_is_empty(features))) {
    stop("Some ", context, " became empty after repair. Clean those geometries in sf first.",
         call. = FALSE)
  }
  features
}

.bloom_safe_union <- function(sfc, context) {
  do_union <- function(geom) {
    u <- sf::st_union(geom)
    if (!all(sf::st_is_valid(u) %in% TRUE)) u <- sf::st_make_valid(u)
    .bloom_extract_polygons(u, context)
  }
  unioned <- tryCatch(do_union(sfc), error = function(e) {
    if (!isTRUE(sf::sf_use_s2())) {
      stop("Could not combine polygons for ", context, ": ", conditionMessage(e), call. = FALSE)
    }
    old_s2 <- suppressMessages(sf::sf_use_s2(FALSE))
    on.exit(suppressMessages(sf::sf_use_s2(old_s2)), add = TRUE)
    tryCatch(do_union(sfc), error = function(e2) {
      stop("Could not combine polygons for ", context, ": ", conditionMessage(e2), call. = FALSE)
    })
  })
  if (!length(unioned) || any(sf::st_is_empty(unioned))) {
    stop("Combined geometry for ", context, " is empty.", call. = FALSE)
  }
  unioned[[1L]]
}

.bloom_prepare_custom <- function(geography, parent = NULL, id = "id",
                                  label = "name", parent_label = NULL) {
  if (!requireNamespace("sf", quietly = TRUE)) {
    stop("Install the optional 'sf' package to use custom geographic boundaries.", call. = FALSE)
  }
  if (inherits(geography, "sf")) {
    features <- geography
  } else {
    if (!file.exists(geography)) stop("spatial file not found: ", geography, call. = FALSE)
    features <- tryCatch(sf::st_read(geography, quiet = TRUE), error = function(e) {
      stop("Could not read the spatial file: ", conditionMessage(e), call. = FALSE)
    })
  }
  if (!inherits(features, "sf") || !nrow(features)) {
    stop("Custom geography must contain polygon features.", call. = FALSE)
  }

  single_level <- is.null(parent)
  if (!single_level && (!is.character(parent) || length(parent) != 1L || is.na(parent) || !nzchar(trimws(parent)))) {
    stop("`parent` must be NULL (for single-level maps) or one parent-area column name.", call. = FALSE)
  }
  if (!is.null(parent_label)) {
    if (single_level) {
      stop("`parent_label` requires `parent` to be set.", call. = FALSE)
    }
    if (!is.character(parent_label) || length(parent_label) != 1L || is.na(parent_label) ||
        !nzchar(trimws(parent_label))) {
      stop("`parent_label` must be one column name.", call. = FALSE)
    }
  }

  required_cols <- c(id, label)
  if (!single_level) required_cols <- c(parent, required_cols)
  if (!is.null(parent_label)) required_cols <- c(required_cols, parent_label)
  for (column in required_cols) {
    if (!is.character(column) || length(column) != 1L || is.na(column) || !column %in% names(features)) {
      stop(sprintf("Custom geography needs a '%s' column.", paste(column, collapse = ", ")), call. = FALSE)
    }
  }

  ids <- trimws(as.character(features[[id]]))
  labels <- trimws(as.character(features[[label]]))
  if (anyNA(ids) || any(!nzchar(ids)) || anyDuplicated(ids)) {
    stop("Child-area IDs must be unique and nonempty.", call. = FALSE)
  }
  labels[is.na(labels) | !nzchar(labels)] <- ids[is.na(labels) | !nzchar(labels)]

  if (!single_level) {
    parents <- trimws(as.character(features[[parent]]))
    if (anyNA(parents) || any(!nzchar(parents))) stop("Parent identifiers cannot be empty.", call. = FALSE)
    if (any(ids %in% parents)) {
      stop("Parent and child IDs must be distinct. Rename any overlapping IDs.", call. = FALSE)
    }
    unique_parents <- unique(parents)
    if (!is.null(parent_label)) {
      raw_plabels <- trimws(as.character(features[[parent_label]]))
      parent_names <- vapply(unique_parents, function(p) {
        vals <- unique(raw_plabels[parents == p])
        vals <- vals[!is.na(vals) & nzchar(vals)]
        if (!length(vals)) return(p)
        if (length(vals) > 1L) {
          stop("Parent '", p, "' has multiple distinct values in `parent_label`.", call. = FALSE)
        }
        vals[[1L]]
      }, character(1), USE.NAMES = FALSE)
    } else {
      parent_names <- unique_parents
    }
  }

  if (is.na(sf::st_crs(features))) {
    stop("Set the coordinate reference system (CRS) before using custom geography.", call. = FALSE)
  }
  features <- sf::st_zm(features, drop = TRUE, what = "ZM")
  types <- as.character(sf::st_geometry_type(features))
  if (any(!types %in% c("POLYGON", "MULTIPOLYGON"))) {
    stop("Custom geography supports Polygon and MultiPolygon boundaries only.", call. = FALSE)
  }
  if (any(sf::st_is_empty(features))) stop("Custom geography contains empty polygons.", call. = FALSE)


  # Repair in source CRS first so s2 spherical topology does not fail on planar slivers,
  # then transform to WGS84 and verify validity again.
  features <- .bloom_repair_sf(features, "polygon boundaries")
  features <- sf::st_transform(features, 4326)
  features <- .bloom_repair_sf(features, "transformed polygon boundaries")

  if (single_level) {
    areas_sf <- sf::st_sf(id = ids, geoid = ids, name = labels,
                          geometry = sf::st_geometry(features))
    all_geom <- .bloom_safe_union(sf::st_geometry(areas_sf), "the overall map outline")
    root_sf <- sf::st_sf(id = "root", name = "Map", geometry = sf::st_sfc(all_geom, crs = 4326))
    geometry <- list(state = .bloom_geojson(root_sf), counties = .bloom_geojson(areas_sf), local = list())
    attr(geometry, "meta") <- list(name = "Custom map", countyLabel = "areas",
                                   localLabel = "areas", root = "", state = "", counties = "",
                                   singleLevel = TRUE)
    return(geometry)
  }

  # Keep the visible area names, and strip all other user data from geometry.
  children <- sf::st_sf(id = ids, geoid = ids, name = labels,
                        parent_id = parents, geometry = sf::st_geometry(features))
  unioned <- lapply(unique_parents, function(p) {
    .bloom_safe_union(sf::st_geometry(features)[which(parents == p)], paste0("parent '", p, "'"))
  })
  parent_geom <- sf::st_sfc(unioned, crs = 4326)
  parent_sf <- sf::st_sf(id = unique_parents, geoid = unique_parents,
                         name = parent_names, geometry = parent_geom)
  all_geom <- .bloom_safe_union(sf::st_geometry(parent_sf), "the overall map outline")
  root_sf <- sf::st_sf(id = "root", name = "Map", geometry = sf::st_sfc(all_geom, crs = 4326))


  # Keep GeoJSON as text until the browser parses it. This preserves even
  # single-feature arrays and single-ring polygons in htmlwidgets JSON.
  locals <- stats::setNames(lapply(unique_parents, function(p) {
    .bloom_geojson(children[which(parents == p), , drop = FALSE])
  }), unique_parents)
  geometry <- list(state = .bloom_geojson(root_sf), counties = .bloom_geojson(parent_sf), local = locals)
  attr(geometry, "meta") <- list(name = "Custom map", countyLabel = "regions",
                                 localLabel = "areas", root = "", state = "", counties = "",
                                 singleLevel = FALSE)
  geometry
}

# GDAL serializes geometry rings with correct GeoJSON nesting and coordinates.
.bloom_geojson <- function(x) {
  file <- tempfile(fileext = ".geojson")
  on.exit(unlink(file), add = TRUE)
  sf::st_write(sf::st_transform(x, 4326), file, layer = "areas", driver = "GeoJSON", quiet = TRUE)
  paste(readLines(file, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}
