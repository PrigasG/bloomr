# Requires bloomr 0.2.0 (Explorer build)
library(bloomr)

indicators <- data.frame(
  geoid = c("34001", "34003", "34005", "34007", "34009", "34011", "34013",
"34015", "34017", "34019", "34021", "34023", "34025", "34027",
"34029", "34031", "34033", "34035", "34037", "34039", "34041"),
  county = c("Atlantic County", "Bergen County", "Burlington County", "Camden County",
"Cape May County", "Cumberland County", "Essex County", "Gloucester County",
"Hudson County", "Hunterdon County", "Mercer County", "Middlesex County",
"Monmouth County", "Morris County", "Ocean County", "Passaic County",
"Salem County", "Somerset County", "Sussex County", "Union County",
"Warren County"),
  change = c(0.37, 0.42, 1.62, 0.78, -0.46, -0.91, -1.03, 1.94, -2.27, 1.08,
-1.24, 0.26, -0.01, 1.18, 3.25, -1.92, 0.77, 1.19, 1.54, -0.16,
1.58)
)

bloom_map(
  "nj",
  data = indicators,
  value = "change",
  value_label = "Growth (2020 to 2023)",
  value_suffix = "%",
  tooltip_fields = c(County = "county")
)
