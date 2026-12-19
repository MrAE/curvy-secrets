# shamir-banners

Turn a short plaintext into a set of email banners using Shamir's (k, n) threshold
scheme. Each banner carries one share, a point (x, y) of a secret polynomial. Any
**k** shares reconstruct the plaintext; fewer reveal nothing. The maths is in
`doc/shamir-banners.pdf`.

## Terms

| Term | Meaning |
|---|---|
| plaintext *m* | the ASCII text to share (`plaintext.txt`) |
| secret *y₀* | the integer encoding of *m*; *y₀ = q(0)*, the polynomial's value at *x₀ = 0* |
| dealer | whoever splits the secret: `encode.R` |
| share *(xᵢ, yᵢ)* | one point *(xᵢ, q(xᵢ))*, held by one shareholder |
| threshold *k* | shares needed to reconstruct *y₀* |
| split, split ID | one run of the dealer (one polynomial, *n* shares); its public 4-character tag, e.g. `#11DC` |
| tier | length class of *m* (48, 96, …), each with its own prime |
| text encoding | *m → y₀* (base 128); decoding is the inverse |
| share format | how *yᵢ* is written: `dec`, `hex` or `Crockford` (the `--enc` option) |
| reconstruction | Lagrange interpolation of ≥ *k* shares at 0, giving *y₀*: `decode.R`, which then decodes *y₀* to *m* |
| banner, combined banner | the picture of one share; all *n* curves of a split overlaid |

There is no ciphertext or key in the usual sense: the shares jointly play that
role. The primes are fixed public parameters; secrecy rests on the shares alone.

**What each artefact reveals** (the dealer's coefficients are uniform and secret;
see "Randomness" below):

| Artefact | Leakage |
|---|---|
| one share or one banner | its *yᵢ* only: nothing about *y₀* beyond the tier |
| any *k − 1* shares or banners | nothing about *y₀* beyond the tier |
| any *k* shares or banners | *y₀*, hence *m* |
| combined banner | every curve, each determined by its *yᵢ*: treat as equivalent to *m* |
| `shares.txt` | all *n* shares: equivalent to *m* |
| split ID, tier | which split; the length class of *m* |

A banner without printed digits (above the on-banner limit) is still
share-equivalent: its curve is determined by *yᵢ*.

**Randomness.** The dealer's coefficients and the split ID come from a
cryptographically secure generator: OpenSSL's `RAND_bytes` through the `openssl`
package if it is installed, otherwise the operating system's `/dev/urandom`. With
neither available, `encode.R` refuses to run; it never falls back to R's own
generator. Each coefficient is drawn by rejection sampling (random bits of the
prime's length, redrawn if ≥ *P*), so it is exactly uniform on the field.

What the scheme then guarantees is information-theoretic: fewer than *k* shares
reveal nothing about *y₀*, whatever computing power is used. What it does not
cover is everything outside the arithmetic: the plaintext file, `shares.txt`
(all *n* shares), backups and synced folders, and a Sent folder holding every
banner. Those are as sensitive as the plaintext itself.

## Requirements

- R ≥ 4.0 with a working `png()` device (standard on macOS, Windows and most Linux builds)
- the `gmp` package: `install.packages("gmp")`
- recommended: the `openssl` package: `install.packages("openssl")`. It is the
  random source; without it `/dev/urandom` is used (macOS, Linux), and on
  Windows `encode.R` will stop and ask for it
- optional, for contact sheets: the `png` package: `install.packages("png")`
- optional, to rebuild the PDF: `pdflatex`

## Quick start

```sh
echo "Happy holidays from the field of 16661 elements!" > plaintext.txt
Rscript encode.R plaintext.txt --out banners
Rscript decode.R banners/shares.txt
```

`encode.R` checks its own output by reconstructing before it writes anything.

## 1. Write the plaintext

A plain text file, **ASCII only, at most 768 characters**. A trailing newline is
dropped. Non-ASCII text is refused with an error.

Length decides the **tier**: the smallest of 48, 96, 192, 384, 768 that holds the
plaintext. Each tier has its own prime, and every share in a tier is the
same size, so a banner reveals only the tier, not the exact length.

| Plaintext length | Tier | Share on banner? | Banner (display size) |
|---|---|---|---|
| 1–48 | 48 | yes, 2 lines | 600 × 200 |
| 49–96 | 96 | yes, 3 lines (4 for `dec`) | 600 × 219 (237) |
| 97–768 | 192–768 | **no**: paste it from `shares.txt` | 600 × 181 |

The cut-off is `--max-banner` (default 96).

## 2. Encode

```sh
Rscript encode.R plaintext.txt [options]
```

| Option | Default | Meaning |
|---|---|---|
| `--k` | `3` | threshold: shares needed to reconstruct |
| `--n` | `5` | number of banners, up to 34 (see "Which x values" below) |
| `--enc` (share format) | `crockford` | `crockford`, `hex`, `dec`, or `all` |
| `--theme` | `both` | `dark`, `light`, or `both` |
| `--out` | `banners` | output folder |
| `--max-banner` | `96` | longest plaintext whose share is printed on the banner |
| `--font` | `mono` | font for the share digits, e.g. `"OCR B"` (must be installed; see below) |
| `--sheet` | off | also write contact sheets (a flag, no value; needs `png`) |
| `--testing-insecure-seed` | off | integer; reproducible but **insecure** output, for tests and examples only |

Output, in the `--out` folder:

- `banner_x05_crockford_dark.png` etc.: one PNG per share × share format × theme,
  1800 px wide, meant to be shown at **600 px wide** in an email.
- Above `--max-banner`: `banner_x05_dark.png` etc., one PNG per share × theme
  (curve, axis and split ID only; the share format doesn't matter without digits).
- `banner_combined_dark.png` / `_light.png`: decorative, all the curves overlaid,
  each in its banner's colour, with every share's x tick lit to match, and the
  split ID so sets don't get mixed up. It has no digits, but every curve is
  determined by its share, so **treat it as equivalent to the plaintext**: a
  reveal once the plaintext is out, not something to send beforehand.
- `shares.txt`: every share as text, one line each, in the format `decode.R` reads.
- With `--sheet`: `sheet_crockford_dark.png` etc. (or `sheet_dark.png` above the
  limit), the whole set stacked in x order with the combined banner last.

### Contact sheets afterwards

To preview a set you've already made, point `sheet.R` at its folder:

```sh
Rscript sheet.R banners                                 # every share format and theme found
Rscript sheet.R banners --enc crockford --theme dark    # just one sheet
```

Each run makes a **new split** with fresh random coefficients and a new 4-character
split ID (`#11DC`, shown under the share-format name). Banners only combine with banners
carrying the same tag.

Because of this, the **same plaintext gives different curves and digits on every run**:
the coefficients change, so every share y changes, and the curve is drawn from y.
Within one run, the share format does not matter: a share written in Crockford,
hex and decimal is the same number with the same curve. To get matching banners in
several formats, make them in one run with `--enc all`, not one run per format.
(`--testing-insecure-seed` fixes the coefficients for reproducible tests. Never
use it for a real secret: the seed space is small enough to search, and reusing a
seed for two plaintexts makes their shares at the same x differ by exactly
*y₀ − y₀′*. Its output is marked `TEST SPLIT` in `shares.txt`, and the examples in
`examples/` are made this way.)

### Which x values

The x values are Fibonacci numbers first, and the axis grows with the set:

| n | x values | axis |
|---|---|---|
| ≤ 6 | 1, 2, 3, 5, 8, 13 | 0–13 |
| 7 | adds 21 | 0–21 |
| 8 | adds 34 | 0–34 |
| 9–34 | adds other whole numbers up to 34, each splitting the widest gap left | 0–34 |

For 21 cards: 1 2 3 5 6 8 10 11 13 15 17 19 21 22 24 25 27 28 30 32 34. A non-Fibonacci x
gets its own labelled tick on its banner. Up to 6 cards keep the original six colours;
larger sets take colours around the colour wheel in order of x.

### Reading a banner

- **x** is the highlighted tick on the 0–13 Fibonacci axis.
- **y** is the block of digits. The small grey word to their left names the
  share format (`Crockford`, `hex` or `dec`); the line below it is the split ID.
  Above the limit only the tag is shown, and y travels as text.
- The curve is drawn from y. It is not needed to reconstruct, but it works as a
  checksum: after typing y back in, a redraw should look identical.

## 3. Send

- Use one banner per email (or per shareholder). Any k of them reconstruct.
- For exact copy-and-paste, put the share's line from `shares.txt` in the email
  signature as plain text, e.g. small grey type under the banner. Above the
  limit this is the only place the share appears.
- Reading digits off the image works by eye. OCR (phone Live Text, Google Lens)
  is reliable only at 2× size, e.g. on a retina screen or zoomed in. In tests
  with JPEG-recompressed banners:

  | | 600 px (1×) | 1200 px (2×) |
  |---|---|---|
  | `dec` | 0–3 errors | exact |
  | `hex` | 4–17 errors | exact |
  | `Crockford` | 8–22 errors | 1–3 errors (0↔Q, 5↔S) |

  With `--font "OCR B"` (a typeface designed for machine reading, as on passports;
  on Debian/Ubuntu install `fonts-ocr-b`), average errors per piece in the same test
  fell from 15.2 to 9.0 (Crockford, 1×), 2.5 to 1.0 (Crockford, 2×) and 1.8 to 0.8
  (dec, 1×); hex was unchanged at 1× and slightly worse at 2×. OCR-B is wider, so a
  decimal share at tier 48 takes three lines instead of two. If the font isn't
  installed, R silently falls back to its default.

  Crockford forgives I/L/O but keeps Q, S, Z, G, B, which OCR confuses with
  0, 5, 2, 6, 8. If readers will use OCR, prefer `hex` or `dec`; Crockford is
  best for typing by eye. Errors per character were the same for 48- and
  96-character plaintexts: the type size doesn't change, only the number of lines.

## 4. Reconstruct

Collect at least k shares into a text file, one per line:

```
# x  format     value
2   crockford  001A3E QKGSX9 CTX5FG 1JPB92 QAHA5G BWGAY6 S5VTV0 PCX3XE JDKCD1 GZ3AK9 BP35J4 ESSX6F ENXDXC ACRY1F
5   hex        087E1A 7D705D 6DE36B 6C1AEF C91812 0ACCC8 209AB8 31EB9E CA9EB5 62F1F3 6365AB 54267A EC8961 4B8F29 D58B12 28D330 438A7C
8   dec        000067 851709 749242 039131 415539 257998 026575 160549 491530 482984 385484 829127 756411 086520 421883 740076 630996 268912 237289 005330 401554
```

```sh
Rscript decode.R collected.txt
```

- Each group on a banner is six characters: five of the share plus a **check character**
  (Luhn mod N, in the same alphabet; see the PDF). A wrong character makes its group's
  check fail and a missed one makes its group too short, so the decoder names the group
  to compare with the banner. Older pieces without check characters still decode.
- Share formats may be mixed. Spacing, dashes, line breaks and case do not matter,
  and a value wrapped onto several lines (as email clients often do) still reads as one
  share: any line that doesn't start with `x format` continues the share above it.
- Crockford is forgiving: `I` and `L` read as `1`, `O` as `0`.
- More than k shares is fine. The same share in two formats is merged (and
  checked for agreement).
- The tier is worked out from the values themselves, so leading zeros may be
  dropped.
- With too few shares, a typo, or shares from different splits, the result is
  random; `decode.R` detects this (it fails a printable-ASCII check, false-accept
  rate ≈ 4 × 10⁻⁶ at tier 48, far smaller above) and exits with status 1 instead
  of printing garbage. Shares of different tiers are refused outright.

### Reconstructing in Python (no R needed)

```python
# primes (public; the scheme does not rely on hiding them): P_t = 2**(7t) + DELTA[t], the least prime above 128**t (see R/shamir.R)
DELTA = {48: 241, 96: 583, 192: 2467, 384: 561, 768: 1041}
B32H, CROC = "0123456789abcdefghijklmnopqrstuv", "0123456789ABCDEFGHJKMNPQRSTVWXYZ"

ALPHA = {"dec": "0123456789", "hex": "0123456789ABCDEF", "crockford": CROC}

def luhn_ok(group, enc):                   # Luhn mod N check of a 6-character group
    a, n, f, s = ALPHA[enc], len(ALPHA[enc]), 1, 0
    for ch in reversed(group):
        v = f * a.index(ch); s += v // n + v % n; f = 3 - f
    return s % n == 0

def parse(value, enc):
    groups = ["".join(c for c in g.upper() if c.isalnum()) for g in value.split()]
    groups = [g.translate(str.maketrans("OIL", "011")) for g in groups if g]
    if all(len(g) == 6 for g in groups[1:]) and len(groups[-1]) == 6:   # with check characters
        groups[0] = groups[0].rjust(6, "0")
        bad = [i + 1 for i, g in enumerate(groups) if not luhn_ok(g, enc)]
        if bad: raise ValueError(f"group(s) {bad} fail their check")
        groups = [g[:5] for g in groups]
    s = "".join(groups)
    if enc == "dec": return int(s)
    if enc == "hex": return int(s, 16)
    return int(s.translate(str.maketrans(CROC, B32H)), 32)

def reconstruct(shares):                   # shares: [(x, y), ...] -> plaintext
    ymax = max(y for _, y in shares)
    P = next(2**(7*t) + d for t, d in sorted(DELTA.items()) if ymax < 2**(7*t) + d)
    y0 = 0
    for i, (xi, yi) in enumerate(shares):
        num = den = 1
        for j, (xj, _) in enumerate(shares):
            if j != i: num, den = num * xj % P, den * (xj - xi) % P
        y0 = (y0 + yi * num * pow(den, -1, P)) % P
    out = []
    while y0: y0, c = divmod(y0, 128); out.append(chr(c))
    return "".join(reversed(out))
```

## Keeping real splits out of git

Make real sets in `private/` (ignored) or outside the repository:

```sh
sh githooks/install.sh                      # once per clone: use githooks/ for hooks
Rscript encode.R plaintext.txt --out private/2026-holiday --k 3 --n 21 --enc dec --insert
```

- **`.gitignore`** ignores `private/`, `out/`, `*.secret*` and every `plaintext*.txt` except
  the examples.
- **`encode.R`** writes a marker `.shamir-real` into the output folder of every real split
  (not for `--testing-insecure-seed`), and warns if the output folder or the plaintext is inside
  a git repository without being ignored.
- **`githooks/pre-commit`** (bash, macOS-compatible) refuses a commit that stages
  1. any file in a real split's folder: a `.shamir-real` marker, or a `shares.txt` without the
     `# TEST SPLIT` line, in that folder or a parent. Banners alone are caught too, through the marker;
  2. a `plaintext*.txt` outside `examples/`, or a file named `*.secret*`;
  3. added lines that look like a share value (seven or more groups of 5–6 digits/capitals, or
     a run of 40+). Test-split folders, `examples/`, and the globs in `.shamir-allow`
     (README, recipient page, the PDF write-up) are skipped for this check.

The hook is a seatbelt, not a guarantee: `git commit --no-verify` skips it, it only runs in
clones where `install.sh` was run, and it can't recognise a plaintext under another name (that
is what `encode.R`'s warning is for). If a secret does get pushed, treat the split as burned:
deleting the commit doesn't recall copies, so make a new split.

## Holiday cards: print inserts and the kids' card

**Inserts.** `--insert` writes a print-ready insert per share to `<out>/inserts/`, typeset with
LaTeX: the front is the banner (vector curve, Fibonacci axis, digits in 10 pt monospace), the back a
QR code to the recipient page with `?id=<split ID>` and short lines ("There are 21 pieces in all. Any 3 of them together reveal it. Your piece is
number 6: the bright mark on the front."). Each `insert_xNN.pdf` is two pages at the trimmed size plus 0.125 in bleed;
`all_inserts.pdf` has the whole set. Default width 6 in (fits 5×7 cards in A7 envelopes and A6
envelopes); change it with `--insert-width`. Without `--url` the back shows a dashed placeholder
instead of a code, so a draft can't be printed with a wrong link.

```sh
Rscript encode.R plaintext.txt --out set --n 21 --k 3 --enc dec --theme light \
    --insert --url https://your.site/shamir/
```

| `--latex`            | what it uses                                                                 |
|----------------------|------------------------------------------------------------------------------|
| `pdflatex` (default) | Inconsolata (`zi4`) if installed, else Bera Mono, else Latin Modern Mono; Helvetica |
| `xelatex`            | any installed font named with `--insert-font`, e.g. `--insert-font "OCR B"`  |
| `none`               | the older inserts drawn with R graphics (no TeX needed; QR via `qrcode` or `segno`) |

The QR code comes from the LaTeX `qrcode` package. The `.tex` sources stay in `inserts/tex/`,
so you can adjust a card and re-run `pdflatex` on it yourself. After typesetting, every insert is
**proofread**: `pdftotext` (poppler) pulls the digits back out of the PDF and they must match
`shares.txt` group for group, or encode.R stops. Without `pdftotext` that check is skipped.
Fonts are embedded and subset (check with `pdffonts`), which print services require.

**Kids' card** (`kids.R`): Shamir's idea with k = 2 in the plane. Each child's card (6 × 4 in)
shows one dot of a hidden, never-flat line; two children copy each other's dot onto their grid,
rule the line, and read where it crosses the thick left edge. Three drafts:

| `--variant` | Secret | `--secret` |
|---|---|---|
| `A` | a number 0–20 | e.g. `7` |
| `B` | a 3-digit lock code: three coloured lines | e.g. `382` |
| `C` | a picture, for children who can't read numbers yet | `star`, `heart`, `tree`, `bell`, `gift`, `moon` |

```sh
Rscript kids.R --variant all --kids 4 --out kids          # random secrets; see kids/ANSWER_*.txt
Rscript kids.R --variant B --kids 6 --secret 382 --out kids
```

Up to 8 children (the grid widens beyond 4). Each run checks that every pair of cards gives the
secret back, and writes the answer to `ANSWER_<variant>.txt`. Keep that file away from the kids.

## Recipient page

`web/index.html` is a single self-contained page for the people who receive banners:
a plain-language explanation, a picture of how to read a banner, and a decoder that
runs entirely in their browser (it mirrors `decode.R`, including all share formats and
tiers). Its Content-Security-Policy forbids every network request, so nothing typed
into it can leave the device, and it also works saved and offline. The decoded message
stays blurred unless the visitor holds the "Press and hold to view" button below it,
which guards against someone glancing at the screen (not against screenshots). Under each
piece the page shows what the decoder read, group by group (check characters dimmed); a
group that fails its check or has the wrong length is outlined in red. Characters it converted
(an O read as 0, a Cyrillic О, a slashed Ø, …) are amber, and any character it cannot
use is red with its group outlined, along with its Unicode code point.

To publish it, upload `index.html` (and `doc/shamir-banners.pdf`, which it links to as
`shamir-banners.pdf`) to the same folder on your site. Link to it as
`https://your.site/path/?id=11DC`: with a split ID in the URL, the page tells the
visitor which set their banner belongs to. Never put a share in the URL.

Serve it as a standalone file rather than inside a site template: the page's security
policy blocks outside scripts and styles, so a template's analytics or theme files
would not load on it.

**Hosting it next to your homepage (GitHub Pages).** No copy is needed:
`.github/workflows/pages.yml` publishes `web/` plus the write-up `doc/shamir-banners.pdf` (copied
next to `index.html`, which links to it) whenever either changes on `main`. Nothing else in the
repository is uploaded. Turn it on once under *Settings → Pages → Source: GitHub Actions*. If your homepage is
a GitHub Pages user site (`<you>.github.io`, or your custom domain), this repository's page
appears under it at `https://<your domain>/<this repo's name>/`, and that is the address for
`--url`. A short repository name keeps the QR code small. On a free plan Pages needs the
repository to be public. That is fine with the git safeguards above, but it is the reason
they matter.

## Changing the primes or tiers

Edit `TIERS` and `DELTA` in `R/shamir.R` (sender and receiver must agree). Each
prime must exceed 128^t; everything else (share-format widths, line breaks, banner
height, curve parameters) is derived from the tier. Find a new offset with
`gmp::nextprime(as.bigz(2)^(7*t)) - as.bigz(2)^(7*t)`.

## Layout

```
encode.R              dealer: plaintext.txt -> banners + shares.txt
decode.R              reconstruction: shares file -> plaintext
sheet.R               folder of banners -> contact sheets
R/shamir.R            tiers and primes, text <-> integer, split, combine, checks
R/encodings.R         share formats: dec / hex / Crockford writing and parsing
R/render.R            curve and banner drawing, dark and light themes, combined banner
R/sheet.R             stacking banners into contact sheets
doc/shamir-banners.*  the mathematics (pdflatex)
lean/                 Lean 4 + Mathlib formalisation of Section 5 (draft; see lean/README.md)
web/index.html        recipient page with in-browser decoder
ON-HOLD.md            checklist of paused work
kids.R                kids' card generator (k = 2 lines on graph paper)
R/insert_tex.R        print-ready envelope inserts typeset with pdflatex/xelatex (TikZ + qrcode)
R/insert.R            the same inserts drawn in R graphics (--latex none)
.github/workflows/pages.yml   publishes web/ + the PDF write-up to GitHub Pages
githooks/             pre-commit hook + install.sh (keeps real splits out of git)
.gitignore, .shamir-allow   ignored secrets; files the hook's content check skips
examples/             48- and 141-char examples; holiday/ has a 21-card set with inserts and kids' drafts
```

## Gotchas (R)

- `gmp::as.bigz("0123")` is read as **octal**; `parse_y()` strips leading zeros first.
- In `as.bigz(x, m)` the second argument is a **modulus**, not a base.
