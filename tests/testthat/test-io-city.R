demo_city <- function() {
  list(
    name = "Demo City",
    lon = 117, lat = 32,
    bbox = c(115.8, 118.2, 30.8, 33.2),
    boundary = read_city_boundary(
      file.path(project_root, "data", "raw", "demo_city_boundary.csv")
    )
  )
}

test_that("station CSV reader standardises columns", {
  file <- file.path(project_root, "data", "raw", "stations_monthly_demo.csv")
  skip_if_not(file.exists(file))
  st <- read_station_csv(file)
  expect_equal(nrow(st), 1441)
  expect_true(all(c("station", "lon", "lat", "site_type", "year", "month",
                    "precip") %in% names(st)))
  expect_true(is.numeric(st$precip))
})

test_that("CF time conversion handles days and months", {
  expect_equal(
    nc_time_to_date(c(0, 31), "days since 2000-01-01 00:00:00"),
    as.Date(c("2000-01-01", "2000-02-01"))
  )
  expect_equal(
    nc_time_to_date(c(0, 1, 2), "months since 2000-01-01"),
    as.Date(c("2000-01-01", "2000-02-01", "2000-03-01"))
  )
  expect_equal(
    nc_time_to_date(c(0, 1), "years since 2000-01-01"),
    as.Date(c("2000-01-01", "2001-01-01"))
  )
})

test_that("city classification matches the station / grid geometry", {
  file <- file.path(project_root, "data", "raw", "stations_monthly_demo.csv")
  skip_if_not(file.exists(file))
  city <- demo_city()
  st <- clean_monthly(read_station_csv(file), verbose = FALSE)
  st <- add_city_zone(st, city)
  expect_equal(unique(st$city_zone[st$station == "CITY_01"]), "urban")
  expect_equal(unique(st$city_zone[st$station != "CITY_01"]), "surrounding")
  expect_true(all(st$distance_km >= 0))
  expect_equal(get_city_bbox(city), city$bbox)
})

test_that("NetCDF reader returns a cropped monthly grid", {
  skip_if_not_installed("ncdf4")
  file <- file.path(project_root, "data", "raw", "demo_grid_monthly.nc")
  skip_if_not(file.exists(file))
  g <- read_nc_precip(
    file,
    bbox = c(116.98, 117.02, 31.98, 32.02),
    verbose = FALSE
  )
  expect_true(all(c("station", "lon", "lat", "date", "precip") %in% names(g)))
  expect_equal(length(unique(g$date)), 360)
  expect_true(all(g$precip >= 0, na.rm = TRUE))
  expect_true(nrow(g) < 5000)
})
