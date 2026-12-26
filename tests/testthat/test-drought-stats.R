make_spi_example <- function() {
  dates <- seq.Date(as.Date("2000-01-01"), by = "month", length.out = 5)
  data.frame(
    station = "A",
    scale = 3L,
    date = dates,
    year = as.integer(format(dates, "%Y")),
    spi = c(-1.2, -1.5, 0.2, -1.1, 2.2),
    category = spi_category(c(-1.2, -1.5, 0.2, -1.1, 2.2)),
    stringsAsFactors = FALSE
  )
}

test_that("drought_frequency includes zero-count categories", {
  spi <- make_spi_example()
  freq <- drought_frequency(spi)
  expect_equal(nrow(freq), 9)
  expect_equal(sum(freq$n), 5)
  expect_equal(freq$total, rep(5, 9))
  expect_equal(freq$category[1], factor("Extreme drought",
                                        levels = URD_CATEGORY_LEVELS))
})

test_that("dry_frequency uses the threshold", {
  spi <- make_spi_example()
  out <- as.data.frame(dry_frequency(spi, threshold = -1))
  expect_equal(out$n_months, 5)
  expect_equal(out$n_dry, 3)
  expect_equal(out$dry_percent, 60)
})

test_that("annual summary counts drought months by year", {
  spi <- make_spi_example()
  out <- as.data.frame(drought_annual_summary(spi, threshold = -1,
                                              min_months = 1))
  expect_equal(nrow(out), 1)
  expect_equal(out$n_months[out$year == 2000], 5)
  expect_equal(out$n_dry[out$year == 2000], 3)
})

test_that("consecutive dry months are combined into events", {
  spi <- make_spi_example()
  ev <- drought_events(spi, threshold = -1)
  expect_equal(nrow(ev), 2)
  expect_equal(ev$duration_months, c(2, 1))
  expect_equal(ev$severity, c(2.7, 1.1))
  expect_equal(format(ev$start_date, "%Y-%m"), c("2000-01", "2000-04"))
})
