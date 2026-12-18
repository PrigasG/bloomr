# Requires bloomr 0.2.0 (Explorer build)
library(bloomr)

map <- bloom_map(
  "nj",
  portable = TRUE
)
htmlwidgets::saveWidget(map, "bloom.html", selfcontained = TRUE)
