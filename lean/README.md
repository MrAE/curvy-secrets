# Lean formalisation (draft)

`ShamirBanners.lean` states and proves the results of Section 5 of
`doc/shamir-banners.pdf` in Lean 4 with Mathlib:

| PDF | Lean |
|---|---|
| Lemma 1 (interpolation, degree at most k−1) | `interpolation_existsUnique` |
| Shamir's form: (k−1) shares + (0, y₀′) = k points | `shamir_counting` |
| Proposition 1: det M = ∏xᵢ · ∏(xⱼ − xᵢ) | `shareMatrix_det` |
| Proposition 1: Φ_{y₀} is a bijection | `shareMap_injective`, `perfect_secrecy` |
| Proposition 1: each share vector has exactly one preimage, for every y₀ | `perfect_secrecy_fibre` |
| Remark, k = 3: collinear points, no exact degree 2 | `collinear_no_exact_degree_two` |
| Remark, k = 3: forcing a₂ ≠ 0 rules out y₀ = 0 | `forced_leading_coeff_leaks` |

Not yet formalised: the general form of the Remark (the leading coefficient is an
affine function of the candidate secret with nonzero slope, for every k).

**Status: draft.** It was written without a local build, so expect a few Mathlib
name or tactic fixes on the first compile.

## Build

You need `elan` (the Lean version manager): <https://lean-lang.org/install/>.

```sh
# a fresh project pinned to Mathlib's toolchain
lake +leanprover-community/mathlib4:lean-toolchain new shamir_lean math
cd shamir_lean
lake exe cache get            # prebuilt Mathlib, avoids compiling it

cp /path/to/shamir-banners/lean/ShamirBanners.lean .
lake env lean ShamirBanners.lean
```

A successful run prints only the six `#print axioms` lines, each listing
`propext`, `Classical.choice` and `Quot.sound`. Any `sorryAx`, or any error,
means it isn't verified yet. Send me the output and I'll fix it.
