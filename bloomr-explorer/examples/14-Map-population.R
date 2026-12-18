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
  population = c(275213L, 957736L, 469167L, 527196L, 94610L, 152326L, 851117L,
308423L, 705472L, 130183L, 381671L, 863623L, 642799L, 514423L,
659197L, 513395L, 65338L, 348842L, 146132L, 572726L, 111252L)
)

bloom_map(
  "nj",
  data = indicators,
  value = "population",
  value_label = "Population (2023)"
)
