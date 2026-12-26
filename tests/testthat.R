library(testthat)

find_project_root <- function(start = getwd()) {
  path <- normalizePath(start, winslash = "/", mustWork = FALSE)
  repeat {
    if (file.exists(file.path(path, "UrbanDroughtR.Rproj"))) return(path)
    parent <- dirname(path)
    if (identical(parent, path)) stop("Could not find the UrbanDroughtR project root.")
    path <- parent
  }
}

project_root <- find_project_root()
setwd(project_root)
testthat::test_dir(
  file.path(project_root, "tests", "testthat"),
  reporter = "summary",
  stop_on_failure = TRUE
)
