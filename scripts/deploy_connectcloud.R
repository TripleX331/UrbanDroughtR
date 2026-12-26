# Run from the UrbanDroughtR project root:
# Rscript scripts/deploy_connectcloud.R
library(rsconnect)
files <- c(
  "app.R",
  "UrbanDroughtR.Rproj",
  "manifest.json",
  list.files("R", recursive = TRUE),
  "data/raw/stations_monthly_demo.csv",
  "data/raw/demo_city_boundary.csv"
)
deployApp(
  appDir = ".",
  appFiles = files,
  manifestPath = "manifest.json",
  appName = "UrbanDroughtR",
  appTitle = "UrbanDroughtR - 城市气象干旱时空分析",
  server = "connect.posit.cloud",
  account = "triplex331",
  appVisibility = "public",
  launch.browser = FALSE,
  logLevel = "normal"
)
