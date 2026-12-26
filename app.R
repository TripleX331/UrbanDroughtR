# Minimal Shiny browser for the synthetic demo ---------------------------------
# Run from the project root with: shiny::runApp(".")
# The app recomputes station SPI from data/raw on startup; it does not need the
# processed grid artefacts.

if (!file.exists("UrbanDroughtR.Rproj")) {
  stop("Run this app from the UrbanDroughtR project root.")
}
if (!requireNamespace("shiny", quietly = TRUE)) {
  stop("Package 'shiny' is required for the optional app.")
}
source("R/load_all.R")

options(UrbanDroughtR.font = "sans")

station_file <- file.path("data", "raw", "stations_monthly_demo.csv")
boundary_file <- file.path("data", "raw", "demo_city_boundary.csv")
if (!all(file.exists(c(station_file, boundary_file)))) {
  stop("Demo raw data are missing. Run scripts/generate_demo_data.R first.")
}

city <- list(
  name = "Demo City", lon = 117, lat = 32,
  bbox = c(115.8, 118.2, 30.8, 33.2),
  boundary = read_city_boundary(boundary_file)
)
stations <- clean_monthly(read_station_csv(station_file), verbose = FALSE)
stations <- add_city_zone(stations, city)
spi_station <- calc_spi(stations, scales = c(3, 6, 12), by_month = TRUE,
                        method = "mle", min_obs = 10L)

ui <- shiny::fluidPage(
  shiny::titlePanel("UrbanDroughtR | 月尺度 SPI 浏览器"),
  shiny::sidebarLayout(
    shiny::sidebarPanel(
      shiny::selectInput(
        "station", "站点",
        choices = sort(unique(spi_station$station))
      ),
      shiny::selectInput(
        "scale", "时间尺度",
        choices = c("3 个月" = 3, "6 个月" = 6, "12 个月" = 12),
        selected = 12
      ),
      shiny::radioButtons(
        "style", "图形样式",
        choices = c("柱状图" = "bar", "分类折线" = "line"),
        selected = "bar"
      ),
      shiny::downloadButton("download_spi", "导出当前 SPI CSV"),
      shiny::helpText(
        "演示数据为合成数据。SPI 采用 Gamma 分布按日历月拟合；",
        "第一版没有 SPEI 和格点数据的交互浏览。"
      ),
      width = 3
    ),
    shiny::mainPanel(
      shiny::plotOutput("spi_plot", height = "520px"),
      shiny::h4("SPI 等级频率"),
      shiny::tableOutput("freq_table"),
      width = 9
    )
  )
)

server <- function(input, output, session) {
  selected <- shiny::reactive({
    spi_station[
      spi_station$station == input$station &
        spi_station$scale == as.integer(input$scale),
      , drop = FALSE
    ]
  })

  output$spi_plot <- shiny::renderPlot({
    p <- plot_spi_ts(
      spi_station,
      stations = input$station,
      scales = as.integer(input$scale),
      style = input$style,
      title = sprintf("SPI-%s at %s", input$scale, input$station),
      subtitle = "Synthetic demo data; local Gamma calibration by calendar month."
    )
    print(p)
  })

  output$freq_table <- shiny::renderTable({
    dat <- drought_frequency(selected())
    dat[, c("category", "n", "percent")]
  }, digits = 1, striped = TRUE, bordered = TRUE, hover = TRUE)

  output$download_spi <- shiny::downloadHandler(
    filename = function() {
      sprintf("SPI_%s_%s.csv", input$station, input$scale)
    },
    content = function(file) {
      utils::write.csv(selected(), file, row.names = FALSE, na = "",
                       fileEncoding = "UTF-8")
    }
  )
}

shiny::shinyApp(ui, server)
