## insert.R -- print-ready envelope inserts, one per share.
##
## Front: the share's banner (light theme prints best). Back: a QR code to the recipient
## page (with ?id=<split ID>) and three short lines saying what this is and what to do.
## Each insert is a 2-page PDF at its trimmed size plus BLEED on every side, as print
## services expect; all inserts of a set also go into one multi-page PDF.
## Needs the 'png' package; QR codes need the R package 'qrcode', or Python with 'segno'.

BLEED  <- 0.125      # inches, each side
MARGIN <- 0.15       # inches of paper around the banner inside the trim
PRINT_SCALE <- 1.45  # digit size on paper relative to the email banner

## QR code as a logical matrix (TRUE = dark module), error correction level M.
qr_matrix <- function(url) {
  if (requireNamespace("qrcode", quietly = TRUE)) {
    m <- as.matrix(qrcode::qr_code(url, ecl = "M"))
    return(matrix(as.logical(m), nrow(m)))
  }
  py <- Sys.which("python3")
  if (nzchar(py)) {
    f <- tempfile(fileext = ".py"); on.exit(unlink(f))
    writeLines(c("import sys, segno",
                 "q = segno.make(sys.argv[1], error='m', micro=False)",
                 "print('\\n'.join(''.join('1' if c else '0' for c in r) for r in q.matrix))"), f)
    rows <- suppressWarnings(system2(py, c(f, shQuote(url)), stdout = TRUE, stderr = FALSE))
    if (length(rows) && all(grepl("^[01]+$", rows)))
      return(do.call(rbind, lapply(strsplit(rows, ""), function(r) r == "1")))
  }
  stop("QR codes need the R package 'qrcode' (install.packages(\"qrcode\")) ",
       "or Python 3 with 'segno' (pip install segno)", call. = FALSE)
}

## Draw a QR code with its 4-module quiet zone in the box (x0, y0) with side s (inches).
draw_qr <- function(m, x0, y0, s, ink = "#1d1d1f", paper = "#ffffff") {
  q <- 4; n <- nrow(m); u <- s / (n + 2 * q)
  rect(x0, y0, x0 + s, y0 + s, col = paper, border = NA)
  idx <- which(m, arr.ind = TRUE)
  rect(x0 + (q + idx[, 2] - 1) * u, y0 + s - (q + idx[, 1]) * u,
       x0 + (q + idx[, 2]) * u,     y0 + s - (q + idx[, 1] - 1) * u, col = ink, border = NA)
}

## Page size (inches, trimmed) for a banner PNG of 1800 x h px at a given trimmed width.
insert_size <- function(banner_h_px, width_in) {
  bw <- width_in - 2 * MARGIN
  c(w = width_in, h = bw * banner_h_px / 1800 + 2 * MARGIN)
}

## Draw both pages of one insert onto the open PDF device (page size = trim + bleed).
draw_insert <- function(share, banner_png, size, url = NULL, n = NULL, k = NULL, theme = "light") {
  th <- THEMES[[theme]]; img <- png::readPNG(banner_png)
  W <- size[["w"]] + 2 * BLEED; H <- size[["h"]] + 2 * BLEED
  page <- function() {
    plot.new(); par(mar = c(0, 0, 0, 0))
    plot.window(c(0, W), c(0, H), xaxs = "i", yaxs = "i")
    rect(0, 0, W, H, col = th$bg, border = NA)                 # background runs into the bleed
  }
  # front: the banner
  page()
  bw <- size[["w"]] - 2 * MARGIN; bh <- bw * nrow(img) / ncol(img)
  rasterImage(img, BLEED + MARGIN, BLEED + MARGIN, BLEED + MARGIN + bw, BLEED + MARGIN + bh,
              interpolate = TRUE)
  # back: QR + instructions
  page()
  s  <- min(size[["h"]] - 2 * MARGIN, 1.6)                     # QR side, at most 1.6 in
  qx <- BLEED + MARGIN; qy <- BLEED + (size[["h"]] - s) / 2
  if (!is.null(url) && nzchar(url)) {
    draw_qr(qr_matrix(sprintf("%s%sid=%s", url, if (grepl("\\?", url)) "&" else "?", share$tag)),
            qx, qy, s, ink = "#1d1d1f", paper = "#ffffff")
  } else {                                                      # draft: placeholder, no code
    rect(qx, qy, qx + s, qy + s, border = th$dim, lty = 2, lwd = 1.2)
    text(qx + s / 2, qy + s / 2, "QR CODE\nadd --url", col = th$dim, cex = 0.7, family = "mono")
  }
  tx <- qx + s + 0.25; top <- BLEED + size[["h"]] - MARGIN - 0.12
  nk <- if (!is.null(n) && !is.null(k)) sprintf("There are %d pieces in all. Any %d of them together reveal it.", n, k) else
        "Enough pieces together reveal it."
  num <- sprintf("Your piece is number %d: the bright mark on the front.", share$x)
  where <- if (!is.null(url) && nzchar(url)) sub("^https?://", "", url) else "[page address]"
  lines <- list(list("A piece of a secret", 1.05, 2, th$ink),
                list(nk, 0.8, 1, th$ink),
                list(num, 0.8, 1, th$ink),
                list("Scan the code, or visit", 0.8, 1, th$ink),
                list(where, 0.8, 2, th$ink),
                list(paste0("and type in your piece.     Set #", share$tag), 0.8, 1, th$dim))
  yy <- top
  for (L in lines) {
    text(tx, yy, L[[1]], adj = c(0, 1), cex = L[[2]], font = L[[3]], col = L[[4]])
    yy <- yy - 0.19 * L[[2]] / 0.8 * (if (L[[2]] > 1) 1.25 else 1)
  }
}

## Write insert_xNN.pdf for each share and all_inserts.pdf into `dir`.
make_inserts <- function(shares, dir, enc = "dec", url = NULL, width_in = 6, k = NULL,
                         theme = "light") {
  if (!requireNamespace("png", quietly = TRUE))
    stop("print inserts need the 'png' package: install.packages(\"png\")", call. = FALSE)
  dir.create(dir, showWarnings = FALSE, recursive = TRUE)
  n <- if (is.null(shares[[1]]$n)) length(shares) else shares[[1]]$n   # size of the whole set
  tmp <- tempfile("banner"); dir.create(tmp)
  pngs <- vapply(shares, function(s) {                     # larger digits for paper (~10.5 pt)
    f <- file.path(tmp, sprintf("b%02d.png", s$x)); render_banner(s, f, enc, theme, scale = PRINT_SCALE); f }, "")
  size <- insert_size(nrow(png::readPNG(pngs[1])), width_in)
  W <- size[["w"]] + 2 * BLEED; H <- size[["h"]] + 2 * BLEED
  for (i in seq_along(shares)) {
    pdf(file.path(dir, sprintf("insert_x%02d.pdf", shares[[i]]$x)), width = W, height = H)
    draw_insert(shares[[i]], pngs[i], size, url, n, k, theme); dev.off()
  }
  pdf(file.path(dir, "all_inserts.pdf"), width = W, height = H)
  for (i in seq_along(shares)) draw_insert(shares[[i]], pngs[i], size, url, n, k, theme)
  dev.off()
  unlink(tmp, recursive = TRUE)
  invisible(size)
}
