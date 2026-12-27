/* AXIOM Tensor CUDA kernels. Self-contained NVRTC source: no host headers.
   Kernel argument order follows the CUDA bridge: input pointers, output
   pointers, int64 scalars, then double scalars. */

template <typename T> __device__ __forceinline__ T ax_exp(T x);
template <> __device__ __forceinline__ double ax_exp<double>(double x) { return exp(x); }
template <> __device__ __forceinline__ float ax_exp<float>(float x) { return expf(x); }
template <typename T> __device__ __forceinline__ T ax_log(T x);
template <> __device__ __forceinline__ double ax_log<double>(double x) { return log(x); }
template <> __device__ __forceinline__ float ax_log<float>(float x) { return logf(x); }
template <typename T> __device__ __forceinline__ T ax_sqrt(T x);
template <> __device__ __forceinline__ double ax_sqrt<double>(double x) { return sqrt(x); }
template <> __device__ __forceinline__ float ax_sqrt<float>(float x) { return sqrtf(x); }
template <typename T> __device__ __forceinline__ T ax_sin(T x);
template <> __device__ __forceinline__ double ax_sin<double>(double x) { return sin(x); }
template <> __device__ __forceinline__ float ax_sin<float>(float x) { return sinf(x); }
template <typename T> __device__ __forceinline__ T ax_cos(T x);
template <> __device__ __forceinline__ double ax_cos<double>(double x) { return cos(x); }
template <> __device__ __forceinline__ float ax_cos<float>(float x) { return cosf(x); }
template <typename T> __device__ __forceinline__ T ax_abs(T x);
template <> __device__ __forceinline__ double ax_abs<double>(double x) { return fabs(x); }
template <> __device__ __forceinline__ float ax_abs<float>(float x) { return fabsf(x); }
template <typename T> __device__ __forceinline__ T ax_floor(T x);
template <> __device__ __forceinline__ double ax_floor<double>(double x) { return floor(x); }
template <> __device__ __forceinline__ float ax_floor<float>(float x) { return floorf(x); }
template <typename T> __device__ __forceinline__ bool ax_isnan(T x) { return x != x; }
template <typename T> __device__ __forceinline__ bool ax_isinf(T x) { return !ax_isnan(x) && (x > 0 ? x - x != 0 : x - x != 0); }
template <typename T> __device__ __forceinline__ T ax_nan();
template <> __device__ __forceinline__ double ax_nan<double>() { return __longlong_as_double(0x7ff8000000000000ULL); }
template <> __device__ __forceinline__ float ax_nan<float>() { return __int_as_float(0x7fc00000); }
template <typename T> __device__ __forceinline__ T ax_inf();
template <> __device__ __forceinline__ double ax_inf<double>() { return __longlong_as_double(0x7ff0000000000000ULL); }
template <> __device__ __forceinline__ float ax_inf<float>() { return __int_as_float(0x7f800000); }

template <typename T> __device__ __forceinline__ T ax_pow_real(T x, T y) {
    /* Same branch structure as tensor_pow_real in the AXIOM CPU implementation. */
    if (x > (T)0) return ax_exp(y * ax_log(x));
    if (x == (T)0) {
        if (y > (T)0) return (T)0;
        if (y == (T)0) return (T)1;
        return ax_inf<T>();
    }
    if (y == ax_floor(y) && ax_abs(y) < (T)1.0e9) {
        T magnitude = ax_exp(y * ax_log(-x));
        long long n = (long long)y;
        return (n % 2 == 0) ? magnitude : -magnitude;
    }
    return ax_nan<T>();
}

template <typename T> __device__ __forceinline__ T ax_binary(T x, T y, long long op) {
    if (op == 0) return x + y;
    if (op == 1) return x - y;
    if (op == 2) return x * y;
    if (op == 3) return x / y;
    if (op == 4) return x > y ? x : y;
    if (op == 5) return x < y ? x : y;
    if (op == 6) return ax_pow_real(x, y);
    return x + y;
}

template <typename T> __device__ __forceinline__ T ax_unary(T x, long long op) {
    if (op == 0) return -x;
    if (op == 1) return ax_abs(x);
    if (op == 2) return ax_sqrt(x);
    if (op == 3) return ax_exp(x);
    if (op == 4) return ax_log(x);
    if (op == 5) return ax_sin(x);
    if (op == 6) return ax_cos(x);
    if (op == 7) return x * x;
    if (op == 8) return (T)1 / x;
    if (op == 9) return x > (T)0 ? x : (T)0;
    if (op == 10) return (T)1 / ((T)1 + ax_exp(-x));
    if (op == 11) {
        T t = ax_exp((T)-2 * ax_abs(x));
        T r = ((T)1 - t) / ((T)1 + t);
        return x < (T)0 ? -r : r;
    }
    return x;
}

template <typename T>
__device__ void ax_unary_body(const T* a, T* out, long long n, long long op) {
    long long i = (long long)blockIdx.x * blockDim.x + threadIdx.x;
    if (i < n) out[i] = ax_unary(a[i], op);
}

extern "C" __global__ void axm_unary_f64(const double* a, double* out, long long n, long long op) { ax_unary_body<double>(a, out, n, op); }
extern "C" __global__ void axm_unary_f32(const float* a, float* out, long long n, long long op) { ax_unary_body<float>(a, out, n, op); }

template <typename T>
__device__ void ax_binary_body(const T* a, const T* b, T* out, long long n, long long rank, long long op,
    long long sh0, long long sh1, long long sh2, long long sh3, long long sh4, long long sh5, long long sh6, long long sh7,
    long long as0, long long as1, long long as2, long long as3, long long as4, long long as5, long long as6, long long as7,
    long long bs0, long long bs1, long long bs2, long long bs3, long long bs4, long long bs5, long long bs6, long long bs7) {
    long long i = (long long)blockIdx.x * blockDim.x + threadIdx.x;
    if (i >= n) return;
    long long shape[8] = {sh0, sh1, sh2, sh3, sh4, sh5, sh6, sh7};
    long long ast[8] = {as0, as1, as2, as3, as4, as5, as6, as7};
    long long bst[8] = {bs0, bs1, bs2, bs3, bs4, bs5, bs6, bs7};
    long long rem = i, ao = 0, bo = 0;
    for (long long d = rank - 1; d >= 0; --d) {
        long long coord = rem % shape[d];
        rem /= shape[d];
        ao += coord * ast[d];
        bo += coord * bst[d];
    }
    out[i] = ax_binary(a[ao], b[bo], op);
}

extern "C" __global__ void axm_binary_f64(const double* a, const double* b, double* out, long long n, long long rank, long long op,
    long long sh0, long long sh1, long long sh2, long long sh3, long long sh4, long long sh5, long long sh6, long long sh7,
    long long as0, long long as1, long long as2, long long as3, long long as4, long long as5, long long as6, long long as7,
    long long bs0, long long bs1, long long bs2, long long bs3, long long bs4, long long bs5, long long bs6, long long bs7) {
    ax_binary_body<double>(a, b, out, n, rank, op, sh0, sh1, sh2, sh3, sh4, sh5, sh6, sh7,
        as0, as1, as2, as3, as4, as5, as6, as7, bs0, bs1, bs2, bs3, bs4, bs5, bs6, bs7);
}

extern "C" __global__ void axm_binary_f32(const float* a, const float* b, float* out, long long n, long long rank, long long op,
    long long sh0, long long sh1, long long sh2, long long sh3, long long sh4, long long sh5, long long sh6, long long sh7,
    long long as0, long long as1, long long as2, long long as3, long long as4, long long as5, long long as6, long long as7,
    long long bs0, long long bs1, long long bs2, long long bs3, long long bs4, long long bs5, long long bs6, long long bs7) {
    ax_binary_body<float>(a, b, out, n, rank, op, sh0, sh1, sh2, sh3, sh4, sh5, sh6, sh7,
        as0, as1, as2, as3, as4, as5, as6, as7, bs0, bs1, bs2, bs3, bs4, bs5, bs6, bs7);
}

template <typename T>
__device__ void ax_matmul_body(const T* a, const T* b, T* out, long long m, long long n, long long k) {
    long long idx = (long long)blockIdx.x * blockDim.x + threadIdx.x;
    if (idx >= m * n) return;
    long long row = idx / n, col = idx % n;
    T acc = (T)0;
    for (long long p = 0; p < k; ++p) acc += a[row * k + p] * b[p * n + col];
    out[idx] = acc;
}
extern "C" __global__ void axm_matmul_f64(const double* a, const double* b, double* out, long long m, long long n, long long k) { ax_matmul_body<double>(a, b, out, m, n, k); }
extern "C" __global__ void axm_matmul_f32(const float* a, const float* b, float* out, long long m, long long n, long long k) { ax_matmul_body<float>(a, b, out, m, n, k); }

template <typename T>
__device__ void ax_dot_body(const T* a, const T* b, T* out, long long n) {
    if (threadIdx.x != 0 || blockIdx.x != 0) return;
    T acc = (T)0;
    for (long long i = 0; i < n; ++i) acc += a[i] * b[i];
    out[0] = acc;
}
extern "C" __global__ void axm_dot_f64(const double* a, const double* b, double* out, long long n) { ax_dot_body<double>(a, b, out, n); }
extern "C" __global__ void axm_dot_f32(const float* a, const float* b, float* out, long long n) { ax_dot_body<float>(a, b, out, n); }

template <typename T>
__device__ void ax_reduce_body(const T* a, T* out, long long n, long long op) {
    /* One deterministic accumulation order per process/device. */
    if (blockIdx.x != 0 || threadIdx.x != 0) return;
    if (op == 0 || op == 2) {
        T acc = (T)0;
        for (long long i = 0; i < n; ++i) acc += a[i];
        out[0] = op == 2 ? acc / (T)n : acc;
    } else if (op == 1) {
        T acc = (T)1;
        for (long long i = 0; i < n; ++i) acc *= a[i];
        out[0] = acc;
    } else if (op == 3) {
        T best = a[0];
        for (long long i = 1; i < n; ++i) { T v = a[i]; if (v > best) best = v; }
        out[0] = best;
    } else {
        T best = a[0];
        for (long long i = 1; i < n; ++i) { T v = a[i]; if (v < best) best = v; }
        out[0] = best;
    }
}
extern "C" __global__ void axm_reduce_f64(const double* a, double* out, long long n, long long op) { ax_reduce_body<double>(a, out, n, op); }
extern "C" __global__ void axm_reduce_f32(const float* a, float* out, long long n, long long op) { ax_reduce_body<float>(a, out, n, op); }

template <typename T>
__device__ void ax_axis_body(const T* a, T* out, long long nout, long long outer, long long inner, long long ksize, long long op) {
    long long o = (long long)blockIdx.x * blockDim.x + threadIdx.x;
    if (o >= nout) return;
    long long oi = o / inner, ii = o % inner;
    long long base = (oi * ksize) * inner + ii;
    if (op == 0 || op == 1) {
        T acc = (T)0;
        for (long long k = 0; k < ksize; ++k) acc += a[base + k * inner];
        out[o] = op == 1 ? acc / (T)ksize : acc;
    } else if (op == 2) {
        T best = a[base];
        for (long long k = 1; k < ksize; ++k) { T v = a[base + k * inner]; if (v > best) best = v; }
        out[o] = best;
    } else {
        T best = a[base];
        for (long long k = 1; k < ksize; ++k) { T v = a[base + k * inner]; if (v < best) best = v; }
        out[o] = best;
    }
}
extern "C" __global__ void axm_axis_f64(const double* a, double* out, long long nout, long long outer, long long inner, long long ksize, long long op) { ax_axis_body<double>(a, out, nout, outer, inner, ksize, op); }
extern "C" __global__ void axm_axis_f32(const float* a, float* out, long long nout, long long outer, long long inner, long long ksize, long long op) { ax_axis_body<float>(a, out, nout, outer, inner, ksize, op); }

template <typename T>
__device__ void ax_softmax_body(const T* a, T* out, long long rows, long long dim) {
    long long r = (long long)blockIdx.x * blockDim.x + threadIdx.x;
    if (r >= rows) return;
    long long base = r * dim;
    T best = a[base];
    for (long long k = 1; k < dim; ++k) { T v = a[base + k]; if (v > best) best = v; }
    T sum = (T)0;
    for (long long k = 0; k < dim; ++k) {
        T e = ax_exp(a[base + k] - best);
        out[base + k] = e;
        sum += e;
    }
    for (long long k = 0; k < dim; ++k) out[base + k] = out[base + k] / sum;
}
extern "C" __global__ void axm_softmax_f64(const double* a, double* out, long long rows, long long dim) { ax_softmax_body<double>(a, out, rows, dim); }
extern "C" __global__ void axm_softmax_f32(const float* a, float* out, long long rows, long long dim) { ax_softmax_body<float>(a, out, rows, dim); }

/* ------------------------------------------------------------------ */
/* IEEE binary16 stored as unsigned short; arithmetic uses float and   */
/* rounds each external result to nearest-even.                        */
/* ------------------------------------------------------------------ */

__device__ __forceinline__ float ax_h2f(unsigned short h) {
    unsigned u = (unsigned)h;
    unsigned sign = (u & 0x8000u) << 16;
    unsigned exp = (u >> 10) & 0x1fu;
    unsigned frac = u & 0x3ffu;
    if (exp == 0u) {
        if (frac == 0u) return __uint_as_float(sign);
        float v = ldexpf((float)frac, -24);
        return sign ? -v : v;
    }
    if (exp == 31u) return __uint_as_float(sign | 0x7f800000u | (frac << 13));
    return __uint_as_float(sign | ((exp + 112u) << 23) | (frac << 13));
}

__device__ __forceinline__ unsigned short ax_f2h(float f) {
    unsigned x = __float_as_uint(f);
    unsigned sign = (x >> 16) & 0x8000u;
    unsigned exp = (x >> 23) & 0xffu;
    unsigned frac = x & 0x7fffffu;
    if (exp == 0xffu) return (unsigned short)(sign | (frac ? 0x7e00u : 0x7c00u));
    int e = (int)exp - 127;
    if (e > 15) return (unsigned short)(sign | 0x7c00u);
    if (e >= -14) {
        unsigned mant = frac >> 13;
        unsigned rem = frac & 0x1fffu;
        unsigned h = sign | ((unsigned)(e + 15) << 10) | mant;
        if (rem > 0x1000u || (rem == 0x1000u && (mant & 1u))) h++;
        return (unsigned short)h;
    }
    if (e < -25) return (unsigned short)sign;
    unsigned sig = frac | 0x800000u;
    unsigned shift = (unsigned)(-e - 1);
    if (shift >= 32u) return (unsigned short)sign;
    unsigned mant = sig >> shift;
    unsigned rem = sig & ((1u << shift) - 1u);
    unsigned half = 1u << (shift - 1);
    if (rem > half || (rem == half && (mant & 1u))) mant++;
    return (unsigned short)(sign | mant);
}

template <typename T> __device__ __forceinline__ T ax_from_h(unsigned short h);
template <> __device__ __forceinline__ float ax_from_h<float>(unsigned short h) { return ax_h2f(h); }
template <> __device__ __forceinline__ double ax_from_h<double>(unsigned short h) { return (double)ax_h2f(h); }
template <typename T> __device__ __forceinline__ unsigned short ax_to_h(T x);
template <> __device__ __forceinline__ unsigned short ax_to_h<float>(float x) { return ax_f2h(x); }
template <> __device__ __forceinline__ unsigned short ax_to_h<double>(double x) { return ax_f2h((float)x); }

__device__ void ax_unary_f16_body(const unsigned short* a, unsigned short* out, long long n, long long op) {
    long long i = (long long)blockIdx.x * blockDim.x + threadIdx.x;
    if (i < n) out[i] = ax_f2h(ax_unary(ax_h2f(a[i]), op));
}
extern "C" __global__ void axm_unary_f16(const unsigned short* a, unsigned short* out, long long n, long long op) { ax_unary_f16_body(a, out, n, op); }

__device__ void ax_binary_f16_body(const unsigned short* a, const unsigned short* b, unsigned short* out, long long n, long long rank, long long op,
    long long sh0, long long sh1, long long sh2, long long sh3, long long sh4, long long sh5, long long sh6, long long sh7,
    long long as0, long long as1, long long as2, long long as3, long long as4, long long as5, long long as6, long long as7,
    long long bs0, long long bs1, long long bs2, long long bs3, long long bs4, long long bs5, long long bs6, long long bs7) {
    long long i = (long long)blockIdx.x * blockDim.x + threadIdx.x;
    if (i >= n) return;
    long long shape[8] = {sh0, sh1, sh2, sh3, sh4, sh5, sh6, sh7};
    long long ast[8] = {as0, as1, as2, as3, as4, as5, as6, as7};
    long long bst[8] = {bs0, bs1, bs2, bs3, bs4, bs5, bs6, bs7};
    long long rem = i, ao = 0, bo = 0;
    for (long long d = rank - 1; d >= 0; --d) {
        long long coord = rem % shape[d];
        rem /= shape[d];
        ao += coord * ast[d];
        bo += coord * bst[d];
    }
    out[i] = ax_f2h(ax_binary(ax_h2f(a[ao]), ax_h2f(b[bo]), op));
}
extern "C" __global__ void axm_binary_f16(const unsigned short* a, const unsigned short* b, unsigned short* out, long long n, long long rank, long long op,
    long long sh0, long long sh1, long long sh2, long long sh3, long long sh4, long long sh5, long long sh6, long long sh7,
    long long as0, long long as1, long long as2, long long as3, long long as4, long long as5, long long as6, long long as7,
    long long bs0, long long bs1, long long bs2, long long bs3, long long bs4, long long bs5, long long bs6, long long bs7) {
    ax_binary_f16_body(a, b, out, n, rank, op, sh0, sh1, sh2, sh3, sh4, sh5, sh6, sh7,
        as0, as1, as2, as3, as4, as5, as6, as7, bs0, bs1, bs2, bs3, bs4, bs5, bs6, bs7);
}

__device__ void ax_matmul_f16_body(const unsigned short* a, const unsigned short* b, unsigned short* out, long long m, long long n, long long k) {
    long long idx = (long long)blockIdx.x * blockDim.x + threadIdx.x;
    if (idx >= m * n) return;
    long long row = idx / n, col = idx % n;
    float acc = 0.0f;
    for (long long p = 0; p < k; ++p) acc += ax_h2f(a[row * k + p]) * ax_h2f(b[p * n + col]);
    out[idx] = ax_f2h(acc);
}
extern "C" __global__ void axm_matmul_f16(const unsigned short* a, const unsigned short* b, unsigned short* out, long long m, long long n, long long k) { ax_matmul_f16_body(a, b, out, m, n, k); }

__device__ void ax_dot_f16_body(const unsigned short* a, const unsigned short* b, unsigned short* out, long long n) {
    if (threadIdx.x != 0 || blockIdx.x != 0) return;
    float acc = 0.0f;
    for (long long i = 0; i < n; ++i) acc += ax_h2f(a[i]) * ax_h2f(b[i]);
    out[0] = ax_f2h(acc);
}
extern "C" __global__ void axm_dot_f16(const unsigned short* a, const unsigned short* b, unsigned short* out, long long n) { ax_dot_f16_body(a, b, out, n); }

__device__ void ax_reduce_f16_body(const unsigned short* a, unsigned short* out, long long n, long long op) {
    if (blockIdx.x != 0 || threadIdx.x != 0) return;
    if (op == 0 || op == 2) {
        float acc = 0.0f;
        for (long long i = 0; i < n; ++i) acc += ax_h2f(a[i]);
        out[0] = ax_f2h(op == 2 ? acc / (float)n : acc);
    } else if (op == 1) {
        float acc = 1.0f;
        for (long long i = 0; i < n; ++i) acc *= ax_h2f(a[i]);
        out[0] = ax_f2h(acc);
    } else if (op == 3) {
        float best = ax_h2f(a[0]);
        for (long long i = 1; i < n; ++i) { float v = ax_h2f(a[i]); if (v > best) best = v; }
        out[0] = ax_f2h(best);
    } else {
        float best = ax_h2f(a[0]);
        for (long long i = 1; i < n; ++i) { float v = ax_h2f(a[i]); if (v < best) best = v; }
        out[0] = ax_f2h(best);
    }
}
extern "C" __global__ void axm_reduce_f16(const unsigned short* a, unsigned short* out, long long n, long long op) { ax_reduce_f16_body(a, out, n, op); }

__device__ void ax_axis_f16_body(const unsigned short* a, unsigned short* out, long long nout, long long outer, long long inner, long long ksize, long long op) {
    long long o = (long long)blockIdx.x * blockDim.x + threadIdx.x;
    if (o >= nout) return;
    long long oi = o / inner, ii = o % inner;
    long long base = (oi * ksize) * inner + ii;
    if (op == 0 || op == 1) {
        float acc = 0.0f;
        for (long long k = 0; k < ksize; ++k) acc += ax_h2f(a[base + k * inner]);
        out[o] = ax_f2h(op == 1 ? acc / (float)ksize : acc);
    } else if (op == 2) {
        float best = ax_h2f(a[base]);
        for (long long k = 1; k < ksize; ++k) { float v = ax_h2f(a[base + k * inner]); if (v > best) best = v; }
        out[o] = ax_f2h(best);
    } else {
        float best = ax_h2f(a[base]);
        for (long long k = 1; k < ksize; ++k) { float v = ax_h2f(a[base + k * inner]); if (v < best) best = v; }
        out[o] = ax_f2h(best);
    }
}
extern "C" __global__ void axm_axis_f16(const unsigned short* a, unsigned short* out, long long nout, long long outer, long long inner, long long ksize, long long op) { ax_axis_f16_body(a, out, nout, outer, inner, ksize, op); }

__device__ void ax_softmax_f16_body(const unsigned short* a, unsigned short* out, long long rows, long long dim) {
    long long r = (long long)blockIdx.x * blockDim.x + threadIdx.x;
    if (r >= rows) return;
    long long base = r * dim;
    float best = ax_h2f(a[base]);
    for (long long k = 1; k < dim; ++k) { float v = ax_h2f(a[base + k]); if (v > best) best = v; }
    float sum = 0.0f;
    for (long long k = 0; k < dim; ++k) sum += expf(ax_h2f(a[base + k]) - best);
    for (long long k = 0; k < dim; ++k) out[base + k] = ax_f2h(expf(ax_h2f(a[base + k]) - best) / sum);
}
extern "C" __global__ void axm_softmax_f16(const unsigned short* a, unsigned short* out, long long rows, long long dim) { ax_softmax_f16_body(a, out, rows, dim); }
