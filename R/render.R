## render.R -- one share -> one banner PNG.
##
## Width 1800 px (display at 600). Height grows with the number of digit lines:
##   600 px for 2 lines, +56 px per extra line; 544 px when the share is left off.
## Layout, top to bottom: framed curve | Fibonacci axis (this share's x lit up) |
## digit lines, with the share-format name and split ID in a small dim column aligned
## to the left edge of the frame.

THEMES <- list(
  dark  = list(bg = "#14161f", ink = "#e9e4d8", dim = "#8f8a80", frame = "#3a3d48", glow = TRUE,
               acc = c("#ffa64d", "#4de3d9", "#ff5c9a", "#b6f25c", "#a98cff", "#ffd84d")),
  light = list(bg = "#fbfaf6", ink = "#1d1d1f", dim = "#8a867c", frame = "#1d1d1f", glow = FALSE,
               acc = c("#e0700f", "#0f9e96", "#d6246a", "#5f9e12", "#6a4ee0", "#b58900")))
## Axis helpers. Shares carry their set's axis range (13, 21 or 34; older shares: 13).
axis_of    <- function(share) if (is.null(share$axis)) 13 else share$axis
axis_ticks <- function(A) c(0, FIB_ALL[FIB_ALL <= A])           # the Fibonacci ticks shown
axis_x     <- function(f, A) 110 + f * (1690 - 110) / A          # axis value -> px
curve_x    <- function(s) 110 + s * (1690 - 110) / 13            # curve parameter -> px

## Accent colour for a share: the original six for sets of up to 6 on the 0-13 axis;
## for larger sets, hues around the colour wheel in order of x.
accent_for <- function(x, A, theme) {
  th <- THEMES[[theme]]
  if (A == 13 && x %in% FIB_X) return(th$acc[match(x, FIB_X)])
  h <- 20 + 320 * (x - 1) / max(1, A - 1)
  if (theme == "dark") hcl(h, c = 70, l = 78) else hcl(h, c = 85, l = 48)
}
FRAME_L <- 60; FRAME_R <- 1740; DIGITS_X <- 290; ROW_H <- 56; CEX_DIGITS <- 1.3
Q30 <- 1073741789                                   # largest prime below 2^30

## Curve parameters u_1..u_23 in [0,1): y cut into 23 chunks of c = ceil((7t+1)/23)
## bits, low end first, so every bit of y feeds the curve. Tier 48: c = 15 and
## u_j = chunk / 2^15. Wider chunks are reduced mod the prime Q30, so a change to a
## chunk goes unseen only if it is a multiple of Q30 (probability ~1e-9).
curve_params <- function(y, t = 48L, m = 23) {
  c <- ceiling(bits_for(t) / m); B <- as.bigz(2)^c
  vapply(seq_len(m), function(j) {
    ch <- (y %/% B^(j - 1)) %% B
    if (c <= 30) as.numeric(ch) / 2^c else as.numeric(ch %% Q30) / Q30
  }, 0)
}

curve_from_y <- function(y, t = 48L, npts = 2500) {
  u <- curve_params(y, t); tt <- seq(0, 13, length.out = npts)
  A <- 0.35 + 0.4 * u[1]; tau_h <- 1 + 2 * u[2]; lambda <- 0.9 + 0.6 * u[3]
  h <- tt + A * exp(-tt / tau_h) * sin(2 * pi * tt / lambda)
  v <- 0
  for (j in 1:5) {
    a <- 0.4 + u[3 + j]; tau <- 2 + 4 * u[8 + j]
    w <- 0.8 + 2.5 * u[13 + j]; phi <- 2 * pi * u[18 + j]
    v <- v + a / j * exp(-tt / tau) * sin(w * tt + phi)
  }
  list(h = pmin(pmax(h, -0.2), 13.2), v = v / max(abs(v)))
}

## Split groups (5 data + 1 check character) into the fewest balanced lines that fit the width.
## Font for the share digits: options(shamir.font = "...") to change; default "mono".
share_font <- function() getOption("shamir.font", "mono")

## Width of "00000 " at CEX_DIGITS in a given font, measured once on the same kind of device.
group_width <- local({
  cache <- list()
  function(font = share_font(), cex = CEX_DIGITS) {
    key <- paste(font, cex)
    if (is.null(cache[[key]])) {
      f <- tempfile(fileext = ".png"); png(f, width = 1800, height = 600, res = 150, type = "cairo")
      par(mar = c(0, 0, 0, 0)); plot.new()
      plot.window(c(0, 1800), c(0, 600), xaxs = "i", yaxs = "i")
      cache[[key]] <<- strwidth("000000 ", family = font, cex = cex)   # 5 data + 1 check
      dev.off(); unlink(f)
    }
    cache[[key]]
  }
})
digit_lines <- function(g, cex = CEX_DIGITS) {
  gw <- group_width(cex = cex)
  gmax <- floor((FRAME_R - DIGITS_X + gw / 7) / gw)              # last group has no space
  nl <- ceiling(length(g) / gmax); per <- ceiling(length(g) / nl)
  split(g, ceiling(seq_along(g) / per))
}

## scale > 1 enlarges the digit text and row spacing (used for print inserts).
render_banner <- function(share, file, enc = "crockford", theme = "dark",
                          show_share = TRUE, col_i = NULL, scale = 1) {
  cexd <- CEX_DIGITS * scale; rowh <- ROW_H * scale
  th  <- THEMES[[theme]]
  A   <- axis_of(share)
  acc <- if (is.null(col_i)) accent_for(share$x, A, theme) else th$acc[col_i]
  t   <- if (is.null(share$tier)) 48L else share$tier
  rows <- if (show_share) digit_lines(format_share(share$y, enc, t), cexd) else list()
  nr  <- if (show_share) max(2, length(rows)) else 1
  off <- (nr - 2) * rowh + (scale - 1) * 2 * ROW_H; H <- 600 + off

  png(file, width = 1800, height = H, res = 150, bg = th$bg, type = "cairo"); on.exit(dev.off())
  par(mar = c(0, 0, 0, 0)); plot.new()
  plot.window(c(0, 1800), c(0, H), xaxs = "i", yaxs = "i")

  # curve
  rect(FRAME_L, 285 + off, FRAME_R, 575 + off, border = th$frame, lwd = 2)
  cv <- curve_from_y(share$y, t); px <- curve_x(cv$h); py <- 430 + off + 115 * cv$v
  if (th$glow) for (w in c(16, 9, 5)) lines(px, py, col = adjustcolor(acc, 0.07 + 0.05 * (w < 10)), lwd = w)
  lines(px, py, col = acc, lwd = 3)

  # axis: Fibonacci ticks; x is the lit tick (labelled even if it isn't a Fibonacci number)
  for (f in sort(unique(c(axis_ticks(A), share$x)))) {
    on <- f == share$x
    segments(axis_x(f, A), 285 + off, axis_x(f, A), 255 + off, col = if (on) acc else th$frame, lwd = if (on) 4 else 2)
    room <- (strwidth(as.character(share$x), cex = 1.6, font = 2) +
             strwidth(as.character(f), cex = 1.6)) / 2 + 8
    near_lit <- !on && abs(axis_x(f, A) - axis_x(share$x, A)) < room     # the lit label wins
    if (on || (f %in% axis_ticks(A) && !near_lit))
      text(axis_x(f, A), 222 + off, f, col = if (on) acc else th$ink, cex = 1.6, font = if (on) 2 else 1)
  }

  # label column (aligned to the frame) and digits; bottom row always at y = 76
  row_y <- function(r) 76 + (nr - r) * rowh
  tag <- paste0("#", share$tag)
  if (show_share) {
    text(FRAME_L, row_y(1), LABEL[[enc]], family = "mono", col = th$dim, cex = 1.15, adj = 0)
    text(FRAME_L, row_y(2), tag,          family = "mono", col = th$dim, cex = 1.15, adj = 0)
    for (r in seq_along(rows))
      text(DIGITS_X, row_y(r), paste(rows[[r]], collapse = " "),
           family = share_font(), col = th$ink, cex = cexd, adj = 0)
  } else {
    text(FRAME_L, row_y(1), tag, family = "mono", col = th$dim, cex = 1.15, adj = 0)
  }
}

## Combined banner (decorative): every share's curve overlaid in its own colour,
## each share's x tick lit in the same colour, and the split ID. No digits are
## printed, but every curve is determined by its y_i: treat it as equivalent to
## the plaintext.
render_combined <- function(shares, file, theme = "dark") {
  th  <- THEMES[[theme]]
  off <- -ROW_H; H <- 600 + off                      # one text row: the tag
  png(file, width = 1800, height = H, res = 150, bg = th$bg, type = "cairo"); on.exit(dev.off())
  par(mar = c(0, 0, 0, 0)); plot.new()
  plot.window(c(0, 1800), c(0, H), xaxs = "i", yaxs = "i")
  A <- axis_of(shares[[1]]); xs <- sapply(shares, `[[`, "x")

  rect(FRAME_L, 285 + off, FRAME_R, 575 + off, border = th$frame, lwd = 2)
  cols <- vapply(xs, accent_for, "", A = A, theme = theme)
  many <- length(shares) > 8                                # thinner lines for big sets
  cvs  <- lapply(shares, function(s) {
    cv <- curve_from_y(s$y, if (is.null(s$tier)) 48L else s$tier)
    list(px = curve_x(cv$h), py = 430 + off + 115 * cv$v) })
  if (th$glow) for (i in seq_along(cvs)) for (w in c(16, 9, 5))   # all glows first,
    lines(cvs[[i]]$px, cvs[[i]]$py, col = adjustcolor(cols[i], (0.06 + 0.04 * (w < 10)) / (1 + many)), lwd = w)
  for (i in seq_along(cvs))                                         # then the lines
    lines(cvs[[i]]$px, cvs[[i]]$py, col = adjustcolor(cols[i], if (many) 0.8 else 0.9), lwd = if (many) 1.8 else 2.6)

  # every share's tick lit in its colour; labels on the Fibonacci ticks only (room)
  for (f in sort(unique(c(axis_ticks(A), xs)))) {
    i <- match(f, xs); on <- !is.na(i)
    segments(axis_x(f, A), 285 + off, axis_x(f, A), 255 + off, col = if (on) cols[i] else th$frame, lwd = if (on) 4 else 2)
    if (f %in% axis_ticks(A))
      text(axis_x(f, A), 222 + off, f, col = if (on) cols[i] else th$ink, cex = 1.6, font = if (on) 2 else 1)
  }
  text(FRAME_L, 76, paste0("#", shares[[1]]$tag), family = "mono", col = th$dim, cex = 1.15, adj = 0)
}
