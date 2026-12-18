# Requires bloomr 0.2.0 (Explorer build)
library(bloomr)

indicators <- data.frame(
  geoid = c("34001", "34003", "34005", "34007", "34009", "34011", "34013",
"34015", "34017", "34019", "34021", "34023", "34025", "34027",
"34029", "34031", "34033", "34035", "34037", "34039", "34041"),
  change = c(-10, -8, -6, -4, -2, 0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22,
24, 26, 28, 30)
)

bloom_map(
  "nj",
  data = indicators,
  value = "change",
  value_label = "Synthetic change",
  colors = bloom_palette(
    palette = "rdbu",
    limits = c(-10, 30),
    midpoint = 0
  ),
  initial_state = "expanded"
)
