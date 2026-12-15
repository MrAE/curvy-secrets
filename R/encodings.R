## encodings.R -- share formats: writing and parsing a share value y_i in three bases.
##
##   dec        base 10
##   hex        base 16
##   crockford  base 32, alphabet 0-9 A-Z minus I L O U
##
## Widths depend only on the tier (enough digits for 7t+1 bits, rounded up to a
## multiple of 5) and are zero-padded, so the printed length never leaks the size
## of y.  Tier 48: dec 105, hex 85, crockford 70.
## When parsing: separators (spaces, line breaks, dashes, dots, ...) are dropped; look-alike
## characters from other scripts are folded (see HOMOGLYPH_*); O, I, L (never digits in any
## format) are read as 0, 1, 1; any other character outside the alphabet is an error.

suppressMessages(library(gmp))

ENCODINGS <- c("crockford", "hex", "dec")
BASE      <- c(dec = 10, hex = 16, crockford = 32)
LABEL     <- c(dec = "dec", hex = "hex", crockford = "Crockford")   # as shown on banners

width_for <- function(enc, t) {
  w <- ceiling(bits_for(t) / log2(BASE[[enc]]))
  as.integer(5 * ceiling(w / 5))
}
## tier implied by a printed width, or NA if the width matches no tier
tier_from_width <- function(enc, w) {
  hit <- TIERS[vapply(TIERS, function(t) width_for(enc, t) == w, TRUE)]
  if (length(hit)) hit[1] else NA_integer_
}

B32H <- "0123456789abcdefghijklmnopqrstuv"   # gmp's native base-32 digits
CROC <- "0123456789ABCDEFGHJKMNPQRSTVWXYZ"   # Crockford digits, same order

pad0 <- function(s, w) {
  if (nchar(s) > w) stop("value too wide for encoding")
  paste0(strrep("0", w - nchar(s)), s)
}

## ---- printing ------------------------------------------------------------------
format_y <- function(y, enc = "crockford", t = 48L) {
  enc <- match.arg(enc, ENCODINGS)
  s <- switch(enc,
    dec       = as.character(y),
    hex       = toupper(as.character(y, b = 16)),
    crockford = chartr(B32H, CROC, as.character(y, b = 32)))
  pad0(s, width_for(enc, t))
}

group5 <- function(s) substring(s, seq(1, nchar(s), 5), pmin(seq(5, nchar(s) + 4, 5), nchar(s)))

## ---- parsing --------------------------------------------------------------------
## Look-alikes from other scripts and symbols, folded to the Latin letter or digit they
## imitate (mirrors HOMOGLYPH in web/index.html). Full-width forms are included so this
## works even without NFKC normalisation.
HOMOGLYPH_FROM <- paste0(
  "\u0410\u0430\u0391\u03b1", "\u0412\u0432\u0392\u03b2", "\u0421\u0441\u03f9\u03f2",
  "\u0415\u0435\u0401\u0451\u0395\u03b5", "\u041d\u043d\u0397",
  "\u0406\u0456\u0399\u03b9", "\u0408\u0458", "\u041a\u043a\u039a\u03ba",
  "\u041c\u043c\u039c", "\u039d\u03bd", "\u041e\u043e\u039f\u03bf\u03c3",
  "\u0420\u0440\u03a1\u03c1", "\u0405\u0455", "\u0422\u0442\u03a4\u03c4",
  "\u0425\u0445\u03a7\u03c7", "\u0423\u0443\u03a5", "\u0396",
  "\u00d8\u00f8\u2205\u2298\u00b0\u25cb\u25ef\u3007\u29b0", "|\u01c0",
  "\uff10\uff11\uff12\uff13\uff14\uff15\uff16\uff17\uff18\uff19")
HOMOGLYPH_TO <- paste0("AAAA", "BBBB", "CCCC", "EEEEEE", "HHH", "IIII", "JJ", "KKKK", "MMM", "NN",
                       "OOOOO", "PPPP", "SS", "TTTT", "XXXX", "YYY", "Z", "000000000", "11",
                       "0123456789")
SEPARATORS <- "[[:space:]\u200b-\u200d\u2060\ufeff\u2010-\u2015_.,:;'\"`\u2018\u2019\u201c\u201d/\\\\()\\[\\]{}-]"

## Clean a written value: drop separators only, fold look-alikes, read O/I/L as 0/1/1,
## and report (never drop) anything else outside the format's alphabet.
clean_y <- function(txt, enc = "crockford") {
  enc <- match.arg(tolower(enc), ENCODINGS)
  if (requireNamespace("stringi", quietly = TRUE)) txt <- stringi::stri_trans_nfkc(txt)
  s <- gsub(SEPARATORS, "", txt, perl = TRUE)
  s <- chartr(HOMOGLYPH_FROM, HOMOGLYPH_TO, s)
  s <- chartr("OIL", "011", toupper(s))
  alpha <- switch(enc, dec = "0123456789", hex = "0123456789ABCDEF", crockford = CROC)
  ch <- strsplit(s, "")[[1]]; bad <- which(!ch %in% strsplit(alpha, "")[[1]])
  if (length(bad)) {
    show <- head(bad, 4)
    desc <- vapply(show, function(k) {
      code <- sprintf("U+%04X", utf8ToInt(ch[k]))
      if (grepl("^[!-~]$", ch[k])) sprintf("'%s' at position %d", ch[k], k)
      else sprintf("'%s' (%s) at position %d", ch[k], code, k)
    }, "")
    stop(sprintf("%s can't appear in a %s share", paste(desc, collapse = ", "), LABEL[[enc]]),
         call. = FALSE)
  }
  s
}

parse_y <- function(txt, enc = "crockford") read_share(txt, enc)$y

## ---- check characters (Luhn mod N) -------------------------------------------------
## Each group of 5 data characters gets a 6th, its Luhn mod N check character in the same
## alphabet (N = 10, 16, 32). A wrong character makes that group's check fail, and a group
## of the wrong length shows a missed or extra character, so errors are located to a group.
## Pieces written without check characters (groups of 5) are still read.

ALPHA <- c(dec = "0123456789", hex = "0123456789ABCDEF", crockford = CROC)

codes_of <- function(s, enc) match(strsplit(s, "")[[1]], strsplit(ALPHA[[enc]], "")[[1]]) - 1L
char_of  <- function(code, enc) substr(ALPHA[[enc]], code + 1L, code + 1L)

## Luhn mod N: from the right, double every second code point, add the base-N digits.
luhn_sum <- function(codes, n, double_first) {
  f <- if (double_first) 2L else 1L; s <- 0L
  for (cp in rev(codes)) { a <- f * cp; s <- s + a %/% n + a %% n; f <- 3L - f }
  s
}
luhn_check_char <- function(group, enc) {
  n <- as.integer(BASE[[enc]])
  char_of((n - luhn_sum(codes_of(group, enc), n, TRUE) %% n) %% n, enc)
}
luhn_valid <- function(group6, enc) {
  n <- as.integer(BASE[[enc]]); luhn_sum(codes_of(group6, enc), n, FALSE) %% n == 0L
}

## A share as written on banners and in shares.txt: groups of 5 data + 1 check character.
format_share <- function(y, enc = "crockford", t = 48L) {
  g <- group5(format_y(y, enc, t))
  paste0(g, vapply(g, luhn_check_char, "", enc = enc, USE.NAMES = FALSE))
}

## Clean one token (no whitespace inside) without failing: returns cleaned string, with
## characters outside the alphabet kept as they are, and their positions.
clean_token <- function(tok, enc) {
  s <- gsub(SEPARATORS, "", tok, perl = TRUE)
  s <- chartr(HOMOGLYPH_FROM, HOMOGLYPH_TO, s)
  s <- chartr("OIL", "011", toupper(s))
  ch <- strsplit(s, "")[[1]]
  list(s = s, bad = which(!ch %in% strsplit(ALPHA[[enc]], "")[[1]]))
}

## Read a written share, with or without check characters. Returns list(y, width, mode);
## stops with a message naming the group(s) at fault.
read_share <- function(txt, enc = "crockford") {
  ## If the spaced groups don't check out (a line break inside a group), retry with all
  ## whitespace removed, cut into sixes from the right; use that if it passes.
  first <- tryCatch(read_share_tokens(txt, enc), error = function(e) e)
  if (!inherits(first, "error") && first$mode == "check") return(first)
  second <- tryCatch(read_share_tokens(gsub("[[:space:]]+", "", txt), enc), error = function(e) e)
  if (!inherits(second, "error") && second$mode == "check") return(second)
  if (!inherits(first, "error")) return(first)         # a piece without check characters
  stop(conditionMessage(first), call. = FALSE)
}

read_share_tokens <- function(txt, enc = "crockford") {
  enc <- match.arg(tolower(enc), ENCODINGS)
  if (requireNamespace("stringi", quietly = TRUE)) txt <- stringi::stri_trans_nfkc(txt)
  txt <- gsub("[​-‍⁠﻿]", "", txt, perl = TRUE)
  toks <- Filter(nzchar, strsplit(trimws(txt), "[[:space:]]+", perl = TRUE)[[1]])
  toks <- vapply(toks, function(tk) clean_token(tk, enc)$s, "", USE.NAMES = FALSE)
  toks <- toks[nzchar(toks)]
  if (!length(toks)) stop("empty share", call. = FALSE)
  # stray characters: report, never drop
  all_s <- paste(toks, collapse = ""); ch <- strsplit(all_s, "")[[1]]
  bad <- which(!ch %in% strsplit(ALPHA[[enc]], "")[[1]])
  if (length(bad)) {
    show <- head(bad, 4)
    desc <- vapply(show, function(k) if (grepl("^[!-~]$", ch[k])) sprintf("'%s' at position %d", ch[k], k)
                   else sprintf("'%s' (U+%04X) at position %d", ch[k], utf8ToInt(ch[k]), k), "")
    stop(sprintf("%s can't appear in a %s share", paste(desc, collapse = ", "), LABEL[[enc]]), call. = FALSE)
  }
  lens <- nchar(toks)
  legacy_w <- vapply(TIERS, function(t) width_for(enc, t), 0L)
  check_w  <- legacy_w * 6L / 5L
  mode <- if (length(toks) == 1L) {
    if (lens %in% check_w || (lens %% 6L == 0L && !lens %in% legacy_w)) "check" else "plain"
  } else if (sum(lens %% 6L == 0L) >= sum(lens == 5L)) "check" else "plain"
  if (mode == "plain") {
    data <- all_s
  } else {
    # one token without spaces: cut into 6s from the right (groups are right-aligned)
    if (length(toks) == 1L) {
      L <- lens; starts <- rev(seq(L - 5L, by = -6L, length.out = ceiling(L / 6)))
      toks <- substring(toks, pmax(starts, 1L), starts + 5L); lens <- nchar(toks)
    }
    groups <- character(0); problems <- character(0); gi <- 0L
    for (k in seq_along(toks)) {
      tk <- toks[k]; len <- lens[k]
      if (len %% 6L == 0L) {
        parts <- substring(tk, seq(1L, len, 6L), seq(6L, len, 6L))
      } else if (k == 1L && len < 6L) {
        parts <- paste0(strrep("0", 6L - len), tk)    # leading zeros may have been dropped
      } else {
        gi <- gi + 1L
        problems <- c(problems, sprintf("group %d ('%s') has %d characters instead of 6: %s",
                                        gi, tk, len, if (len < 6L) "one was missed" else "an extra one, or two groups ran together"))
        next
      }
      for (g in parts) {
        gi <- gi + 1L
        if (luhn_valid(g, enc)) groups <- c(groups, substr(g, 1L, 5L))
        else problems <- c(problems, if (k == 1L && len < 6L)
          sprintf("group 1 ('%s') has %d characters instead of 6, and padding it doesn't pass its check", tk, len)
          else sprintf("group %d ('%s') fails its check: one of these characters is wrong", gi, g))
      }
    }
    if (length(problems)) stop(paste(problems, collapse = "; "), call. = FALSE)
    data <- paste(groups, collapse = "")
  }
  width <- nchar(data)
  y <- switch(enc,
    dec = { d <- sub("^0+", "", data); as.bigz(if (d == "") "0" else d) },
    hex = as.bigz(paste0("0x", data)),
    crockford = {
      v <- strtoi(strsplit(chartr(CROC, B32H, data), "")[[1]], 32L)
      bits <- vapply(v, function(d) paste(rev(as.integer(intToBits(d))[1:5]), collapse = ""), "")
      as.bigz(paste0("0b", paste(bits, collapse = "")))
    })
  list(y = y, width = width, mode = mode)
}
