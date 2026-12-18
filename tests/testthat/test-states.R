test_that("the state catalog includes bundled maps and accepts full names", {
  states <- bloom_states()
  expect_equal(nrow(states), 32L)
  expect_identical(vapply(states$name, .bloom_state, character(1), USE.NAMES = FALSE),
                   states$code)
  expect_equal(nrow(bloom_counties("Texas")), 254L)
  expect_true("bergen" %in% bloom_counties(" NJ ")$id)
  expect_identical(bloom_map("New Jersey")$x$geography, "nj")
})

test_that("Census views request only the layers they use", {
  skip_if_not_installed("sf")
  skip_if_not_installed("testthat", "3.2.0")
  polygon <- sf::st_polygon(list(matrix(c(0,0,1,0,1,1,0,1,0,0), ncol = 2, byrow = TRUE)))
  calls <- character()
  layer <- function(layer) {
    calls <<- c(calls, layer)
    id <- switch(layer, us_state = "06", us_county = "06037", "06_cousub" = "0603792360")
    name <- switch(layer, us_state = "California", us_county = "Los Angeles County",
                   "06_cousub" = "Palos Verdes CCD")
    sf::st_sf(STATEFP = "06", GEOID = id, NAME = name, NAMELSAD = name,
              geometry = sf::st_sfc(polygon, crs = 4326))
  }
  local_mocked_bindings(.bloom_layer = layer)
  x <- bloom_map("CA", view = "state_county", bloom_areas = "los-angeles")$x
  expect_setequal(calls, c("us_state", "us_county"))
  expect_length(x$inlineGeometry$local, 0)
  expect_identical(x$customMeta$name, "California")
  expect_error(bloom_map("ca", view = "state_county", bloom_areas = "bergen"), "bloom_counties")
  expect_error(bloom_map("ca", view = "county_local", county = "bergen"), "not found")
  y <- bloom_map("California", view = "county_local", county = "06037",
                 bloom_areas = "0603792360")$x
  expect_identical(y$customMeta$name, "Los Angeles County")
  expect_identical(y$inlineGeometry$counties, bloom_map("ca")$x$inlineGeometry$local[["los-angeles"]])
  d <- data.frame(geoid = c("06037", "0603792360", "34003"), rate = 1:3)
  expect_identical(bloom_check_data(d, value = "rate", geography = "ca")$matched, 2L)
})

test_that("custom polygon files retain attributes", {
  skip_if_not_installed("sf")
  areas <- sf::st_read(system.file("extdata", "demo-service-areas.geojson", package = "bloomr"),
                       quiet = TRUE)
  dir <- tempfile()
  dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE))
  for (ext in c("shp", "gpkg")) {
    path <- file.path(dir, paste0("areas.", ext))
    sf::st_write(areas, path, quiet = TRUE)
    map <- bloom_map(path, parent = "district", id = "area_id", label = "area_name", value = "rate")
    expect_length(map$x$data, 24L)
    expect_length(map$x$inlineGeometry$local, 4L)
  }
})
