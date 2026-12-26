test_that("SPI time-series plots build in both styles", {
  dates <- seq.Date(as.Date("2000-01-01"), by = "month", length.out = 60)
  dat <- expand.grid(date = dates, scale = c(3, 6), stringsAsFactors = FALSE)
  dat$station <- "A"
  dat$year <- as.integer(format(dat$date, "%Y"))
  dat$spi <- rep(c(-1.2, -1.6, 0.2, 0.7, 1.3, 2.1), length.out = nrow(dat))
  dat$category <- spi_category(dat$spi)

  p_bar <- plot_spi_ts(dat, style = "bar")
  p_line <- plot_spi_ts(dat, style = "line")
  expect_s3_class(p_bar, "ggplot")
  expect_s3_class(p_line, "ggplot")
  expect_no_error(ggplot2::ggplot_build(p_bar))
  expect_no_error(ggplot2::ggplot_build(p_line))
})

test_that("drought frequency charts build", {
  dates <- seq.Date(as.Date("2000-01-01"), by = "month", length.out = 36)
  dat <- data.frame(
    station = "A", scale = 3L, date = dates,
    spi = rep(c(-1.3, 0.1, 0.8), length.out = 36),
    stringsAsFactors = FALSE
  )
  dat$category <- spi_category(dat$spi)
  freq <- drought_frequency(dat)
  p <- plot_drought_frequency(freq, scales = 3)
  expect_s3_class(p, "ggplot")
  expect_no_error(ggplot2::ggplot_build(p))
})

test_that("spatial and zone comparison plots build", {
  grid <- expand.grid(lon = 116:118, lat = 31:33, KEEP.OUT.ATTRS = FALSE,
                      stringsAsFactors = FALSE)
  grid$value <- seq_len(nrow(grid)) / 10
  p_map <- plot_spatial_grid(grid, value = "value", type = "spi",
                             title = "Test map")
  expect_s3_class(p_map, "ggplot")
  expect_no_error(ggplot2::ggplot_build(p_map))

  annual <- data.frame(
    city_zone = rep(c("urban", "surrounding"), each = 20),
    year = rep(1991:2010, 2),
    annual_value = c(stats::rnorm(20, 5, 0.2),
                     stats::rnorm(20, 7, 0.2))
  )
  comp <- compare_zones(annual)
  p_zone <- plot_zone_comparison(comp)
  expect_s3_class(p_zone, "ggplot")
  expect_no_error(ggplot2::ggplot_build(p_zone))
})
