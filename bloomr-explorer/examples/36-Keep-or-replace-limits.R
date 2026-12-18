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
  score = c(0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100, 105, -5, NA, 12,
25, 38, 55, 67, 82, 98)
)

library(shiny)
ui <- fluidPage(
  actionButton("values", "Change values"),
  actionButton("limits", "Change limits"),
  bloomOutput("map")
)
server <- function(input, output, session) {
  p <- bloomProxy("map", session)
  output$map <- renderBloom(bloom_map(
  "nj",
  data = indicators,
  value = "score",
  value_label = "Scale test (synthetic)",
  tooltip_fields = c(County = "county"),
  initial_state = "expanded",
  colors = bloom_palette(
    palette = "viridis",
    limits = c(0, 100)
  )
))
  observeEvent(input$values, {
    d <- indicators
    d$score <- d$score / 2
    bloom_update_data(p, d, value = "score")
  })
  observeEvent(input$limits, {
    bloom_update_data(p, indicators, value = "score",
      colors = bloom_palette("plasma", limits = c(0, 120)))
  })
}
shinyApp(ui, server)
