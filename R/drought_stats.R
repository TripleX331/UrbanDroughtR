# Drought frequency, annual counts and events ---------------------------------

# Frequency of every SPI category for each station and scale, including
# categories that never occur (zero counts).
drought_frequency <- function(spi) {
  required <- c("station", "scale", "category")
  if (!all(required %in% names(spi))) {
    stop("`spi` must contain station, scale and category columns.")
  }
  spi$category <- factor(spi$category, levels = URD_CATEGORY_LEVELS)

  counts <- spi %>%
    dplyr::filter(!is.na(.data$category)) %>%
    dplyr::count(.data$station, .data$scale, .data$category, name = "n") %>%
    dplyr::mutate(category = as.character(.data$category))

  totals <- spi %>%
    dplyr::group_by(.data$station, .data$scale) %>%
    dplyr::summarise(total = sum(!is.na(.data$category)), .groups = "drop")

  keys <- unique(spi[, c("station", "scale"), drop = FALSE])
  expanded <- merge(
    keys,
    data.frame(category = URD_CATEGORY_LEVELS, stringsAsFactors = FALSE),
    by = NULL
  )
  out <- merge(expanded, counts,
               by = c("station", "scale", "category"), all.x = TRUE)
  out <- merge(out, totals, by = c("station", "scale"), all.x = TRUE)
  out$n[is.na(out$n)] <- 0L
  out$total[is.na(out$total)] <- 0L
  out$percent <- ifelse(out$total > 0, 100 * out$n / out$total, NA_real_)
  out$category <- factor(out$category, levels = URD_CATEGORY_LEVELS)
  out <- out[order(out$station, out$scale, out$category), , drop = FALSE]
  rownames(out) <- NULL
  out[, c("station", "scale", "category", "n", "total", "percent")]
}

# Proportion of months at or below a drought threshold (default SPI <= -1).
dry_frequency <- function(spi, threshold = -1) {
  required <- c("station", "scale", "spi")
  if (!all(required %in% names(spi))) {
    stop("`spi` must contain station, scale and spi columns.")
  }
  spi %>%
    dplyr::group_by(.data$station, .data$scale) %>%
    dplyr::summarise(
      n_months = sum(!is.na(.data$spi)),
      n_dry = sum(!is.na(.data$spi) & .data$spi <= threshold),
      dry_percent = if (dplyr::n() && sum(!is.na(.data$spi)) > 0) {
        100 * sum(!is.na(.data$spi) & .data$spi <= threshold) /
          sum(!is.na(.data$spi))
      } else {
        NA_real_
      },
      .groups = "drop"
    )
}

# Annual drought months and mean/minimum SPI. Years with fewer than min_months
# valid SPI values are dropped by default (e.g. the first year of SPI-12).
drought_annual_summary <- function(spi, threshold = -1, min_months = 6L) {
  required <- c("station", "scale", "year", "spi")
  if (!all(required %in% names(spi))) {
    stop("`spi` must contain station, scale, year and spi columns.")
  }
  out <- spi %>%
    dplyr::group_by(.data$station, .data$scale, .data$year) %>%
    dplyr::summarise(
      n_months = sum(!is.na(.data$spi)),
      n_dry = sum(!is.na(.data$spi) & .data$spi <= threshold),
      dry_percent = if (sum(!is.na(.data$spi)) > 0) {
        100 * sum(!is.na(.data$spi) & .data$spi <= threshold) /
          sum(!is.na(.data$spi))
      } else {
        NA_real_
      },
      mean_spi = if (all(is.na(.data$spi))) NA_real_ else mean(.data$spi, na.rm = TRUE),
      min_spi = if (all(is.na(.data$spi))) NA_real_ else min(.data$spi, na.rm = TRUE),
      max_spi = if (all(is.na(.data$spi))) NA_real_ else max(.data$spi, na.rm = TRUE),
      .groups = "drop"
    )
  if (!is.null(min_months)) out <- out[out$n_months >= min_months, , drop = FALSE]
  out[order(out$station, out$scale, out$year), , drop = FALSE]
}

# Consecutive dry months form drought events. Severity is the sum of -SPI over
# the event; intensity is severity / duration.
drought_events <- function(spi, threshold = -1) {
  required <- c("station", "scale", "date", "spi")
  if (!all(required %in% names(spi))) {
    stop("`spi` must contain station, scale, date and spi columns.")
  }
  groups <- unique(spi[, c("station", "scale"), drop = FALSE])
  events <- list()
  event_id <- 0L

  for (i in seq_len(nrow(groups))) {
    dd <- spi[
      spi$station == groups$station[[i]] & spi$scale == groups$scale[[i]],
      , drop = FALSE
    ]
    dd <- dd[order(dd$date), , drop = FALSE]
    dry <- !is.na(dd$spi) & dd$spi <= threshold
    if (!any(dry)) next

    runs <- rle(dry)
    ends <- cumsum(runs$lengths)
    starts <- ends - runs$lengths + 1L
    for (j in which(runs$values)) {
      idx <- starts[[j]]:ends[[j]]
      event_id <- event_id + 1L
      severity <- sum(-dd$spi[idx], na.rm = TRUE)
      events[[length(events) + 1L]] <- data.frame(
        station = groups$station[[i]],
        scale = groups$scale[[i]],
        event_id = event_id,
        start_date = dd$date[idx[[1]]],
        end_date = dd$date[idx[[length(idx)]]],
        duration_months = length(idx),
        severity = severity,
        intensity = severity / length(idx),
        peak_spi = min(dd$spi[idx], na.rm = TRUE),
        mean_spi = mean(dd$spi[idx], na.rm = TRUE),
        stringsAsFactors = FALSE
      )
    }
  }

  if (!length(events)) {
    return(data.frame(
      station = character(), scale = integer(), event_id = integer(),
      start_date = as.Date(character()), end_date = as.Date(character()),
      duration_months = integer(), severity = numeric(), intensity = numeric(),
      peak_spi = numeric(), mean_spi = numeric(), stringsAsFactors = FALSE
    ))
  }
  out <- do.call(rbind, events)
  rownames(out) <- NULL
  out
}
