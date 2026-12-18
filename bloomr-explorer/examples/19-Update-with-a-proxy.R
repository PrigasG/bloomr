# Requires bloomr 0.2.0 (Explorer build)
library(bloomr)

library(shiny)
ui <- fluidPage(
  sliderInput("spread", "Spread", 0.5, 1.5, 1, step = 0.05),
  bloomOutput("map")
)
server <- function(input, output, session) {
  output$map <- renderBloom(bloom_map("nj"))
  observeEvent(input$spread, {
    bloom_update_bloom(bloomProxy("map", session), bloom_spread = input$spread)
  })
}
shinyApp(ui, server)
