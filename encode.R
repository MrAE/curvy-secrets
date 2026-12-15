#!/usr/bin/env Rscript
## encode.R -- the dealer: plaintext.txt -> n shares as banner PNGs + shares.txt
##
## Usage:
##   Rscript encode.R plaintext.txt [--k 3] [--n 5] [--enc crockford|hex|dec|all]
##                                [--theme dark|light|both] [--out banners]
##                                [--max-banner 96] [--sheet] [--font "OCR B"]
##                                [--insert] [--url https://...] [--insert-width 6]
##                                [--latex pdflatex|xelatex|none] [--insert-font "OCR B"]
##                                [--testing-insecure-seed N]
##
## Plaintexts up to --max-banner characters get their share printed on the banner.
## Longer plaintexts (up to 768 characters) get banners without the share; paste
## the share from shares.txt as text instead.
## --sheet also writes contact sheets (needs the 'png' package); see sheet.R.
## --insert also writes print-ready envelope inserts (front: banner, back: QR code to --url
## with ?id=<split ID>) into <out>/inserts/, typeset with pdflatex by default (R/insert_tex.R);
## --latex xelatex lets --insert-font name any installed font; --latex none draws them in R.
## Randomness comes from a cryptographic source (see R/shamir.R). --testing-insecure-seed makes
## output reproducible and is INSECURE: for tests and examples only.

here <- dirname(sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1]))
for (f in c("shamir.R", "encodings.R", "render.R", "sheet.R", "insert.R", "insert_tex.R")) source(file.path(here, "R", f))

args <- commandArgs(TRUE)
opt  <- list(k = "3", n = "5", enc = "crockford", theme = "both", out = "banners",
             `max-banner` = "96", `testing-insecure-seed` = NA, sheet = FALSE, font = "mono",
             insert = FALSE, url = "", `insert-width` = "6", latex = "pdflatex", `insert-font` = "")
pos  <- character(0); i <- 1
while (i <= length(args)) {
  if (startsWith(args[i], "--")) {
    key <- substring(args[i], 3)
    if (!key %in% names(opt)) stop("unknown option --", key)
    if (key %in% c("sheet", "insert")) { opt[[key]] <- TRUE; i <- i + 1; next }   # flags
    opt[[key]] <- args[i + 1]; i <- i + 2
  } else { pos <- c(pos, args[i]); i <- i + 1 }
}
if (length(pos) != 1) stop("usage: Rscript encode.R plaintext.txt [options]")

options(shamir.font = opt$font)       # font for the share digits (must be installed)
msg    <- sub("[\r\n]+$", "", paste(readLines(pos[1], warn = FALSE), collapse = "\n"))
k      <- as.integer(opt$k); n <- as.integer(opt$n)
encs   <- if (opt$enc == "all") ENCODINGS else match.arg(opt$enc, ENCODINGS)
themes <- if (opt$theme == "both") c("dark", "light") else match.arg(opt$theme, names(THEMES))
seed   <- if (is.na(opt$`testing-insecure-seed`)) NULL else as.integer(opt$`testing-insecure-seed`)
if (!is.null(seed)) {
  message("WARNING: --testing-insecure-seed gives reproducible, INSECURE shares. Use only for tests.")
} else invisible(csprng_source())                     # fail early if no secure source
L      <- nchar(msg, type = "bytes")
on_banner <- L <= as.integer(opt$`max-banner`)

shares <- shamir_split(msg, k, n, seed)
t      <- shares[[1]]$tier
stopifnot(identical(recover_plaintext(shares[seq_len(k)]), msg))   # self-check
dir.create(opt$out, showWarnings = FALSE, recursive = TRUE)
if (is.null(seed)) {
  # A real split: mark its folder for githooks/pre-commit, and warn if git could pick it up.
  writeLines(c(sprintf("real split #%s -- secret material, never commit this folder.", shares[[1]]$tag),
               "githooks/pre-commit refuses any file in a folder holding this marker."),
             file.path(opt$out, ".shamir-real"))
  git_exposed <- function(path) {                 # inside a git work tree and not ignored?
    if (!nzchar(Sys.which("git"))) return(FALSE)
    d <- if (dir.exists(path)) path else dirname(path)
    inside <- suppressWarnings(system2("git", c("-C", shQuote(d), "rev-parse", "--is-inside-work-tree"),
                                       stdout = TRUE, stderr = FALSE))
    if (!identical(inside, "true")) return(FALSE)
    ign <- suppressWarnings(system2("git", c("-C", shQuote(d), "check-ignore", "-q", shQuote(normalizePath(path))),
                                    stdout = FALSE, stderr = FALSE))
    ign != 0
  }
  for (pth in c(opt$out, pos[1])) if (git_exposed(pth))
    message("WARNING: ", pth, " is inside a git repository and not ignored. Real splits belong in ",
            "private/ (ignored) or outside the repo; githooks/pre-commit will refuse them.")
}

txt <- c(sprintf("# split #%s: (k, n) = (%d, %d), %d chars (tier %d). Any %d lines with different x reconstruct.",
                 shares[[1]]$tag, k, n, L, t, k),
         if (!is.null(seed)) "# TEST SPLIT (--testing-insecure-seed): reproducible and INSECURE. Do not use for real secrets.",
         "# columns: x  format  value")
for (s in shares) {
  for (e in encs) {
    txt <- c(txt, sprintf("%-2d  %-9s  %s", s$x, e, paste(format_share(s$y, e, t), collapse = " ")))
    if (on_banner) for (th in themes)
      render_banner(s, file.path(opt$out, sprintf("banner_x%02d_%s_%s.png", s$x, e, th)), e, th)
  }
  if (!on_banner) for (th in themes)                 # one banner per share: no digits on it
    render_banner(s, file.path(opt$out, sprintf("banner_x%02d_%s.png", s$x, th)), theme = th, show_share = FALSE)
}
for (th in themes)                                   # decorative: all curves, no shares
  render_combined(shares, file.path(opt$out, sprintf("banner_combined_%s.png", th)), th)
writeLines(txt, file.path(opt$out, "shares.txt"))
if (opt$sheet) invisible(make_sheets(opt$out))
if (opt$insert) {
  ienc <- if (opt$enc == "all") "dec" else encs[1]
  idir <- file.path(opt$out, "inserts"); iw <- as.numeric(opt$`insert-width`)
  sz <- if (opt$latex == "none") make_inserts(shares, idir, enc = ienc, url = opt$url, width_in = iw, k = k)
        else make_inserts_tex(shares, idir, enc = ienc, url = opt$url, width_in = iw, k = k,
                              engine = match.arg(opt$latex, c("pdflatex", "xelatex")),
                              mono_font = if (nzchar(opt$`insert-font`)) opt$`insert-font` else NULL)
  cat(sprintf("inserts (%s): %.2f x %.2f in trimmed (+%.3f in bleed each side)%s -> %s/inserts/\n",
              if (opt$latex == "none") "drawn in R" else paste(opt$latex, "+ proofread"),
              sz[["w"]], sz[["h"]], BLEED,
              if (nzchar(opt$url)) "" else ", QR placeholder (no --url)", opt$out))
}
cat(sprintf("split #%s: %d chars, tier %d, %d banners, %s -> %s/\n", shares[[1]]$tag, L, t, n,
            if (on_banner) "share printed on banners" else "share NOT on banners: paste it from shares.txt",
            opt$out))
