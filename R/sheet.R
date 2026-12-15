## sheet.R -- stack a split's banners into one contact sheet, for previewing a set.
## Needs the 'png' package (install.packages("png")); nothing else does.

SHEET_GAP <- c(dark = "#2a2d38", light = "#d8d5cc")       # strip between banners

stack_pngs <- function(files, out, gap_col = "#777777", gap = 40) {
  if (!requireNamespace("png", quietly = TRUE))
    stop("making sheets needs the 'png' package: install.packages(\"png\")", call. = FALSE)
  ims <- lapply(files, png::readPNG)
  w <- unique(vapply(ims, ncol, 0L)); if (length(w) != 1) stop("banners differ in width", call. = FALSE)
  hs <- vapply(ims, nrow, 0L); H <- sum(hs) + gap * (length(hs) - 1)
  png(out, width = w, height = H, bg = gap_col, type = "cairo"); on.exit(dev.off())
  par(mar = c(0, 0, 0, 0)); plot.new()
  plot.window(c(0, w), c(0, H), xaxs = "i", yaxs = "i")
  y <- H
  for (i in seq_along(ims)) {
    y <- y - hs[i]; rasterImage(ims[[i]], 0, y, w, y + hs[i], interpolate = FALSE); y <- y - gap
  }
  invisible(out)
}

## Find the banners in `dir` and write one sheet per (share format, theme) present:
##   sheet_<enc>_<theme>.png  (shares on the banners), or
##   sheet_<theme>.png        (shares not on the banners).
## Banners are stacked in x order; the combined banner, if present, goes last.
make_sheets <- function(dir, encs = NULL, themes = NULL) {
  f  <- list.files(dir, pattern = "^banner_x[0-9]+_.*\\.png$")
  m  <- regmatches(f, regexec("^banner_x([0-9]+)_(?:([a-z]+)_)?(dark|light)\\.png$", f, perl = TRUE))
  df <- do.call(rbind, lapply(m[lengths(m) > 0], function(v)
          data.frame(file = v[1], x = as.integer(v[2]), enc = v[3], theme = v[4])))
  if (is.null(df)) stop("no banner_x*.png files in ", dir, call. = FALSE)
  if (!is.null(encs))   df <- df[df$enc %in% c(encs, ""), ]
  if (!is.null(themes)) df <- df[df$theme %in% themes, ]
  if (!nrow(df)) stop("no banners in ", dir, " match that share format/theme", call. = FALSE)
  out <- character(0)
  for (key in unique(paste(df$enc, df$theme))) {
    sub <- df[paste(df$enc, df$theme) == key, ]; sub <- sub[order(sub$x), ]
    th  <- sub$theme[1]; enc <- sub$enc[1]
    files <- file.path(dir, sub$file)
    comb  <- file.path(dir, sprintf("banner_combined_%s.png", th))
    if (file.exists(comb)) files <- c(files, comb)
    name <- if (nzchar(enc)) sprintf("sheet_%s_%s.png", enc, th) else sprintf("sheet_%s.png", th)
    out  <- c(out, stack_pngs(files, file.path(dir, name), SHEET_GAP[[th]]))
  }
  out
}
