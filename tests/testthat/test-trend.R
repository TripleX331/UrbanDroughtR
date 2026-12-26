test_that("Mann-Kendall detects monotonic trends", {
  up <- mann_kendall(1:20)
  expect_equal(up$n, 20)
  expect_equal(up$S, 190)
  expect_lt(up$p_value, 0.001)
  expect_equal(up$trend, "increasing")
  expect_equal(up$tau, 1)

  down <- mann_kendall(20:1)
  expect_lt(down$S, 0)
  expect_lt(down$p_value, 0.001)
  expect_equal(down$trend, "decreasing")
})

test_that("Mann-Kendall handles ties", {
  x <- c(1, 1, 2, 2, 3, 3, 4, 4, 5, 5)
  out <- mann_kendall(x)
  expect_true(is.finite(out$p_value))
  expect_true(out$varS > 0)
})

test_that("Sen's slope is correct", {
  expect_equal(sens_slope(1:10), 1)
  expect_equal(sens_slope(1:10, time = 2000:2009), 1)
  tt <- trend_test(1:10, time = 2000:2009)
  expect_equal(tt$sen_slope, 1)
  expect_true(is.finite(tt$intercept))
})

test_that("Pettitt detects a mean shift", {
  set.seed(42)
  x <- c(stats::rnorm(20, 0, 0.4), stats::rnorm(20, 2, 0.4))
  out <- pettitt_test(x, time = 1:40)
  expect_equal(out$change_index, 20)
  expect_lt(out$p_value, 0.05)
  expect_equal(out$direction, "increasing")
  expect_true(out$significant)
  expect_lt(out$pre_mean, out$post_mean)
})

test_that("annualize aggregates mean and sum", {
  dates <- seq.Date(as.Date("2000-01-01"), by = "month", length.out = 24)
  df <- data.frame(
    station = "A",
    date = dates,
    year = as.integer(format(dates, "%Y")),
    month = as.integer(format(dates, "%m")),
    spi = rep(1:12, 2),
    precip = rep(1:12, 2)
  )
  ann_mean <- annualize(df, "spi", "station", fun = "mean", min_months = 12)
  expect_equal(nrow(ann_mean), 2)
  expect_equal(ann_mean$annual_value, c(6.5, 6.5))
  ann_sum <- annualize(df, "precip", "station", fun = "sum", min_months = 12)
  expect_equal(ann_sum$annual_value, c(78, 78))
})

test_that("grouped trend tests return one row per group", {
  df <- data.frame(
    station = rep(c("A", "B"), each = 20),
    year = rep(1991:2010, times = 2),
    value = c(1:20, rep(1, 20))
  )
  res <- run_trend_tests(df, "value", "station", time_col = "year")
  expect_equal(nrow(res), 2)
  expect_equal(res$trend[res$station == "A"], "increasing")
  expect_equal(res$trend[res$station == "B"], "no significant trend")

  p <- run_pettitt_tests(df, "value", "station", time_col = "year")
  expect_equal(nrow(p), 2)
})
