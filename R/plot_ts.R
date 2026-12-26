# Time-series and frequency figures -------------------------------------------

spi_date_breaks <- function(dates) {
  span <- as.numeric(diff(range(dates, na.rm = TRUE))) / 365.25
  if (!is.finite(span)) return("5 years")
  if (span > 40) "10 years" else if (span > 20) "5 years" else if (span > 10) "2 years" else "1 year"
}

plot_spi_ts <- function(spi, stations = NULL, scales = NULL,
                        style = c("bar", "line"),
                        title = "SPI time series",
                        subtitle = NULL,
                        fill_title = "SPI category") {
  style <- match.arg(style)
  needed <- c("station", "date", "scale", "spi", "category")
  if (!all(needed %in% names(spi))) {
    stop("`spi` must contain station, date, scale, spi and category columns.")
  }

  dat <- spi
  if (!is.null(stations)) dat <- dat[dat$station %in% stations, , drop = FALSE]
  if (!is.null(scales)) dat <- dat[dat$scale %in% scales, , drop = FALSE]
  if (!nrow(dat)) stop("No SPI rows remain after filtering.")

  dat$category <- factor(dat$category, levels = URD_CATEGORY_LEVELS)
  dat$scale_label <- factor(
    paste0("SPI-", dat$scale),
    levels = paste0("SPI-", sort(unique(dat$scale)))
  )
  date_values <- dat$date
  n_station <- length(unique(dat$station))
  n_scale <- length(unique(dat$scale))
  base_family <- getOption("UrbanDroughtR.font", "sans")

  if (style == "bar") {
    dat <- dat[!is.na(dat$spi), , drop = FALSE]
    if (!nrow(dat)) stop("No non-missing SPI values to plot.")
    p <- ggplot2::ggplot(dat, ggplot2::aes(x = .data$date, y = .data$spi)) +
      ggplot2::geom_col(
        ggplot2::aes(fill = .data$category), width = 31,
        position = "identity", na.rm = TRUE
      )
  } else {
    seg <- dat %>%
      dplyr::group_by(.data$station, .data$scale) %>%
      dplyr::arrange(.data$date, .by_group = TRUE) %>%
      dplyr::mutate(
        date_end = dplyr::lead(.data$date),
        spi_end = dplyr::lead(.data$spi)
      ) %>%
      dplyr::filter(!is.na(.data$spi), !is.na(.data$spi_end)) %>%
      dplyr::ungroup()
    if (!nrow(seg)) stop("No non-missing SPI segments to plot.")
    p <- ggplot2::ggplot(
      seg,
      ggplot2::aes(x = .data$date, xend = .data$date_end,
                   y = .data$spi, yend = .data$spi_end,
                   colour = .data$category)
    ) +
      ggplot2::geom_segment(linewidth = 0.38, lineend = "round", na.rm = TRUE)
  }

  p <- p +
    ggplot2::geom_hline(yintercept = 0, colour = "grey20", linewidth = 0.35) +
    ggplot2::geom_hline(yintercept = c(-1, 1), colour = "grey45",
                        linetype = "dashed", linewidth = 0.25) +
    ggplot2::scale_x_date(
      date_breaks = spi_date_breaks(date_values), date_labels = "%Y",
      expand = ggplot2::expansion(mult = c(0.01, 0.01))
    ) +
    ggplot2::labs(
      x = "Year", y = "SPI", title = title,
      subtitle = subtitle %||% (if (style == "bar") {
        "Monthly SPI; dashed lines mark SPI = \u00b11."
      } else {
        "Monthly SPI; line segments are coloured by SPI category; dashed lines mark SPI = \u00b11."
      })
    ) +
    theme_urd(base_family = base_family)

  if (style == "bar") {
    p <- p +
      ggplot2::labs(fill = fill_title) +
      scale_fill_drought(drop = FALSE) +
      ggplot2::guides(fill = ggplot2::guide_legend(nrow = 2, byrow = TRUE))
  } else {
    p <- p +
      ggplot2::labs(colour = fill_title) +
      scale_colour_drought(drop = FALSE) +
      ggplot2::guides(colour = ggplot2::guide_legend(nrow = 2, byrow = TRUE))
  }

  if (n_station > 1 && n_scale > 1) {
    p <- p + ggplot2::facet_grid(station ~ scale_label)
  } else if (n_station > 1) {
    p <- p + ggplot2::facet_wrap(~ station, ncol = 1)
  } else if (n_scale > 1) {
    p <- p + ggplot2::facet_wrap(~ scale_label, ncol = 1)
  }
  p
}

plot_spi <- function(...) plot_spi_ts(...)

plot_drought_frequency <- function(freq, scales = NULL, stations = NULL,
                                   value = c("percent", "count"),
                                   title = "Frequency of SPI categories",
                                   subtitle = NULL) {
  value <- match.arg(value)
  needed <- c("station", "scale", "category", value)
  if (!all(needed %in% names(freq))) {
    stop("`freq` must contain station, scale, category and the requested value.")
  }

  dat <- freq
  if (!is.null(scales)) dat <- dat[dat$scale %in% scales, , drop = FALSE]
  if (!is.null(stations)) dat <- dat[dat$station %in% stations, , drop = FALSE]
  if (!nrow(dat)) stop("No frequency rows remain after filtering.")

  dat$category <- factor(dat$category, levels = URD_CATEGORY_LEVELS)
  dat$scale_label <- factor(
    paste0("SPI-", dat$scale),
    levels = paste0("SPI-", sort(unique(dat$scale)))
  )
  dat$label_text <- if (value == "percent") {
    sprintf("%.1f", dat$percent)
  } else {
    as.character(dat$n)
  }

  n_station <- length(unique(dat$station))
  n_scale <- length(unique(dat$scale))
  base_family <- getOption("UrbanDroughtR.font", "sans")

  p <- ggplot2::ggplot(
    dat,
    ggplot2::aes(x = .data$category, y = .data[[value]], fill = .data$category)
  ) +
    ggplot2::geom_col(width = 0.78, show.legend = FALSE) +
    ggplot2::geom_text(
      ggplot2::aes(label = .data$label_text), vjust = -0.35, size = 2.7,
      family = base_family, show.legend = FALSE
    ) +
    scale_fill_drought(drop = FALSE) +
    ggplot2::scale_x_discrete(
      labels = function(x) gsub(" ", "\n", x, fixed = TRUE),
      drop = FALSE
    ) +
    ggplot2::scale_y_continuous(
      expand = ggplot2::expansion(mult = c(0, 0.12))
    ) +
    ggplot2::labs(
      x = "SPI category", y = if (value == "percent") {
        "Frequency (%)"
      } else {
        "Number of months"
      },
      title = title,
      subtitle = subtitle
    ) +
    theme_urd(base_family = base_family) +
    ggplot2::theme(
      legend.position = "none",
      axis.text.x = ggplot2::element_text(lineheight = 0.85)
    )

  if (n_station > 1 && n_scale > 1) {
    p <- p + ggplot2::facet_grid(station ~ scale_label)
  } else if (n_station > 1) {
    p <- p + ggplot2::facet_wrap(~ station,
                                 ncol = min(2L, length(unique(dat$station))))
  } else if (n_scale > 1) {
    p <- p + ggplot2::facet_wrap(~ scale_label, ncol = 1)
  }
  p
}

plot_zone_comparison <- function(comp, ylab = "Annual mean SPI",
                                 title = "Urban vs surrounding",
                                 subtitle = NULL, h = 0) {
  if (!is.list(comp) || is.null(comp$wide)) {
    stop("`comp` must be the output of compare_zones().")
  }
  wide <- comp$wide
  zones <- setdiff(names(wide), c("year", "difference"))
  if (length(zones) != 2L) stop("Could not identify the two zones in `wide`.")

  long <- rbind(
    data.frame(year = wide$year, zone = zones[[1]], value = wide[[zones[[1]]]],
               stringsAsFactors = FALSE),
    data.frame(year = wide$year, zone = zones[[2]], value = wide[[zones[[2]]]],
               stringsAsFactors = FALSE)
  )
  long$zone <- factor(long$zone, levels = zones)

  p_value <- NA_real_
  method <- NA_character_
  n_pairs <- NA_integer_
  if (is.data.frame(comp$test) && nrow(comp$test)) {
    preferred <- grep("t-test", comp$test$method, value = TRUE)
    row <- if (length(preferred)) {
      comp$test[comp$test$method == preferred[[1]], , drop = FALSE][1, ]
    } else {
      comp$test[1, , drop = FALSE]
    }
    p_value <- row$p_value
    method <- row$method
    n_pairs <- row$n_pairs
  }
  if (is.null(subtitle)) {
    subtitle <- if (is.na(p_value)) {
      "Paired comparison over years"
    } else {
      sprintf("%s: n = %s, p %s", method, n_pairs,
              format.pval(p_value, digits = 3, eps = 0.001))
    }
  }

  base_family <- getOption("UrbanDroughtR.font", "sans")
  p <- ggplot2::ggplot(
    long,
    ggplot2::aes(x = .data$year, y = .data$value, colour = .data$zone)
  ) +
    ggplot2::geom_line(linewidth = 0.55, na.rm = TRUE) +
    ggplot2::geom_point(size = 1.2, na.rm = TRUE) +
    ggplot2::scale_colour_manual(
      values = stats::setNames(c("#d95f02", "#1b9e77"), zones),
      name = "Zone"
    ) +
    ggplot2::labs(
      x = "Year", y = ylab, title = title, subtitle = subtitle
    ) +
    theme_urd(base_family = base_family) +
    ggplot2::theme(legend.position = "bottom")

  if (!is.null(h)) {
    p <- p + ggplot2::geom_hline(yintercept = h, colour = "grey55",
                                 linewidth = 0.3)
  }
  p
}
