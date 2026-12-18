# Requires bloomr 0.2.0 (Explorer build)
library(bloomr)
areas <- sf::st_read(system.file("extdata", "demo-service-areas.geojson", package = "bloomr"), quiet = TRUE)
areas$district_code <- sprintf("D%02d", match(areas$district, sort(unique(areas$district))))

bloom_map(
  areas,
  id = "area_id",
  label = "area_name",
  value = "rate",
  parent = "district_code",
  parent_label = "district",
  initial_state = "expanded"
)
