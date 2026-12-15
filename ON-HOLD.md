# On hold

Items paused on purpose, with enough context to pick each one up again.

## Proofs (Lean)

- [ ] Build `lean/ShamirBanners.lean` locally (`lean/README.md` has the steps) and send me
      the output; I'll fix any Mathlib name or tactic errors.
- [ ] Confirm every `#print axioms` line lists only `propext`, `Classical.choice`,
      `Quot.sound`, with no `sorryAx`.
- [ ] Formalise the general Remark: for fixed k−1 shares, the leading coefficient of the
      interpolant is affine in the candidate secret with nonzero slope (all k, not just k = 3).
- [ ] Once verified: add a Lean appendix to `doc/shamir-banners.pdf` mapping each result
      to its theorem name, and only then state in the PDF that it is machine-checked.

## Hardening (operational)

- [ ] Write one file per share (`share_x01.txt`, …) instead of a single `shares.txt`
      holding all n shares.
- [x] Git safeguards: `.gitignore`, `.shamir-real` marker + warning in encode.R, and
      `githooks/pre-commit` (real-split folders, plaintexts, share-like lines). Run
      `sh githooks/install.sh` in your clone.
- [ ] README guidance on handling: generate offline, avoid synced folders, don't send every
      banner from one mailbox, delete the plaintext after verifying reconstruction.

## Holiday cards

- [x] Axis to 34 and up to 34 cards (Fibonacci x first, then gap-filling integers).
- [x] Print inserts: banner front, QR + instructions back, 300 dpi with bleed (`--insert`).
- [x] Inserts typeset with pdflatex (xelatex for named fonts), proofread against shares.txt.
- [x] Kids' card drafts A (number), B (lock code), C (pictures) in `kids.R`.
- [ ] Give the recipient page's URL, then rebuild the inserts with `--url` (QR codes).
- [ ] Confirm the card/envelope size; adjust `--insert-width` if not 5×7 / A6.
- [ ] Pick a kids' variant and the number of children; set the secret.
- [ ] Decide inline check characters vs a separate check row under each line.
- [ ] Write the real plaintext (≤ 48 characters keeps decimal to three lines on the insert).

## Recipient page

- [x] QR codes on the print inserts (link with `?id=<split ID>`, quiet margin, scans verified).
- [ ] Optional: QR images for email use (same generator; not yet a separate output).
- [x] Hold-to-view: the decoded message is blurred unless the button below it is held
      (pointer, touch, or space bar); it re-blurs when the tab is hidden.
- [ ] Optional: auto-clear the decoder (pieces and message) after a few minutes idle.

## Loose ends

- [ ] The "highlighted dots" seen on a locally rendered curve: check whether they appear on
      the light theme too, and which OS/graphics device rendered them (glow artefact?).
