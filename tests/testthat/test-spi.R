make_monthly_series <- function(seed = 123) {
  set.seed(seed)
  dates <- seq.Date(as.Date("1991-01-01"), by = "month", length.out = 360)
  data.frame(
    station = "A",
    year = as.integer(format(dates, "%Y")),
    month = as.integer(format(dates, "%m")),
    precip = stats::rgamma(360, shape = 3, scale = 20),
    stringsAsFactors = FALSE
  )
}

test_that("calc_spi produces multi-scale SPI and categories", {
  dat <- clean_monthly(make_monthly_series(), verbose = FALSE)
  spi <- calc_spi(dat, scales = c(3, 6, 12), by_month = TRUE)

  expect_equal(nrow(spi), 360 * 3)
  expect_true(all(c("station", "date", "scale", "spi", "category") %in%
                    names(spi)))
  expect_equal(sort(unique(spi$scale)), c(3, 6, 12))
  expect_s3_class(spi$category, "factor")
  expect_equal(levels(spi$category), URD_CATEGORY_LEVELS)
  expect_true(all(is.na(spi$spi[spi$scale == 3])[1:2]))
  expect_true(all(is.na(spi$spi[spi$scale == 12])[1:11]))
  expect_false(anyNA(spi$spi[spi$scale == 12][12:360]))
  expect_lt(abs(mean(spi$spi, na.rm = TRUE)), 0.1)
  expect_lt(abs(stats::sd(spi$spi, na.rm = TRUE) - 1), 0.15)
})

test_that("calc_spi supports a fixed calibration period", {
  dat <- clean_monthly(make_monthly_series(), verbose = FALSE)
  all_data <- calc_spi(dat, scales = 12)
  cal <- calc_spi(dat, scales = 12,
                  calibration = as.Date(c("1991-01-01", "2010-12-31")))
  expect_false(isTRUE(all.equal(all_data$spi, cal$spi)))
  expect_equal(nrow(all_data), nrow(cal))
})

test_that("calc_spi rejects incomplete monthly series", {
  dat <- clean_monthly(make_monthly_series(), verbose = FALSE)
  dat <- dat[-20, ]
  expect_error(calc_spi(dat, scales = 3), "gap-free")
})

test_that("spi_standardize handles zeros and rejects negative values", {
  set.seed(99)
  x <- stats::rgamma(360, shape = 3, scale = 20)
  x[sample.int(360, 60)] <- 0
  season <- rep(1:12, 30)
  spi <- spi_standardize(x, season = season, min_obs = 10, min_nonzero = 4)
  expect_true(all(is.finite(spi)))
  expect_true(all(spi > -4 & spi < 4))
  expect_error(spi_standardize(c(-1, 1:20)), "non-negative")
})

test_that("gamma fitting helpers are consistent", {
  x <- c(1, 2, 3, 4, 5)
  mom <- fit_gamma_mom(x)
  expect_equal(unname(mom[["shape"]]), mean(x)^2 / stats::var(x))
  expect_equal(unname(mom[["rate"]]), mean(x) / stats::var(x))
  mle <- fit_gamma_mle(x)
  expect_true(all(is.finite(mle)))
  expect_true(all(mle > 0))
})
