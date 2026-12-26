# Cleaning and QC for monthly station/grid time series ------------------------

complete_monthly_groups <- function(df) {
  meta_cols <- setdiff(names(df), c("station", "date", "precip"))
  parts <- lapply(split(df, df$station), function(dd) {
    dd <- dd[order(dd$date), , drop = FALSE]
    start <- min(dd$date)
    end <- max(dd$date)
    expected <- seq.Date(start, end, by = "month")

    if (nrow(dd) == length(expected) && all(dd$date == expected)) {
      return(dd)
    }

    full <- data.frame(date = expected, stringsAsFactors = FALSE)
    merged <- merge(full, dd[, c("date", "precip"), drop = FALSE],
                    by = "date", all.x = TRUE, sort = FALSE)
    merged$station <- dd$station[[1]]
    for (nm in meta_cols) merged[[nm]] <- first_non_na(dd[[nm]])
    merged <- merged[, c("station", "date", "precip", meta_cols), drop = FALSE]
    merged[order(merged$date), , drop = FALSE]
  })
  out <- do.call(rbind, parts)
  rownames(out) <- NULL
  out
}

# Canonical monthly table:
#   station, date, year, month, precip, [station metadata columns]
# Missing months are made explicit with NA precipitation. Extra columns are
# carried through as station-level metadata.
clean_monthly <- function(df, precip_unit = "mm", fill_gaps = TRUE,
                          dedup = TRUE, verbose = TRUE) {
  if (!is.data.frame(df)) stop("`df` must be a data.frame.")
  df <- standardise_columns(df)
  input_rows <- nrow(df)

  if (isTRUE(verbose)) {
    if (!"station" %in% names(df)) {
      message("No station column found; using a single station named 'STATION'.")
    }
  }
  if (!"station" %in% names(df)) df$station <- "STATION"
  if (!"precip" %in% names(df)) {
    stop("Monthly data must contain a precipitation column (e.g. precip).")
  }

  if (!"date" %in% names(df)) {
    if (!all(c("year", "month") %in% names(df))) {
      stop("Monthly data must contain a date column or both year and month.")
    }
    df$date <- as.Date(sprintf(
      "%04d-%02d-01", as.integer(df$year), as.integer(df$month)
    ))
  } else {
    df$date <- suppressWarnings(as.Date(df$date))
  }

  bad_date <- is.na(df$date)
  if (any(bad_date)) {
    warning("Dropping ", sum(bad_date), " row(s) with an invalid date.")
    df <- df[!bad_date, , drop = FALSE]
  }
  if (!nrow(df)) stop("No valid rows remain after removing invalid dates.")

  df$date <- month_start(df$date)
  df$station <- as.character(df$station)
  df$precip <- suppressWarnings(as.numeric(df$precip))

  sentinels <- c(-9999, -999, -999.9, 9999, 32700)
  bad_value <- is.na(df$precip) | df$precip %in% sentinels | df$precip < 0
  df$precip[bad_value] <- NA_real_
  if (isTRUE(verbose) && any(bad_value)) {
    message("Set ", sum(bad_value), " missing/negative precipitation value(s) to NA.")
  }

  if (!is.null(precip_unit)) {
    df$precip <- precip_units_to_mm(df$precip, precip_unit, df$date)
  }

  df$year <- as.integer(format(df$date, "%Y"))
  df$month <- as.integer(format(df$date, "%m"))
  core <- c("station", "date", "year", "month", "precip")
  meta_cols <- setdiff(names(df), core)
  df <- df[, c(core, meta_cols), drop = FALSE]
  df <- df[order(df$station, df$date), , drop = FALSE]

  if (anyDuplicated(df[, c("station", "date")])) {
    if (!isTRUE(dedup)) {
      stop("Duplicate station-month records found; set dedup = TRUE to average them.")
    }
    if (isTRUE(verbose)) {
      message("Averaging duplicate station-month records.")
    }
    df <- df %>%
      dplyr::group_by(.data$station, .data$date) %>%
      dplyr::summarise(
        precip = if (all(is.na(.data$precip))) NA_real_ else mean(.data$precip, na.rm = TRUE),
        dplyr::across(dplyr::all_of(meta_cols), first_non_na),
        .groups = "drop"
      )
  }

  if (isTRUE(fill_gaps)) {
    df <- complete_monthly_groups(df)
  }

  df$year <- as.integer(format(df$date, "%Y"))
  df$month <- as.integer(format(df$date, "%m"))
  df <- df[, c("station", "date", "year", "month", "precip", meta_cols),
           drop = FALSE]
  df <- df[order(df$station, df$date), , drop = FALSE]
  rownames(df) <- NULL

  attr(df, "clean_info") <- list(
    input_rows = input_rows,
    output_rows = nrow(df),
    precip_unit = precip_unit
  )
  df
}

quality_summary <- function(monthly, value = "precip",
                            meta_cols = c("lon", "lat", "city_zone", "site_type")) {
  if (!all(c("station", "date", value) %in% names(monthly))) {
    stop("`monthly` must contain station, date and the requested value column.")
  }
  present_meta <- intersect(meta_cols, names(monthly))
  monthly %>%
    dplyr::group_by(.data$station) %>%
    dplyr::summarise(
      dplyr::across(dplyr::all_of(present_meta), dplyr::first),
      start_date = min(.data$date),
      end_date = max(.data$date),
      n_months = dplyr::n(),
      n_missing = sum(is.na(.data[[value]])),
      missing_pct = round(100 * mean(is.na(.data[[value]])), 2),
      value_mean = if (all(is.na(.data[[value]]))) NA_real_ else mean(.data[[value]], na.rm = TRUE),
      value_sd = if (sum(!is.na(.data[[value]])) < 2) NA_real_ else stats::sd(.data[[value]], na.rm = TRUE),
      value_min = if (all(is.na(.data[[value]]))) NA_real_ else min(.data[[value]], na.rm = TRUE),
      value_max = if (all(is.na(.data[[value]]))) NA_real_ else max(.data[[value]], na.rm = TRUE),
      .groups = "drop"
    )
}
