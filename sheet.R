#!/usr/bin/env Rscript
## sheet.R -- contact sheets from a folder of banners made by encode.R
##
## Usage:  Rscript sheet.R banners [--enc crockford|hex|dec|all]   (share format) [--theme dark|light|both]
##
## Writes sheet_<enc>_<theme>.png (or sheet_<theme>.png when the shares are not on
## the banners) into the same folder: the banners in x order, combined banner last.
## Needs the 'png' package.

here <- dirname(sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1]))
source(file.path(here, "R", "sheet.R"))

args <- commandArgs(TRUE)
opt  <- list(enc = "all", theme = "both"); pos <- character(0); i <- 1
while (i <= length(args)) {
  if (startsWith(args[i], "--")) {
    key <- substring(args[i], 3)
    if (!key %in% names(opt)) stop("unknown option --", key, call. = FALSE)
    opt[[key]] <- args[i + 1]; i <- i + 2
  } else { pos <- c(pos, args[i]); i <- i + 1 }
}
if (length(pos) != 1) stop("usage: Rscript sheet.R banners [--enc ...] [--theme ...]", call. = FALSE)

encs   <- if (opt$enc == "all") NULL else opt$enc
themes <- if (opt$theme == "both") NULL else opt$theme
out <- make_sheets(pos[1], encs, themes)
cat(sprintf("wrote %d sheet(s): %s\n", length(out), paste(basename(out), collapse = ", ")))
