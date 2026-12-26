# Reproducible synthetic demo data for UrbanDroughtR ---------------------------
# All data are simulated. Replace data/raw/* with real observations to run an
# actual analysis. This script requires ncdf4 to write the gridded NetCDF file.

find_root <- function() {
  path <- normalizePath(getwd(), winslash = "/", mustWork = FALSE)
  repeat {
    if (file.exists(file.path(path, "UrbanDroughtR.Rproj"))) return(path)
    parent <- dirname(path)
    if (identical(parent, path)) stop("Run this script from the UrbanDroughtR project root.")
    path <- parent
  }
}
root <- find_root()
setwd(root)
source(file.path(root, "R", "load_all.R"))

set.seed(20240601)

years <- 1991:2020
months <- rep(1:12, length(years))
years_vec <- rep(years, each = 12)
dates <- as.Date(sprintf("%04d-%02d-01", years_vec, months))
n_time <- length(dates)

# Monthly climatology for a humid subtropical city (mm/month).
month_mean <- c(38, 46, 78, 110, 148, 185, 215, 178, 122, 78, 50, 36)
month_shape <- c(2.2, 2.3, 2.8, 3.2, 3.6, 3.8, 3.8, 3.6, 3.2, 3.0, 2.5, 2.2)

ar1 <- function(n, phi, sd) {
  e <- stats::rnorm(n, 0, sd)
  z <- numeric(n)
  z[[1]] <- e[[1]] / sqrt(1 - phi^2)
  if (n > 1) for (t in 2:n) z[[t]] <- phi * z[[t - 1]] + e[[t]]
  z
}

# Regional wet/dry anomalies, shared by stations and grid cells.
common_ar <- ar1(n_time, phi = 0.55, sd = 0.15)
common_mult <- exp(common_ar)
common_mult[years_vec == 1998] <- common_mult[years_vec == 1998] * 1.35
common_mult[years_vec == 2003] <- common_mult[years_vec == 2003] * 0.85
common_mult[years_vec == 2011] <- common_mult[years_vec == 2011] * 0.62
common_mult[years_vec == 2012] <- common_mult[years_vec == 2012] * 0.85
common_mult[years_vec == 2019] <- common_mult[years_vec == 2019] * 0.58

# City boundary: an irregular ellipse around (117E, 32N).
theta <- seq(0, 2 * pi, length.out = 181)
rx <- 0.30 * (1 + 0.08 * sin(3 * theta) + 0.04 * cos(5 * theta))
ry <- 0.24 * (1 + 0.06 * cos(4 * theta) + 0.03 * sin(2 * theta))
boundary <- data.frame(
  lon = 117 + rx * cos(theta),
  lat = 32 + ry * sin(theta)
)
names(boundary) <- c("lon", "lat")

# Station simulations ---------------------------------------------------------
stations <- data.frame(
  station = c("CITY_01", "SUBURB_01", "RURAL_01", "RURAL_02"),
  lon = c(117.02, 117.40, 116.42, 117.58),
  lat = c(32.01, 32.12, 31.58, 31.47),
  site_type = c("urban", "suburban", "rural", "rural"),
  stringsAsFactors = FALSE
)
stations$mean_factor <- c(0.88, 0.98, 1.02, 0.95)
stations$trend_rate <- c(-0.0090, -0.0012, 0.0012, 0.0000)
stations$step_factor <- c(1, 1, 1, 0.76)
stations$step_year <- c(9999, 9999, 9999, 2008)

simulate_station <- function(i) {
  s <- stations[i, ]
  station_ar <- ar1(n_time, phi = 0.35, sd = 0.07)
  mean_factor <- s$mean_factor *
    (1 + s$trend_rate * (years_vec - 1991)) *
    ifelse(years_vec >= s$step_year, s$step_factor, 1)
  mu <- month_mean[months] * mean_factor * common_mult * exp(station_ar)
  shape <- month_shape[months]
  precip <- stats::rgamma(n_time, shape = shape, scale = mu / shape)
  data.frame(
    station = s$station,
    lon = s$lon,
    lat = s$lat,
    site_type = s$site_type,
    year = years_vec,
    month = months,
    precip = round(precip, 1),
    stringsAsFactors = FALSE
  )
}
station_data <- do.call(rbind, lapply(seq_len(nrow(stations)), simulate_station))
station_data$precip[station_data$station == "CITY_01" &
                      station_data$year == 1997 & station_data$month == 7] <- -9999
station_data$precip[station_data$station == "SUBURB_01" &
                      station_data$year == 2003 & station_data$month == 2] <- -9999
station_data$precip[station_data$station == "RURAL_02" &
                      station_data$year == 2015 & station_data$month == 9] <- NA
# One accidental duplicate row to exercise cleaning/deduplication.
dup <- station_data[station_data$station == "RURAL_01" &
                      station_data$year == 2010 & station_data$month == 1, ]
station_data <- rbind(station_data, dup)

station_data <- station_data[order(station_data$station,
                                   station_data$year,
                                   station_data$month), ]
write.csv(station_data, file.path("data", "raw", "stations_monthly_demo.csv"),
          row.names = FALSE, na = "")
write.csv(boundary, file.path("data", "raw", "demo_city_boundary.csv"),
          row.names = FALSE)

# Grid simulation -------------------------------------------------------------
if (!requireNamespace("ncdf4", quietly = TRUE)) {
  stop("Package 'ncdf4' is required to create demo_grid_monthly.nc.")
}
lon <- seq(115.8, 118.2, length.out = 41)
lat <- seq(30.8, 33.2, length.out = 41)
n_lon <- length(lon)
n_lat <- length(lat)
coords <- expand.grid(lon = lon, lat = lat, KEEP.OUT.ATTRS = FALSE,
                      stringsAsFactors = FALSE)
n_cells <- nrow(coords)
inside <- point_in_polygon(coords$lon, coords$lat, boundary)

sx <- (coords$lon - 117) / 1.2
sy <- (coords$lat - 32) / 1.2
spatial_factor <- exp(
  0.10 * cos(1.6 * sx) - 0.08 * sin(1.4 * sy) + 0.05 * sin(2.2 * sx + 1.4 * sy)
)
mean_factor <- spatial_factor * ifelse(inside, 0.90, 1.00)
trend_rate <- ifelse(inside, -0.0075, -0.0008)
trend_factor <- 1 + outer(trend_rate, years_vec - 1991)

cell_ar <- matrix(0, nrow = n_cells, ncol = n_time)
cell_ar[, 1] <- stats::rnorm(n_cells, 0, 0.10)
if (n_time > 1) {
  for (t in 2:n_time) {
    cell_ar[, t] <- 0.50 * cell_ar[, t - 1] + stats::rnorm(n_cells, 0, 0.08)
  }
}

base_mean <- outer(mean_factor, month_mean[months])
base_mean <- base_mean * trend_factor
base_mean <- sweep(base_mean, 2, common_mult, "*")
base_mean <- base_mean * exp(cell_ar)
shape_mat <- matrix(month_shape[months], nrow = n_cells, ncol = n_time,
                    byrow = TRUE)
precip_mat <- matrix(
  stats::rgamma(length(base_mean), shape = as.vector(shape_mat),
                scale = as.vector(base_mean / shape_mat)),
  nrow = n_cells, ncol = n_time
)
precip_mat <- round(precip_mat, 1)

# A small amount of missing data.
missing_idx <- sample.int(length(precip_mat), size = round(0.0008 * length(precip_mat)))
precip_mat[missing_idx] <- -9999

# NetCDF is written with dimensions (lon, lat, time).
arr <- array(precip_mat, dim = c(n_lon, n_lat, n_time))
lon_dim <- ncdf4::ncdim_def("lon", "degrees_east", lon)
lat_dim <- ncdf4::ncdim_def("lat", "degrees_north", lat)
time_dim <- ncdf4::ncdim_def(
  "time", "days since 1991-01-01 00:00:00",
  as.numeric(dates - as.Date("1991-01-01")), unlim = FALSE
)
var <- ncdf4::ncvar_def(
  name = "precip", units = "mm/month",
  dim = list(lon_dim, lat_dim, time_dim), missval = -9999,
  longname = "Monthly precipitation (synthetic demo)", prec = "float"
)
nc_file <- file.path("data", "raw", "demo_grid_monthly.nc")
if (file.exists(nc_file)) unlink(nc_file)
nc <- ncdf4::nc_create(nc_file, var)
ncdf4::ncvar_put(nc, var, arr)
ncdf4::ncatt_put(nc, 0, "title", "Synthetic monthly precipitation grid for UrbanDroughtR")
ncdf4::ncatt_put(nc, 0, "comment", "Generated by scripts/generate_demo_data.R; not real observations.")
ncdf4::nc_close(nc)

cat("Wrote synthetic station data, city boundary and NetCDF grid.\n")
cat("Stations:", nrow(station_data), "rows before cleaning.\n")
cat("Grid:", n_lon, "x", n_lat, "cells,", n_time, "months.\n")
