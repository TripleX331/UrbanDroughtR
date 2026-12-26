# Shared constants, helpers, colours and plotting theme -----------------------

`%||%` <- function(x, y) if (is.null(x)) y else x

URD_CATEGORY_LEVELS <- c(
  "Extreme drought", "Severe drought", "Moderate drought", "Mild drought",
  "Near normal", "Mild wet", "Moderate wet", "Severe wet", "Extreme wet"
)

URD_CATEGORY_COLORS <- c(
  "Extreme drought"  = "#67000d",
  "Severe drought"   = "#a50f15",
  "Moderate drought" = "#cb181d",
  "Mild drought"     = "#fb6a4a",
  "Near normal"      = "#d9d9d9",
  "Mild wet"         = "#9ecae1",
  "Moderate wet"     = "#6baed6",
  "Severe wet"       = "#3182bd",
  "Extreme wet"      = "#08519c"
)

# Standard SPI class boundaries (McKee et al., 1993)
SPI_BREAKS <- c(-Inf, -2, -1.5, -1, -0.5, 0.5, 1, 1.5, 2, Inf)

spi_category <- function(spi) {
  x <- as.numeric(spi)
  out <- rep(NA_character_, length(x))
  ok <- !is.na(x)
  y <- x[ok]

  z <- rep(NA_character_, length(y))
  z[y <= -2] <- "Extreme drought"
  z[y > -2 & y <= -1.5] <- "Severe drought"
  z[y > -1.5 & y <= -1] <- "Moderate drought"
  z[y > -1 & y <= -0.5] <- "Mild drought"
  z[y > -0.5 & y < 0.5] <- "Near normal"
  z[y >= 0.5 & y < 1] <- "Mild wet"
  z[y >= 1 & y < 1.5] <- "Moderate wet"
  z[y >= 1.5 & y < 2] <- "Severe wet"
  z[y >= 2] <- "Extreme wet"
  out[ok] <- z

  factor(out, levels = URD_CATEGORY_LEVELS)
}

is_drought <- function(spi, threshold = -1) {
  !is.na(spi) & spi <= threshold
}

scale_fill_drought <- function(drop = FALSE, ...) {
  ggplot2::scale_fill_manual(
    values = URD_CATEGORY_COLORS,
    drop = drop,
    na.translate = FALSE,
    na.value = "grey85",
    ...
  )
}

scale_colour_drought <- function(drop = FALSE, ...) {
  ggplot2::scale_colour_manual(
    values = URD_CATEGORY_COLORS,
    drop = drop,
    na.translate = FALSE,
    na.value = "grey85",
    ...
  )
}

theme_urd <- function(base_size = 12,
                      base_family = getOption("UrbanDroughtR.font", "sans")) {
  ggplot2::theme_bw(base_size = base_size, base_family = base_family) +
    ggplot2::theme(
      panel.grid.minor = ggplot2::element_blank(),
      panel.grid.major.x = ggplot2::element_blank(),
      panel.grid.major.y = ggplot2::element_line(linewidth = 0.25, colour = "grey91"),
      panel.border = ggplot2::element_rect(linewidth = 0.35, colour = "grey25"),
      strip.background = ggplot2::element_rect(fill = "grey95", colour = "grey25",
                                               linewidth = 0.35),
      strip.text = ggplot2::element_text(face = "bold", size = base_size - 1),
      axis.title = ggplot2::element_text(face = "bold"),
      axis.text = ggplot2::element_text(colour = "grey20"),
      legend.position = "bottom",
      legend.title = ggplot2::element_text(face = "bold", size = base_size - 2),
      legend.text = ggplot2::element_text(size = base_size - 2),
      legend.key.height = ggplot2::unit(0.35, "cm"),
      legend.key.width = ggplot2::unit(0.45, "cm"),
      plot.title = ggplot2::element_text(face = "bold", size = base_size + 2,
                                         hjust = 0),
      plot.subtitle = ggplot2::element_text(colour = "grey30", size = base_size - 1,
                                            hjust = 0),
      plot.caption = ggplot2::element_text(colour = "grey35", size = base_size - 3,
                                           hjust = 0),
      plot.title.position = "plot"
    )
}

# Save a ggplot at a consistent size and resolution. `path` may include an
# extension; it is used as a stem and both PNG and PDF files are produced.
save_figure <- function(plot, path, width = 7, height = 5, dpi = 300,
                        formats = c("png", "pdf")) {
  formats <- match.arg(formats, c("png", "pdf"), several.ok = TRUE)
  out_dir <- dirname(path)
  if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)
  stem <- sub("\\.(png|pdf)$", "", path, ignore.case = TRUE)
  files <- character(length(formats))

  for (i in seq_along(formats)) {
    fmt <- formats[[i]]
    out_file <- paste0(stem, ".", fmt)
    if (fmt == "png") {
      ggplot2::ggsave(
        filename = out_file, plot = plot, width = width, height = height,
        units = "in", dpi = dpi, bg = "white", limitsize = FALSE
      )
    } else {
      dev <- if (isTRUE(capabilities("cairo"))) grDevices::cairo_pdf else "pdf"
      ggplot2::ggsave(
        filename = out_file, plot = plot, width = width, height = height,
        units = "in", dpi = dpi, bg = "white", limitsize = FALSE, device = dev
      )
    }
    files[[i]] <- out_file
  }
  invisible(files)
}

write_table <- function(df, path) {
  out_dir <- dirname(path)
  if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)
  utils::write.csv(df, path, row.names = FALSE, na = "", fileEncoding = "UTF-8")
  invisible(path)
}

# Time helpers ---------------------------------------------------------------

month_index <- function(x) {
  d <- as.Date(x)
  as.integer(format(d, "%Y")) * 12L + as.integer(format(d, "%m"))
}

month_start <- function(x) {
  as.Date(format(as.Date(x), "%Y-%m-01"))
}

decimal_year <- function(x) {
  if (inherits(x, "Date")) {
    d <- as.Date(x)
    return(as.integer(format(d, "%Y")) + (as.integer(format(d, "%j")) - 1) / 365.25)
  }
  as.numeric(x)
}

days_in_month <- function(x) {
  d <- month_start(x)
  y <- as.integer(format(d, "%Y"))
  m <- as.integer(format(d, "%m"))
  y2 <- ifelse(m == 12L, y + 1L, y)
  m2 <- ifelse(m == 12L, 1L, m + 1L)
  as.integer(as.Date(sprintf("%04d-%02d-01", y2, m2)) - d)
}

# Data-frame utilities -------------------------------------------------------

standardise_columns <- function(df) {
  aliases <- list(
    station   = c("station", "station_id", "site", "site_id", "stn"),
    date      = c("date", "datetime", "time"),
    year      = c("year", "yr"),
    month     = c("month", "mon", "mn"),
    precip    = c("precip", "precipitation", "prcp", "rain", "rainfall", "pr", "prec"),
    lon       = c("lon", "longitude", "x", "lon_deg"),
    lat       = c("lat", "latitude", "y", "lat_deg"),
    site_type = c("site_type", "site_class", "site_label"),
    city_zone = c("city_zone", "zone_city")
  )

  names(df) <- trimws(names(df))
  nms <- names(df)
  nms_low <- tolower(nms)
  for (target in names(aliases)) {
    # Keep an exact canonical name.
    if (target %in% nms) next
    # Rename a case-only variant (e.g. Year -> year).
    j <- match(target, nms_low)
    if (!is.na(j)) {
      names(df)[j] <- target
      nms[j] <- target
      nms_low[j] <- target
      next
    }
    for (alias in aliases[[target]]) {
      j <- match(alias, nms_low)
      if (!is.na(j)) {
        names(df)[j] <- target
        nms[j] <- target
        nms_low[j] <- target
        break
      }
    }
  }
  df
}

first_non_na <- function(x) {
  i <- which(!is.na(x))
  if (length(i)) x[[i[[1]]]] else x[[1]][NA_integer_]
}

# Monthly completeness: every station must have every calendar month between
# its first and last observation.
is_monthly_complete <- function(df, station_col = "station", date_col = "date") {
  idx <- month_index(df[[date_col]])
  groups <- split(idx, df[[station_col]])
  out <- vapply(groups, function(z) {
    if (!length(z)) return(FALSE)
    z <- sort(z)
    if (anyDuplicated(z)) return(FALSE)
    all(diff(z) == 1L)
  }, logical(1))
  all(out)
}

# Unit conversion ------------------------------------------------------------

# Convert common precipitation units to mm per month.
# Supports totals (mm, cm, m, inch, kg m-2) and rates (mm/day, mm/s,
# kg m-2 s-1, etc.). Rates require month dates.
precip_units_to_mm <- function(x, units, dates = NULL) {
  if (is.null(units) || length(units) == 0 || is.na(units) || !nzchar(trimws(units))) {
    warning("Precipitation units were not supplied; assuming mm per month.")
    return(as.numeric(x))
  }

  u <- tolower(trimws(units))
  u <- gsub("[[:space:]]+", "", u)
  u <- gsub("[\u2212\u2013]", "-", u)
  x <- as.numeric(x)

  # A monthly total may contain the words "month"/"mon-1"; avoid confusing it
  # with the "h" in "month" when detecting per-hour rates.
  monthly_total <- grepl("month|mon-?1|mon\\^-1", u)

  # Flux/rate units need the number of days in the month.
  rate_days <- NULL
  if (!monthly_total &&
      grepl("kg.*m-?2.*s|mm/?s(\\b|-1|\\^-1)|mm.*s-1|mm.*s\\^-1|(^|/)m/?s(\\b|-1|\\^-1)", u)) {
    rate_days <- 86400
  } else if (!monthly_total &&
             grepl("kg.*m-?2.*d|mm/?d(\\b|-1|\\^-1)|mm.*d-1|mm.*d\\^-1|day-1|/day", u)) {
    rate_days <- 1
  } else if (!monthly_total &&
             grepl("mm/?h(\\b|-1|\\^-1)|mmh-1|mmhour|/hr|/hour|hour-1|h-1", u)) {
    rate_days <- 24
  }

  if (!is.null(rate_days)) {
    if (is.null(dates)) {
      stop("Precipitation units are a rate; supply monthly `dates` for conversion.")
    }
    return(x * days_in_month(dates) * rate_days)
  }

  # Depth/total units.
  if (grepl("mm|millimet", u)) return(x)
  if (grepl("cm|centimet", u)) return(x * 10)
  if (grepl("inch|inches|(^|[^a-z])in($|[^a-z])", u)) return(x * 25.4)
  if (grepl("kg.*m-?2|kg/m2", u)) return(x)
  if (grepl("meter|metre|(^|[^a-z])m($|[^a-z])", u)) return(x * 1000)

  stop("Unsupported precipitation units: '", units,
       "'. Supported examples: mm, cm, m, inch, kg m-2, mm/day, mm/s, kg m-2 s-1.")
}

# Geometry -------------------------------------------------------------------

haversine_km <- function(lon1, lat1, lon2, lat2) {
  radius <- 6371.0088
  to_rad <- pi / 180
  dlat <- (lat2 - lat1) * to_rad
  dlon <- (lon2 - lon1) * to_rad
  a <- sin(dlat / 2)^2 +
    cos(lat1 * to_rad) * cos(lat2 * to_rad) * sin(dlon / 2)^2
  2 * radius * asin(pmin(1, sqrt(a)))
}

point_in_polygon <- function(x, y, polygon, include_boundary = TRUE) {
  if (is.null(polygon) || nrow(polygon) < 3) {
    stop("A polygon with at least three vertices is required.")
  }
  px <- as.numeric(polygon$lon)
  py <- as.numeric(polygon$lat)
  x <- as.numeric(x)
  y <- as.numeric(y)
  n <- length(px)

  inside <- rep(FALSE, length(x))
  on_boundary <- rep(FALSE, length(x))
  for (i in seq_len(n)) {
    j <- if (i == n) 1L else i + 1L
    x1 <- px[[i]]; y1 <- py[[i]]
    x2 <- px[[j]]; y2 <- py[[j]]

    cross <- (x - x1) * (y2 - y1) - (y - y1) * (x2 - x1)
    within <- x >= min(x1, x2) - 1e-10 & x <= max(x1, x2) + 1e-10 &
      y >= min(y1, y2) - 1e-10 & y <= max(y1, y2) + 1e-10
    on_boundary <- on_boundary | (abs(cross) < 1e-10 & within)

    cond <- ((y1 > y) != (y2 > y)) &
      (x < (x2 - x1) * (y - y1) / (y2 - y1) + x1)
    cond[is.na(cond)] <- FALSE
    inside <- xor(inside, cond)
  }
  if (include_boundary) inside <- inside | on_boundary
  inside
}
