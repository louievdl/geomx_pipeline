#!/usr/bin/env Rscript

# Export the complete differential-expression tables saved by the GeoMx DCC
# analysis. The pipeline workspace contains these tables in the named list
# `xlsx_tt`; this utility normalises worksheet names and writes one XLSX sheet
# per contrast without changing the saved workspace.

usage <- function(status = 64L) {
  cat(
    "Usage:\n",
    "  Rscript post_hoc_export_dge_tables.R ANALYSIS_RDA OUTPUT_XLSX\n\n",
    "Example:\n",
    "  Rscript post_hoc_export_dge_tables.R results/tmp.rda results/dge_tables.xlsx\n",
    file = if (status == 0L) stdout() else stderr(),
    sep = ""
  )
  quit(save = "no", status = status)
}

arguments <- commandArgs(trailingOnly = TRUE)
if (length(arguments) == 1L && arguments[[1]] %in% c("-h", "--help")) usage(0L)
if (length(arguments) != 2L) usage()

analysis_rda <- normalizePath(arguments[[1]], winslash = "/", mustWork = TRUE)
output_xlsx <- arguments[[2]]
if (!grepl("\\.xlsx$", output_xlsx, ignore.case = TRUE)) {
  stop("OUTPUT_XLSX must end in .xlsx: ", output_xlsx, call. = FALSE)
}
output_xlsx <- normalizePath(
  file.path(dirname(output_xlsx), basename(output_xlsx)),
  winslash = "/",
  mustWork = FALSE
)
dir.create(dirname(output_xlsx), recursive = TRUE, showWarnings = FALSE)

if (!requireNamespace("openxlsx", quietly = TRUE)) {
  stop("The openxlsx package is required to export the workbook.", call. = FALSE)
}

workspace <- new.env(parent = emptyenv())
loaded_objects <- load(analysis_rda, envir = workspace)
if (!"xlsx_tt" %in% loaded_objects || !exists("xlsx_tt", envir = workspace, inherits = FALSE)) {
  stop("The analysis workspace does not contain an object named xlsx_tt: ", analysis_rda, call. = FALSE)
}

xlsx_tt <- get("xlsx_tt", envir = workspace, inherits = FALSE)
if (!is.list(xlsx_tt) || !length(xlsx_tt)) {
  stop("xlsx_tt must be a non-empty list of differential-expression tables.", call. = FALSE)
}
if (is.null(names(xlsx_tt)) || anyNA(names(xlsx_tt)) || any(!nzchar(names(xlsx_tt)))) {
  stop("Every element of xlsx_tt must have a non-empty name.", call. = FALSE)
}

normalise_sheet_name <- function(name) {
  name <- sub("_gene_table$", "", name)
  name <- gsub(":", "", name, fixed = TRUE)
  name <- gsub("[\\[\\]*?/\\\\:]", "_", name)
  name <- trimws(name)
  if (!nzchar(name)) name <- "contrast"
  substr(name, 1L, 31L)
}

make_unique_sheet_names <- function(names_in) {
  cleaned <- vapply(names_in, normalise_sheet_name, character(1))
  output <- character(length(cleaned))
  used <- character()

  for (index in seq_along(cleaned)) {
    root <- cleaned[[index]]
    candidate <- root
    suffix_index <- 1L
    while (tolower(candidate) %in% tolower(used)) {
      suffix_index <- suffix_index + 1L
      suffix <- paste0("_", suffix_index)
      candidate <- paste0(substr(root, 1L, 31L - nchar(suffix)), suffix)
    }
    output[[index]] <- candidate
    used <- c(used, candidate)
  }
  output
}

invalid_tables <- which(!vapply(xlsx_tt, function(x) is.data.frame(x) || is.matrix(x), logical(1)))
if (length(invalid_tables)) {
  stop(
    "xlsx_tt contains non-tabular entries at position(s): ",
    paste(invalid_tables, collapse = ", "),
    call. = FALSE
  )
}
xlsx_tt <- lapply(xlsx_tt, as.data.frame, check.names = FALSE)
names(xlsx_tt) <- make_unique_sheet_names(names(xlsx_tt))

openxlsx::write.xlsx(
  xlsx_tt,
  file = output_xlsx,
  rowNames = FALSE,
  overwrite = TRUE
)

if (!file.exists(output_xlsx) || file.info(output_xlsx)$size <= 0) {
  stop("Workbook export did not create a non-empty file: ", output_xlsx, call. = FALSE)
}

cat(
  "Exported ", length(xlsx_tt),
  " differential-expression table(s) to ", output_xlsx, "\n",
  sep = ""
)
