# Requires bloomr 0.2.0 (Explorer build)
library(bloomr)
areas <- sf::st_read(system.file("extdata", "demo-service-areas.geojson", package = "bloomr"), quiet = TRUE)

bloom_map(
  areas,
  id = "area_id",
  label = "area_name",
  value = "rate",
  initial_state = "expanded"
)
