# Run the complete UrbanDroughtR demo on synthetic station + NetCDF data -------
# Run from the project root: source("run_demo.R")

if (!file.exists("UrbanDroughtR.Rproj")) {
  stop("Run this script from the UrbanDroughtR project root.")
}
source("R/load_all.R")

options(UrbanDroughtR.font = "sans")

raw_dir <- file.path("data", "raw")
processed_dir <- file.path("data", "processed")
table_dir <- file.path("output", "tables")
figure_dir <- file.path("output", "figures")
for (d in c(processed_dir, table_dir, figure_dir)) {
  if (!dir.exists(d)) dir.create(d, recursive = TRUE)
}

raw_station_file <- file.path(raw_dir, "stations_monthly_demo.csv")
raw_grid_file <- file.path(raw_dir, "demo_grid_monthly.nc")
raw_boundary_file <- file.path(raw_dir, "demo_city_boundary.csv")
if (!all(file.exists(c(raw_station_file, raw_grid_file, raw_boundary_file)))) {
  stop("Demo raw data are missing. Run scripts/generate_demo_data.R first.")
}

boundary <- read_city_boundary(raw_boundary_file)
city <- list(
  name = "Demo City",
  lon = 117,
  lat = 32,
  bbox = c(115.8, 118.2, 30.8, 33.2),
  boundary = boundary
)

message("\n== 1. Station data ==")
stations <- read_station_csv(raw_station_file)
stations <- clean_monthly(stations, precip_unit = "mm", fill_gaps = TRUE,
                          dedup = TRUE, verbose = TRUE)
stations <- add_city_zone(stations, city)
if (!is_monthly_complete(stations)) {
  stop("Station series are not gap-free after cleaning.")
}
station_meta <- unique(stations[, c("station", "lon", "lat", "city_zone",
                                    "site_type"), drop = FALSE])

station_qa <- quality_summary(stations)
write_table(station_qa, file.path(table_dir, "station_quality.csv"))
write_table(stations, file.path(processed_dir, "stations_clean.csv"))
write_table(station_meta, file.path(table_dir, "station_metadata.csv"))
saveRDS(stations, file.path(processed_dir, "stations_clean.rds"))

spi_station <- calc_spi(stations, scales = c(3, 6, 12), by_month = TRUE,
                        method = "mle", min_obs = 10L, min_nonzero = 4L)
write_table(spi_station, file.path(table_dir, "station_spi_3_6_12.csv"))
saveRDS(spi_station, file.path(processed_dir, "spi_station.rds"))

drought_freq_station <- drought_frequency(spi_station)
dry_freq_station <- dry_frequency(spi_station, threshold = -1)
drought_annual_station <- drought_annual_summary(spi_station, threshold = -1,
                                                 min_months = 6L)
drought_events_station <- drought_events(spi_station, threshold = -1)

write_table(drought_freq_station,
            file.path(table_dir, "drought_category_frequency_station.csv"))
write_table(dry_freq_station,
            file.path(table_dir, "dry_frequency_station.csv"))
write_table(drought_annual_station,
            file.path(table_dir, "drought_annual_station.csv"))
write_table(drought_events_station,
            file.path(table_dir, "drought_events_station.csv"))

annual_spi_station <- annualize(spi_station, value = "spi",
                                group_vars = c("station", "scale"),
                                fun = "mean", min_months = 6L)
mk_spi <- run_trend_tests(annual_spi_station, value = "annual_value",
                          group_vars = c("station", "scale"))
pettitt_spi <- run_pettitt_tests(annual_spi_station, value = "annual_value",
                                 group_vars = c("station", "scale"))

annual_precip_station <- annualize(stations, value = "precip",
                                   group_vars = "station", fun = "sum",
                                   min_months = 12L)
mk_precip <- run_trend_tests(annual_precip_station, value = "annual_value",
                             group_vars = "station")
pettitt_precip <- run_pettitt_tests(annual_precip_station,
                                    value = "annual_value",
                                    group_vars = "station")

mk_spi <- dplyr::left_join(mk_spi, station_meta, by = "station") %>%
  dplyr::relocate(lon, lat, city_zone, site_type, .after = scale)
pettitt_spi <- dplyr::left_join(pettitt_spi, station_meta, by = "station") %>%
  dplyr::relocate(lon, lat, city_zone, site_type, .after = scale)
mk_precip <- dplyr::left_join(mk_precip, station_meta, by = "station") %>%
  dplyr::relocate(lon, lat, city_zone, site_type, .after = station)
pettitt_precip <- dplyr::left_join(pettitt_precip, station_meta, by = "station") %>%
  dplyr::relocate(lon, lat, city_zone, site_type, .after = station)

write_table(annual_spi_station, file.path(table_dir, "annual_spi_station.csv"))
write_table(annual_precip_station,
            file.path(table_dir, "annual_precip_station.csv"))
write_table(mk_spi, file.path(table_dir, "mann_kendall_spi_station.csv"))
write_table(pettitt_spi,
            file.path(table_dir, "pettitt_change_spi_station.csv"))
write_table(mk_precip,
            file.path(table_dir, "mann_kendall_precip_station.csv"))
write_table(pettitt_precip,
            file.path(table_dir, "pettitt_change_precip_station.csv"))

message("== 2. Gridded NetCDF data ==")
grid_raw <- read_nc_precip(raw_grid_file, bbox = city$bbox)
grid <- clean_monthly(grid_raw, precip_unit = "mm", fill_gaps = TRUE,
                      dedup = TRUE, verbose = FALSE)
grid <- add_city_zone(grid, city)

grid_qa <- grid %>%
  dplyr::group_by(.data$city_zone) %>%
  dplyr::summarise(
    n_cells = dplyr::n_distinct(.data$station),
    n_months = dplyr::n_distinct(.data$date),
    start_date = min(.data$date),
    end_date = max(.data$date),
    missing_pct = round(100 * mean(is.na(.data$precip)), 2),
    mean_precip = mean(.data$precip, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  as.data.frame()
write_table(grid_qa, file.path(table_dir, "grid_quality_by_zone.csv"))

spi_grid <- calc_spi(grid, scales = 12, by_month = TRUE, method = "mle",
                     min_obs = 10L, min_nonzero = 4L)
saveRDS(spi_grid, file.path(processed_dir, "spi_grid_12.rds"))

# Annual precipitation and SPI surfaces (used for trend maps and comparison).
annual_precip_grid <- annualize(
  grid, value = "precip",
  group_vars = c("station", "lon", "lat", "city_zone"),
  fun = "sum", min_months = 12L
)
annual_spi_grid <- annualize(
  spi_grid, value = "spi",
  group_vars = c("station", "lon", "lat", "city_zone", "scale"),
  fun = "mean", min_months = 6L
)

grid_precip_trend <- run_trend_tests(
  annual_precip_grid, value = "annual_value",
  group_vars = c("station", "lon", "lat", "city_zone")
)
grid_spi_trend <- run_trend_tests(
  annual_spi_grid, value = "annual_value",
  group_vars = c("station", "lon", "lat", "city_zone")
)
write_table(grid_precip_trend,
            file.path(table_dir, "mann_kendall_precip_grid.csv"))
write_table(grid_spi_trend,
            file.path(table_dir, "mann_kendall_spi_grid.csv"))

grid_mean_precip <- annual_precip_grid %>%
  dplyr::group_by(.data$station, .data$lon, .data$lat, .data$city_zone) %>%
  dplyr::summarise(
    value = if (all(is.na(.data$annual_value))) NA_real_ else
      mean(.data$annual_value, na.rm = TRUE),
    .groups = "drop"
  )
write_table(grid_mean_precip,
            file.path(table_dir, "grid_mean_annual_precip.csv"))

# Zone comparison: annual precipitation (static urban dry-island signal).
zone_precip_annual <- zone_mean_ts(
  annual_precip_grid, value = "annual_value", zone_col = "city_zone",
  time_col = "year"
)
cmp_precip <- compare_zones(zone_precip_annual, value = "mean_value",
                            zone_col = "city_zone", year_col = "year")
write_table(cmp_precip$annual,
            file.path(table_dir, "urban_rural_precip_annual_long.csv"))
write_table(cmp_precip$wide,
            file.path(table_dir, "urban_rural_precip_annual_wide.csv"))
write_table(cmp_precip$summary,
            file.path(table_dir, "urban_rural_precip_summary.csv"))
write_table(cmp_precip$test,
            file.path(table_dir, "urban_rural_precip_test.csv"))

# Zone comparison: annual mean SPI. Note that local SPI standardisation makes
# the long-term mean close to zero; this table is a useful methodological check.
zone_spi_annual <- zone_mean_ts(
  annual_spi_grid, value = "annual_value", zone_col = "city_zone",
  time_col = "year", group_vars = "scale"
)
cmp_spi <- compare_zones(
  zone_spi_annual[zone_spi_annual$scale == 12, , drop = FALSE],
  value = "mean_value", zone_col = "city_zone", year_col = "year"
)
write_table(cmp_spi$annual,
            file.path(table_dir, "urban_rural_spi_annual_long.csv"))
write_table(cmp_spi$wide,
            file.path(table_dir, "urban_rural_spi_annual_wide.csv"))
write_table(cmp_spi$summary,
            file.path(table_dir, "urban_rural_spi_summary.csv"))
write_table(cmp_spi$test,
            file.path(table_dir, "urban_rural_spi_test.csv"))

# A chosen drought month: lowest urban-mean SPI-12 in the record.
drought_month <- spi_grid %>%
  dplyr::filter(!is.na(.data$spi), .data$city_zone == "urban") %>%
  dplyr::group_by(.data$date) %>%
  dplyr::summarise(mean_spi = mean(.data$spi), .groups = "drop") %>%
  dplyr::slice_min(.data$mean_spi, n = 1L, with_ties = FALSE) %>%
  dplyr::pull(.data$date)
drought_month <- as.Date(drought_month[[1]])
grid_spi_month <- spi_grid[spi_grid$date == drought_month, , drop = FALSE]
write_table(grid_spi_month,
            file.path(table_dir, "grid_spi_12_drought_month.csv"))

# ---------------------------------------------------------------------------
# Figures
# ---------------------------------------------------------------------------
message("== 3. Figures ==")

p1 <- plot_spi_ts(
  spi_station, stations = "CITY_01", scales = c(3, 6, 12), style = "bar",
  title = "SPI time series at the urban station (CITY_01)",
  subtitle = paste0("Synthetic demo data; bars are coloured by SPI category; ",
                    "dashed lines mark SPI = \u00b11.")
)
save_figure(p1, file.path(figure_dir, "fig1_spi_timeseries_city"),
            width = 10, height = 8.5)

p2 <- plot_spi_ts(
  spi_station, scales = 12, style = "line",
  title = "SPI-12 at all stations",
  subtitle = "Synthetic demo data; line segments are coloured by SPI category."
)
save_figure(p2, file.path(figure_dir, "fig2_spi12_stations"),
            width = 8.5, height = 8.0)

p3 <- plot_drought_frequency(
  drought_freq_station, scales = 12,
  title = "Frequency of SPI-12 categories",
  subtitle = "1991\u20132020; synthetic demo data"
)
save_figure(p3, file.path(figure_dir, "fig3_drought_frequency_spi12"),
            width = 11, height = 6.8)

p4 <- plot_spatial_grid(
  grid_mean_precip, value = "value", city = city,
  title = "Mean annual precipitation, 1991\u20132020",
  subtitle = "Synthetic Demo City",
  fill_label = "mm per year", type = "precip"
)
save_figure(p4, file.path(figure_dir, "fig4_mean_precip_map"),
            width = 7.4, height = 6.2)

p5 <- plot_spi_map(
  spi_grid, scale = 12, date = drought_month, city = city,
  title = sprintf("SPI-12 in %s", format(drought_month, "%Y-%m")),
  subtitle = "Synthetic demo data; lowest urban-mean SPI-12 on record",
  limits = c(-2.5, 2.5)
)
save_figure(p5, file.path(figure_dir, "fig5_spi12_drought_map"),
            width = 7.4, height = 6.2)

p6 <- plot_trend_map(
  grid_spi_trend, city = city,
  title = "Trend in annual mean SPI-12",
  subtitle = "Sen's slope; Mann-Kendall test (synthetic demo data)",
  fill_label = "Sen slope (SPI per year)"
)
save_figure(p6, file.path(figure_dir, "fig6_spi12_trend_map"),
            width = 7.4, height = 6.2)

p7 <- plot_zone_comparison(
  cmp_precip,
  ylab = "Mean annual precipitation (mm)",
  title = "Urban vs surrounding annual precipitation"
)
save_figure(p7, file.path(figure_dir, "fig7_urban_rural_precip"),
            width = 8.8, height = 5.2)

# R session information for reproducibility.
writeLines(capture.output(sessionInfo()),
           file.path(table_dir, "session_info.txt"))

message("== Demo complete ==")
message("Figures: ", normalizePath(figure_dir))
message("Tables:  ", normalizePath(table_dir))
message("Drought month mapped: ", format(drought_month, "%Y-%m"))
message(sprintf("Grid cells: %s (urban %s, surrounding %s)",
                nrow(grid_spi_trend),
                sum(grid_spi_trend$city_zone == "urban"),
                sum(grid_spi_trend$city_zone == "surrounding")))
message(sprintf("Annual precip urban vs surrounding (paired t-test p = %s)",
                format.pval(cmp_precip$test$p_value[
                  cmp_precip$test$method == "paired t-test"
                ][[1]], digits = 3)))

invisible(list(
  stations = stations,
  spi_station = spi_station,
  drought_frequency = drought_freq_station,
  drought_events = drought_events_station,
  mk_spi = mk_spi,
  pettitt_spi = pettitt_spi,
  mk_precip = mk_precip,
  pettitt_precip = pettitt_precip,
  grid = grid,
  spi_grid = spi_grid,
  grid_spi_trend = grid_spi_trend,
  grid_precip_trend = grid_precip_trend,
  comparison_precip = cmp_precip,
  comparison_spi = cmp_spi,
  drought_month = drought_month,
  figures = file.path(figure_dir, c(
    "fig1_spi_timeseries_city", "fig2_spi12_stations",
    "fig3_drought_frequency_spi12", "fig4_mean_precip_map",
    "fig5_spi12_drought_map", "fig6_spi12_trend_map",
    "fig7_urban_rural_precip"
  ))
))
