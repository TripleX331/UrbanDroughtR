# City boundary, extent and urban/surrounding masks --------------------------

get_city_boundary <- function(city) {
  if (is.null(city)) stop("`city` must be a list with a boundary or radius.")
  b <- city$boundary
  if (is.null(b) && !is.null(city$boundary_file)) {
    b <- read_city_boundary(city$boundary_file)
  }
  if (is.character(b) && length(b) == 1L) b <- read_city_boundary(b)
  if (is.null(b)) return(NULL)
  if (!is.data.frame(b)) stop("`city$boundary` must be a data.frame or file path.")
  b <- standardise_columns(as.data.frame(b))
  if (!all(c("lon", "lat") %in% names(b))) {
    stop("City boundary must contain lon and lat columns.")
  }
  b <- b[!is.na(b$lon) & !is.na(b$lat), c("lon", "lat"), drop = FALSE]
  if (nrow(b) < 3) stop("City boundary needs at least three vertices.")
  rownames(b) <- NULL
  b
}

get_city_bbox <- function(city) {
  if (!is.null(city$bbox)) {
    bb <- as.numeric(city$bbox)
    if (length(bb) != 4) {
      stop("`city$bbox` must be c(lon_min, lon_max, lat_min, lat_max).")
    }
    return(bb)
  }

  boundary <- get_city_boundary(city)
  radius <- city$study_radius_km %||% city$urban_radius_km

  if (!is.null(boundary) && is.null(radius)) {
    lon_r <- range(boundary$lon)
    lat_r <- range(boundary$lat)
    dx <- diff(lon_r) * 0.5
    dy <- diff(lat_r) * 0.5
    return(c(lon_r[1] - dx, lon_r[2] + dx, lat_r[1] - dy, lat_r[2] + dy))
  }

  if (!is.null(radius)) {
    if (is.null(city$lon) || is.null(city$lat)) {
      stop("`city$lon` and `city$lat` are needed to derive a study radius extent.")
    }
    dlat <- radius / 111.32
    dlon <- radius / (111.32 * cos(city$lat * pi / 180))
    return(c(city$lon - dlon, city$lon + dlon,
             city$lat - dlat, city$lat + dlat))
  }

  stop("Could not determine a study extent. Supply city$bbox, city$boundary or ",
       "city$study_radius_km with city$lon/city$lat.")
}

# Classify points using a polygon when available, otherwise a radius around the
# city centre. Adds distance_km, in_city and city_zone.
classify_city_points <- function(points, city) {
  if (!all(c("lon", "lat") %in% names(points))) {
    stop("Points must include lon and lat.")
  }
  if (!is.null(city$lon) && !is.null(city$lat)) {
    distance <- haversine_km(points$lon, points$lat, city$lon, city$lat)
  } else {
    distance <- rep(NA_real_, nrow(points))
  }

  boundary <- get_city_boundary(city)
  if (!is.null(boundary)) {
    in_city <- point_in_polygon(points$lon, points$lat, boundary)
  } else if (!is.null(city$urban_radius_km)) {
    in_city <- distance <= city$urban_radius_km
  } else {
    stop("Supply a city boundary or city$urban_radius_km.")
  }
  in_city[is.na(in_city)] <- FALSE

  points$distance_km <- distance
  points$in_city <- in_city
  points$city_zone <- ifelse(in_city, "urban", "surrounding")
  points
}

# Add city classification to a station or grid long table. One station is
# assumed to correspond to one location.
add_city_zone <- function(data, city) {
  if (!all(c("station", "lon", "lat") %in% names(data))) {
    stop("`data` must contain station, lon and lat columns.")
  }
  cells <- unique(data[, c("station", "lon", "lat"), drop = FALSE])
  if (anyDuplicated(cells$station)) {
    stop("A station has more than one coordinate pair; cannot assign one zone.")
  }
  cells <- classify_city_points(cells, city)
  idx <- match(data$station, cells$station)
  data$distance_km <- cells$distance_km[idx]
  data$in_city <- cells$in_city[idx]
  data$city_zone <- cells$city_zone[idx]
  data
}

crop_city_extent <- function(data, city, bbox = NULL) {
  if (!all(c("lon", "lat") %in% names(data))) {
    stop("`data` must contain lon and lat columns.")
  }
  bb <- bbox %||% get_city_bbox(city)
  keep <- data$lon >= min(bb[c(1, 2)]) & data$lon <= max(bb[c(1, 2)]) &
    data$lat >= min(bb[c(3, 4)]) & data$lat <= max(bb[c(3, 4)])
  data[keep, , drop = FALSE]
}

mask_city_grid <- function(grid, city, crop = TRUE) {
  if (isTRUE(crop)) grid <- crop_city_extent(grid, city)
  add_city_zone(grid, city)
}
