# Spatial distribution and trend maps ----------------------------------------

nice_scale_km <- function(target) {
  if (!is.finite(target) || target <= 0) return(50)
  magnitude <- 10^floor(log10(target))
  d <- target / magnitude
  multiplier <- if (d >= 5) 5 else if (d >= 2) 2 else 1
  magnitude * multiplier
}

add_map_decorations <- function(p, xlim, ylim, mean_lat,
                                base_family = getOption("UrbanDroughtR.font", "sans")) {
  xspan <- diff(xlim)
  yspan <- diff(ylim)
  x_width_km <- xspan * 111.32 * cos(mean_lat * pi / 180)
  bar_km <- nice_scale_km(x_width_km * 0.28)
  bar_deg <- bar_km / (111.32 * cos(mean_lat * pi / 180))
  x0 <- xlim[[1]] + 0.06 * xspan
  y0 <- ylim[[1]] + 0.10 * yspan

  p <- p +
    ggplot2::annotate(
      "segment", x = x0, xend = x0 + bar_deg, y = y0, yend = y0,
      linewidth = 0.35, colour = "grey15"
    ) +
    ggplot2::annotate(
      "segment", x = x0, xend = x0, y = y0 - 0.018 * yspan,
      yend = y0 + 0.018 * yspan, linewidth = 0.3, colour = "grey15"
    ) +
    ggplot2::annotate(
      "segment", x = x0 + bar_deg, xend = x0 + bar_deg,
      y = y0 - 0.018 * yspan, yend = y0 + 0.018 * yspan,
      linewidth = 0.3, colour = "grey15"
    ) +
    ggplot2::annotate(
      "text", x = x0 + bar_deg / 2, y = y0 + 0.05 * yspan,
      label = paste0(bar_km, " km"), size = 3, family = base_family
    )

  x_north <- xlim[[2]] - 0.07 * xspan
  y_north0 <- ylim[[2]] - 0.21 * yspan
  y_north1 <- ylim[[2]] - 0.09 * yspan
  p +
    ggplot2::annotate(
      "segment", x = x_north, xend = x_north, y = y_north0, yend = y_north1,
      linewidth = 0.35, colour = "grey15",
      arrow = grid::arrow(type = "closed", length = grid::unit(0.10, "cm"))
    ) +
    ggplot2::annotate(
      "text", x = x_north, y = y_north1 + 0.055 * yspan, label = "N",
      size = 3.2, fontface = "bold", family = base_family
    )
}

plot_spatial_grid <- function(data, value = "value", city = NULL,
                              title = NULL, subtitle = NULL,
                              fill_label = NULL,
                              type = c("spi", "trend", "frequency", "precip"),
                              limits = NULL, p_value_col = NULL,
                              caption = NULL, decorations = TRUE) {
  type <- match.arg(type)
  needed <- c("lon", "lat", value)
  if (!all(needed %in% names(data))) {
    stop("`data` must contain lon, lat and the requested value column.")
  }
  dat <- data
  dat[[value]] <- as.numeric(dat[[value]])
  missing_dat <- dat[
    !is.na(dat$lon) & !is.na(dat$lat) & is.na(dat[[value]]), ,
    drop = FALSE
  ]
  dat <- dat[!is.na(dat$lon) & !is.na(dat$lat) & !is.na(dat[[value]]), ,
             drop = FALSE]
  if (!nrow(dat)) stop("No non-missing grid values to plot.")
  if (anyDuplicated(paste(dat$lon, dat$lat))) {
    stop("Spatial data should contain one value per grid cell.")
  }

  if (type %in% c("spi", "trend")) {
    if (is.null(limits)) {
      m <- max(abs(dat[[value]]), na.rm = TRUE)
      if (!is.finite(m) || m == 0) m <- 1
      lims <- c(-m, m)
    } else {
      m <- max(abs(limits), na.rm = TRUE)
      lims <- c(-m, m)
    }
  } else {
    if (is.null(limits)) {
      if (type == "frequency") {
        m <- max(dat[[value]], na.rm = TRUE)
        if (!is.finite(m) || m <= 0) m <- 1
        lims <- c(0, m)
      } else {
        lims <- range(dat[[value]], na.rm = TRUE)
        if (!all(is.finite(lims)) || diff(lims) == 0) lims <- c(0, 1)
      }
    } else {
      lims <- range(limits, na.rm = TRUE)
    }
  }

  boundary <- if (!is.null(city)) get_city_boundary(city) else NULL
  ux <- sort(unique(dat$lon))
  uy <- sort(unique(dat$lat))
  dx <- if (length(ux) > 1L) stats::median(diff(ux)) else 1
  dy <- if (length(uy) > 1L) stats::median(diff(uy)) else 1
  base_family <- getOption("UrbanDroughtR.font", "sans")
  extra_caption <- character()

  p <- ggplot2::ggplot(
    dat,
    ggplot2::aes(x = .data$lon, y = .data$lat, fill = .data[[value]])
  ) +
    ggplot2::geom_tile(width = dx * 1.002, height = dy * 1.002,
                       linewidth = 0, na.rm = TRUE)

  if (nrow(missing_dat)) {
    p <- p + ggplot2::geom_tile(
      data = missing_dat,
      ggplot2::aes(x = .data$lon, y = .data$lat),
      inherit.aes = FALSE, width = dx * 1.002, height = dy * 1.002,
      fill = "grey88", linewidth = 0, na.rm = TRUE
    )
    extra_caption <- c(extra_caption, "Grey cells: missing data.")
  }

  if (!is.null(p_value_col)) {
    if (!p_value_col %in% names(dat)) {
      stop("P-value column not found: ", p_value_col)
    }
    sig <- dat[!is.na(dat[[p_value_col]]) & dat[[p_value_col]] < 0.05, ,
               drop = FALSE]
    if (nrow(sig)) {
      p <- p + ggplot2::geom_point(
        data = sig, ggplot2::aes(x = .data$lon, y = .data$lat),
        inherit.aes = FALSE, shape = 16, size = 0.65, colour = "black",
        alpha = 0.65, na.rm = TRUE
      )
      extra_caption <- c(extra_caption,
                         "Dots indicate Mann-Kendall p < 0.05.")
    }
  }

  if (!is.null(boundary)) {
    p <- p + ggplot2::geom_path(
      data = boundary, ggplot2::aes(x = .data$lon, y = .data$lat),
      inherit.aes = FALSE, colour = "grey10", linewidth = 0.45
    )
    extra_caption <- c(extra_caption, "Black outline: city boundary.")
  }

  if (type %in% c("spi", "trend")) {
    fill_scale <- ggplot2::scale_fill_gradient2(
      low = "#67000d", mid = "#f7f7f7", high = "#08519c", midpoint = 0,
      limits = lims, oob = scales::squish, na.value = "grey90",
      name = fill_label
    )
  } else if (type == "frequency") {
    fill_scale <- ggplot2::scale_fill_gradient(
      low = "#fff5eb", high = "#67000d",
      limits = lims, oob = scales::squish, na.value = "grey90",
      name = fill_label
    )
  } else {
    fill_scale <- ggplot2::scale_fill_gradient(
      low = "#f7fbff", high = "#08519c",
      limits = lims, oob = scales::squish, na.value = "grey90",
      name = fill_label
    )
  }

  if (length(extra_caption)) {
    caption <- paste(c(caption, extra_caption), collapse = " ")
  }

  x_r <- range(dat$lon)
  y_r <- range(dat$lat)
  x_pad <- if (diff(x_r) > 0) diff(x_r) * 0.015 else dx * 0.5
  y_pad <- if (diff(y_r) > 0) diff(y_r) * 0.015 else dy * 0.5
  xlim <- c(x_r[[1]] - x_pad, x_r[[2]] + x_pad)
  ylim <- c(y_r[[1]] - y_pad, y_r[[2]] + y_pad)
  mean_lat <- mean(y_r, na.rm = TRUE)

  p <- p +
    fill_scale +
    ggplot2::labs(
      x = "Longitude (\u00b0E)", y = "Latitude (\u00b0N)",
      title = title, subtitle = subtitle, caption = caption
    ) +
    theme_urd(base_family = base_family) +
    ggplot2::theme(
      panel.grid = ggplot2::element_blank(),
      panel.background = ggplot2::element_rect(fill = "white", colour = NA),
      legend.position = "right",
      legend.title = ggplot2::element_text(face = "bold", size = 11),
      axis.text = ggplot2::element_text(size = 10)
    )

  if (isTRUE(decorations)) {
    p <- add_map_decorations(p, xlim, ylim, mean_lat, base_family)
  }
  p +
    ggplot2::coord_fixed(
      ratio = 1 / cos(mean_lat * pi / 180),
      xlim = xlim, ylim = ylim, expand = FALSE
    )
}

plot_spi_map <- function(spi_grid, scale = 12, date = NULL, city = NULL,
                         title = NULL, subtitle = NULL,
                         limits = c(-2.5, 2.5), ...) {
  needed <- c("station", "lon", "lat", "date", "scale", "spi")
  if (!all(needed %in% names(spi_grid))) {
    stop("`spi_grid` must contain station, lon, lat, date, scale and spi.")
  }
  dat <- spi_grid[spi_grid$scale == scale, , drop = FALSE]
  if (!nrow(dat)) stop("No grid rows found for scale ", scale, ".")

  if (!is.null(date)) {
    if (length(date) != 1L) stop("`date` must be a single month.")
    target <- month_start(as.Date(date))
    dat <- dat[dat$date == target, , drop = FALSE]
    if (!nrow(dat)) stop("No grid rows found for date ", format(target, "%Y-%m"), ".")
    dat <- dat[, c("lon", "lat", "spi"), drop = FALSE]
    names(dat)[names(dat) == "spi"] <- "value"
    if (is.null(title)) {
      title <- sprintf("SPI-%s in %s", scale, format(target, "%Y-%m"))
    }
  } else {
    valid_dates <- dat$date[!is.na(dat$spi)]
    if (!length(valid_dates)) stop("No non-missing SPI values to map.")
    dat <- dat %>%
      dplyr::group_by(.data$station, .data$lon, .data$lat) %>%
      dplyr::summarise(
        value = if (all(is.na(.data$spi))) NA_real_ else mean(.data$spi, na.rm = TRUE),
        .groups = "drop"
      )
    if (is.null(title)) {
      yr <- range(as.integer(format(valid_dates, "%Y")), na.rm = TRUE)
      title <- sprintf("Mean SPI-%s, %s\u2013%s", scale, yr[[1]], yr[[2]])
    }
  }

  if (is.null(subtitle) && !is.null(city) && !is.null(city$name)) {
    subtitle <- city$name
  }
  plot_spatial_grid(
    dat, value = "value", city = city, title = title, subtitle = subtitle,
    fill_label = paste0("SPI-", scale), type = "spi", limits = limits, ...
  )
}

plot_trend_map <- function(trend, city = NULL,
                           title = "Trend in annual mean SPI",
                           subtitle = NULL,
                           fill_label = "Sen slope (SPI per year)",
                           limits = NULL, ...) {
  if (!all(c("lon", "lat", "sen_slope") %in% names(trend))) {
    stop("`trend` must contain lon, lat and sen_slope columns.")
  }
  dat <- trend
  names(dat)[names(dat) == "sen_slope"] <- "value"
  p_col <- if ("p_value" %in% names(dat)) "p_value" else NULL
  if (is.null(subtitle)) {
    subtitle <- "Sen's slope; Mann-Kendall test"
  }
  plot_spatial_grid(
    dat, value = "value", city = city, title = title, subtitle = subtitle,
    fill_label = fill_label, type = "trend", limits = limits,
    p_value_col = p_col, ...
  )
}

plot_drought_frequency_map <- function(spi_grid, scale = 12, threshold = -1,
                                       city = NULL, title = NULL,
                                       subtitle = NULL, limits = NULL, ...) {
  needed <- c("station", "lon", "lat", "date", "scale", "spi")
  if (!all(needed %in% names(spi_grid))) {
    stop("`spi_grid` must contain station, lon, lat, date, scale and spi.")
  }
  dat <- spi_grid[spi_grid$scale == scale, , drop = FALSE]
  if (!nrow(dat)) stop("No grid rows found for scale ", scale, ".")
  if (is.null(title)) {
    title <- sprintf("Drought frequency (SPI-%s \u2264 %s)", scale, threshold)
  }
  dat <- dat %>%
    dplyr::group_by(.data$station, .data$lon, .data$lat) %>%
    dplyr::summarise(
      value = 100 * mean(!is.na(.data$spi) & .data$spi <= threshold),
      .groups = "drop"
    )
  if (is.null(subtitle) && !is.null(city) && !is.null(city$name)) {
    subtitle <- city$name
  }
  plot_spatial_grid(
    dat, value = "value", city = city, title = title, subtitle = subtitle,
    fill_label = "Drought frequency (%)", type = "frequency", limits = limits,
    ...
  )
}
