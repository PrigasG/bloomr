# Requires bloomr 0.2.0 (Explorer build)
library(bloomr)

library(shiny)
ui <- fluidPage(
  actionButton("replay", "Replay"),
  bloomOutput("map")
)
server <- function(input, output, session) {
  p <- bloomProxy("map", session)
  output$map <- renderBloom(bloom_map("nj"))
  observeEvent(input$replay, {
    bloom_reset(p)
    bloom_expand(p)
    bloom_select(p, "bergen")
    bloom_expand(p, "local")
  }, ignoreNULL = FALSE)
}
shinyApp(ui, server)
