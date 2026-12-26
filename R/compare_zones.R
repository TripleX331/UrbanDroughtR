# Urban vs surrounding summary and paired comparison ---------------------------

# Spatial mean for each zone and time step (and optional extra grouping,
# e.g. SPI scale).
zone_mean_ts <- function(data, value, zone_col = "city_zone",
                         time_col = "date", group_vars = NULL) {
  needed <- c(value, zone_col, time_col)
  if (!all(needed %in% names(data))) {
    stop("Missing columns: ", paste(setdiff(needed, names(data)), collapse = ", "))
  }
  out <- data %>%
    dplyr::group_by(dplyr::across(dplyr::all_of(c(group_vars, zone_col, time_col)))) %>%
    dplyr::summarise(
      mean_value = if (all(is.na(.data[[value]]))) NA_real_ else mean(.data[[value]], na.rm = TRUE),
      n = sum(!is.na(.data[[value]])),
      .groups = "drop"
    )
  out[order(out[[zone_col]], out[[time_col]]), , drop = FALSE]
}

# Paired comparison of two zones. Input should contain one value per zone and
# year (e.g. annual mean SPI). Returns annual values, wide differences, summary
# statistics and paired t / Wilcoxon tests.
compare_zones <- function(annual, value = "annual_value", zone_col = "city_zone",
                          year_col = "year", zones = c("urban", "surrounding"),
                          alpha = 0.05) {
  needed <- c(value, zone_col, year_col)
  if (!all(needed %in% names(annual))) {
    stop("Missing columns: ", paste(setdiff(needed, names(annual)), collapse = ", "))
  }
  if (length(zones) != 2L) stop("`zones` must contain exactly two labels.")
  if (!all(zones %in% annual[[zone_col]])) {
    stop("Both zones must be present in the data: ", paste(zones, collapse = ", "))
  }

  sub <- annual[annual[[zone_col]] %in% zones, c(zone_col, year_col, value),
                drop = FALSE]
  names(sub)[names(sub) == value] <- "value"
  names(sub)[names(sub) == year_col] <- "year"
  names(sub)[names(sub) == zone_col] <- "zone"
  sub <- sub %>%
    dplyr::group_by(.data$zone, .data$year) %>%
    dplyr::summarise(value = mean(.data$value, na.rm = TRUE), .groups = "drop")

  u <- sub[sub$zone == zones[[1]], c("year", "value"), drop = FALSE]
  s <- sub[sub$zone == zones[[2]], c("year", "value"), drop = FALSE]
  names(u)[[2]] <- zones[[1]]
  names(s)[[2]] <- zones[[2]]
  wide <- merge(u, s, by = "year")
  wide$difference <- wide[[zones[[1]]]] - wide[[zones[[2]]]]
  wide <- wide[order(wide$year), , drop = FALSE]

  summary <- sub %>%
    dplyr::group_by(.data$zone) %>%
    dplyr::summarise(
      n_years = dplyr::n(),
      mean = mean(.data$value, na.rm = TRUE),
      median = stats::median(.data$value, na.rm = TRUE),
      sd = if (dplyr::n() < 2) NA_real_ else stats::sd(.data$value, na.rm = TRUE),
      min = min(.data$value, na.rm = TRUE),
      max = max(.data$value, na.rm = TRUE),
      .groups = "drop"
    )

  tests <- data.frame(
    method = character(), n_pairs = integer(), estimate = numeric(),
    statistic = numeric(), conf_low = numeric(), conf_high = numeric(),
    p_value = numeric(), stringsAsFactors = FALSE
  )

  diff <- wide$difference[!is.na(wide$difference)]
  if (length(diff) >= 3L) {
    tt <- tryCatch(stats::t.test(diff, mu = 0, conf.level = 1 - alpha),
                   error = function(e) NULL)
    if (!is.null(tt)) {
      tests <- rbind(tests, data.frame(
        method = "paired t-test", n_pairs = length(diff),
        estimate = unname(tt$estimate[[1]]),
        statistic = unname(tt$statistic[[1]]),
        conf_low = tt$conf.int[[1]], conf_high = tt$conf.int[[2]],
        p_value = tt$p.value, stringsAsFactors = FALSE
      ))
    }

    ww <- tryCatch(
      stats::wilcox.test(diff, mu = 0, conf.int = TRUE, exact = FALSE,
                         conf.level = 1 - alpha),
      error = function(e) NULL
    )
    if (!is.null(ww)) {
      tests <- rbind(tests, data.frame(
        method = "paired Wilcoxon", n_pairs = length(diff),
        estimate = unname(ww$estimate[[1]]),
        statistic = unname(ww$statistic[[1]]),
        conf_low = unname(ww$conf.int[[1]]),
        conf_high = unname(ww$conf.int[[2]]),
        p_value = ww$p.value, stringsAsFactors = FALSE
      ))
    }
  }

  list(
    annual = sub,
    wide = wide,
    summary = as.data.frame(summary),
    test = tests
  )
}
