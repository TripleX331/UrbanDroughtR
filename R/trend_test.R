# Mann-Kendall trend, Sen slope and Pettitt change-point tests -----------------

mann_kendall <- function(x, alpha = 0.05, continuity = TRUE, na.rm = TRUE) {
  x <- as.numeric(x)
  n_missing <- sum(is.na(x))
  if (isTRUE(na.rm)) {
    x <- x[!is.na(x)]
  } else if (anyNA(x)) {
    stop("`x` contains missing values and na.rm = FALSE.")
  }
  n <- length(x)

  empty <- data.frame(
    n = n, n_missing = n_missing, S = NA_real_, varS = NA_real_,
    Z = NA_real_, p_value = NA_real_, tau = NA_real_,
    trend = NA_character_, stringsAsFactors = FALSE
  )
  if (n < 3) return(empty)

  S <- 0
  for (i in seq_len(n - 1L)) {
    S <- S + sum(sign(x[(i + 1L):n] - x[[i]]))
  }

  ties <- table(x)
  tie_term <- sum(ties * (ties - 1) * (2 * ties + 5))
  varS <- (n * (n - 1) * (2 * n + 5) - tie_term) / 18

  if (!is.finite(varS) || varS <= 0) {
    Z <- 0
    p_value <- 1
  } else {
    if (isTRUE(continuity)) {
      if (S > 0) {
        Z <- (S - 1) / sqrt(varS)
      } else if (S < 0) {
        Z <- (S + 1) / sqrt(varS)
      } else {
        Z <- 0
      }
    } else {
      Z <- S / sqrt(varS)
    }
    p_value <- 2 * stats::pnorm(-abs(Z))
  }

  trend <- if (p_value < alpha && S > 0) {
    "increasing"
  } else if (p_value < alpha && S < 0) {
    "decreasing"
  } else {
    "no significant trend"
  }

  data.frame(
    n = n, n_missing = n_missing, S = as.numeric(S), varS = varS,
    Z = Z, p_value = p_value, tau = S / (n * (n - 1) / 2),
    trend = trend, stringsAsFactors = FALSE
  )
}

# Sen's slope with an optional numeric/date time vector.
sens_slope <- function(x, time = NULL) {
  x <- as.numeric(x)
  if (is.null(time)) time <- seq_along(x)
  if (length(time) != length(x)) stop("`time` and `x` must have the same length.")
  t <- decimal_year(time)

  ok <- !is.na(x) & !is.na(t)
  x <- x[ok]
  t <- t[ok]
  n <- length(x)
  if (n < 2L) return(NA_real_)

  slopes <- unlist(lapply(seq_len(n - 1L), function(i) {
    dt <- t[(i + 1L):n] - t[[i]]
    s <- (x[(i + 1L):n] - x[[i]]) / dt
    s[is.finite(s)]
  }), use.names = FALSE)
  if (!length(slopes)) return(NA_real_)
  stats::median(slopes, na.rm = TRUE)
}

trend_test <- function(x, time = NULL, alpha = 0.05, continuity = TRUE) {
  x <- as.numeric(x)
  mk <- mann_kendall(x, alpha = alpha, continuity = continuity)
  slope <- sens_slope(x, time = time)

  if (is.null(time)) time <- seq_along(x)
  if (length(time) != length(x)) stop("`time` and `x` must have the same length.")
  t <- decimal_year(time)
  ok <- !is.na(x) & !is.na(t)
  intercept <- if (sum(ok) >= 2L && is.finite(slope)) {
    stats::median(x[ok] - slope * t[ok], na.rm = TRUE)
  } else {
    NA_real_
  }

  mk$sen_slope <- slope
  mk$intercept <- intercept
  mk
}

run_trend_tests <- function(data, value, group_vars, time_col = "year",
                            alpha = 0.05, continuity = TRUE) {
  if (!value %in% names(data)) stop("Value column not found: ", value)
  if (!all(group_vars %in% names(data))) {
    stop("Missing group columns: ",
         paste(setdiff(group_vars, names(data)), collapse = ", "))
  }
  if (!time_col %in% names(data)) stop("Time column not found: ", time_col)

  key <- do.call(paste, c(data[, group_vars, drop = FALSE], sep = "\r"))
  parts <- split(seq_len(nrow(data)), key)

  out <- lapply(parts, function(ii) {
    g <- data[ii, , drop = FALSE]
    res <- trend_test(g[[value]], time = g[[time_col]], alpha = alpha,
                      continuity = continuity)
    cbind(g[1, group_vars, drop = FALSE], res)
  })
  out <- do.call(rbind, out)
  rownames(out) <- NULL
  out
}

pettitt_test <- function(x, time = NULL, alpha = 0.05) {
  x <- as.numeric(x)
  if (is.null(time)) time <- seq_along(x)
  if (length(time) != length(x)) stop("`time` and `x` must have the same length.")

  n_missing <- sum(is.na(x) | is.na(time))
  ok <- !is.na(x) & !is.na(time)
  x <- x[ok]
  time <- time[ok]
  n <- length(x)

  if (n < 2L) {
    return(data.frame(
      n = n, n_missing = n_missing, K = NA_real_, p_value = NA_real_,
      change_index = NA_integer_, change_time = time[NA_integer_],
      pre_mean = NA_real_, post_mean = NA_real_, direction = NA_character_,
      significant = NA, stringsAsFactors = FALSE
    ))
  }

  ranks <- rank(x, ties.method = "average")
  U <- 2 * cumsum(ranks) - (seq_len(n)) * (n + 1)
  abs_U <- abs(U[seq_len(n - 1L)])
  change_index <- which.max(abs_U)
  K <- max(abs_U)

  if (n < 8L) {
    p_value <- NA_real_
  } else {
    p_value <- min(1, 2 * exp(-6 * K^2 / (n^3 + n^2)))
  }

  pre_mean <- mean(x[seq_len(change_index)])
  post_mean <- mean(x[(change_index + 1L):n])
  direction <- if (post_mean > pre_mean) "increasing" else if (post_mean < pre_mean) "decreasing" else "no change"

  data.frame(
    n = n, n_missing = n_missing, K = K, p_value = p_value,
    change_index = change_index, change_time = time[change_index],
    pre_mean = pre_mean, post_mean = post_mean, direction = direction,
    significant = if (is.na(p_value)) NA else p_value < alpha,
    stringsAsFactors = FALSE
  )
}

run_pettitt_tests <- function(data, value, group_vars, time_col = "year",
                              alpha = 0.05) {
  if (!value %in% names(data)) stop("Value column not found: ", value)
  if (!all(group_vars %in% names(data))) {
    stop("Missing group columns: ",
         paste(setdiff(group_vars, names(data)), collapse = ", "))
  }
  if (!time_col %in% names(data)) stop("Time column not found: ", time_col)

  key <- do.call(paste, c(data[, group_vars, drop = FALSE], sep = "\r"))
  parts <- split(seq_len(nrow(data)), key)

  out <- lapply(parts, function(ii) {
    g <- data[ii, , drop = FALSE]
    res <- pettitt_test(g[[value]], time = g[[time_col]], alpha = alpha)
    cbind(g[1, group_vars, drop = FALSE], res)
  })
  out <- do.call(rbind, out)
  rownames(out) <- NULL
  out
}

# Annual aggregation of a monthly table. For SPI use fun="mean" with
# min_months=6; for precipitation totals use fun="sum" with min_months=12.
annualize <- function(data, value, group_vars, time_col = "date",
                      fun = c("mean", "sum"), min_months = 6L) {
  fun <- match.arg(fun)
  if (!value %in% names(data)) stop("Value column not found: ", value)
  if (!all(group_vars %in% names(data))) {
    stop("Missing group columns: ",
         paste(setdiff(group_vars, names(data)), collapse = ", "))
  }
  if (!time_col %in% names(data)) stop("Time column not found: ", time_col)

  time_value <- data[[time_col]]
  if (inherits(time_value, "Date") || is.character(time_value)) {
    year <- as.integer(format(as.Date(time_value), "%Y"))
  } else {
    year <- as.integer(time_value)
  }
  data$.year <- year

  out <- data %>%
    dplyr::group_by(dplyr::across(dplyr::all_of(c(group_vars, ".year")))) %>%
    dplyr::summarise(
      n_months = sum(!is.na(.data[[value]])),
      annual_value = if (fun == "sum") {
        sum(.data[[value]], na.rm = TRUE)
      } else {
        mean(.data[[value]], na.rm = TRUE)
      },
      .groups = "drop"
    ) %>%
    dplyr::rename(year = .year)

  if (!is.null(min_months)) out <- out[out$n_months >= min_months, , drop = FALSE]
  out <- out[do.call(order, c(out[group_vars], list(out$year))), , drop = FALSE]
  rownames(out) <- NULL
  out
}
