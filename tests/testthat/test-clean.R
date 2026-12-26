test_that("clean_monthly fills gaps, removes duplicates and flags sentinels", {
  dates <- seq.Date(as.Date("2000-01-01"), by = "month", length.out = 24)
  df <- data.frame(
    station = "A",
    year = as.integer(format(dates, "%Y")),
    month = as.integer(format(dates, "%m")),
    precip = seq(10, 120, length.out = 24)
  )
  df <- df[-c(5, 17), ]
  df$precip[3] <- -9999
  df <- rbind(df, df[1, ])

  out <- suppressMessages(clean_monthly(df))
  expect_equal(nrow(out), 24)
  expect_equal(out$date, dates)
  expect_equal(anyDuplicated(out[c("station", "date")]), 0L)
  expect_equal(sum(is.na(out$precip)), 3)
  expect_true(is_monthly_complete(out))
  expect_s3_class(out$date, "Date")
  expect_true(all(c("station", "date", "year", "month", "precip") %in%
                    names(out)))
})

test_that("clean_monthly converts precipitation units", {
  dates <- seq.Date(as.Date("2000-01-01"), by = "month", length.out = 3)
  df <- data.frame(station = "A", date = dates, precip = c(1, 2, 3))
  out <- clean_monthly(df, precip_unit = "cm", verbose = FALSE)
  expect_equal(out$precip, c(10, 20, 30))
})

test_that("clean_monthly can refuse duplicate records", {
  dates <- seq.Date(as.Date("2000-01-01"), by = "month", length.out = 3)
  df <- data.frame(station = "A", date = dates, precip = c(1, 2, 3))
  df <- rbind(df, df[1, ])
  expect_error(clean_monthly(df, dedup = FALSE, verbose = FALSE),
               "Duplicate station-month")
})

test_that("quality_summary reports missingness", {
  dates <- seq.Date(as.Date("2000-01-01"), by = "month", length.out = 24)
  df <- data.frame(station = "A", date = dates, precip = seq_len(24))
  df$precip[c(2, 4, 6)] <- NA
  out <- quality_summary(df)
  expect_equal(out$n_months, 24)
  expect_equal(out$n_missing, 3)
  expect_equal(out$missing_pct, 12.5)
})
