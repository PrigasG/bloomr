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
  births = c(2779L, 9117L, 4731L, 6227L, 744L, 1857L, 9950L, 3057L, 8855L,
1116L, 4130L, 8603L, 6315L, 5024L, 10251L, 6332L, 721L, 3190L,
1416L, 6624L, 1016L)
)
print(bloom_check_data(indicators, value = "births", geography = "nj"))

bloom_map(
  "nj",
  data = indicators,
  value = "births",
  value_label = "Births (2023)",
  tooltip_fields = c(County = "county")
)
