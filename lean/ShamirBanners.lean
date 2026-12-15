/-
Shamir Banners: machine-checked statements for Section 5 of doc/shamir-banners.pdf.

  Lemma 1        interpolation_existsUnique   (degree at most k-1, i.e. degree < k)
  Shamir's form  shamir_counting              ((k-1) shares + (0, y₀') = k points)
  Prop. 1        shareMatrix_det, shareMap_injective, perfect_secrecy, perfect_secrecy_fibre
  Remark         collinear_no_exact_degree_two, forced_leading_coeff_leaks

Status: DRAFT, written without a local Lean/Mathlib build. Expect small API-name fixes.
Build: see lean/README.md.  The `#print axioms` lines at the end should report only
`propext`, `Classical.choice`, `Quot.sound` (no `sorryAx`).
-/
import Mathlib

open Polynomial

namespace ShamirBanners

variable {F : Type*} [Field F]

/-! ## Lemma 1 (Interpolation) -/

/-- **Lemma 1.** Through `k` points `(v i, r i)` with distinct abscissae there is exactly one
polynomial of degree at most `k - 1` (stated as `degree < k`, which also allows `p = 0`). -/
theorem interpolation_existsUnique {k : ℕ} (v : Fin k → F) (hv : Function.Injective v)
    (r : Fin k → F) :
    ∃! p : F[X], p.degree < k ∧ ∀ i, p.eval (v i) = r i := by
  classical
  have hinj : Set.InjOn v (Finset.univ : Finset (Fin k)) := fun a _ b _ h => hv h
  set p := Lagrange.interpolate (Finset.univ : Finset (Fin k)) v r
  have hdeg : p.degree < k := by
    simpa using Lagrange.degree_interpolate_lt (s := Finset.univ) (v := v) (r := r) hinj
  have heval : ∀ i, p.eval (v i) = r i := fun i =>
    Lagrange.eval_interpolate_at_node (s := Finset.univ) (v := v) (r := r) hinj
      (Finset.mem_univ i)
  refine ⟨p, ⟨hdeg, heval⟩, ?_⟩
  rintro q ⟨hq, hqe⟩
  refine Polynomial.eq_of_degrees_lt_of_eval_index_eq (s := Finset.univ) hinj ?_ ?_ ?_
  · simpa using hq
  · simpa using hdeg
  · intro i _
    rw [hqe i, heval i]

/-- **Shamir's form of the secrecy count.** Given `k - 1 = m` shares at distinct nonzero
abscissae and any candidate secret `y₀'`, adjoining the point `(0, y₀')` gives `m + 1 = k`
points, so exactly one polynomial of degree at most `k - 1` passes through them all. -/
theorem shamir_counting {m : ℕ} (x : Fin m → F) (hx : Function.Injective x)
    (hx0 : ∀ i, x i ≠ 0) (y : Fin m → F) (y₀' : F) :
    ∃! p : F[X], p.degree < (m + 1 : ℕ) ∧ p.eval 0 = y₀' ∧ ∀ i, p.eval (x i) = y i := by
  have hinj : Function.Injective (Fin.cons (0 : F) x : Fin (m + 1) → F) := by
    rw [Fin.cons_injective_iff]
    exact ⟨fun ⟨i, hi⟩ => hx0 i hi, hx⟩
  simpa [Fin.forall_fin_succ] using
    interpolation_existsUnique (Fin.cons (0 : F) x : Fin (m + 1) → F) hinj
      (Fin.cons y₀' y : Fin (m + 1) → F)

/-! ## Proposition 1 (Perfect secrecy), as a bijection -/

/-- The dealer's map for fixed abscissae `x` and secret `y₀` (with `m = k - 1`):
coefficients `(a₁, …, a_m)` ↦ shares `(q(x₁), …, q(x_m))`,
where `q(X) = y₀ + ∑ⱼ a_{j+1} X^{j+1}`. -/
def shareMap {m : ℕ} (x : Fin m → F) (y₀ : F) (a : Fin m → F) : Fin m → F :=
  fun i => y₀ + ∑ j : Fin m, a j * x i ^ ((j : ℕ) + 1)

/-- The matrix `M = diag(x) · V(x)` from the proof of Proposition 1,
with `V` the Vandermonde matrix `V i j = x i ^ j`. -/
def shareMatrix {m : ℕ} (x : Fin m → F) : Matrix (Fin m) (Fin m) F :=
  Matrix.diagonal x * Matrix.vandermonde x

/-- `Φ_{y₀}(a) = M a + y₀ 𝟏`. -/
lemma shareMap_apply {m : ℕ} (x : Fin m → F) (y₀ : F) (a : Fin m → F) (i : Fin m) :
    shareMap x y₀ a i = y₀ + (shareMatrix x).mulVec a i := by
  simp only [shareMap, shareMatrix, Matrix.mulVec, dotProduct, Matrix.diagonal_mul,
    Matrix.vandermonde_apply]
  congr 1
  refine Finset.sum_congr rfl fun j _ => ?_
  ring

/-- `det M = (∏ xᵢ) · ∏_{i<j} (xⱼ - xᵢ)`. -/
lemma shareMatrix_det {m : ℕ} (x : Fin m → F) :
    (shareMatrix x).det = (∏ i, x i) * ∏ i : Fin m, ∏ j ∈ Finset.Ioi i, (x j - x i) := by
  rw [shareMatrix, Matrix.det_mul, Matrix.det_diagonal, Matrix.det_vandermonde]

lemma shareMatrix_det_ne_zero {m : ℕ} (x : Fin m → F) (hx : Function.Injective x)
    (hx0 : ∀ i, x i ≠ 0) : (shareMatrix x).det ≠ 0 := by
  rw [shareMatrix, Matrix.det_mul, Matrix.det_diagonal]
  exact mul_ne_zero (Finset.prod_ne_zero_iff.mpr fun i _ => hx0 i)
    (Matrix.det_vandermonde_ne_zero_iff.mpr hx)

theorem shareMap_injective {m : ℕ} (x : Fin m → F) (hx : Function.Injective x)
    (hx0 : ∀ i, x i ≠ 0) (y₀ : F) : Function.Injective (shareMap x y₀) := by
  intro a b hab
  have hM : (shareMatrix x).mulVec a = (shareMatrix x).mulVec b := by
    funext i
    have h := congrFun hab i
    rw [shareMap_apply, shareMap_apply] at h
    exact add_left_cancel h
  have hdet : IsUnit (shareMatrix x).det :=
    isUnit_iff_ne_zero.mpr (shareMatrix_det_ne_zero x hx hx0)
  have h := congrArg (fun w => (shareMatrix x)⁻¹.mulVec w) hM
  simpa [Matrix.mulVec_mulVec, Matrix.nonsing_inv_mul _ hdet] using h

/-- **Proposition 1.** Over a finite field, for every secret `y₀` the dealer's map from
coefficients to any `k - 1` shares (distinct nonzero abscissae) is a bijection. -/
theorem perfect_secrecy [Finite F] {m : ℕ} (x : Fin m → F) (hx : Function.Injective x)
    (hx0 : ∀ i, x i ≠ 0) (y₀ : F) : Function.Bijective (shareMap x y₀) :=
  Finite.injective_iff_bijective.mp (shareMap_injective x hx hx0 y₀)

/-- **Proposition 1, counting form.** For every secret `y₀` and every possible share vector
`s`, exactly one coefficient vector produces `s`. So with uniform coefficients every share
vector has probability `1 / |F|^(k-1)`, whatever `y₀` is: the shares are independent of the
secret. -/
theorem perfect_secrecy_fibre [Fintype F] [DecidableEq F] {m : ℕ} (x : Fin m → F)
    (hx : Function.Injective x) (hx0 : ∀ i, x i ≠ 0) (y₀ : F) (s : Fin m → F) :
    (Finset.univ.filter fun a => shareMap x y₀ a = s).card = 1 := by
  obtain ⟨a, ha⟩ := (perfect_secrecy x hx hx0 y₀).2 s
  rw [Finset.card_eq_one]
  refine ⟨a, ?_⟩
  ext b
  simp only [Finset.mem_filter, Finset.mem_univ, true_and, Finset.mem_singleton]
  constructor
  · intro hb
    exact shareMap_injective x hx hx0 y₀ (hb.trans ha.symm)
  · intro hb
    rw [hb]
    exact ha

/-! ## Remark (degenerate configurations), case k = 3 -/

/-- The collinear points `(0,0), (1,1), (2,2)` lie on no polynomial of degree exactly 2
(in any field of characteristic ≠ 2): the unique interpolant of degree ≤ 2 is `X`. -/
theorem collinear_no_exact_degree_two (h2 : (2 : F) ≠ 0) (p : F[X]) (hp : p.natDegree = 2)
    (e0 : p.eval 0 = 0) (e1 : p.eval 1 = 1) (e2 : p.eval 2 = 2) : False := by
  have h02 : (0 : F) ≠ 2 := fun h => h2 h.symm
  have h12 : (1 : F) ≠ 2 := by
    intro h
    apply one_ne_zero (α := F)
    linear_combination -h
  have hv : Function.Injective (![0, 1, 2] : Fin 3 → F) := by
    intro i j hij
    fin_cases i <;> fin_cases j <;> simp_all [h02, h12, Ne.symm h02, Ne.symm h12]
  have hU := interpolation_existsUnique (![0, 1, 2] : Fin 3 → F) hv ![0, 1, 2]
  have hp0 : p ≠ 0 := Polynomial.ne_zero_of_natDegree_gt (n := 0) (by rw [hp]; norm_num)
  have hpdeg : p.degree < (3 : ℕ) :=
    (Polynomial.natDegree_lt_iff_degree_lt hp0).mp (by rw [hp]; norm_num)
  have hXdeg : (X : F[X]).degree < (3 : ℕ) :=
    (Polynomial.natDegree_lt_iff_degree_lt X_ne_zero).mp (by rw [natDegree_X]; norm_num)
  have hpX : p = X := hU.unique
    ⟨hpdeg, by intro i; fin_cases i <;> simp [e0, e1, e2]⟩
    ⟨hXdeg, by intro i; fin_cases i <;> simp⟩
  rw [hpX, natDegree_X] at hp
  norm_num at hp

/-- Forcing `a₂ ≠ 0` ("degree exactly 2") leaks. If the dealer's quadratic
`a₀ + a₁ X + a₂ X²` passes through the shares `(1,1)` and `(2,2)`, then `a₀ = 2 a₂`, so
`a₂ ≠ 0` forces the secret `a₀ ≠ 0`: the two shareholders could rule out `y₀ = 0`. -/
theorem forced_leading_coeff_leaks (h2 : (2 : F) ≠ 0) (a₀ a₁ a₂ : F)
    (hq1 : a₀ + a₁ * 1 + a₂ * 1 ^ 2 = 1) (hq2 : a₀ + a₁ * 2 + a₂ * 2 ^ 2 = 2)
    (ha₂ : a₂ ≠ 0) : a₀ ≠ 0 := by
  have h : a₀ = 2 * a₂ := by linear_combination 2 * hq1 - hq2
  rw [h]
  exact mul_ne_zero h2 ha₂

end ShamirBanners

/-! Axiom check: each should list only propext, Classical.choice, Quot.sound. -/
#print axioms ShamirBanners.interpolation_existsUnique
#print axioms ShamirBanners.shamir_counting
#print axioms ShamirBanners.perfect_secrecy
#print axioms ShamirBanners.perfect_secrecy_fibre
#print axioms ShamirBanners.collinear_no_exact_degree_two
#print axioms ShamirBanners.forced_leading_coeff_leaks
