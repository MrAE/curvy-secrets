#!/usr/bin/env Rscript
## decode.R -- reconstruction: shares file -> secret y0 -> plaintext
##
## Usage:  Rscript decode.R shares.txt
##
## One share per line:  x  format  value      (e.g.  2  hex  0001A 9F3C0 ...)
## Lines starting with '#' are ignored.  Spacing, dashes and case in the value
## do not matter.  Share formats may be mixed.  Give at least k lines with different x.

here <- dirname(sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1]))
for (f in c("shamir.R", "encodings.R")) source(file.path(here, "R", f))

args <- commandArgs(TRUE)
if (length(args) != 1) stop("usage: Rscript decode.R shares.txt", call. = FALSE)
L <- trimws(readLines(args[1], warn = FALSE, encoding = "UTF-8"))
L <- L[nzchar(L) & !startsWith(L, "#")]

## A share starts with "x format ..."; lines that don't start that way continue the
## previous share (values wrapped across lines by an email client).
start <- grepl("^[0-9]+\\s+(crockford|hex|dec)(\\s|$)", L, ignore.case = TRUE)
if (length(L) && !start[1])
  stop(sprintf("cannot read line (want: x format value): %s", L[1]), call. = FALSE)
L <- vapply(split(L, cumsum(start)), paste, "", collapse = " ")

shares <- lapply(L, function(l) {
  tok <- strsplit(l, "\\s+")[[1]]
  if (length(tok) < 3 || !grepl("^[0-9]+$", tok[1]))
    stop(sprintf("cannot read line (want: x format value): %s", l), call. = FALSE)
  enc <- tolower(tok[2]); v <- paste(tok[-(1:2)], collapse = " ")   # keep the groups
  rs <- tryCatch(read_share(v, enc), error = function(e)
    stop(sprintf("share x = %s: %s", tok[1], conditionMessage(e)), call. = FALSE))
  y <- rs$y
  ## if the printed width is a tier's width, the value must lie below that tier's prime
  wt <- tier_from_width(enc, rs$width)
  if (!is.na(wt) && y >= prime_for(wt))
    stop(sprintf("value for x = %s is too large to be a share (typo in the leading digits?)", tok[1]), call. = FALSE)
  list(x = as.integer(tok[1]), y = y, wt = wt)
})
## the same share may appear in several formats: keep one per x, but check they agree
xs <- sapply(shares, `[[`, "x")
for (x in unique(xs[duplicated(xs)]))
  if (length(unique(sapply(shares[xs == x], function(s) as.character(s$y)))) > 1)
    stop(sprintf("conflicting values for x = %d (typo?)", x), call. = FALSE)
shares <- shares[!duplicated(xs)]

wts <- unique(na.omit(sapply(shares, `[[`, "wt")))
if (length(wts) > 1) stop("shares have different lengths: they come from different splits", call. = FALSE)
t   <- max(c(wts, infer_tier(shares)))
msg <- recover_plaintext(shares, t)
if (is.na(msg)) {
  message(sprintf("No readable plaintext from %d share(s): too few, a typo, or shares from different splits.",
                  length(shares)))
  quit(status = 1)
}
cat(msg, "\n", sep = "")
