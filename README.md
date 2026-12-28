# axiom-bcl

AXIOM-only BCL (Base Class Library) sources for the AXIOM programming language.
BCL projects are written in AXIOM and compiled as static AXIOM libraries
(`outputType: "staticLibrary"`) that other AXIOM projects reference through their
`.axproj` `references` list.
Each BCL project is organized by topic into multiple `.axm` source files (e.g. `parse`, `fit`,
`predict`, `render`) that `axc` compiles together as one library module. Static AXIOM libraries emit only `.ll` / `.obj` / `.lib`
(no DLL and no VB.NET P/Invoke interop module).

## Projects

### `src/Csv` — `Axiom.BCL.Csv`
CSV table parsing, serialization and file read/write (RFC 4180 style quoting,
escaped quotes, embedded newlines, CRLF/LF, optional custom delimiter Char).

Public AXIOM API:
- `csv_parse(text) -> (Vec (Vec Str))`, `csv_parse_delim(text, delim)`
- `csv_encode(rows) -> Str`, `csv_encode_delim(rows, delim)`, `csv_escape_field(field, delim)`
- `csv_read_file(path) -> (Vec (Vec Str))`, `csv_read_file_delim(path, delim)`
- `csv_write_file(path, rows) -> Unit`, `csv_write_file_delim(path, rows, delim)`
- `csv_row_count(rows)`, `csv_col_count(rows)`, `csv_is_rectangular(rows)`
- `csv_header(rows)`, `csv_data_rows(rows)`, `csv_row(rows, i)`, `csv_cell(rows, r, c)`,
  `csv_column(rows, c)`, `csv_column_index(rows, header_name)`

Build to a static library:
```bash
axc build bcl/src/Csv/Csv.axproj
```
Outputs `bcl/src/Csv/bin/Axiom.BCL.Csv.{ll,obj,lib}`.

Reference from another AXIOM project (`*.axproj`):
```json
{
  "references": [ "../../../bcl/src/Csv/Csv.axproj" ],
  "exports": [ "my_csv_api" ]
}
```
Referenced BCL projects are built automatically when their `.lib` is missing or stale.
File I/O used by the BCL is provided by the standard library (`read_file`, `write_file`,
`file_exists?`).

### `src/DataFrame` — `Axiom.BCL.DataFrame`
R-like tabular DataFrame built on `Axiom.BCL.Csv` (references `../Csv/Csv.axproj`).
A DataFrame value is represented as `(Tuple (Vec Str) (Vec (Vec Str)))`:
`field 0` = ordered column names (header), `field 1` = data rows (row-major text cells).
All manipulation operations return new independent DataFrames (input is not mutated).

Public AXIOM API:
- Constructors / CSV IO: `df_new`, `df_from_table`, `df_from_csv`, `df_from_csv_delim`,
  `df_from_csv_text`, `df_from_csv_text_delim`, `df_to_table`, `df_to_csv`, `df_to_csv_delim`,
  `df_to_csv_text`, `df_to_csv_text_delim`
- Shape / metadata: `df_nrow`, `df_ncol`, `df_colnames`, `df_rows`, `df_col_index`, `df_has_col`
- Access: `df_col`, `df_col_by_name`, `df_row`, `df_cell`, `df_cell_by_name`
- Typed columns: `df_col_f64`, `df_col_f64_by_name`, `df_col_int`, `df_col_int_by_name`
- Numeric summaries: `df_col_sum_f64`, `df_col_mean_f64`, `df_col_min_f64`, `df_col_max_f64`
- Manipulation: `df_select`, `df_drop_col`, `df_rename_col`, `df_mutate_col`, `df_mutate_f64`,
  `df_filter`, `df_arrange_f64`, `df_arrange_str`, `df_head`, `df_slice_rows`
- Grouping: `df_group_count`, `df_group_mean_f64`

Build:
```bash
axc build bcl/src/DataFrame/DataFrame.axproj
```
Outputs `bcl/src/DataFrame/bin/Axiom.BCL.DataFrame.{ll,obj,lib}` (automatically builds the referenced CSV static library if needed).

Demo/test projects: `demo/DataFrameAxiom/DataFrameDemo.axproj` (AXIOM library referencing this project)
and `demo/VbDataFrameDemo/VbDataFrameDemo.vbproj` (VB.NET consumer testing DataFrame operations on
`demo/bezdekIris.csv`).

### `src/Stats` — `Axiom.BCL.Stats`
AXIOM-only statistics library built on `Axiom.BCL.DataFrame` (which references `Axiom.BCL.Csv`).
Implements descriptive statistics, Student's t distribution p-values (Lanczos log-gamma +
regularized incomplete beta), t-tests (one-sample, two-sample Student/pooled, Welch unequal
variance, paired, and generic dispatch), Benjamini-Hochberg FDR adjusted p-values, and
DataFrame/CSV group helpers.

Public AXIOM API:
- Descriptive: `stats_mean`, `stats_variance` (sample, n-1), `stats_sd`
- Special functions: `stats_lgamma`, `stats_betacf`, `stats_betai`, `stats_gammp` (regularized lower incomplete gamma), `stats_gammq` (regularized upper incomplete gamma)
- p-values: `stats_t_pvalue_two_sided(t, df)`, `stats_t_pvalue_one_sided(t, df)` (upper tail),
  `stats_f_pvalue_upper(f_stat, df1, df2)`, `stats_f_pvalue_two_sided(f_stat, df1, df2)`,
  `stats_chisq_pvalue_upper(x, df)`
- t-tests (return `(Tuple F64 F64 F64)` = t, two-sided p, df):
  `stats_t_test_one_sample(xs, mu0)`, `stats_t_test_student(a, b)` (equal variance/pooled),
  `stats_t_test_welch(a, b)` (unequal variance), `stats_t_test_ind(a, b, equal_var)`,
  `stats_t_test_paired(a, b)`
- Fisher's exact test: `stats_fisher_exact(a, b, c, d)` for the 2x2 table `[[a,b],[c,d]]`,
  returning `(Tuple F64 F64 F64)` = (two-sided p, p_less `P(X <= a)`, p_greater `P(X >= a)`);
  two-sided p sums hypergeometric probabilities `<= P(observed)` (relative tolerance 1e-7)
- F-test (variance ratio): `stats_f_test(a, b)` returns `(Tuple F64 F64 F64 F64 F64)` =
  (f_stat = var(a)/var(b), two-sided p, upper-tail p, df1 = n_a-1, df2 = n_b-1)
- Chi-square tests (each returns `(Tuple F64 F64 F64)` = (chi2 statistic, p-value, df)):
  - `stats_chisq_gof(observed, expected)` goodness-of-fit, `df = k-1`
  - `stats_chisq_independence(table)` contingency-table independence for a rectangular
    `(Vec (Vec F64))` table, `df = (rows-1)*(cols-1)`
- Multiple testing: `stats_fdr_bh(pvalues)` — Benjamini-Hochberg adjusted p-values in input order
- DataFrame/CSV helpers: `stats_t_test_df_groups(df, value_col, group_col, group_a, group_b, equal_var)`,
  `stats_t_test_csv_groups(path, value_col, group_col, group_a, group_b, equal_var)`

Build:
```bash
axc build bcl/src/Stats/Stats.axproj
```
Outputs `bcl/src/Stats/bin/Axiom.BCL.Stats.{ll,obj,lib}` (automatically builds the referenced
DataFrame/CSV static libraries if needed).

Demo/test projects: `demo/StatsAxiom/StatsDemo.axproj` (AXIOM library referencing this project and
using DataFrame/CSV APIs on `demo/bezdekIris.csv`) and `demo/VbStatsDemo/VbStatsDemo.vbproj`
(VB.NET consumer verifying t-test statistics/p-values, BH FDR adjusted p-values, Fisher exact,
F-test and chi-square reference values).

### `src/Cuda` — `Axiom.BCL.Cuda`
Optional CUDA compute substrate, built as an ordinary AXIOM static library. Its CUDA C kernels
live in `kernels/tensor_ops.cu` and are embedded in the library through the project's
`"resources": { "cuda/tensor_ops": "kernels/tensor_ops.cu" }` entry. AXIOM source reads the
source text with `(resource_text "cuda/tensor_ops")`; the resource is kept in the same compiled
object as the library code and is therefore retained when static libraries are linked.

The runtime bridge loads `nvcuda.dll` and an installed NVRTC (`nvrtc64*.dll`) only when CUDA is
actually used. It compiles the embedded source for the current device through NVRTC and executes
the resulting kernels through the CUDA driver. No CUDA headers, import libraries or SDK are
needed to build an AXIOM project. Set `AXIOM_CUDA_DISABLE=1` to force the unavailable state,
`AXIOM_CUDA_DEVICE=<index>` to select a device, or `AXIOM_CUDA_LIBDIR` to point at the directory
containing the NVRTC DLL. Failed initialisation or compilation is reported by `cuda_status` and
`cuda_last_error`; it does not abort a CPU-only program.

Public AXIOM API (`_f64`, `_f32` and `_f16` variants):
- `cuda_status()`, `cuda_available?()`, `cuda_last_error()`
- `cuda_{f64,f32,f16}_unary(op, data)`, `cuda_{f64,f32,f16}_binary(op, a, b, shape, a_strides, b_strides)`
- `cuda_{f64,f32,f16}_matmul(a, b, m, n, k)`, `cuda_{f64,f32,f16}_dot(a, b)`
- `cuda_{f64,f32,f16}_reduce(op, data)`, `cuda_{f64,f32,f16}_axis(op, data, outer, inner, ksize)`
- `cuda_{f64,f32,f16}_softmax(data, rows, dim)`

FP64/FP32 data use `(Vec F64)`/`(Vec F32)`. FP16 data use `(Vec U16)` carrying raw IEEE
binary16 bits; the bridge packs them as 16-bit device elements and kernels convert to float for
arithmetic, rounding every visible result to nearest-even binary16 (overflow to infinity,
subnormals and signed zero included). The bridge moves inputs to the device and outputs back for each call, uses synchronous execution
and deterministic reduction order, and releases all temporary device memory on success or
failure. `dot` and full reductions currently use one GPU thread; this layer targets correct
offload rather than maximum throughput. Unary/binary elementwise kernels, matmul, dot, full and
axis reductions and softmax are supported. Binary broadcast kernels support up to 8 dimensions:
in explicit `"cuda"` mode a higher-rank binary operation traps as unsupported, while `"auto"`
mode keeps such an operation on the CPU.

Build to a static library:
```bash
axc build bcl/src/Cuda/Cuda.axproj
```
Scripts discover and build this project automatically through its `.axproj` reference from Tensor.
The GPU DebugAudit suite is `test/Valid/CudaGpuAudit/CudaGpuAudit.axproj`.

### `src/Tensor` — `Axiom.BCL.Tensor`
TensorFlow-like tensor library written entirely in AXIOM (no VB interop). Provides immutable
FP64, FP32 and FP16 tensor objects with identical operator suites, NumPy/TensorFlow-style
trailing-axis broadcasting and deterministic traps on invalid shapes/indices.

Representation:
- `F64Tensor = (Tuple (Vec Int) (Vec F64))`, `F32Tensor = (Tuple (Vec Int) (Vec F32))` and
  `F16Tensor = (Tuple (Vec Int) (Vec U16))` as `[shape, flat row-major data]`. Rank-0 tensors
  are scalars (empty shape, one value).
- FP16 elements are IEEE 754 binary16 bit patterns in `U16`. Use `f16_encode(f64)` and
  `f16_decode(bits)` (or the tensor casts) rather than interpreting `U16` as an arithmetic value.
  The current LLVM backend lowers `U16` as signed 16-bit storage, so raw bits at or above 32768
  can appear negative through `toInt`; use `f16_decode` or normalize with `(+ raw 65536)`. Raw
  bit literals above 32767 can be written `(toU16 49152)`.
- Every operator returns a new tensor and copies shape/data (functional semantics). F16
  arithmetic uses F32 intermediates and rounds each visible result to binary16 with ties-to-even;
  subnormals, signed zero, infinity and NaN follow IEEE binary16.

Public AXIOM API (each name exists with `_f64`, `_f32` and `_f16`, e.g. `tensor_f64_matmul` /
`tensor_f32_matmul` / `tensor_f16_matmul`):
- Creation: `new(shape, values)`, `zeros`, `ones`, `full`, `scalar`, `vector`, `eye(n)`,
  `arange(start, stop, step)`, `from_rows(rows)`
- Metadata / cast: `shape`, `ndim`, `size`, `dtype` (`"F64"`/`"F32"`/`"F16"`), `to_vec`, `item`,
  `tensor_f64_to_f32`, `tensor_f32_to_f64`, `tensor_f64_to_f16`, `tensor_f32_to_f16`,
  `tensor_f16_to_f64`, `tensor_f16_to_f32`, plus `f16_encode` / `f16_decode`
- Binary (broadcasting): `add`, `sub`, `mul`, `div`, `maximum`, `minimum`, `pow`
- Unary / activations: `neg`, `abs`, `sqrt`, `exp`, `log`, `sin`, `cos`, `square`,
  `reciprocal`, `relu`, `sigmoid`, `tanh`, `softmax` (last axis, max-subtracted)
- Linear algebra: `matmul` (rank-2), `dot` (rank-1 -> rank-0), `transpose` (reverses axes),
  `reshape` (supports one `-1` dimension)
- Reductions: `reduce_sum`, `reduce_mean`, `reduce_max`, `reduce_min`, `reduce_prod`
  (all-element -> rank-0); `sum_axis`, `mean_axis`, `max_axis`, `min_axis` (remove axis,
  negative axes allowed)
- Indexing: `at(indices)` (negative indices allowed), `slice(starts, sizes)`, `row(i)`,
  `concat(other, axis)`
- Comparison: `all_equal`, `all_close(rtol, atol)`. F64 takes F64 tolerances, F32 takes F32,
  and F16 takes F64 tolerances compared against decoded values.

`tensor_f16_new` and other F16 constructors take `(Vec U16)` raw bits, while casts accept
F64/F32 tensors. `tensor_f16_scalar(value U16)` and `tensor_f16_item` use raw bits;
`tensor_f16_arange` takes F64 bounds and quantizes bounds/step to FP16. F16 binary kernels also
support at most rank 8 on CUDA, with the same strict/auto behavior as the other precisions.

Build:
```bash
axc build bcl/src/Tensor/Tensor.axproj
```
Outputs `bcl/src/Tensor/bin/Axiom.BCL.Tensor.{ll,obj,lib}` (the library does not depend on the
CSV/DataFrame/Stats layers; it references `Axiom.BCL.Cuda`, whose runtime dependency is optional).

Compute backend: `tensor_backend()` reports `"cpu"`, `"cuda"` or `"auto"` and
`tensor_set_backend(mode)` changes the process-wide mode for subsequent calls. The default is
`"cpu"`. `"cuda"` requires a usable CUDA device and NVRTC and traps on runtime failures; `"auto"`
uses CUDA when available and eligible, otherwise the original CPU path. Selection affects
elementwise binary/unary operations, matmul/dot, full and axis reductions, and softmax for F64,
F32 and F16. Creation, layout changes, slicing, concatenation, indexing and comparisons stay on
the CPU. F16 CUDA arithmetic uses float intermediates and binary16 rounding just like the CPU
path. Tensors remain ordinary host-memory values: each GPU operation uploads its inputs and
downloads its result. Traps are validated before backend dispatch, so both paths enforce the same shape and
index rules. CPU and CUDA results are reproducible on a given backend but are not guaranteed to be
bit-identical; compare them with `all_close` and appropriate tolerances. CUDA error paths never
silently resume on the CPU after a GPU operation has started.

Demo/test projects: `demo/TensorAxiom/TensorDemo.axproj` (AXIOM library referencing this
project and exporting VB-friendly wrappers plus an AXIOM selfcheck) and
`demo/VbTensorDemo/VbTensorDemo.vbproj` (VB.NET consumer verifying creation, broadcasting,
elementwise/unary ops, matmul, transpose/reshape, reductions, slicing/concat, softmax,
broadcast bias + MLP forward pass, and FP32 rounding semantics).

### `src/KMeans` — `Axiom.BCL.KMeans`
Tensor-based K-Means clustering built on `Axiom.BCL.Tensor` (`references: ["../Tensor/Tensor.axproj"]`).
Squared distances are computed by tensor broadcasting (`reshape X [n 1 d]`, centroids `[1 k d]`,
subtract, square, `sum_axis 2` -> `[n k]`); centroid updates use column masks and `sum_axis`/scaling;
initialization is k-means++ with a deterministic LCG PRNG seeded by the caller.

Public AXIOM API:
- `kmeans_dist2(x, centroids) -> F64Tensor [n k]`
- `kmeans_assign(x, centroids) -> (Vec Int)` labels (argmin distance per row)
- `kmeans_inertia(x, centroids, labels) -> F64` (sum of squared distances)
- `kmeans_kmeanspp_init(x, k, seed) -> F64Tensor [k d]`
- `kmeans_update_centroids(x, labels, k, old_centroids) -> F64Tensor [k d]` (empty clusters keep old centroid)
- `kmeans_fit_tensor(x, k, max_iters, seed)` and `kmeans_fit(x_flat, n, d, k, max_iters, seed)`
  return `(Tuple (Vec Int) (Vec F64) F64 Int)` = (labels, centroids flat row-major, inertia, iterations)
- `kmeans_predict_tensor(x, centroids) -> (Vec Int)`, `kmeans_predict(x_flat, n, d, centroids_flat, k) -> (Vec Int)`

Traps on invalid ranks/shapes, `k` outside `[1, n]`, empty input, `max_iters < 1`, mismatched lengths,
and out-of-range labels.

Build:
```bash
axc build bcl/src/KMeans/KMeans.axproj
```
Outputs `bcl/src/KMeans/bin/Axiom.BCL.KMeans.{ll,obj,lib}`.

Demo/test projects: `demo/KMeansAxiom/KMeansDemo.axproj` (reads `demo/bezdekIris.csv` through
`Axiom.BCL.DataFrame`/`Csv`, exposes fit/predict/purity APIs) and
`demo/VbKMeansDemo/VbKMeansDemo.vbproj` (VB.NET checks WCSS recomputation, assignment optimality,
purity, prediction consistency, determinism and k=2/k=3 inertia ordering; reported inertia 78.8514,
purity 0.8933 for k=3).

### `src/Mlp` — `Axiom.BCL.Mlp`
Tensor-based multilayer perceptron built on `Axiom.BCL.Tensor` (`references: ["../Tensor/Tensor.axproj"]`).
Architecture: input `[batch, in_dim]` -> dense W1/b1 -> hidden activation (0 = tanh, 1 = sigmoid) ->
dense W2/b2 -> softmax. Loss is softmax cross-entropy; training is full-batch gradient descent via
backpropagation using tensor matmul/transpose/broadcast arithmetic. Deterministic Xavier-uniform
initialization seeded by the caller.

Model value: `MlpModel = (Tuple F64Tensor F64Tensor F64Tensor F64Tensor Int)` = `(W1, b1, W2, b2, hidden_act)`.
Public AXIOM API:
- `mlp_model_init(in_dim, hidden_dim, out_dim, hidden_act, seed) -> MlpModel`
- `mlp_w1`, `mlp_b1`, `mlp_w2`, `mlp_b2`, `mlp_hidden_act` accessors
- `mlp_forward_logits(model, x)`, `mlp_predict_proba(model, x)`
- `mlp_one_hot(labels, classes) -> F64Tensor`
- `mlp_cross_entropy(probs, y) -> F64`, `mlp_loss(model, x, y) -> F64`
- `mlp_predict(model, x) -> (Vec Int)`, `mlp_accuracy(model, x, labels) -> F64`
- `mlp_train_step(model, x, y, lr) -> MlpModel`, `mlp_fit(model, x, y, epochs, lr) -> MlpModel`

Build:
```bash
axc build bcl/src/Mlp/Mlp.axproj
```
Outputs `bcl/src/Mlp/bin/Axiom.BCL.Mlp.{ll,obj,lib}`.

Demo/test projects: `demo/MlpTensorAxiom/MlpTensorDemo.axproj` (reads `demo/bezdekIris.csv` via
DataFrame, standardizes features with tensor ops, stratified 120/30 split, trains/evaluates MLP and
returns metrics/confusion data) and `demo/VbMlpTensorDemo/VbMlpTensorDemo.vbproj` (VB.NET checks XOR
selfcheck, loss decrease, accuracy, confusion matrix, probability normalization/argmax and determinism;
4->16 tanh->3, 600 epochs, lr 0.5, seed 42 reaches ~98.3% train / ~96.7% test accuracy on the 120/30 split).

### `src/FuzzyCmeans` — `Axiom.BCL.FuzzyCmeans`
Tensor-based Fuzzy C-Means (FCM) clustering built on `Axiom.BCL.Tensor` (`references: ["../Tensor/Tensor.axproj"]`).
Membership matrix `U` has shape `[n c]` with values in `[0,1]` and rows summing to 1; fuzzifier `m > 1`.
Centers `v_j = sum_i u_ij^m x_i / sum_i u_ij^m`; memberships `u_ij = (max(d2_ij, 1e-12))^(-1/(m-1))`
normalized per row; objective `J_m = sum_i sum_j u_ij^m ||x_i - v_j||^2`. Squared distances use tensor
broadcast subtraction/square/`sum_axis`, center/membership updates use `matmul`/`transpose`/`pow`/
row-column sums, and initialization is deterministic positive random rows normalized per row using
a caller-supplied LCG seed.

Public AXIOM API:
- `fcm_init_memberships(n, c, seed) -> F64Tensor [n c]`
- `fcm_dist2(x, centers) -> F64Tensor [n c]`
- `fcm_update_centers(x, u, m) -> F64Tensor [c d]`
- `fcm_update_memberships(dists, m) -> F64Tensor [n c]`
- `fcm_objective(x, centers, u, m) -> F64`
- `fcm_fit_tensor(x, c, m, max_iters, eps, seed)` and `fcm_fit(x_flat, n, d, c, m, max_iters, eps, seed)`
  return `(Tuple (Vec F64) (Vec F64) F64 Int)` = (memberships flat `[n*c]`, centers flat `[c*d]`, objective, iterations)
- `fcm_predict_memberships_tensor(x, centers, m) -> F64Tensor`, `fcm_predict_memberships(x_flat, n, d, centers_flat, c, m) -> (Vec F64)`
- `fcm_predict_labels(x_flat, n, d, centers_flat, c, m) -> (Vec Int)`, `fcm_memberships_to_labels(u_flat, n, c) -> (Vec Int)`

Traps on invalid ranks/shapes, `c` outside `[1, n]`, `m <= 1`, `max_iters < 1`, negative `eps`, and length mismatches.

Build:
```bash
axc build bcl/src/FuzzyCmeans/FuzzyCmeans.axproj
```
Outputs `bcl/src/FuzzyCmeans/bin/Axiom.BCL.FuzzyCmeans.{ll,obj,lib,h}`.

Demo/test projects: `demo/FuzzyCmeansAxiom/FuzzyCmeansDemo.axproj` (reads `demo/bezdekIris.csv` through
`Axiom.BCL.DataFrame`/`Csv`, exposes fit/labels/predict/purity APIs and a synthetic selfcheck) and
`demo/VbFuzzyCmeansDemo/VbFuzzyCmeansDemo.vbproj` (VB.NET verifies membership rows sum to 1, argmax labels,
independently recomputed fuzzy weighted centers and objective, purity, prediction and same-seed determinism;
Iris `c=3, m=2, max_iters=100, eps=1e-6, seed=7`: objective `60.505710629536594`, 35 iterations,
cluster sizes 50/40/60, purity `0.8933333333333333`).

### `src/Dbscan` — `Axiom.BCL.Dbscan`
Tensor-based DBSCAN density clustering built on `Axiom.BCL.Tensor` (`references: ["../Tensor/Tensor.axproj"]`).
The pairwise squared Euclidean distance matrix `[n n]` is computed with tensor broadcasting
(`reshape X [n 1 d] - reshape X [1 n d]`, square, `sum_axis 2`). A point is a core point when its
epsilon-neighborhood (distance `<= eps`, including itself) has at least `min_pts` points; core points
are expanded deterministically into clusters, border points join a same-cluster core point's cluster,
and remaining points are labeled noise `-1`.

Public AXIOM API:
- `dbscan_dist2(x) -> F64Tensor [n n]`
- `dbscan_region_query(dist2, point, eps) -> (Vec Int)` (sorted neighbor indices within `eps`)
- `dbscan_fit_tensor(x, eps, min_pts)` and `dbscan_fit(x_flat, n, d, eps, min_pts)`
  return `(Tuple (Vec Int) Int)` = (labels with `-1` noise and clusters `0..k-1`, cluster count `k`)

Traps on invalid ranks/shapes, non-square distance matrix, point index out of range, `eps < 0`,
`min_pts < 1`, and length mismatches.

Build:
```bash
axc build bcl/src/Dbscan/Dbscan.axproj
```
Outputs `bcl/src/Dbscan/bin/Axiom.BCL.Dbscan.{ll,obj,lib,h}`.

Demo/test projects: `demo/DbscanAxiom/DbscanDemo.axproj` (reads `demo/bezdekIris.csv` via DataFrame/CSV,
exposes fit/purity APIs and a synthetic selfcheck) and `demo/VbDbscanDemo/VbDbscanDemo.vbproj` (VB.NET
independently validates core/border/noise/connectivity properties, purity, determinism and a second
parameter set; Iris `eps=0.4, min_pts=4`: 4 clusters, 25 noise, 125 clustered, purity `0.976`;
`eps=0.3, min_pts=2`: 21 clusters, 43 noise, purity `106/107`).

### `src/Hclust` — `Axiom.BCL.Hclust`
Tensor-based agglomerative hierarchical clustering and dendrogram library built on `Axiom.BCL.Tensor`
(`references: ["../Tensor/Tensor.axproj"]`). The `[n n]` squared Euclidean distance matrix is computed with
tensor broadcasting (`hclust_dist2`); linkage construction scans the closest active pair deterministically
and applies Lance-Williams updates for four methods:
`0 = single` (minimum distance), `1 = complete` (maximum distance), `2 = average` (UPGMA, arithmetic mean
of distances), `3 = Ward` (squared-distance minimum-variance formula with `sqrt` merge distance).
Linkage output is a flat row-major `[(n-1) x 4]` matrix
`(left_child_id, right_child_id, merge_distance, cluster_size)`: leaves are node ids `0..n-1`, merge `r`
creates node id `n+r`, and merge distances are non-decreasing.

Public AXIOM API:
- `hclust_dist2(x) -> F64Tensor [n n]`
- `hclust_linkage_tensor(x, method) -> F64Tensor [(n-1) 4]`
- `hclust_linkage(x_flat, n, d, method) -> (Vec F64)` flat linkage matrix
- `hclust_cut_k(linkage, n, k) -> (Vec Int)` cut dendrogram into exactly `k` clusters (`1 <= k <= n`);
  labels `0..k-1` assigned in order of first leaf appearance
- `hclust_cut_height(linkage, n, height) -> (Vec Int)` merge all linkage rows with distance `<= height`
  and return cluster labels

Traps on invalid ranks/shapes, empty data, invalid method code, mismatched flat array lengths,
invalid linkage length, and `k` outside `[1, n]`.

Build:
```bash
axc build bcl/src/Hclust/Hclust.axproj
```
Outputs `bcl/src/Hclust/bin/Axiom.BCL.Hclust.{ll,obj,lib,h}`.

Demo/test projects: `demo/HclustAxiom/HclustDemo.axproj` (reads `demo/bezdekIris.csv` through
`Axiom.BCL.DataFrame`/`Csv` and exports linkage/cut/purity APIs plus a synthetic selfcheck) and
`demo/VbHclustDemo/VbHclustDemo.vbproj` (VB.NET verifies dendrogram structure, child ids, merge sizes,
non-decreasing distances, root size 150, cuts by k and height, determinism, and all four linkage methods;
average linkage on Iris `k=3`: sizes 50/64/36, purity `0.9066666666666666`, last merge distance
`4.062682686118028`; single/complete/ward k=3 purities `0.68`, `0.84`, `0.8933333333333333`).

### `src/Tsne` — `Axiom.BCL.Tsne`
Tensor-based t-SNE dimensionality reduction built on `Axiom.BCL.Tensor` (`references: ["../Tensor/Tensor.axproj"]`).
`tsne_pairwise_d2` computes the `[n n]` pairwise squared Euclidean distance matrix with tensor broadcasting.
`tsne_affinities(d2, perplexity)` binary-searches the Gaussian precision `beta_i` per point so the conditional
distribution `p_{j|i} ~ exp(-beta_i d2_ij)` has entropy `log(perplexity)`, then symmetrizes
`P_ij = (p_{j|i}+p_{i|j})/(2n)`. `tsne_fit_tensor` initializes `Y [n 2]` deterministically (LCG uniform in
`[-1e-4, 1e-4]`) and minimizes `KL(P || Q)` with Student-t low-dimensional similarities
`Q_ij = w_ij / sum_{a!=b} w_ab`, `w_ij = (1 + ||y_i-y_j||^2)^(-1)`, using early exaggeration 12 (first third
of iterations, momentum 0.5) then exaggeration 1 and momentum 0.8.

Public AXIOM API:
- `tsne_pairwise_d2(x) -> F64Tensor [n n]`
- `tsne_affinities(d2, perplexity) -> F64Tensor [n n]`
- `tsne_fit_tensor(x, perplexity, max_iters, learning_rate, seed)` and
  `tsne_fit(x_flat, n, d, perplexity, max_iters, learning_rate, seed)` return
  `(Tuple (Vec F64) F64)` = (embedding flat `[n*2]`, final KL divergence)

Traps on invalid ranks/shapes, `n < 2`, perplexity outside `(0, n-1)`, `max_iters < 1`,
non-positive learning rate, and length mismatch.

Build:
```bash
axc build bcl/src/Tsne/Tsne.axproj
```
Outputs `bcl/src/Tsne/bin/Axiom.BCL.Tsne.{ll,obj,lib,h}`.

Demo/test projects: `demo/TsneAxiom/TsneDemo.axproj` (reads `demo/bezdekIris.csv` via DataFrame/CSV and
exports affinity/embedding APIs plus a synthetic selfcheck) and
`demo/VbTsneDemo/VbTsneDemo.vbproj` (verifies affinity symmetry/non-negativity/unit sum, embedding finiteness
and non-degeneracy, determinism, and 2D cluster structure; `perplexity=30, max_iters=600, lr=50, seed=42`:
KL `0.13893515778377455`, centroid accuracy `0.9466666666666667`, 5-NN agreement `0.9533333333333334`).

### `src/Umap` — `Axiom.BCL.Umap`
Tensor-based UMAP-style dimensionality reduction built on `Axiom.BCL.Tensor` (`references: ["../Tensor/Tensor.axproj"]`).
`umap_fuzzy_graph(x, n_neighbors)` builds a fuzzy simplicial-set graph: k-nearest neighbors per point,
local connectivity `rho_i` = nearest-neighbor distance, binary search of `sigma_i` so that
`sum_j exp(-max(d_ij-rho_i,0)/sigma_i) = log2(k)`, directed memberships `v_{j|i}`, and fuzzy union
`w_ij = v_{j|i}+v_{i|j}-v_{j|i}*v_{i|j}`. `umap_fit_tensor` initializes `Y [n 2]` deterministically
(LCG uniform in `[-0.1, 0.1]`) and minimizes the fuzzy cross-entropy with the UMAP default low-dimensional
curve (`min_dist=0.1, spread=1.0`): `q_ij = 1/(1 + a*d_ij^(2b))`, `a = 1.5769434603113077`,
`b = 0.8950608781227859`, full-batch momentum gradient descent (momentum 0.9) with per-point gradient-norm
clipping to 1.0.

Public AXIOM API:
- `umap_dist2(x) -> F64Tensor [n n]`
- `umap_fuzzy_graph(x, n_neighbors) -> F64Tensor [n n]`
- `umap_fit_tensor(x, n_neighbors, max_iters, learning_rate, seed)` and
  `umap_fit(x_flat, n, d, n_neighbors, max_iters, learning_rate, seed)` return
  `(Tuple (Vec F64) F64)` = (embedding flat `[n*2]`, final fuzzy cross-entropy)

Traps on invalid ranks/shapes, `n < 2`, `n_neighbors` outside `[2, n-1]`, `max_iters < 1`,
non-positive learning rate, and length mismatch.

Build:
```bash
axc build bcl/src/Umap/Umap.axproj
```
Outputs `bcl/src/Umap/bin/Axiom.BCL.Umap.{ll,obj,lib,h}`.

Demo/test projects: `demo/UmapAxiom/UmapDemo.axproj` (reads `demo/bezdekIris.csv` via DataFrame/CSV and
exports fuzzy-graph/embedding APIs plus a synthetic selfcheck) and
`demo/VbUmapDemo/VbUmapDemo.vbproj` (verifies graph symmetry/diagonal/weight bounds/total weight, embedding
quality, determinism, and a second parameter set; `n_neighbors=15, max_iters=300, lr=0.1, seed=42`:
graph total weight `922.0247902356496`, loss `854.8430232092066`, centroid accuracy `0.9666666666666667`,
5-NN agreement `0.956`).

### `src/NetCdf` — `Axiom.BCL.NetCdf`
AXIOM-only NetCDF classic (CDF-1 / CDF-2) reader/writer built on `Axiom.BCL.DataFrame`
(`references: ["../DataFrame/DataFrame.axproj"]`). It loads DataFrames from NetCDF files
and writes DataFrames as NetCDF files so a DataFrame (including one loaded from NetCDF)
can serve as the unified data source for BCL algorithms.

File format support:
- Reader: CDF-1 (version 1) and CDF-2 (64-bit offset, version 2), fixed and record
  (unlimited-dimension, interleaved) variables, all classic numeric types
  (`NC_BYTE`, `NC_SHORT`, `NC_INT`, `NC_FLOAT`, `NC_DOUBLE`) plus `NC_CHAR`, global and
  variable attributes (skipped/validated), big-endian byte order.
- Writer: CDF-1 with dimension `row` (fixed length, or unlimited/record when `nrow = 0`),
  optional `strlen` dimension for text columns; numeric columns become 1-D `NC_INT`
  (all cells canonical 32-bit integers) or `NC_DOUBLE` (all cells parse as F64) variables,
  other columns become 2-D `NC_CHAR` `[row, strlen]` variables with NUL padding.
- DataFrame mapping on read: 1-D variables become columns named after the variable;
  rank>=2 numeric variable `v` expands into columns `v_0`, `v_1`, ...; 2-D `NC_CHAR`
  variables become trimmed string columns; numeric cells are formatted with AXIOM's
  canonical shortest round-trip form.

Public AXIOM API:
- `nc_is_netcdf(path) -> Bool`, `nc_version(path) -> Int`
- `nc_var_names(path) -> (Vec Str)`, `nc_dim_names(path) -> (Vec Str)`,
  `nc_dim_len(path, name) -> Int`
- `nc_read_var_f64(path, name) -> (Vec F64)`, `nc_read_var_int(path, name) -> (Vec Int)`,
  `nc_read_var_str(path, name) -> (Vec Str)`
- `nc_read_df(path) -> DataFrame`, `nc_write_df(path, df) -> Unit`
- `nc_read_f64_matrix(path, columns) -> (Vec F64)` (row-major feature matrix of named columns)

Binary support added to the AXIOM runtime/prelude for this library:
`read_binary`, `write_binary`, `str_to_bytes`, `bytes_slice_str`, `bytes_push_*!`
(`u8`/`u16`/`u32`/`i32`/`i64`/`f32`/`f64`/`bytes`/`str`) and `bytes_get_*`
(`u8`/`i8`/`u16`/`i16`/`u32`/`i32`/`i64`/`f32`/`f64`) big-endian codecs operating on
`(Vec Int)` byte buffers.

Build:
```bash
axc build bcl/src/NetCdf/NetCdf.axproj
```
Outputs `bcl/src/NetCdf/bin/Axiom.BCL.NetCdf.{ll,obj,lib,h}`.

Demo/test projects: `demo/NetCdfAxiom/NetCdfDemo.axproj` (writes Iris CSV DataFrame as
NetCDF, reloads it, exposes DataFrame metadata/column/algorithm APIs plus a synthetic
round-trip selfcheck) and `demo/VbNetCdfDemo/VbNetCdfDemo.vbproj` (independently parses
the generated classic file, writes external CDF-1/CDF-2/record files for the AXIOM reader,
and verifies Stats t-tests and K-Means on the NetCDF-loaded DataFrame match the CSV path).

### `src/Pca` — `Axiom.BCL.Pca`
Tensor-based Principal Component Analysis built on `Axiom.BCL.Tensor` (`references: ["../Tensor/Tensor.axproj"]`).
Centers columns, computes the sample covariance matrix (divisor `n-1`, or `1` when `n=1`), runs a symmetric
Jacobi eigendecomposition, sorts eigenvalues descending, and projects `(X - mean) * loadings^T`.

Public AXIOM API:
- `pca_covariance_tensor(x) -> F64Tensor [d d]`
- `pca_eigen_sym_tensor(a) -> (Tuple F64Tensor F64Tensor)` = (eigenvalues desc `[d]`, eigenvector rows `[d d]`)
- `pca_fit_tensor(x, k)` and flat `pca_fit(x_flat, n, d, k)` return
  `(scores, loadings, mean, explained_variance_ratio, eigenvalues)`; tensors are `[n k]`, `[k d]`, `[d]`, `[k]`, `[k]`
- `pca_transform_tensor(x, mean, loadings)` and flat `pca_transform(x_flat, n, d, k, mean, loadings) -> (Vec F64)`

Traps on invalid ranks/shapes, `n < 1`, `d < 1`, `k` outside `[1, d]`, non-square eigen input, and length mismatches.

Build:
```bash
axc build bcl/src/Pca/Pca.axproj
```
Outputs `bcl/src/Pca/bin/Axiom.BCL.Pca.{ll,obj,lib,h}`.

Demo/test projects: `demo/PcaTensorAxiom/PcaTensorDemo.axproj` (Iris PCA fit/covariance/transform APIs plus a
synthetic selfcheck) and `demo/VbPcaTensorDemo/VbPcaTensorDemo.vbproj` (verifies covariance against an independent
computation, eigenvalue spectrum `4.228241706034862 / 0.24267074792863316 / 0.07820950004291868 / 0.02383509297345014`,
orthonormal loadings, explained variance `0.9776852063187949` for `k=2`, zero-mean unit-variance scores and
transform consistency).

### `src/Nmf` — `Axiom.BCL.Nmf`
Tensor-based Non-negative Matrix Factorization built on `Axiom.BCL.Tensor` (`references: ["../Tensor/Tensor.axproj"]`).
Minimizes `0.5 * ||V - W H||_F^2` with Lee-Seung multiplicative updates:
`H <- H * (W^T V) / (W^T W H + eps)`, `W <- W * (V H^T) / (W H H^T + eps)`. Initialization is deterministic
(LCG seeded by the caller, scaled by `sqrt(mean(V)/k)`), so identical inputs/parameters/seed give identical factors.

Public AXIOM API:
- `nmf_fit_tensor(v, k, max_iters, tol, seed)` and flat `nmf_fit(v_flat, m, n, k, max_iters, tol, seed)` return
  `(W, H, final_loss, iterations)`; tensor `W [m k]`, `H [k n]`; `tol > 0` enables relative-improvement early stop
- `nmf_loss_tensor(v, w, h) -> F64`, `nmf_loss(v, w, h, m, n, k) -> F64`
- `nmf_reconstruct_tensor(w, h) -> F64Tensor [m n]`, `nmf_reconstruct(w, h, m, n, k) -> (Vec F64)`

Traps on invalid ranks/shapes, non-positive dimensions, `max_iters < 1`, negative input entries, length mismatches.

Build:
```bash
axc build bcl/src/Nmf/Nmf.axproj
```
Outputs `bcl/src/Nmf/bin/Axiom.BCL.Nmf.{ll,obj,lib,h}`.

Demo/test projects: `demo/NmfAxiom/NmfDemo.axproj` (Iris factorization + generic array fit/reconstruct APIs plus a
synthetic selfcheck) and `demo/VbNmfDemo/VbNmfDemo.vbproj` (verifies non-negativity, determinism, loss/reconstruction
consistency with an independent computation, convergence on an exact rank-2 matrix and loss decrease on Iris).

### `src/Linreg` — `Axiom.BCL.Linreg`
Tensor-based linear and polynomial least-squares fitting built on `Axiom.BCL.Tensor`
(`references: ["../Tensor/Tensor.axproj"]`). Solves normal equations `(X^T X + ridge*I) beta = X^T y` with
Gaussian elimination and partial pivoting; reports `r2 = 1 - SSE/SST` and `rmse = sqrt(SSE/n)`.

Public AXIOM API:
- `linreg_simple_fit(x, y) -> (intercept, slope, r2)`, `linreg_simple_predict(xs, a, b) -> (Vec F64)`,
  `linreg_simple_fit_tensor(x, y) -> (Tuple F64 F64 F64)`
- `linreg_lstsq(x, y, n, p, ridge)` and `linreg_lstsq_tensor(x, y, ridge)` -> `(beta, fitted, r2, rmse)` for a
  design matrix `X [n p]` (add an intercept column yourself if needed)
- `linreg_fit(x, y, n, p, ridge)` and `linreg_fit_tensor(x, y, ridge)` -> `(beta, fitted, r2, rmse)` with an
  automatic intercept (`beta` length `p+1`, ridge does not penalize the intercept)
- `linreg_predict(x, n, p, beta)` / `linreg_predict_tensor(x, beta)` (intercept model),
  `linreg_predict_design(x, n, p, beta)` / `linreg_predict_design_tensor(x, beta)`
- `linreg_polyfit(x, y, degree) -> (coeffs ascending c0..c_degree, r2, rmse)` and `linreg_polyval(x, coeffs) -> (Vec F64)`

Traps on invalid ranks/shapes, mismatched lengths, too few points, zero x variance in simple regression,
`ridge < 0`, and singular/ill-conditioned systems.

Build:
```bash
axc build bcl/src/Linreg/Linreg.axproj
```
Outputs `bcl/src/Linreg/bin/Axiom.BCL.Linreg.{ll,obj,lib,h}`.

Demo/test projects: `demo/LinregAxiom/LinregDemo.axproj` (Iris simple/multiple regression plus generic array
fit/predict/poly APIs and a synthetic selfcheck) and `demo/VbLinregDemo/VbLinregDemo.vbproj` (verifies exact
linear/polynomial recovery, ridge regression against an independent normal-equation solver, and Iris simple/multiple
regression parity).

### `src/Ridge` — `Axiom.BCL.Ridge`
Ridge regression (`min ||y - b0 - X beta||^2 + alpha * ||beta||^2`, intercept unpenalized) built on
`Axiom.BCL.Tensor` (`references: ["../Tensor/Tensor.axproj"]`). Features are centered and the normal equations
`(Z^T Z + alpha * I) beta = Z^T y_c` are solved by Gaussian elimination with partial pivoting; optional
standardization penalizes standardized coefficients and maps beta/intercept back to the original scale.

Public AXIOM API:
- `ridge_fit(x, y, n, p, alpha)` and `ridge_fit_standardized(x, y, n, p, alpha)` ->
  `(beta, intercept, fitted, r2, rmse)`
- `ridge_predict(x, n, p, beta, intercept) -> (Vec F64)`
- `ridge_fit_path(x, y, n, p, alphas) -> (betas per alpha, intercepts, r2 per alpha)`
- `ridge_fit_tensor(x, y, alpha)` / `ridge_fit_standardized_tensor(x, y, alpha)` ->
  `(beta tensor, intercept, fitted tensor, r2, rmse)`;
  `ridge_predict_tensor(x, beta, intercept) -> F64Tensor`

Traps on non-positive dimensions, `alpha < 0`, mismatched lengths and singular/ill-conditioned normal equations.

Build: `axc build bcl/src/Ridge/Ridge.axproj` -> `bcl/src/Ridge/bin/Axiom.BCL.Ridge.{ll,obj,lib,h}`.

### `src/Lasso` — `Axiom.BCL.Lasso`
Lasso regression (`min (1/(2n)) ||y - b0 - X beta||^2 + alpha * ||beta||_1`, intercept unpenalized) built on
`Axiom.BCL.Tensor` (`references: ["../Tensor/Tensor.axproj"]`). Features are standardized internally, solved by
cyclic coordinate descent with soft-thresholding (`beta_j <- soft_threshold(rho_j, alpha) / d_j`) and mapped back
to the original scale; zero-variance features receive coefficient 0.

Public AXIOM API:
- `lasso_fit(x, y, n, p, alpha, max_iters, tol) -> (beta, intercept, fitted, r2, rmse, iterations)`
- `lasso_fit_path(x, y, n, p, alphas, max_iters, tol) -> (betas per alpha, intercepts, iterations per alpha)`
- `lasso_predict(x, n, p, beta, intercept) -> (Vec F64)`
- `lasso_fit_tensor(x, y, alpha, max_iters, tol) -> (beta tensor, intercept, fitted tensor, r2, rmse, iterations)`;
  `lasso_predict_tensor(x, beta, intercept) -> F64Tensor`

Traps on non-positive dimensions, `alpha < 0`, `max_iters < 1`, `tol < 0`, mismatched lengths and empty alpha paths.

Build: `axc build bcl/src/Lasso/Lasso.axproj` -> `bcl/src/Lasso/bin/Axiom.BCL.Lasso.{ll,obj,lib,h}`.

### `src/Logistic` — `Axiom.BCL.Logistic`
Binary and multinomial logistic regression built on `Axiom.BCL.Tensor`
(`references: ["../Tensor/Tensor.axproj"]`). Binary sigmoid logistic regression uses L2-penalized
mean negative log-likelihood (intercept unpenalized) with standardized-feature Newton-Raphson steps and
backtracking line search; multinomial softmax regression uses full-batch gradient descent with backtracking.

Public AXIOM API (binary, labels 0/1):
- `logreg_fit(x, labels, n, p, l2, max_iters, tol) -> (coef, intercept, proba, log_loss, iterations)`
- `logreg_predict_proba(x, n, p, coef, intercept) -> (Vec F64)`,
  `logreg_predict(x, n, p, coef, intercept, threshold) -> (Vec Int)`,
  `logreg_accuracy(x, labels, n, p, coef, intercept, threshold) -> F64`,
  `logreg_log_loss(labels, proba, n) -> F64`
- Tensor: `logreg_fit_tensor`, `logreg_predict_proba_tensor`, `logreg_predict_tensor`

Public AXIOM API (multiclass):
- `logreg_fit_multiclass(x, labels, n, p, classes, l2, max_iters, tol) ->
  (weights [classes*p] class-major, bias [classes], proba [n*classes], log_loss, iterations)`
- `logreg_predict_proba_multiclass`, `logreg_predict_multiclass`, `logreg_accuracy_multiclass`,
  `logreg_log_loss_multiclass`
- Tensor: `logreg_fit_multiclass_tensor`, `logreg_predict_proba_multiclass_tensor`,
  `logreg_predict_multiclass_tensor`

Traps on invalid dimensions/regularization/iteration/tol arguments, mismatched lengths and out-of-range labels.

Build: `axc build bcl/src/Logistic/Logistic.axproj` -> `bcl/src/Logistic/bin/Axiom.BCL.Logistic.{ll,obj,lib,h}`.

### `src/Svm` — `Axiom.BCL.Svm`
Support vector machines and epsilon-support vector regression built on `Axiom.BCL.Tensor`
(`references: ["../Tensor/Tensor.axproj"]`). Kernels: 0 = linear, 1 = RBF `exp(-gamma * ||x-z||^2)`.
Binary C-SVC uses sequential minimal optimization (SMO) with deterministic LCG fallback; multiclass uses
one-vs-rest binary models; epsilon-SVR solves `max_beta -1/2 beta^T K beta + y^T beta - eps*||beta||_1`
subject to `sum beta = 0`, `beta in [-C, C]` by exact two-coordinate dual ascent.

Model layouts:
- Binary SVM: `(support_vectors [m*p], alpha [m], y_sign [m], bias, kernel, gamma)`
- Multiclass SVM: `(per-class support_vectors, alpha, y_sign, bias, kernel, gamma)`
- SVR: `(support_vectors [m*p], beta [m], bias, kernel, gamma, iterations)`

Public AXIOM API:
- `svm_kernel_matrix(x, n, p, kernel, gamma) -> (Vec F64)`
- `svm_fit_binary(x, labels, n, p, kernel, gamma, c, tol, max_passes, seed)`,
  `svm_decision(x, n, p, model) -> (Vec F64)`,
  `svm_predict_binary(x, n, p, model) -> (Vec Int)`,
  `svm_accuracy_binary(labels, preds) -> F64`
- `svm_fit_multiclass(x, labels, n, p, classes, kernel, gamma, c, tol, max_passes, seed)`,
  `svm_predict_multiclass(x, n, p, classes, model) -> (Vec Int)`,
  `svm_accuracy_multiclass(labels, preds) -> F64`
- `svr_fit(x, y, n, p, kernel, gamma, c, eps, max_iters, tol)`,
  `svr_predict(x, n, p, model) -> (Vec F64)`
- Tensor: `svm_fit_binary_tensor`, `svm_predict_binary_tensor`, `svm_fit_multiclass_tensor`,
  `svm_predict_multiclass_tensor`, `svr_fit_tensor`, `svr_predict_tensor`

Traps on invalid dimensions/lengths, invalid kernel/gamma, `C <= 0`, `eps < 0`, `tol <= 0`, invalid/absent labels.

Build: `axc build bcl/src/Svm/Svm.axproj` -> `bcl/src/Svm/bin/Axiom.BCL.Svm.{ll,obj,lib,h}`.

### `src/RandomForest` — `Axiom.BCL.RandomForest`
Random forests built on `Axiom.BCL.Tensor` (`references: ["../Tensor/Tensor.axproj"]`).
CART classification trees minimize weighted Gini impurity; regression trees minimize total squared error.
Each tree uses a bootstrap sample and random feature subsampling at every node with deterministic LCG seeds;
splits require `min_samples_leaf` samples on both sides and stop at `max_depth`.

Forest layout: `(per-tree feature, threshold, left, right, values, classes)` where `classes = 0` marks a
regression forest; classification leaf values are class distributions and regression leaf values are means.

Public AXIOM API:
- `rf_fit_classifier(x, labels, n, p, classes, n_trees, max_depth, min_samples_leaf, max_features, seed)`
- `rf_predict_proba_classifier(x, n, p, model) -> (Vec F64)` (n*classes row-major),
  `rf_predict_classifier(x, n, p, model) -> (Vec Int)`
- `rf_fit_regressor(x, y, n, p, n_trees, max_depth, min_samples_leaf, max_features, seed)`,
  `rf_predict_regressor(x, n, p, model) -> (Vec F64)`
- Tensor: `rf_fit_classifier_tensor`, `rf_predict_proba_classifier_tensor`,
  `rf_predict_classifier_tensor`, `rf_fit_regressor_tensor`, `rf_predict_regressor_tensor`

Traps on invalid dimensions/hyperparameters, mismatched lengths and out-of-range labels.

Build: `axc build bcl/src/RandomForest/RandomForest.axproj` -> `bcl/src/RandomForest/bin/Axiom.BCL.RandomForest.{ll,obj,lib,h}`.

### `src/Xgboost` — `Axiom.BCL.Xgboost`
XGBoost-style gradient boosted decision trees built on `Axiom.BCL.Tensor`
(`references: ["../Tensor/Tensor.axproj"]`). Uses second-order Taylor gradients with exact split enumeration:
`gain = 0.5 * [GL^2/(HL+lambda) + GR^2/(HR+lambda) - G^2/(H+lambda)] - gamma` and leaf weight
`-G/(H+lambda) * learning_rate`; supports `lambda`, `gamma`, `min_child_weight`, row `subsample`, and
`colsample_bytree` with deterministic LCG subsampling. Objectives: 0 = squared-error regression,
1 = binary logistic classification (initialized at the logit of the base rate).

Model layout: `(per-round feature, threshold, left, right, leaf_weight, base_score, objective)`.

Public AXIOM API:
- `xgb_fit_regressor(x, y, n, p, n_rounds, max_depth, learning_rate, lambda, gamma,
  min_child_weight, subsample, colsample_bytree, seed)`
- `xgb_fit_classifier(x, labels, n, p, n_rounds, max_depth, learning_rate, lambda, gamma,
  min_child_weight, subsample, colsample_bytree, seed)`
- `xgb_predict_raw(x, n, p, model) -> (Vec F64)`,
  `xgb_predict_regressor(x, n, p, model) -> (Vec F64)`,
  `xgb_predict_proba_classifier(x, n, p, model) -> (Vec F64)`,
  `xgb_predict_classifier(x, n, p, model) -> (Vec Int)`
- Tensor: `xgb_fit_regressor_tensor`, `xgb_predict_regressor_tensor`, `xgb_predict_raw_tensor`,
  `xgb_fit_classifier_tensor`, `xgb_predict_proba_classifier_tensor`, `xgb_predict_classifier_tensor`

Traps on invalid dimensions/hyperparameters/lengths, `subsample`/`colsample_bytree` outside `(0, 1]`,
non-positive learning rate, and invalid labels.

Build: `axc build bcl/src/Xgboost/Xgboost.axproj` -> `bcl/src/Xgboost/bin/Axiom.BCL.Xgboost.{ll,obj,lib,h}`.

DebugAudit suite: `test/Valid/MlSuiteAudit/MlSuiteAudit.axproj` (`axc audit test/Valid/MlSuiteAudit/MlSuiteAudit.axproj`)
covers closed forms, sparsity, metrics, determinism, tensor wrappers, SMO/SVR convergence and boosted-tree accuracy.

### `src/Shap` — `Axiom.BCL.Shap`
SHAP explanation library for the classic ML BCL suite built on `Axiom.BCL.Json`,
`Axiom.BCL.Graphics` and the Svm/Svr, RandomForest and Xgboost static libraries
(`references` to those projects).
Ridge, Lasso and Logistic are supported through their fitted coefficient/intercept outputs
and linear/softmax logit-space exact SHAP values. Linear-kernel SVM/SVR also use exact
linear SHAP (effective weight vectors derived from support vectors); RBF SVM/SVR,
RandomForest and XGBoost use interventional SHAP over the caller-supplied background
dataset: exact subset enumeration (all `2^p` coalitions) when `p <= exact_limit`, otherwise
deterministic permutation sampling with `n_perms` random feature orders per explained sample.

Result layout (`ShapResult`):
`(base_values [outputs], shap_values [n*outputs*p], predictions [n*outputs], n, outputs, p, method_code)`
with shap values ordered sample-major, then output-major, then feature-major; for scalar
outputs this reduces to `[n*p]`. Additivity holds: `prediction(i,o) = base_values[o] + sum_j shap(i,o,j)`.
`base_values[o]` is always the mean model output over the background rows.
Method codes: `0 = linear_exact`, `1 = exact_interventional`, `2 = permutation_interventional`.

Public AXIOM API:
- Configuration: `shap_config_default() -> (8, 64, 0)`, `shap_config(exact_limit, n_perms, seed)`
- Linear/Logistic exact SHAP:
  `shap_linear_bg(bg, m, p, beta, intercept, x, n)`,
  `shap_linear_multi_bg(bg, m, p, classes, weights, bias, x, n)`,
  `shap_ridge_bg(...)`, `shap_lasso_bg(...)`, `shap_logistic_binary_bg(bg, m, p, coef, intercept, x, n)`,
  `shap_logistic_multiclass_bg(bg, m, p, classes, weights, bias, x, n)`
- SVM/SVR: `shap_svm_binary_bg(bg, m, p, model, x, n, cfg)` (decision margin),
  `shap_svm_multiclass_bg(bg, m, p, classes, model, x, n, cfg)` (per-class margins),
  `shap_svr_bg(bg, m, p, model, x, n, cfg)` (prediction)
- RandomForest: `shap_rf_classifier_bg(bg, m, p, model, x, n, cfg)` (per-class probabilities),
  `shap_rf_regressor_bg(bg, m, p, model, x, n, cfg)` (prediction)
- XGBoost: `shap_xgb_classifier_bg(bg, m, p, model, x, n, cfg)` (raw margin/logit),
  `shap_xgb_regressor_bg(bg, m, p, model, x, n, cfg)` (prediction)
- Result helpers: `shap_result_base_values`, `shap_result_shap_values`, `shap_result_predictions`,
  `shap_result_method`, `shap_mean_abs_shap(result, output_index)`,
  `shap_feature_ranking(result, output_index)`, `shap_default_feature_names(p)`,
  `shap_default_output_names(outputs)`
- JSON export: `shap_to_json(result, x, feature_names, output_names, model_type, output_space, background_size) -> Str`
  and `shap_write_json(path, ...) -> Unit`.
- SVG plotting via `Axiom.BCL.Graphics` (each returns a complete SVG document string, saveable with
  `write_file` / `gfx_write_file`): `shap_plot_bar_svg(result, feature_names, output_index, width, height)`,
  `shap_plot_beeswarm_svg(result, x, feature_names, output_index, width, height)`,
  `shap_plot_waterfall_svg(result, x, feature_names, output_index, sample_index, width, height)`,
  `shap_plot_dependence_svg(result, x, feature_names, feature_index, output_index, width, height)`.
  JSON schema `axiom.shap.v1` contains top-level `modelType`, `method`, `outputSpace`,
  `featureNames`, `outputNames`, `featureValues`, `baseValues`, `predictionMatrix`, and per-output
  sections with `shapValues`, `meanAbsShap`, `featureOrder`, `barPlot`, `waterfallPlot`
  (per-sample sorted contributions) and `dependencePlot` (per-feature `x`/`y` arrays) ready for
  summary/beeswarm, bar, waterfall/force and dependence plotting. Non-finite values become `null`.

Traps on invalid dimensions/lengths, invalid config/model arguments, invalid SVM kernel/gamma
and output index out of range.

Build: `axc build bcl/src/Shap/Shap.axproj` -> `bcl/src/Shap/bin/Axiom.BCL.Shap.{ll,obj,lib,h}`.

DebugAudit suite: `test/Valid/ShapAudit/ShapAudit.axproj`
(`axc audit test/Valid/ShapAudit/ShapAudit.axproj`) verifies exact linear/logistic SHAP,
linear-kernel SVM/SVR SHAP, RBF/tree interventional SHAP additivity and predictions,
exact and permutation paths, and the parsed JSON plot-data schema.

### `src/Rk45` — `Axiom.BCL.Rk45`
AXIOM-only adaptive Dormand-Prince RK45 (DOPRI5, order 5 with embedded order-4 error estimate) ODE
initial-value solver for `y' = f(t, y)`, `y(t0) = y0`.

Public AXIOM API:
- `rk45_method_name() -> Str`
- `rk45_solve(rhs, t0, y0, t_out, rtol, atol, h_init, max_steps)` where
  `rhs : (-> F64 (Vec F64) (Vec F64))` = `(t, y) -> dy/dt`, `y0` is the initial state, and
  `t_out` is a non-empty strictly increasing vector of forward output times (`>= t0`; first entry
  may equal `t0`). Returns `(Tuple (Vec F64) (Vec F64) Int Int Int)` =
  `(times, states, accepted_steps, rejected_steps, rhs_evals)`. `states` is row-major
  `[len(t_out) * dim]`; `times` is a copy of `t_out`.
  Adaptive step control uses scaled RMS error `sqrt(mean((err_i/(atol+rtol*max(|y_i|,|y5_i|)))^2))`
  with step acceptance when `<= 1`, step-size factor clipped to `[0.2, 5]` accepted /
  `[0.1, 0.5]` rejected; steps are clipped to land exactly on requested output times.
  Uses 7 RHS evaluations per step attempt (no FSAL reuse).
  Traps on invalid arguments/output times, non-finite initial state, wrong RHS output length,
  step-size underflow and exceeding `max_steps`.

Build: `axc build bcl/src/Rk45/Rk45.axproj` -> `bcl/src/Rk45/bin/Axiom.BCL.Rk45.{ll,obj,lib,h}`.

### `src/Cvode` — `Axiom.BCL.Cvode`
AXIOM-only Sundials CVODE-style stiff/nonstiff ODE initial-value solver for `y' = f(t, y)`.
Supports two methods selected by an integer code:
- `0` = `CV_ADAMS`: variable-order (1..5) Adams-Bashforth predictor / Adams-Moulton PECE corrector
  with variable-step Lagrange integration weights, for nonstiff problems.
- `1` = `CV_BDF`: variable-order (1..5) BDF with variable-step Lagrange derivative weights,
  Newton iteration using a one-sided finite-difference dense Jacobian and Gaussian elimination
  with partial pivoting, for stiff problems.

Public AXIOM API:
- `cvode_method_adams() -> 0`, `cvode_method_bdf() -> 1`,
  `cvode_method_name(method) -> Str`
- `cvode_solve(rhs, t0, y0, t_out, method, rtol, atol, max_steps)` where
  `rhs : (-> F64 (Vec F64) (Vec F64))`, `t_out` is non-empty strictly increasing forward output
  times (`>= t0`; first entry may equal `t0`). Returns
  `(Tuple (Vec F64) (Vec F64) Int Int Int)` =
  `(times, states, accepted_steps, rejected_steps, rhs_evals)`; `states` is row-major
  `[len(t_out) * dim]`. Initial step size is chosen automatically from the output span and clipped
  by tolerance-based error control. Both methods adapt order up to 5 and step size using a scaled
  RMS tolerance norm; Newton convergence uses a weighted correction norm threshold `0.1`.
  Verified on the classic stiff Robertson chemical-kinetics benchmark (3-variable stiff system)
  and Prothero-Robinson stiff equation.
  Traps on invalid method/tolerances/arguments/output times, non-finite initial state, wrong RHS
  output length, step-size underflow and exceeding `max_steps`.

Build: `axc build bcl/src/Cvode/Cvode.axproj` -> `bcl/src/Cvode/bin/Axiom.BCL.Cvode.{ll,obj,lib,h}`.

DebugAudit suite: `test/Valid/OdeAudit/OdeAudit.axproj`
(`axc audit test/Valid/OdeAudit/OdeAudit.axproj`) verifies RK45 on exponential decay, harmonic
oscillator and nonlinear logistic ODEs; CVODE Adams-Moulton on nonstiff problems; and CVODE BDF
Newton on stiff Prothero-Robinson, decoupled stiff and Robertson systems.

### `src/Image` — `Axiom.BCL.Image`
AXIOM-only image codec library for BMP, PNG and JPEG files. An image value is
`(Tuple Int Int (Vec Int))` = (width, height, RGB pixels) with row-major top-to-bottom RGB8 pixels
(alpha ignored; grayscale/palette expanded to RGB).

Public AXIOM API:
- Image values: `img_new(w, h)`, `img_from_pixels(w, h, pixels)`, `img_width`, `img_height`,
  `img_pixels`, `img_copy`, `img_get_pixel(img, x, y) -> (r, g, b)`,
  `img_set_pixel(img, x, y, r, g, b)`, `img_fill(img, r, g, b)`
- Format helpers: `img_detect_format(path) -> Int`, `img_format_unknown/bmp/png/jpeg() -> Int`,
  `img_load(path)`, `img_save(path, img)` (extension `.bmp` / `.png` / `.jpg` / `.jpeg`)
- BMP: `img_load_bmp(path)`, `img_save_bmp(path, img)` — reader supports BI_RGB 8-bit palette,
  24-bit BGR and 32-bit BGRA, bottom-up and top-down; writer emits 24-bit BI_RGB bottom-up with
  4-byte padded rows.
- PNG: `img_load_png(path)`, `img_save_png(path, img)` — reader supports non-interlaced 8/16-bit
  color types 0/2/3/4/6, filters 0..4 and DEFLATE stored/fixed/dynamic Huffman blocks; writer emits
  8-bit RGB (color type 2) with filter 0 rows and stored zlib blocks.
- JPEG: `img_load_jpeg(path)`, `img_save_jpeg(path, img)`, `img_save_jpeg_quality(path, img, quality)`
  — baseline sequential SOF0 decoder (8-bit, 1 or 3 components, 4:4:4/4:2:2/4:2:0 with bilinear chroma
  upsampling, DRI restarts; progressive/arithmetic JPEGs are rejected); baseline encoder writes 4:4:4
  JFIF with scaled Annex-K quantization tables (quality 1..100) and standard Huffman tables.

Build:
```bash
axc build bcl/src/Image/Image.axproj
```
Outputs `bcl/src/Image/bin/Axiom.BCL.Image.{ll,obj,lib,h}`.

Demo/test projects: `demo/ImageAxiom/ImageDemo.axproj` (writes/reads BMP/PNG/JPEG pattern images and
exports VB.NET-friendly array/path APIs plus a selfcheck) and `demo/VbImageDemo/VbImageDemo.vbproj`
(decodes Pillow-generated RGB/RGBA/gray/palette PNG/BMP and 4:4:4/4:2:0/gray JPEG fixtures, independently
validates BMP headers/pixels, PNG chunk CRCs/zlib stored block/Adler32 and JPEG markers, and verifies
round trips and conversions). Image fixtures live in `demo/ImageAxiom/fixtures/`.

### `src/Cnn` — `Axiom.BCL.Cnn`
AXIOM-only convolutional neural network built on `Axiom.BCL.Tensor`. Architecture is
NHWC input `[batch, H, W, Cin]` -> valid 2D convolution `[K, K, Cin, Cout]` + bias -> ReLU ->
2x2 stride-2 max-pool -> flatten -> dense `[Hp*Wp*Cout, classes]` + bias -> softmax.
`CnnModel = (Tuple F64Tensor F64Tensor F64Tensor F64Tensor)` stores
`(conv_weight, conv_bias, dense_weight, dense_bias)`.

Public AXIOM API: `cnn_model_init(in_h, in_w, in_channels, kernel_size, out_channels, classes, seed)`,
accessors `cnn_conv_w`/`cnn_conv_b`/`cnn_dense_w`/`cnn_dense_b`, `cnn_forward_logits`,
`cnn_predict_proba`, `cnn_predict`, `cnn_one_hot`, `cnn_cross_entropy`, `cnn_loss`,
`cnn_accuracy`, `cnn_train_step`, `cnn_fit`. Full gradients flow through dense, ReLU, max-pool
(using the forward argmax) and convolution layers; initialization uses deterministic Xavier
uniform weights (LCG seeded by the caller).

Build: `axc build bcl/src/Cnn/Cnn.axproj` -> `bcl/src/Cnn/bin/Axiom.BCL.Cnn.{ll,obj,lib}`.
Dense matmuls, activations, reductions and softmax use Tensor operators and therefore the optional
CUDA backend when selected; convolution, pooling and flatten layout are executed by AXIOM loops.
Audit tests live in `test/Valid/NeuralNetsAudit`.

### `src/Gnn` — `Axiom.BCL.Gnn`
AXIOM-only graph convolutional network for node classification built on `Axiom.BCL.Tensor`.
Two GCN layers compute `H = ReLU(A_norm * X * W1 + b1)` and
`logits = A_norm * H * W2 + b2`, followed by softmax. `A_norm` is produced by
`gnn_normalize_adjacency` as `D^-1/2 (A + I) D^-1/2`; `X` is `[nodes, features]`.
`GnnModel = (Tuple F64Tensor F64Tensor F64Tensor F64Tensor)` stores `(W1, b1, W2, b2)`.

Public API: `gnn_model_init(in_features, hidden, classes, seed)`, accessors `gnn_w1`/`w2`/`b1`/`b2`,
`gnn_normalize_adjacency`, `gnn_forward_logits`, `gnn_predict_proba`, `gnn_predict`,
`gnn_one_hot`, `gnn_cross_entropy`, `gnn_loss`, `gnn_accuracy`, `gnn_train_step`, `gnn_fit`.
Loss and gradients use a non-negative node mask `(Vec F64)` (for semi-supervised training);
prediction covers all nodes. Training is full-batch backpropagation through both GCN layers.

Build: `axc build bcl/src/Gnn/Gnn.axproj` -> `bcl/src/Gnn/bin/Axiom.BCL.Gnn.{ll,obj,lib}`.
Graph propagation/dense/softmax operations are Tensor operators and can use CUDA when selected.
Audit tests live in `test/Valid/NeuralNetsAudit`.

### `src/Snn` — `Axiom.BCL.Snn`
AXIOM-only two-layer leaky integrate-and-fire (LIF) spiking neural network built on
`Axiom.BCL.Tensor`. Input spikes have shape `[batch, timesteps, in_dim]`; each LIF layer evolves
`U_t = beta * V_{t-1} + (S_prev_t * W + b)`, emits `S_t = (U_t > threshold)` and resets by
subtraction `V_t = U_t - threshold * S_t`. Output reads mean firing rates over time followed by
softmax; `snn_output_spikes` returns the output-layer spike tensor `[batch, timesteps, out_dim]`.
`SnnModel = (Tuple F64Tensor F64Tensor F64Tensor F64Tensor F64 F64)` stores
`(W1, b1, W2, b2, beta, threshold)`.

Public API: `snn_model_init(in_dim, hidden, out_dim, beta, threshold, seed)`, accessors
`snn_w1`/`w2`/`b1`/`b2`/`beta`/`threshold`, `snn_output_spikes`, `snn_output_rates`,
`snn_predict_proba`, `snn_one_hot`, `snn_cross_entropy`, `snn_loss`, `snn_predict`, `snn_accuracy`,
`snn_train_step`, `snn_fit`. Training uses a fast-sigmoid surrogate derivative and backpropagation
through time across both LIF layers. `beta` must be in `[0,1)`, `threshold > 0`.

Build: `axc build bcl/src/Snn/Snn.axproj` -> `bcl/src/Snn/bin/Axiom.BCL.Snn.{ll,obj,lib}`.
Dense input projections, readout and gradient matmuls use Tensor operators (and CUDA when
selected); temporal LIF simulation itself runs in AXIOM loops.
Audit tests live in `test/Valid/NeuralNetsAudit`.

### `src/Lnn` — `Axiom.BCL.Lnn`
AXIOM-only liquid neural network built on `Axiom.BCL.Tensor`, implementing a recurrent layer with
input- and state-dependent liquid time constants. For an input sequence
`x [batch, timesteps, in_dim]`:
`z_t = x_t * W_in + h_{t-1} * W_rec + b`,
`g_t = sigmoid(x_t * W_gate + h_{t-1} * U_gate + b_gate)`,
`h_t = (1 - g_t * dt) * h_{t-1} + (g_t * dt) * tanh(z_t)`,
followed by temporal mean pooling `meanh = mean_t(h_t)`, dense readout
`logits = meanh * W_out + b_out` and softmax. `dt` is in `(0, 1]`.
`LnnModel = (Tuple F64Tensor F64Tensor F64Tensor F64Tensor F64Tensor F64Tensor F64Tensor F64Tensor F64)`
stores `(W_in, W_rec, W_gate, U_gate, b, b_gate, W_out, b_out, dt)`.

Public AXIOM API: `lnn_model_init(in_dim, hidden_dim, out_dim, dt, seed)`, accessors `lnn_win`,
`lnn_wrec`, `lnn_wgate`, `lnn_ugate`, `lnn_b`, `lnn_bgate`, `lnn_wout`, `lnn_bout`, `lnn_dt`,
`lnn_hidden_states` (`[batch, timesteps, hidden]`), `lnn_forward_logits`, `lnn_predict_proba`,
`lnn_one_hot`, `lnn_cross_entropy`, `lnn_loss`, `lnn_predict`, `lnn_accuracy`, `lnn_train_step`,
`lnn_fit`. Training is full backpropagation through time over all weights (input/readout projects,
recurrent and gate matrices, biases) using the liquid gate derivative; initialization is
deterministic Xavier-uniform from the caller's seed.

Build: `axc build bcl/src/Lnn/Lnn.axproj` -> `bcl/src/Lnn/bin/Axiom.BCL.Lnn.{ll,obj,lib}`.
Input projections, readout and gradient Tensor expressions use the Tensor operator backend
(including CUDA when selected by the backend setting); the scalar temporal recurrence and BPTT
loops run in AXIOM. Audit tests live in `test/Valid/NeuralNetsAudit`.

### `src/Transformer` — `Axiom.BCL.Transformer`
AXIOM-only Transformer algorithm primitives on rank-2 token sequences `[T, d]`, built on
`Axiom.BCL.Tensor`. Public APIs: `transformer_layer_norm(x, gamma, beta, eps)`,
`transformer_rms_norm(x, gamma, eps)`, `transformer_gelu(x)`,
`transformer_sinusoidal_positions(seq_len, dim)`, `transformer_embedding(table, ids)`,
`transformer_scale_embedding(x, scale)`, `transformer_attention(q,k,v)` returning
`(output, weights)`, `transformer_additive_mask`, `transformer_causal_mask(q_len,k_len)`,
`transformer_attention_masked`, `transformer_multihead_attention(..., heads)`,
`transformer_multihead_attention_masked`, `transformer_feed_forward(..., activation)` (0 ReLU,
1 GELU, 2 tanh), `transformer_encoder_layer(...)` (post-LN self-attention + GELU FFN) and
`transformer_argmax_row`. Attention uses scaled dot products, softmax and per-head column
slicing/concatenation; all dense operations use Tensor operators (CPU or CUDA backend).

### `src/Bert` — `Axiom.BCL.Bert`
AXIOM-only BERT encoder model built on `Axiom.BCL.Transformer`: token/position/segment
embeddings, two post-LN multi-head encoder layers, a CLS pooler with tanh, a classification head
and a masked-language-model head tied to the token embedding matrix. Parameter storage is a flat
`Vec` of F64 tensors (layout documented in `bert.axm`); configuration exposes `bert_vocab_size`,
`bert_max_positions`, `bert_hidden_size`, `bert_heads`, `bert_classes`.
`bert_model_init(vocab, max_positions, hidden, intermediate, heads, classes, seed)` creates a
deterministic Xavier model. APIs: `bert_encode(ids, segment_ids)` -> hidden `[T,H]`,
`bert_pooled`, `bert_classify_logits`/`bert_classify`, `bert_mlm_logits`/`bert_mlm_predict`
(MLM logits `[T,V]`), and `bert_apply_mlm_mask(ids, positions, mask_id)`. This BCL module
implements forward inference and heads, not BERT pretraining backpropagation.

### `src/T5` — `Axiom.BCL.T5`
AXIOM-only T5 encoder-decoder model built on `Axiom.BCL.Transformer`: shared token embedding,
pre-RMSNorm encoder and decoder blocks, relative-position-bucketed multi-head attention (causal
decoder self-attention, encoder-decoder cross-attention), gated feed-forward layers and a tied LM
head. APIs: `t5_model_init(vocab, d_model, d_ff, heads, max_len, num_buckets, max_distance, seed)`,
config accessors `t5_vocab_size`/`t5_d_model`/`t5_heads`/`t5_d_ff`/`t5_max_len`,
`t5_relative_bucket(rel, buckets, max_distance, bidirectional)`, `t5_attention(...)`,
`t5_encoder_hidden`, `t5_decoder_logits`, `t5_forward_logits`, and
`t5_greedy_decode(m, encoder_ids, start_id, eos_id, max_new_tokens) -> (Vec Int)`. Parameter
layout is documented in `t5.axm`. This BCL module implements forward inference and greedy
decoding, not T5 pretraining.

### `src/Nlp` — `Axiom.BCL.Nlp`
AXIOM-only natural-language-processing library with a Hugging Face tokenizer loader and text
preprocessing algorithms. `nlp_tokenizer_load(tokenizer_json, tokenizer_config_json)` and
`nlp_tokenizer_load_dir(dir)` read the `BPE` tokenizer JSON format used by
`bcl/data/hugging_face_tokenizer` (DeepSeek `tokenizer.json` + `tokenizer_config.json`) using
`Axiom.BCL.Json`, building compact chained hash tables for vocabulary, merge ranks and added
tokens. Loaded tokenizer exposes `nlp_vocab_size` (128815 for the bundled DeepSeek tokenizer),
`nlp_bos_id` (0), `nlp_eos_id` (1), `nlp_pad_id` (1, config uses EOS as pad), `nlp_unk_id` (-1),
`nlp_id_to_token`, `nlp_token_to_id`, `nlp_added_token_id`.

Text tokenization APIs: `nlp_encode(tok, text) -> (Vec Int)`, `nlp_decode(tok, ids) -> Str`,
`nlp_token_count`, `nlp_encode_batch`, `nlp_pretokenize(text) -> (Vec Str)`,
`nlp_bpe_symbols(tok, word) -> (Vec Str)`, GPT-2 byte-mapping helpers
`nlp_byte_to_unicode_char` / `nlp_unicode_char_to_byte`, added/special token recognition
(`<|...|>` candidates matched against `added_tokens` before byte-level BPE), UTF-8 byte encoding
and decoding, and sequence utilities `nlp_truncate_ids`, `nlp_pad_ids`, `nlp_attention_mask`,
`nlp_sliding_windows`. Pre-tokenization implements the tokenizer's number (1-3 digits), CJK
isolation, ASCII punctuation/contraction attachment, whitespace/newline and optional-leading-space
letter rules without a regex engine; byte-level BPE then merges with the loaded merge ranks.
Audit tests use `test/Valid/TransformersNlpAudit` and the bundled data files.

### `src/Json` — `Axiom.BCL.Json`
RFC 8259 JSON parsing, serialization, DOM queries and document generation written in pure AXIOM.
A parsed document is a flat node table `(Vec (Tuple Str Str Str Int))` of `(kind text key parent)`,
with root index 0; children follow their parent in source order and object member names are stored in `key`.
Used by `Axiom.BCL.DebugAudit` for structured JSON reports.

Public AXIOM API:
- `json_parse(text) -> (Vec (Tuple Str Str Str Int))`, `json_stringify(nodes) -> Str`, `json_pretty(nodes) -> Str`
- `json_node_count(nodes)`, `json_kind(nodes, i)`, `json_text(nodes, i)`, `json_key(nodes, i)`, `json_parent(nodes, i)`
- `json_child_count(nodes, parent)`, `json_child_at(nodes, parent, k) -> (Opt Int)`, `json_get(nodes, parent, key) -> (Opt Int)`
- `json_value_str(nodes, i) -> (Opt Str)`, `json_value_int(nodes, i) -> (Opt Int)`,
  `json_value_f64(nodes, i) -> (Opt F64)`, `json_value_bool(nodes, i) -> (Opt Bool)`
- Builders: `json_quote(text)`, `json_string(value)`, `json_int(value)`, `json_f64(value)`, `json_bool(value)`,
  `json_null`, `json_array(items)`, `json_object(keys, values)`, `json_object_from_pairs(pairs)`

Build:
```bash
axc build bcl/src/Json/Json.axproj
```
Outputs `bcl/src/Json/bin/Axiom.BCL.Json.{ll,obj,lib,h}` and `Axiom.BCL.Json.annotations.json`.

### `src/DebugAudit` — `Axiom.BCL.DebugAudit`
Runtime debugging/audit library modeled on scibASIC `DebugAudit.vb` (references `../Json/Json.axproj`).
Its API uses the five compiler-active custom annotations (`[@conditional "DEBUG"]`,
`[@caller_arg]`, `[@caller_file]`, `[@caller_line]`, `[@caller_member]`) so call sites receive
source expression text, file, line and enclosing function name automatically.
Tests are discovered by `axc audit` via `[@test]` / `[@audit_setup]` / `[@audit_teardown]` /
`[@audit_skip]`.

Public AXIOM API:
- Captures: `debug_audit_capture(value)`, `debug_audit_capture_as(name, value)`, `debug_audit_snapshot(keys, values)`
- Assertions: `debug_audit_check(flag)`, `debug_audit_check_always(flag, msg)`,
  `debug_audit_test(flag)`, `debug_audit_require(flag)`, `debug_audit_are_equal(expected, actual)`
- Timing & marks: `debug_audit_watch_begin(name)`, `debug_audit_watch_end`, `debug_audit_mark(name, value)`
- State & reports: `debug_audit_failure_count`, `debug_audit_last_failure`, `debug_audit_records`,
  `debug_audit_captures`, `debug_audit_set_max_events`, `debug_audit_set_throw_on_failure`,
  `debug_audit_clear_captures`, `debug_audit_reset`, `debug_audit_dump`, `debug_audit_to_json`,
  `debug_audit_save_report`

Build and run tests:
```bash
axc build bcl/src/DebugAudit/DebugAudit.axproj
axc audit test/Valid/debug_audit_selfcheck.axm --report report.json
```
See [`skill/debug-audit.md`](skill/debug-audit.md) for the complete usage guide.

### `src/Xml` — `Axiom.BCL.Xml`
XML parsing, DOM queries, entity decoding and serialization written in pure AXIOM.
A parsed document is a flat node table `(Vec (Tuple Str Str Str Str Int))` of `(kind name text attrs parent)`;
root index 0 is a document node, attributes are stored as a space-separated encoded `key="value"` string.
Supported: elements, self-closing tags, attributes (single/double quoted), comments, CDATA,
processing instructions (skipped), predefined and numeric character entities.

Public AXIOM API:
- `xml_parse(text)`, `xml_serialize(nodes)`, `xml_pretty(nodes)`
- `xml_node_count`, `xml_kind`, `xml_name`, `xml_text`, `xml_attrs`, `xml_parent`
- `xml_child_count`, `xml_child_at`, `xml_attr(nodes, i, key)`, `xml_find(nodes, parent, tagName)`, `xml_inner_text`
- Builders: `xml_escape`, `xml_escape_attr`, `xml_element(name, attrs, body)`, `xml_document(body)`

Build:
```bash
axc build bcl/src/Xml/Xml.axproj
```

### `src/Svg` — `Axiom.BCL.Svg`
SVG file parsing, querying and generation built on `Axiom.BCL.Xml` (`references: ["../Xml/Xml.axproj"]`).
SVG documents are XML DOM node tables `(Vec (Tuple Str Str Str Str Int))`; parsing validates the `<svg>` root,
width/height/viewBox are parsed (including `px` suffix), and shape/text/group builders append SVG elements
using escaped attributes.

Public AXIOM API:
- Parse/load/save: `svg_parse(text)`, `svg_load(path)`, `svg_serialize(nodes)`, `svg_write_file(path, nodes)`,
  `svg_new(width, height)` (`<svg xmlns=... width height viewBox>`), `svg_root(nodes)`, `svg_is_svg(nodes)`
- Metadata/query: `svg_width`, `svg_height`, `svg_view_box`, `svg_kind`, `svg_name`, `svg_attrs`,
  `svg_attr`, `svg_attr_or`, `svg_attr_f64_or`, `svg_text_content`, `svg_find_all(nodes, tag)`, `svg_count(nodes, tag)`,
  `svg_number(v)`
- DOM building: `svg_attrs_join(keys, values)`, `svg_append_element(nodes, parent, tag, attrs)`,
  `svg_append_text(nodes, parent, text)`, `svg_set_attr(nodes, i, key, value)`
- Shape builders: `svg_add_rect`, `svg_add_line`, `svg_add_circle`, `svg_add_ellipse`, `svg_add_polyline`,
  `svg_add_polygon`, `svg_add_path`, `svg_add_text`, `svg_add_text_node`, `svg_add_group`

Traps on malformed XML, non-`<svg>` root, invalid numbers/viewBox, missing dimensions.

Build: `axc build bcl/src/Svg/Svg.axproj` -> `bcl/src/Svg/bin/Axiom.BCL.Svg.{ll,obj,lib,h}`.

### `src/Graphics` — `Axiom.BCL.Graphics`
.NET-System.Drawing.Graphics-style drawing API that emits SVG through `Axiom.BCL.Svg`
(`references: ["../Svg/Svg.axproj"]`).
`Graphics` is a tuple `(svg_nodes, width, height, translateX, translateY, rotateDeg, scaleX, scaleY)`;
drawing calls append SVG elements with the current transform attribute. `Pen` is `(color, width, dasharray)`,
`Font` is `(family, size, style)` with style `0` normal, `1` bold, `2` italic, `3` bold italic; a brush is a
CSS/SVG color string.

Public AXIOM API:
- Colors/pen/font: `gfx_rgb(r,g,b)`, `gfx_rgba(r,g,b,a)`, `gfx_pen(color,width)`,
  `gfx_pen_dash(color,width,dasharray)`, `gfx_font(family,size,bold,italic)`,
  `gfx_font_style(family,size,style)`, `gfx_font_default(size)`
- Canvas/transforms/output: `gfx_new(width,height)`, `gfx_width`, `gfx_height`, `gfx_nodes`,
  `gfx_clear(g,color)`, `gfx_reset_transform`, `gfx_translate_transform(g,dx,dy)`,
  `gfx_rotate_transform(g,degrees)`, `gfx_scale_transform(g,sx,sy)`, `gfx_measure_string(g,text,font)`,
  `gfx_to_svg(g) -> Str`, `gfx_write_file(path, g)`
- Drawing: `gfx_draw_line`, `gfx_draw_lines` (polyline), `gfx_draw_polygon`, `gfx_fill_polygon`,
  `gfx_draw_rectangle`, `gfx_fill_rectangle`, `gfx_draw_ellipse`, `gfx_fill_ellipse`,
  `gfx_draw_circle`, `gfx_fill_circle`, `gfx_draw_path`, `gfx_fill_path`, `gfx_draw_string`,
  `gfx_draw_string_centered`

Traps on invalid colors/dimensions/fonts/transforms, non-even point arrays and malformed sizes.

Build: `axc build bcl/src/Graphics/Graphics.axproj` -> `bcl/src/Graphics/bin/Axiom.BCL.Graphics.{ll,obj,lib,h}`.

DebugAudit suite: `test/Valid/SvgGraphicsAudit/SvgGraphicsAudit.axproj` covers SVG parsing/querying/generation/file
round-trips and Graphics drawing primitives, transforms, text and SVG file output.

### `src/Html` — `Axiom.BCL.Html`
Tolerant HTML5-style parsing and generation written in pure AXIOM (same flat node-table layout as XML,
tag and attribute names lowercased). Handles DOCTYPE, comments, void elements
(`br`, `img`, `input`, `meta`, `link`, `hr`, ...), boolean and unquoted attributes, entities and
mismatched closing tags.

Public AXIOM API:
- `html_parse(text)`, `html_serialize(nodes)`, `html_pretty(nodes)`
- `html_node_count`, `html_kind`, `html_tag`, `html_text`, `html_attrs`, `html_parent`
- `html_child_count`, `html_child_at`, `html_attr(nodes, i, key)`, `html_find(nodes, parent, tagName)`, `html_inner_text`
- Builders: `html_escape`, `html_escape_attr`, `html_element(tag, attrs, body)`, `html_document(body)`

Build:
```bash
axc build bcl/src/Html/Html.axproj
```

### `src/Yaml` — `Axiom.BCL.Yaml`
Indentation-based YAML parsing and block-style generation written in pure AXIOM (references `../Json/Json.axproj`).
Uses the same flat node table as `Axiom.BCL.Json`: `(Vec (Tuple Str Str Str Int))` = `(kind text key parent)`,
root index 0; supports block mappings, block sequences, compact `- key: value` items, quoted/plain scalars,
null/bool/number/string typing, comments, and JSON-subset flow collections (`[1, 2]`, `{k: v}`).

Public AXIOM API:
- `yaml_parse(text)`, `yaml_stringify(nodes)`, `yaml_pretty(nodes)`
- `yaml_node_count`, `yaml_kind`, `yaml_text`, `yaml_key`, `yaml_parent`
- `yaml_child_count`, `yaml_child_at`, `yaml_get(nodes, parent, key)`
- `yaml_value_str/int/f64/bool(nodes, i)`
- Builders: `yaml_quote`, `yaml_string`, `yaml_int`, `yaml_f64`, `yaml_bool`, `yaml_null`,
  `yaml_array(items)`, `yaml_object(keys, values)`, `yaml_object_from_pairs(pairs)`

Build:
```bash
axc build bcl/src/Yaml/Yaml.axproj
```

DebugAudit test suite for all three libraries lives in
`test/Valid/BclFormatsAudit/BclFormatsAudit.axproj` and runs with
`axc audit test/Valid/BclFormatsAudit/BclFormatsAudit.axproj --report report.json`.

## C/C++ headers and release publishing

Every `library` / `staticLibrary` AXIOM project generates a C/C++ header
`<outputDirectory>/<outputName>.h` alongside its `.lib` (disable with
`"generateHeader": false`, or override the path with `"headerFile"`). The header has an
include guard, `#include <stdbool.h>` / `<stdint.h>`, `extern "C"` guards for C++ and
declares each exported C ABI symbol (`axm_fn_<name>`) with exact C parameter/return types:
`Int`/`I64` -> `int64_t`, `F64` -> `double`, `F32` -> `float`, `Bool` -> `bool`,
`Char`/`Ordering` -> `int32_t`, `Str` -> `const char*` (UTF-8), `(Arr F64)` -> `double*`,
and dynamic heap values (`Tuple`, `Vec`, `List`, `Set`, `Map`, `Opt`, `Res`, `Ref`,
closures, handles, `Bytes`, tensor/DataFrame objects) -> opaque `void*`.

Publish all BCL static libraries and their headers to the distribution folders:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\publish-bcl.ps1
```

The script clears each `bcl/src/*/bin` output directory, rebuilds every BCL project in
reference order with `axc`, copies generated `*.h` headers to `dist/include` and the
corresponding `.lib` archives to `dist/lib`. Optional parameters: `-Axc <path-to-axc.exe>`,
`-IncludeDir <dir>`, `-LibDir <dir>`.

Example C usage (`dist/include/Axiom.BCL.Tensor.h` + `dist/lib/Axiom.BCL.Tensor.lib`):

```c
#include "Axiom.BCL.Tensor.h"

int main(void) {
    void* t = axm_fn_tensor_f64_scalar(2.5);
    double v = axm_fn_tensor_f64_item(t);
    void* s = axm_fn_tensor_f64_arange(1.0, 5.0, 1.0);
    double sum = axm_fn_tensor_f64_item(axm_fn_tensor_f64_reduce_sum(s));
    return (v == 2.5 && sum == 10.0) ? 0 : 1;
}
```

### `src/CommandLine` — `Axiom.BCL.CommandLine`
scibasic CLI v2 framework for AXIOM, C and C++ command-line programs (modeled on
`Microsoft.VisualBasic.CommandLine` / scibasic.net). AXIOM has no runtime reflection,
so the v2 typed-parameter architecture is driven by custom annotations and compiled
by `axc cli`.

Annotations (see `bcl/skill/command-line.md`):
- `[@cli "Tool" "Description"]` on `(module ...)`
- `[@export_api "/greet"]`, `[@description "..."]`, `[@usage "..."]`, `[@example "..."]`, `[@note "..."]` on command `defn`s returning `Int` or `Unit`
- `[@argument "--name" "Who to greet." [default]]` / `[@parameter "--alias"]` on typed parameters (`Str`, `Int`, `F64`, `Bool`, `(Opt T)`; defaults make parameters optional, `Bool` is a bare switch defaulting to `false`, `Opt` defaults to `None`)
- `[@execute_empty]`, `[@execute_file]`, `[@execute_not_found]`, `[@execute_query]` hooks

Public AXIOM API highlights:
- Parsing: `cli_tokenize`, `cli_parse_string`, `cli_parse_argv`, `cli_parse_tokens`, `cli_parse_os_argv`, `cli_os_argv`, `cli_os_arg_count`, `cli_os_arg` (uses the prelude builtin `command_line_args`)
- `CommandLine` queries: `cli_name`, `cli_raw`, `cli_tokens`, `cli_params`, `cli_param_names`, `cli_bool_flags`, `cli_single_value`, `cli_has_param`, `cli_has_flag`, `cli_has`, `cli_get`, `cli_get_or`, `cli_require`, `cli_env`, `cli_env_has`, `cli_env_names`
- v2 typed binding: `cli_bind_str`, `cli_bind_int`, `cli_bind_f64`, `cli_bind_bool`, `cli_bind_str_or`, `cli_bind_int_or`, `cli_bind_f64_or`, `cli_opt_str`, `cli_opt_int`, `cli_opt_f64`, `cli_opt_bool`, `cli_parse_bool`
- Names / dispatch helpers: `cli_trim_prefix`, `cli_normalize`, `cli_text_equals`, `cli_command_is`, `cli_is_help_command`, `cli_first_param`, `cli_is_double_query_command`, `cli_double_query_term`, `cli_is_possible_file`
- Hook context: `cli_set_current`, `cli_current`, `cli_current_get`, `cli_current_has_flag`
- Help: `cli_help_command`, `cli_help_arguments`, `cli_help_summary`, `cli_help_manual`, `cli_related_commands`, `cli_help_suggest`

Parser behavior mirrors scibasic: quoted whitespace tokenization, `--key=value` assignment
splitting, `-`/`--`/`/` switches and bare `BoolFlags`, duplicate-key traps, `/@set k=v;k=v`
environment variables with `$name` interpolation, prefix-trimmed `-`→`_` case-insensitive
name matching. Built-in commands: `?`, `??`, `--help`, `??term`, `man` (`--out <file>`).

Build and test:
```bash
axc build bcl/src/CommandLine/CommandLine.axproj
axc cli test/Valid/cli_v2_demo.axm --out cli_v2_demo.exe
axc audit test/Valid/CliFrameworkAudit/CliFrameworkAudit.axproj --report report.json
```
Outputs `bcl/src/CommandLine/bin/Axiom.BCL.CommandLine.{ll,obj,lib,h}` and
`Axiom.BCL.CommandLine.annotations.json`; the static library's C header/AXIOM runtime
is also published to `dist/include/Axiom.BCL.CommandLine.h` and `dist/lib/Axiom.BCL.CommandLine.lib`
by `scripts/publish-bcl.ps1`. C and C++ programs link the `.lib`, include the header and
use `axm_fn_cli_*` APIs (opaque `void*` for parsed CLI/vector/option handles, UTF-8 strings).
