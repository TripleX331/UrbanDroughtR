test_that("SPI categories follow standard thresholds", {
  x <- c(
    -Inf, -2.0001, -2, -1.5001, -1.5, -1.0001, -1, -0.5001, -0.5,
    0, 0.4999, 0.5, 0.9999, 1, 1.4999, 1.5, 1.9999, 2, Inf, NA
  )
  expected <- c(
    "Extreme drought", "Extreme drought", "Extreme drought",
    "Severe drought", "Severe drought", "Moderate drought",
    "Moderate drought", "Mild drought", "Mild drought",
    "Near normal", "Near normal", "Mild wet", "Mild wet",
    "Moderate wet", "Moderate wet", "Severe wet", "Severe wet",
    "Extreme wet", "Extreme wet", NA
  )
  out <- spi_category(x)
  expect_s3_class(out, "factor")
  expect_equal(levels(out), URD_CATEGORY_LEVELS)
  expect_equal(as.character(out), expected)
})

test_that("rolling sums require complete windows", {
  expect_equal(roll_sum_complete(1:5, 3), c(NA, NA, 6, 9, 12))
  expect_equal(roll_sum_complete(c(1, 2, NA, 4, 5), 3),
               rep(NA_real_, 5))
  expect_equal(roll_sum_complete(c(NA, 1, 2, 3), 2),
               c(NA, NA, 3, 5))
  expect_error(roll_sum_complete(1:5, 0))
})

test_that("precipitation units convert to mm per month", {
  feb <- as.Date("2020-02-01")
  expect_equal(precip_units_to_mm(1, "mm"), 1)
  expect_equal(precip_units_to_mm(1, "mm/month"), 1)
  expect_equal(precip_units_to_mm(1, "cm"), 10)
  expect_equal(precip_units_to_mm(1, "m"), 1000)
  expect_equal(precip_units_to_mm(1, "inch"), 25.4)
  expect_equal(precip_units_to_mm(2, "mm/day", feb), 58)
  expect_equal(precip_units_to_mm(1, "kg m-2 s-1", feb), 29 * 86400)
  expect_error(precip_units_to_mm(1, "mm/day"))
  expect_error(precip_units_to_mm(1, "unknown-unit"))
})

test_that("date helpers work", {
  expect_equal(days_in_month(as.Date(c("2020-02-01", "2021-02-01",
                                      "2020-04-01"))), c(29L, 28L, 30L))
  expect_equal(month_index(as.Date(c("2000-01-15", "2000-02-01"))),
               c(24001L, 24002L))
  expect_equal(as.character(month_start(as.Date("2000-02-17"))), "2000-02-01")
})

test_that("polygon and distance helpers work", {
  square <- data.frame(
    lon = c(0, 1, 1, 0, 0),
    lat = c(0, 0, 1, 1, 0)
  )
  expect_equal(
    point_in_polygon(c(0.5, 2, 0), c(0.5, 0.5, 0), square),
    c(TRUE, FALSE, TRUE)
  )
  expect_equal(round(haversine_km(0, 0, 0, 1)), 111)
})

test_that("monthly completeness is detected", {
  complete <- data.frame(
    station = "A",
    date = seq.Date(as.Date("2000-01-01"), by = "month", length.out = 4)
  )
  expect_true(is_monthly_complete(complete))
  incomplete <- complete[-2, ]
  expect_false(is_monthly_complete(incomplete))
  duplicate <- rbind(complete, complete[1, ])
  expect_false(is_monthly_complete(duplicate))
})

test_that("column aliases are standardised", {
  df <- data.frame(
    Station_ID = "A", precipitation = 10, Year = 2000, Month = 1,
    Longitude = 117, Latitude = 32
  )
  names_out <- names(standardise_columns(df))
  expect_true(all(c("station", "precip", "year", "month", "lon", "lat") %in%
                    names_out))
})
