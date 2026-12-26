# Standardised Precipitation Index (SPI) --------------------------------------

# Rolling sum over k months, returning NA unless the whole window is observed.
roll_sum_complete <- function(x, k = 3) {
  x <- as.numeric(x)
  if (length(k) != 1L || is.na(k) || k < 1 || k != as.integer(k)) {
    stop("`k` must be a positive integer.")
  }
  k <- as.integer(k)
  n <- length(x)
  out <- rep(NA_real_, n)
  if (n < k) return(out)

  good <- !is.na(x)
  cs <- c(0, cumsum(ifelse(good, x, 0)))
  cc <- c(0, cumsum(good))
  idx <- k:n
  complete <- (cc[idx + 1L] - cc[idx - k + 1L]) == k
  out[idx[complete]] <- cs[idx[complete] + 1L] - cs[idx[complete] - k + 1L]
  out
}

# Maximum-likelihood gamma parameters from a positive vector.
fit_gamma_mle <- function(x) {
  x <- x[!is.na(x) & x > 0]
  fail <- c(shape = NA_real_, rate = NA_real_)
  if (length(x) < 2) return(fail)
  m <- mean(x)
  v <- stats::var(x)
  if (!is.finite(m) || !is.finite(v) || m <= 0 || v <= 0) return(fail)

  s <- log(m) - mean(log(x))
  if (!is.finite(s) || s <= 0) return(fail)
  f <- function(a) log(a) - digamma(a) - s
  lo <- 1e-4
  hi <- 1e6
  f_lo <- f(lo)
  f_hi <- f(hi)
  if (!is.finite(f_lo) || !is.finite(f_hi)) return(fail)
  if (f_lo <= 0) {
    shape <- lo
  } else if (f_hi >= 0) {
    shape <- hi
  } else {
    shape <- stats::uniroot(f, c(lo, hi), tol = 1e-8)$root
  }
  c(shape = shape, rate = shape / m)
}

fit_gamma_mom <- function(x) {
  x <- x[!is.na(x) & x > 0]
  fail <- c(shape = NA_real_, rate = NA_real_)
  if (length(x) < 2) return(fail)
  m <- mean(x)
  v <- stats::var(x)
  if (!is.finite(m) || !is.finite(v) || m <= 0 || v <= 0) return(fail)
  c(shape = m^2 / v, rate = m / v)
}

fit_gamma <- function(x, method = c("mle", "mom"), fallback = TRUE) {
  method <- match.arg(method)
  par <- if (method == "mle") fit_gamma_mle(x) else fit_gamma_mom(x)
  ok <- is.finite(par[["shape"]]) && is.finite(par[["rate"]]) &&
    par[["shape"]] > 0 && par[["rate"]] > 0
  if (!ok && isTRUE(fallback) && method == "mle") {
    par <- fit_gamma_mom(x)
  }
  par
}

# Convert a series to SPI. `season` groups observations for distribution
# fitting (calendar month by default); `fit` selects the reference period used
# to estimate the distribution. Values outside `fit` are still transformed.
spi_standardize <- function(x, season = NULL, fit = NULL,
                            method = c("mle", "mom"), min_obs = 10L,
                            min_nonzero = 4L, clamp = 1e-6,
                            fallback = TRUE) {
  x <- as.numeric(x)
  n <- length(x)
  if (is.null(season)) season <- rep(1L, n)
  if (length(season) != n) stop("`season` must have the same length as `x`.")
  season <- factor(season)
  if (is.null(fit)) fit <- rep(TRUE, n)
  fit <- as.logical(fit)
  fit[is.na(fit)] <- FALSE
  if (length(fit) != n) stop("`fit` must have the same length as `x`.")
  if (any(x < 0, na.rm = TRUE)) {
    stop("SPI requires non-negative precipitation totals.")
  }
  method <- match.arg(method)

  spi <- rep(NA_real_, n)
  group_idx <- split(seq_len(n), season)
  for (ii in group_idx) {
    vals_fit <- x[ii][fit[ii]]
    vals_fit <- vals_fit[!is.na(vals_fit)]
    if (length(vals_fit) < min_obs) next
    if (sum(vals_fit > 0) < min_nonzero) next

    p0 <- mean(vals_fit == 0)
    par <- fit_gamma(vals_fit, method = method, fallback = fallback)
    if (!is.finite(par[["shape"]]) || !is.finite(par[["rate"]]) ||
        par[["shape"]] <= 0 || par[["rate"]] <= 0) next

    xv <- x[ii]
    p <- rep(NA_real_, length(xv))
    is_zero <- !is.na(xv) & xv == 0
    is_pos <- !is.na(xv) & xv > 0
    p[is_zero] <- p0
    if (any(is_pos)) {
      p[is_pos] <- p0 + (1 - p0) * stats::pgamma(
        xv[is_pos], shape = par[["shape"]], rate = par[["rate"]]
      )
    }
    p <- pmin(pmax(p, clamp), 1 - clamp)
    spi[ii] <- stats::qnorm(p)
  }
  spi
}

# Compute SPI at one or more accumulation scales for all stations in a cleaned
# monthly table, optionally using a fixed reference period.
calc_spi <- function(monthly, scales = c(3, 6, 12), by_month = TRUE,
                     method = c("mle", "mom"), calibration = NULL,
                     min_obs = 10L, min_nonzero = 4L, clamp = 1e-6) {
  if (!is.data.frame(monthly)) stop("`monthly` must be a data.frame.")
  required <- c("station", "date", "precip")
  if (!all(required %in% names(monthly))) {
    stop("`monthly` must contain station, date and precip columns.")
  }
  monthly$date <- as.Date(monthly$date)
  if (anyNA(monthly$date)) stop("`monthly$date` contains invalid dates.")
  if (anyNA(monthly$precip)) {
    # NAs are valid observations of missing data; only negative values are invalid.
  }
  if (any(monthly$precip < 0, na.rm = TRUE)) {
    stop("`monthly$precip` contains negative values; clean the data first.")
  }
  if (!is_monthly_complete(monthly)) {
    stop("Monthly series must be gap-free (one row per station and calendar ",
         "month). Run clean_monthly(..., fill_gaps = TRUE) first.")
  }

  method <- match.arg(method)
  scales <- as.integer(scales)
  if (!length(scales) || anyNA(scales) || any(scales < 1L)) {
    stop("`scales` must be positive integers.")
  }
  scales <- unique(scales)

  if (!is.null(calibration)) {
    cal <- as.Date(calibration)
    if (length(cal) != 2L || anyNA(cal)) {
      stop("`calibration` must be a two-element date vector.")
    }
    cal <- range(cal, na.rm = TRUE)
  } else {
    cal <- NULL
  }

  monthly <- monthly[order(monthly$station, monthly$date), , drop = FALSE]
  meta_cols <- setdiff(
    names(monthly),
    c("station", "date", "year", "month", "precip", "scale", "precip_sum",
      "spi", "category")
  )

  by_station <- split(monthly, monthly$station)
  out <- vector("list", length(by_station) * length(scales))
  out_i <- 1L

  for (station_name in names(by_station)) {
    dd <- by_station[[station_name]]
    dd <- dd[order(dd$date), , drop = FALSE]
    year <- as.integer(format(dd$date, "%Y"))
    month <- as.integer(format(dd$date, "%m"))
    season <- if (isTRUE(by_month)) month else rep(1L, nrow(dd))

    for (scale in scales) {
      roll <- roll_sum_complete(dd$precip, scale)
      fit_index <- if (is.null(cal)) {
        rep(TRUE, nrow(dd))
      } else {
        dd$date >= cal[[1]] & dd$date <= cal[[2]]
      }

      spi <- spi_standardize(
        roll, season = season, fit = fit_index, method = method,
        min_obs = min_obs, min_nonzero = min_nonzero, clamp = clamp
      )

      res <- data.frame(
        station = dd$station,
        date = dd$date,
        year = year,
        month = month,
        scale = as.integer(scale),
        precip_sum = roll,
        spi = as.numeric(spi),
        category = spi_category(spi),
        stringsAsFactors = FALSE
      )
      for (nm in meta_cols) res[[nm]] <- dd[[nm]]
      out[[out_i]] <- res
      out_i <- out_i + 1L
    }
  }

  res <- do.call(rbind, out)
  rownames(res) <- NULL
  res$category <- factor(res$category, levels = URD_CATEGORY_LEVELS)
  res[, c("station", "date", "year", "month", "scale", "precip_sum", "spi",
          "category", meta_cols), drop = FALSE]
}

# Convenience helper mirroring the rolling-sum step of the project brief.
rolling_precip <- function(df, k = 3) {
  required <- c("station", "date", "precip")
  if (!all(required %in% names(df))) {
    stop("`df` must contain station, date and precip columns.")
  }
  df %>%
    dplyr::group_by(.data$station) %>%
    dplyr::arrange(.data$date, .by_group = TRUE) %>%
    dplyr::mutate(precip_sum = roll_sum_complete(.data$precip, k = k)) %>%
    dplyr::ungroup()
}
