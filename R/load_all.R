# Source all toolkit functions and attach the two core packages.
if (!requireNamespace("dplyr", quietly = TRUE)) {
  stop("Package 'dplyr' is required. install.packages('dplyr')")
}
if (!requireNamespace("ggplot2", quietly = TRUE)) {
  stop("Package 'ggplot2' is required. install.packages('ggplot2')")
}
suppressPackageStartupMessages({
  library(dplyr)
  library(ggplot2)
})

.urd_self <- NULL
for (.urd_frame in rev(sys.frames())) {
  if (!is.null(.urd_frame$ofile)) {
    .urd_self <- .urd_frame$ofile
    break
  }
}

.urd_root <- if (!is.null(.urd_self)) {
  normalizePath(dirname(dirname(.urd_self)), winslash = "/", mustWork = FALSE)
} else {
  normalizePath(getwd(), winslash = "/", mustWork = FALSE)
}
repeat {
  if (file.exists(file.path(.urd_root, "R", "utils.R"))) break
  parent <- dirname(.urd_root)
  if (identical(parent, .urd_root)) {
    stop("Could not find the UrbanDroughtR project root from ", getwd(),
         ". Run this script from the project root.")
  }
  .urd_root <- parent
}

.urd_files <- c(
  "utils.R", "read_data.R", "clean_data.R", "city_mask.R",
  "calc_spi.R", "drought_stats.R", "trend_test.R", "compare_zones.R",
  "plot_ts.R", "plot_map.R"
)
for (.urd_file in .urd_files) {
  source(file.path(.urd_root, "R", .urd_file), encoding = "UTF-8")
}
rm(.urd_file, .urd_files, .urd_root, .urd_self, .urd_frame)
