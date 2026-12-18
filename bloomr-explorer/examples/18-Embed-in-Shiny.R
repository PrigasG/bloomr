# Requires bloomr 0.2.0 (Explorer build)
library(bloomr)

library(shiny)
ui <- fluidPage(
  bloomOutput("map")
)
server <- function(input, output, session) {
  output$map <- renderBloom(bloom_map(
    "nj",
    controls = TRUE
  ))
}
shinyApp(ui, server)
