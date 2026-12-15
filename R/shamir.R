## shamir.R -- Shamir (k, n) threshold scheme for short ASCII plaintexts.
##
## Terms (see doc/shamir-banners.pdf, Section 1):
##   plaintext m   the ASCII text
##   secret y0     its integer encoding (base-128 digits = ASCII codes), y0 = q(0)
##   share         (x_i, y_i) = (x_i, q(x_i)), q(x) = y0 + a_1 x + ... + a_{k-1} x^{k-1} (mod P_t)
## The dealer (shamir_split) draws a_1..a_{k-1}; reconstruction (shamir_combine)
## interpolates q at 0.
##
## Length tiers: a plaintext of L characters uses the smallest tier t >= L and the
## prime P_t = 2^(7t) + DELTA[t], the least prime above 128^t. The primes are
## private: they are never printed on a banner. Shares are as large as P_t, so the
## tier (not the exact length) is what a share reveals.

suppressMessages(library(gmp))

TIERS <- c(48L, 96L, 192L, 384L, 768L)                     # max plaintext length per tier
DELTA <- c(`48` = 241, `96` = 583, `192` = 2467, `384` = 561, `768` = 1041)
FIB_X   <- c(1, 2, 3, 5, 8, 13)                 # n <= 6: the original 0-13 Fibonacci axis
FIB_ALL <- c(1, 2, 3, 5, 8, 13, 21, 34)         # Fibonacci ticks up to the largest axis
X_MAX   <- 34L

## Abscissae for n shares, sorted: Fibonacci numbers first (axis 0-13, 0-21 or 0-34); beyond
## the 8 Fibonacci values, other integers in 1..34, each splitting the widest remaining gap.
x_values <- function(n) {
  stopifnot(n >= 1, n <= X_MAX)
  if (n <= length(FIB_X)) return(FIB_X[seq_len(n)])
  xs <- FIB_ALL[seq_len(min(n, length(FIB_ALL)))]
  while (length(xs) < n) {
    pts <- sort(c(0, xs)); gaps <- diff(pts); g <- which.max(gaps)
    xs <- c(xs, pts[g] + gaps[g] %/% 2)
  }
  sort(xs)
}
axis_max <- function(xs) { m <- max(xs); if (m <= 13) 13 else if (m <= 21) 21 else 34 }

prime_for  <- function(t) as.bigz(2)^(7 * t) + DELTA[[as.character(t)]]
tier_for   <- function(L) {
  t <- TIERS[TIERS >= L][1]
  if (is.na(t)) stop(sprintf("plaintext is %d chars; max is %d", L, max(TIERS)))
  t
}
bits_for   <- function(t) 7L * t + 1L                       # P_t has exactly 7t+1 bits

## ---- text encoding: plaintext m <-> secret y0 ------------------------------------------------------
text_to_int <- function(msg) {
  cc <- utf8ToInt(msg)
  if (any(cc > 127)) stop("plaintext must be ASCII")
  if (any(cc == 0))  stop("plaintext may not contain NUL")
  y0 <- as.bigz(0)
  for (c in cc) y0 <- y0 * 128 + c
  y0
}

int_to_text <- function(y0) {
  cc <- integer(0)
  while (y0 > 0) { cc <- c(as.integer(y0 %% 128), cc); y0 <- y0 %/% 128 }
  intToUtf8(cc)
}

## ---- randomness ---------------------------------------------------------------
## All of the dealer's randomness (coefficients a_j and the split ID) comes from
## random_bytes(). Normally that is a cryptographically secure generator: OpenSSL's
## RAND_bytes via the 'openssl' package, else the OS device /dev/urandom. There is no
## fallback to R's own generator: without a secure source the dealer refuses to run.
## A test seed switches to a deterministic, INSECURE stream for reproducible output.

csprng_source <- function() {
  if (requireNamespace("openssl", quietly = TRUE)) return("openssl")
  if (file.exists("/dev/urandom")) return("/dev/urandom")
  stop("no cryptographic random source: install.packages(\"openssl\")", call. = FALSE)
}

random_bytes <- function(nbytes, test_seed = NULL) {
  if (!is.null(test_seed)) return(as.raw(sample.int(256L, nbytes, replace = TRUE) - 1L))
  switch(csprng_source(),
    openssl = openssl::rand_bytes(nbytes),
    "/dev/urandom" = {
      con <- file("/dev/urandom", "rb", raw = TRUE); on.exit(close(con))
      b <- readBin(con, "raw", nbytes)
      if (length(b) != nbytes) stop("short read from /dev/urandom", call. = FALSE)
      b
    })
}

## Exactly uniform on [0, P) by rejection sampling: draw bitlen(P) random bits,
## retry if the value is >= P. P_t is just above 2^(7t), so about half the draws
## are kept; there is no modulo bias at all.
uniform_mod <- function(P, test_seed = NULL) {
  bits <- nchar(as.character(P, b = 2)); nbytes <- ceiling(bits / 8)
  keep <- 255L %/% 2L^(8L * nbytes - bits)               # mask for the top byte
  repeat {
    b <- random_bytes(nbytes, test_seed)
    b[1] <- as.raw(bitwAnd(as.integer(b[1]), keep))
    v <- as.bigz(paste0("0x", paste(as.character(b), collapse = "")))
    if (v < P) return(v)
  }
}

## ---- split (the dealer) ------------------------------------------------------------------
## test_seed: NULL for real use. An integer gives reproducible, INSECURE output
## (for tests and examples only).
shamir_split <- function(msg, k = 3, n = 5, test_seed = NULL) {
  stopifnot(k >= 2, n >= k, n <= X_MAX)
  if (!is.null(test_seed)) set.seed(test_seed)
  t   <- tier_for(nchar(msg, type = "bytes")); P <- prime_for(t)
  y0  <- text_to_int(msg)
  a   <- y0                                             # a[1] = y0, the secret
  for (j in seq_len(k - 1)) a <- c(a, uniform_mod(P, test_seed))
  tb  <- random_bytes(2, test_seed)
  tag <- toupper(paste(as.character(tb), collapse = ""))  # split ID: public label
  xs  <- x_values(n); ax <- axis_max(xs)
  lapply(xs, function(x) {
    acc <- a[k]                                        # Horner
    for (j in (k - 1):1) acc <- (acc * x + a[j]) %% P
    list(x = x, y = acc, tag = tag, tier = t, test = !is.null(test_seed), axis = ax, n = n)
  })
}

## ---- combine: Lagrange interpolation at 0 -------------------------------------
## Works with any r >= k distinct shares of the same split.
shamir_combine <- function(shares, t) {
  P  <- prime_for(t)
  xs <- sapply(shares, `[[`, "x")
  if (anyDuplicated(xs)) stop("duplicate x values")
  y0 <- as.bigz(0)
  for (i in seq_along(xs)) {
    num <- as.bigz(1); den <- as.bigz(1)
    for (j in seq_along(xs)[-i]) { num <- num * xs[j]; den <- den * (xs[j] - xs[i]) }
    y0 <- (y0 + shares[[i]]$y * num * inv.bigz(den %% P, P)) %% P
  }
  y0
}

## Smallest tier whose prime exceeds every y. A share of tier t is uniform on
## [0, P_t), so it lands below P_{t'} for a smaller tier t' with probability
## about 2^-(7t/2): negligible.
infer_tier <- function(shares) {
  ymax <- Reduce(max, lapply(shares, `[[`, "y"))
  for (t in TIERS) if (ymax < prime_for(t)) return(t)
  stop("share value larger than every tier's prime")
}

## Reconstruct y0 and decode it to the plaintext, with a plausibility check: too
## few or mismatched shares give a uniformly random value, which is almost never
## printable ASCII of length <= t.
recover_plaintext <- function(shares, t = infer_tier(shares)) {
  y0 <- shamir_combine(shares, t)
  if (y0 >= as.bigz(128)^t) return(NA_character_)
  m <- int_to_text(y0); cc <- utf8ToInt(m)
  if (any(cc < 32 & !(cc %in% c(9, 10, 13)))) return(NA_character_)
  m
}
