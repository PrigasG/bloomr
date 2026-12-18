# Requires bloomr 0.2.0 (Explorer build)
library(bloomr)

bloom_map(
  "nj",
  animation = bloom_animation(
    duration = 1200,
    scale = 1.15,
    spread = 1.1
  ),
  duration = 470
)
