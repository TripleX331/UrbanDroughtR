# Data ingestion: station CSV and gridded NetCDF ------------------------------

# Station / site monthly precipitation CSV. Common column names are renamed to
# the canonical fields: station, date, year, month, precip, lon, lat, zone.
read_station_csv <- function(file,
                             na.strings = c("", "NA", "NaN", "-999", "-999.9",
                                            "-9999", "9999", "32700")) {
  if (!file.exists(file)) stop("File not found: ", file)
  df <- utils::read.csv(
    file, header = TRUE, stringsAsFactors = FALSE, check.names = FALSE,
    na.strings = na.strings
  )
  names(df) <- sub("^\ufeff", "", names(df))
  standardise_columns(df)
}

# Backwards-compatible name used in the project brief.
read_monthly_precip <- read_station_csv

read_city_boundary <- function(file) {
  if (!file.exists(file)) stop("City boundary file not found: ", file)
  poly <- utils::read.csv(file, stringsAsFactors = FALSE, check.names = FALSE,
                          na.strings = c("", "NA"))
  names(poly) <- sub("^\ufeff", "", names(poly))
  poly <- standardise_columns(poly)
  if (!all(c("lon", "lat") %in% names(poly))) {
    stop("City boundary must contain lon and lat columns.")
  }
  poly <- poly[!is.na(poly$lon) & !is.na(poly$lat), c("lon", "lat"), drop = FALSE]
  if (nrow(poly) < 3) stop("City boundary needs at least three vertices.")
  if (!all(poly[1, ] == poly[nrow(poly), ])) {
    poly <- rbind(poly, poly[1, , drop = FALSE])
  }
  rownames(poly) <- NULL
  poly
}

# Parse a CF-style origin string such as "1991-01-01 00:00:00".
parse_cf_origin <- function(x) {
  x <- trimws(x)
  x <- sub("\\s*(UTC|GMT|Z)$", "", x, ignore.case = TRUE)
  x <- sub("\\.\\d+$", "", x)
  formats <- c(
    "%Y-%m-%d %H:%M:%S", "%Y-%m-%d %H:%M",
    "%Y-%m-%dT%H:%M:%S", "%Y-%m-%dT%H:%M", "%Y-%m-%d"
  )
  for (fmt in formats) {
    z <- suppressWarnings(as.POSIXct(x, tz = "UTC", format = fmt))
    if (!is.na(z)) return(z)
  }
  z <- suppressWarnings(as.POSIXct(x, tz = "UTC"))
  if (is.na(z)) stop("Cannot parse NetCDF time origin: ", x)
  z
}

# Convert CF time values to dates. The project works with monthly data, so
# values are returned at the month level by the calling reader.
nc_time_to_date <- function(values, units) {
  if (is.null(units) || is.na(units) || !nzchar(trimws(units))) {
    stop("NetCDF time dimension has no `units` attribute.")
  }
  if (!grepl("since", units, ignore.case = TRUE)) {
    stop("Unsupported CF time units (no 'since'): ", units)
  }
  values <- as.numeric(values)
  unit_part <- tolower(trimws(sub("since.*$", "", units, ignore.case = TRUE)))
  origin <- parse_cf_origin(sub("^.*?since", "", units, ignore.case = TRUE))

  if (grepl("^days?$", unit_part)) {
    return(as.Date(origin + values * 86400, tz = "UTC"))
  }
  if (grepl("^hours?$", unit_part)) {
    return(as.Date(origin + values * 3600, tz = "UTC"))
  }
  if (grepl("^minutes?$", unit_part)) {
    return(as.Date(origin + values * 60, tz = "UTC"))
  }
  if (grepl("^seconds?$", unit_part)) {
    return(as.Date(origin + values, tz = "UTC"))
  }
  if (grepl("^weeks?$", unit_part)) {
    return(as.Date(origin + values * 7 * 86400, tz = "UTC"))
  }
  if (grepl("^months?$", unit_part)) {
    origin_month <- month_start(as.Date(origin, tz = "UTC"))
    offsets <- floor(values)
    dates <- seq.Date(origin_month, by = "month",
                      length.out = max(offsets) - min(offsets) + 1L)
    return(dates[offsets - min(offsets) + 1L])
  }
  if (grepl("^years?$", unit_part)) {
    origin_month <- month_start(as.Date(origin, tz = "UTC"))
    offsets <- floor(values * 12)
    dates <- seq.Date(origin_month, by = "month",
                      length.out = max(offsets) - min(offsets) + 1L)
    return(dates[offsets - min(offsets) + 1L])
  }

  stop("Unsupported CF time unit: ", unit_part)
}

find_precip_var <- function(nc, var = NULL) {
  vars <- names(nc$var)
  if (!is.null(var)) {
    if (!var %in% vars) {
      stop("Variable '", var, "' not found. Available: ",
           paste(vars, collapse = ", "))
    }
    return(var)
  }

  exact_names <- c("precip", "precipitation", "pr", "prcp", "prec", "rain",
                   "rainfall", "tp")
  low_vars <- tolower(vars)
  exact <- vars[low_vars %in% exact_names]
  safe <- function(v) {
    std <- ncdf4::ncatt_get(nc, v, "standard_name")$value
    lng <- ncdf4::ncatt_get(nc, v, "long_name")$value
    paste(c(std, lng, v), collapse = " ")
  }
  scored <- vars[vapply(vars, function(v) {
    grepl("precip|rain", safe(v), ignore.case = TRUE)
  }, logical(1))]

  if (length(exact) >= 1) {
    if (length(exact) > 1) {
      pref <- c("precip", "precipitation", "pr", "prcp", "prec", "rain",
                "rainfall", "tp")
      for (p in pref) {
        hit <- exact[tolower(exact) == p]
        if (length(hit)) return(hit[[1]])
      }
    }
    return(exact[[1]])
  }
  if (length(scored) == 1) return(scored[[1]])
  if (length(scored) > 1) {
    stop("Multiple precipitation variables found: ",
         paste(scored, collapse = ", "), ". Set `var` explicitly.")
  }
  stop("Could not identify a precipitation variable. Available: ",
       paste(vars, collapse = ", "), ". Set `var` explicitly.")
}

# Read a monthly precipitation NetCDF file and return a long data.frame with
# artificial station IDs for grid cells. The NetCDF must be on a regular
# longitude/latitude grid with a CF time dimension. Extra dimensions are only
# allowed if their length is one.
read_nc_precip <- function(file, var = NULL, lon_range = NULL, lat_range = NULL,
                           time_range = NULL, bbox = NULL,
                           convert_units = TRUE, verbose = TRUE) {
  if (!requireNamespace("ncdf4", quietly = TRUE)) {
    stop("Package 'ncdf4' is required to read NetCDF files.")
  }
  if (!file.exists(file)) stop("NetCDF file not found: ", file)
  if (!is.null(bbox)) {
    if (length(bbox) != 4) stop("`bbox` must be c(lon_min, lon_max, lat_min, lat_max).")
    lon_range <- bbox[c(1, 2)]
    lat_range <- bbox[c(3, 4)]
  }

  nc <- ncdf4::nc_open(file)
  on.exit(ncdf4::nc_close(nc), add = TRUE)

  varid <- find_precip_var(nc, var)
  v <- nc$var[[varid]]
  dim_objs <- v$dim
  dim_names <- vapply(dim_objs, function(d) d$name, character(1))
  dim_lens <- vapply(dim_objs, function(d) length(d$vals), integer(1))
  name_l <- tolower(dim_names)
  unit_l <- vapply(dim_objs, function(d) {
    u <- d$units
    if (is.null(u)) "" else tolower(u)
  }, character(1))

  find_dim <- function(name_pattern, unit_pattern, label) {
    idx <- which(grepl(name_pattern, name_l))
    if (!length(idx)) idx <- which(grepl(unit_pattern, unit_l))
    if (!length(idx)) stop("Could not identify the ", label, " dimension.")
    if (length(idx) > 1) stop("Multiple candidate ", label, " dimensions found.")
    idx
  }

  lon_i <- find_dim("(^|[^a-z])lon|longitude^$", "degrees_east", "longitude")
  lat_i <- find_dim("(^|[^a-z])lat|latitude^$", "degrees_north", "latitude")
  time_i <- find_dim("(^time$|^t$)", "since", "time")

  extra <- setdiff(seq_along(dim_names), c(lon_i, lat_i, time_i))
  if (length(extra) && any(dim_lens[extra] > 1L)) {
    stop("Only 3-D (lon, lat, time) monthly grids are supported; extra ",
         "dimensions must have length one.")
  }

  arr <- ncdf4::ncvar_get(nc, varid, collapse_degen = FALSE)
  if (length(dim(arr)) != length(dim_names)) {
    stop("Unexpected NetCDF array dimensions after reading.")
  }

  ord <- c(lon_i, lat_i, time_i, extra)
  arr <- aperm(arr, ord)
  if (length(extra)) {
    idx <- c(rep(list(TRUE), 3), rep(list(1L), length(extra)))
    arr <- do.call("[", c(list(arr), idx, list(drop = TRUE)))
    arr <- array(as.vector(arr), dim = dim_lens[c(lon_i, lat_i, time_i)])
  }
  # Now arr has dimensions (lon, lat, time).
  lon <- as.numeric(dim_objs[[lon_i]]$vals)
  lat <- as.numeric(dim_objs[[lat_i]]$vals)
  time_vals <- as.numeric(dim_objs[[time_i]]$vals)

  time_units <- dim_objs[[time_i]]$units
  if (is.null(time_units) || !nzchar(time_units)) {
    time_units <- ncdf4::ncatt_get(nc, dim_names[[time_i]], "units")$value
  }
  dates <- month_start(nc_time_to_date(time_vals, time_units))
  if (anyDuplicated(dates)) {
    stop("The NetCDF time axis has multiple values per month. ",
         "This reader expects monthly data; aggregate sub-monthly data first.")
  }

  # Sort coordinates and time so map output is deterministic.
  lon_order <- order(lon)
  lat_order <- order(lat)
  time_order <- order(dates)
  lon <- lon[lon_order]
  lat <- lat[lat_order]
  dates <- dates[time_order]
  arr <- arr[lon_order, lat_order, time_order, drop = FALSE]

  keep_lon <- rep(TRUE, length(lon))
  keep_lat <- rep(TRUE, length(lat))
  keep_time <- rep(TRUE, length(dates))

  if (!is.null(lon_range)) {
    keep_lon <- lon >= min(lon_range) & lon <= max(lon_range)
  }
  if (!is.null(lat_range)) {
    keep_lat <- lat >= min(lat_range) & lat <= max(lat_range)
  }
  if (!is.null(time_range)) {
    if (inherits(time_range, "Date")) {
      tr <- as.Date(time_range)
    } else if (is.numeric(time_range) && length(time_range) == 2L) {
      tr <- as.Date(c(sprintf("%04d-01-01", time_range[[1]]),
                      sprintf("%04d-12-31", time_range[[2]])))
    } else {
      tr <- as.Date(time_range)
    }
    if (any(is.na(tr))) stop("Could not parse `time_range` as dates.")
    keep_time <- dates >= min(tr) & dates <= max(tr)
  }

  if (!any(keep_lon)) stop("No longitudes fall inside the requested range.")
  if (!any(keep_lat)) stop("No latitudes fall inside the requested range.")
  if (!any(keep_time)) stop("No time steps fall inside the requested range.")

  lon <- lon[keep_lon]
  lat <- lat[keep_lat]
  dates <- dates[keep_time]
  arr <- arr[keep_lon, keep_lat, keep_time, drop = FALSE]

  n_lon <- length(lon)
  n_lat <- length(lat)
  n_time <- length(dates)
  n_cells <- n_lon * n_lat

  coords <- expand.grid(
    lon = lon, lat = lat, KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE
  )
  coords$station <- sprintf("G%05d", seq_len(n_cells))

  out <- data.frame(
    station = rep(coords$station, times = n_time),
    lon = rep(coords$lon, times = n_time),
    lat = rep(coords$lat, times = n_time),
    date = rep(dates, each = n_cells),
    precip = as.numeric(arr),
    stringsAsFactors = FALSE
  )

  units <- ncdf4::ncatt_get(nc, varid, "units")$value
  if (is.null(units)) units <- ""
  if (isTRUE(convert_units)) {
    out$precip <- precip_units_to_mm(out$precip, units, out$date)
  }

  attr(out, "nc_meta") <- list(
    file = file, variable = varid, original_units = units,
    time_units = time_units
  )

  if (isTRUE(verbose)) {
    message(sprintf(
      "Read %s: %s x %s grid cells, %s months (%s to %s).",
      varid, n_lon, n_lat, n_time,
      format(min(dates), "%Y-%m"), format(max(dates), "%Y-%m")
    ))
  }
  out
}
