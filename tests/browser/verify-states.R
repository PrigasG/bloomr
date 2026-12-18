# Run from the repository root with Rscript tests/browser/verify-states.R.
# Downloads 2024 Census boundaries unless the cache is already populated.
pkgload::load_all()
states <- bloom_states()
counts <- lapply(states$code[states$source == "Census 2024"], function(code) {
  x <- bloom_map(code)$x
  counties <- jsonlite::fromJSON(x$inlineGeometry$counties, simplifyVector = FALSE)$features
  ids <- vapply(counties, function(f) f$properties$id, character(1))
  stopifnot(identical(x$geography, code), !anyDuplicated(ids),
            setequal(ids, names(x$inlineGeometry$local)))
  n <- vapply(counties, function(f) {
    raw <- x$inlineGeometry$local[[f$properties$id]]
    features <- jsonlite::fromJSON(raw, simplifyVector = FALSE)$features
    geoids <- vapply(features, function(z) z$properties$geoid, character(1))
    stopifnot(length(geoids) > 0, all(nchar(geoids) == 10),
              all(startsWith(geoids, f$properties$geoid)), !anyDuplicated(geoids))
    length(geoids)
  }, integer(1))
  single <- bloom_map(code, view = "county_local", county = ids[1])$x
  overview <- bloom_map(code, view = "state_county", bloom_areas = ids[1])$x
  stopifnot(identical(single$inlineGeometry$counties, x$inlineGeometry$local[[ids[1]]]),
            length(overview$inlineGeometry$local) == 0,
            identical(overview$bloomAreas, list(ids[1])))
  message(code, "  ", length(ids), "  ", sum(n))
  c(counties = length(ids), subdivisions = sum(n))
})
print(colSums(do.call(rbind, counts)))
