## insert_tex.R -- print-ready envelope inserts typeset with LaTeX (pdflatex or xelatex).
##
## R computes the share, the curve's points, the axis and the line breaks, and writes a
## TikZ document; LaTeX typesets it: vector curve, embedded fonts, and the QR code from the
## 'qrcode' package (no other QR software needed). Two pages per insert, front (banner) and
## back (QR + instructions), at the trimmed size plus BLEED on every side.
##
## Fonts. pdflatex: Inconsolata (package zi4) if installed, else Bera Mono, else Latin
## Modern Mono; sans-serif Helvetica (helvet). xelatex: any installed font by name
## (mono_font), e.g. "OCR B" or "DejaVu Sans Mono"; sans-serif stays Latin Modern Sans.
##
## Output: <dir>/insert_xNN.pdf, <dir>/all_inserts.pdf, and the .tex sources in <dir>/tex/.

BLEED  <- 0.125            # inches, each side
MARGIN <- 0.15             # inches of paper inside the trim
DIGIT_PT <- 10             # digit size on paper, points
ROW_IN   <- 0.19           # line spacing of the digit rows, inches

tex_escape <- function(s) {
  s <- gsub("\\\\", "\\\\textbackslash{}", s)
  s <- gsub("([#$%&_{}])", "\\\\\\1", s, perl = TRUE)
  s <- gsub("~", "\\\\textasciitilde{}", s, fixed = TRUE)
  gsub("\\^", "\\\\textasciicircum{}", s)
}
qr_escape <- function(s) gsub("([\\\\#$%&_{}~^])", "\\\\\\1", s, perl = TRUE)   # qrcode package
hexcol <- function(col) toupper(substr(col2hex(col), 2, 7))
col2hex <- function(col) { v <- col2rgb(col); sprintf("#%02X%02X%02X", v[1], v[2], v[3]) }
num <- function(v) formatC(v, format = "f", digits = 4)

## Group lines for a trimmed width: assumes a worst-case monospace advance of 0.6 em,
## so the layout holds for any of the fonts above.
tex_digit_lines <- function(groups, avail_in) {
  gw <- 7 * 0.6 * DIGIT_PT / 72                    # "000000 " in inches
  gmax <- max(1, floor((avail_in + 0.6 * DIGIT_PT / 72) / gw))
  nl <- ceiling(length(groups) / gmax); per <- ceiling(length(groups) / nl)
  split(groups, ceiling(seq_along(groups) / per))
}

## Geometry shared by front and back (inches; origin = bottom-left of the page incl. bleed).
insert_geometry <- function(nrows, width_in) {
  frame_h <- 0.95; axis_h <- 0.26; gap <- 0.12
  h <- MARGIN + frame_h + axis_h + gap + nrows * ROW_IN + MARGIN
  list(W = width_in, H = h, PW = width_in + 2 * BLEED, PH = h + 2 * BLEED,
       fx0 = BLEED + MARGIN, fx1 = BLEED + width_in - MARGIN,
       fy1 = BLEED + h - MARGIN, fy0 = BLEED + h - MARGIN - frame_h,
       rows_top = BLEED + MARGIN + (nrows - 0.5) * ROW_IN)
}

tex_front <- function(share, enc, g, rows, theme = "light") {
  th <- THEMES[[theme]]; A <- axis_of(share); t <- if (is.null(share$tier)) 48L else share$tier
  acc <- accent_for(share$x, A, theme); fw <- g$fx1 - g$fx0; fh <- g$fy1 - g$fy0
  pad <- 50 / 1680 * fw                                  # same proportions as the banner
  ax <- function(f) g$fx0 + pad + f * (fw - 2 * pad) / A
  cx <- function(s) g$fx0 + pad + s * (fw - 2 * pad) / 13
  cv <- curve_from_y(share$y, t, npts = 900)
  cy <- g$fy0 + fh / 2 + (115 / 145) * (fh / 2) * cv$v
  pts <- paste(sprintf("(%s,%s)", num(cx(cv$h)), num(cy)), collapse = " ")
  # axis: Fibonacci ticks + the lit x; a Fibonacci label too close to the lit one is dropped
  lw <- function(f) nchar(as.character(f)) * 0.5 * 8 / 72      # label width at 8 pt sans
  ticks <- sort(unique(c(axis_ticks(A), share$x)))
  axis_tex <- vapply(ticks, function(f) {
    on <- f == share$x
    clash <- !on && abs(ax(f) - ax(share$x)) < (lw(f) + lw(share$x)) / 2 + 0.04
    lab <- if (on || (f %in% axis_ticks(A) && !clash))
      sprintf("\\node[%s, font=\\sffamily\\fontsize{8}{9}\\selectfont%s] at (%s,%s) {%d};",
              if (on) "acc" else "ink", if (on) "\\bfseries" else "", num(ax(f)), num(g$fy0 - 0.16), f) else ""
    sprintf("\\draw[%s, line width=%s] (%s,%s) -- (%s,%s); %s",
            if (on) "acc" else "frame", if (on) "1.4pt" else "0.6pt",
            num(ax(f)), num(g$fy0), num(ax(f)), num(g$fy0 - 0.07), lab)
  }, "")
  dx <- g$fx0 + 0.72
  row_tex <- vapply(seq_along(rows), function(r)
    sprintf("\\node[anchor=west, ink, font=\\ttfamily\\fontsize{%d}{%d}\\selectfont] at (%s,%s) {%s};",
            DIGIT_PT, DIGIT_PT + 2, num(dx - 0.05), num(g$rows_top - (r - 1) * ROW_IN),
            paste(rows[[r]], collapse = "\\ ")), "")
  c(sprintf("\\definecolor{acc}{HTML}{%s}", hexcol(acc)),
    "\\begin{tikzpicture}[x=1in, y=1in]",
    sprintf("\\fill[paper] (0,0) rectangle (%s,%s);", num(g$PW), num(g$PH)),
    sprintf("\\draw[frame, line width=0.6pt] (%s,%s) rectangle (%s,%s);", num(g$fx0), num(g$fy0), num(g$fx1), num(g$fy1)),
    sprintf("\\draw[acc, line width=1.2pt, line join=round, line cap=round] plot coordinates {%s};", pts),
    axis_tex,
    sprintf("\\node[anchor=west, dim, font=\\ttfamily\\fontsize{7}{8}\\selectfont] at (%s,%s) {%s};",
            num(g$fx0), num(g$rows_top), tex_escape(LABEL[[enc]])),
    sprintf("\\node[anchor=west, dim, font=\\ttfamily\\fontsize{7}{8}\\selectfont] at (%s,%s) {\\#%s};",
            num(g$fx0), num(g$rows_top - ROW_IN), share$tag),
    row_tex,
    "\\end{tikzpicture}")
}

tex_back <- function(share, g, url, n, k, theme = "light") {
  s <- min(g$H - 2 * MARGIN, 1.55); qx <- BLEED + MARGIN + 0.05; qy <- BLEED + (g$H - s) / 2
  qr <- if (!is.null(url) && nzchar(url)) {
    full <- sprintf("%s%sid=%s", url, if (grepl("\\?", url)) "&" else "?", share$tag)
    c(sprintf("\\fill[white] (%s,%s) rectangle ++(%s,%s);", num(qx), num(qy), num(s), num(s)),
      sprintf("\\node[anchor=south west, inner sep=0pt] at (%s,%s) {\\qrcode[height=%sin, level=M, nolink]{%s}};",
              num(qx + 0.08), num(qy + 0.08), num(s - 0.16), qr_escape(full)))
  } else c(sprintf("\\draw[dim, dashed, line width=0.6pt] (%s,%s) rectangle ++(%s,%s);", num(qx), num(qy), num(s), num(s)),
           sprintf("\\node[dim, align=center, font=\\ttfamily\\fontsize{7}{9}\\selectfont] at (%s,%s) {QR CODE\\\\add -{}-url};",
                   num(qx + s / 2), num(qy + s / 2)))
  where <- if (!is.null(url) && nzchar(url)) tex_escape(sub("^https?://", "", url)) else "[page address]"
  tx <- qx + s + 0.25; tw <- BLEED + g$W - MARGIN - tx
  body <- sprintf(paste0(
    "{\\fontsize{13}{16}\\selectfont\\bfseries A piece of a secret}\\\\[6pt]",
    "There are %d pieces in all. Any %d of them together reveal it.\\\\[3pt]",
    "Your piece is \\textbf{number %d}: the bright mark on the front.\\\\[3pt]",
    "Scan the code, or visit\\\\ \\textbf{%s}\\\\ and type in your piece.\\\\[5pt]",
    "{\\color{dim}Set \\#%s}"), n, k, share$x, where, share$tag)
  c("\\begin{tikzpicture}[x=1in, y=1in]",
    sprintf("\\fill[paper] (0,0) rectangle (%s,%s);", num(g$PW), num(g$PH)),
    qr,
    sprintf("\\node[anchor=west, ink, align=left, text width=%sin, font=\\sffamily\\fontsize{9.5}{12}\\selectfont] at (%s,%s) {%s};",
            num(tw), num(tx), num(qy + s / 2), body),
    "\\end{tikzpicture}")
}

tex_preamble <- function(g, engine, mono_font, theme = "light") {
  th <- THEMES[[theme]]
  fonts <- if (engine == "xelatex") c("\\usepackage{fontspec}",
      sprintf("\\setmonofont{%s}", if (is.null(mono_font)) "DejaVu Sans Mono" else mono_font))
    else c("\\usepackage[T1]{fontenc}",
      "\\IfFileExists{zi4.sty}{\\usepackage{zi4}}{\\IfFileExists{beramono.sty}{\\usepackage[scaled=0.92]{beramono}}{\\usepackage{lmodern}}}",
      "\\usepackage[scaled=0.95]{helvet}")
  c("\\documentclass{article}",
    sprintf("\\usepackage[paperwidth=%sin, paperheight=%sin, margin=0pt]{geometry}", num(g$PW), num(g$PH)),
    fonts, "\\usepackage{xcolor}", "\\usepackage{tikz}", "\\usepackage{qrcode}",
    sprintf("\\definecolor{paper}{HTML}{%s}", hexcol(th$bg)),
    sprintf("\\definecolor{ink}{HTML}{%s}", hexcol(th$ink)),
    sprintf("\\definecolor{dim}{HTML}{%s}", hexcol(th$dim)),
    sprintf("\\definecolor{frame}{HTML}{%s}", hexcol(th$frame)),
    "\\pagestyle{empty}\\setlength{\\parindent}{0pt}\\frenchspacing",
    "\\begin{document}")
}

run_latex <- function(tex_file, out_dir, engine) {
  if (!nzchar(Sys.which(engine))) stop(engine, " not found: install TeX Live / MacTeX", call. = FALSE)
  log <- suppressWarnings(system2(engine, c("-interaction=nonstopmode", "-halt-on-error",
                                            "-output-directory", shQuote(out_dir), shQuote(tex_file)),
                                  stdout = TRUE, stderr = TRUE))
  pdf <- file.path(out_dir, sub("\\.tex$", ".pdf", basename(tex_file)))
  if (!file.exists(pdf) || !is.null(attr(log, "status")))
    stop(engine, " failed on ", basename(tex_file), ":\n", paste(tail(grep("^!|Error|error", log, value = TRUE), 6), collapse = "\n"),
         call. = FALSE)
  unlink(file.path(out_dir, paste0(sub("\\.tex$", "", basename(tex_file)), c(".aux", ".log"))))
  pdf
}

## Proofread: pull the text back out of an insert PDF (needs pdftotext, from poppler) and check
## that the share's groups appear exactly as in shares.txt. Returns TRUE, FALSE, or NA if
## pdftotext isn't installed.
proofread_insert <- function(pdf, share, enc) {
  if (!nzchar(Sys.which("pdftotext"))) return(NA)
  txt <- suppressWarnings(system2("pdftotext", c("-f", "1", "-l", "1", "-raw", shQuote(pdf), "-"), stdout = TRUE))
  got <- regmatches(paste(txt, collapse = " "), gregexpr("[0-9A-Z]{6}", paste(txt, collapse = " ")))[[1]]
  want <- format_share(share$y, enc, if (is.null(share$tier)) 48L else share$tier)
  identical(tail(got, length(want)), want)
}

## Write and typeset every insert of a set. Returns the trimmed size (inches) invisibly.
make_inserts_tex <- function(shares, dir, enc = "dec", url = NULL, width_in = 6, k = NULL,
                             engine = "pdflatex", mono_font = NULL, theme = "light") {
  dir.create(file.path(dir, "tex"), showWarnings = FALSE, recursive = TRUE)
  n <- if (is.null(shares[[1]]$n)) length(shares) else shares[[1]]$n
  t <- if (is.null(shares[[1]]$tier)) 48L else shares[[1]]$tier
  if (is.null(k)) k <- 2
  avail <- (width_in - 2 * MARGIN) - 0.72
  rows_of <- function(s) tex_digit_lines(format_share(s$y, enc, t), avail)
  nrows <- max(vapply(shares, function(s) length(rows_of(s)), 0L))
  g <- insert_geometry(nrows, width_in)
  pages <- function(s) c(tex_front(s, enc, g, rows_of(s), theme), "\\newpage",
                         tex_back(s, g, url, n, k, theme))
  pre <- tex_preamble(g, engine, mono_font, theme)
  for (s in shares) {
    f <- file.path(dir, "tex", sprintf("insert_x%02d.tex", s$x))
    writeLines(c(pre, pages(s), "\\end{document}"), f)
    out <- file.path(dir, sprintf("insert_x%02d.pdf", s$x))
    file.copy(run_latex(f, file.path(dir, "tex"), engine), out, overwrite = TRUE)
    if (isFALSE(proofread_insert(out, s, enc)))
      stop("proofreading failed: the digits in ", basename(out), " don't match the share", call. = FALSE)
  }
  f <- file.path(dir, "tex", "all_inserts.tex")
  writeLines(c(pre, unlist(lapply(seq_along(shares), function(i)
    c(if (i > 1) "\\newpage", pages(shares[[i]])))), "\\end{document}"), f)
  file.copy(run_latex(f, file.path(dir, "tex"), engine), file.path(dir, "all_inserts.pdf"), overwrite = TRUE)
  unlink(list.files(file.path(dir, "tex"), pattern = "\\.pdf$", full.names = TRUE))
  invisible(c(w = g$W, h = g$H))
}
