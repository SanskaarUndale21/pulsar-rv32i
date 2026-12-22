/*
 * Benchmark suite: runs five classic kernels, checks their results and reports
 * cycles, instructions and CPI (cycles per instruction) from the hardware counters.
 */
#include "pulsar.h"

#define N_SORT 64

static uint32_t fib_rec(uint32_t n) { return n < 2 ? n : fib_rec(n - 1) + fib_rec(n - 2); }

static uint32_t bench_fib(void) { return fib_rec(15); }                    /* 610 */

static uint32_t lcg_state;
static uint32_t lcg(void) { lcg_state = lcg_state * 1664525u + 1013904223u; return lcg_state; }

static uint32_t bench_sort(void)
{
    static int32_t a[N_SORT];
    lcg_state = 1;
    for (int i = 0; i < N_SORT; i++)
        a[i] = (int32_t)(lcg() >> 8);
    for (int i = 0; i < N_SORT - 1; i++)
        for (int j = 0; j < N_SORT - 1 - i; j++)
            if (a[j] > a[j + 1]) {
                int32_t t = a[j]; a[j] = a[j + 1]; a[j + 1] = t;
            }
    for (int i = 1; i < N_SORT; i++)
        if (a[i - 1] > a[i])
            return 0;
    return (uint32_t)a[0] ^ (uint32_t)a[N_SORT - 1];
}

static uint32_t bench_crc32(void)
{
    static uint8_t buf[1024];
    for (int i = 0; i < 1024; i++)
        buf[i] = (uint8_t)(i * 7 + 3);
    uint32_t crc = 0xFFFFFFFFu;
    for (int i = 0; i < 1024; i++) {
        crc ^= buf[i];
        for (int b = 0; b < 8; b++)
            crc = (crc >> 1) ^ (0xEDB88320u & (0u - (crc & 1u)));
    }
    return ~crc;
}

static uint32_t bench_matmul(void)
{
    static int32_t A[8][8], B[8][8], C[8][8];
    for (int i = 0; i < 8; i++)
        for (int j = 0; j < 8; j++) {
            A[i][j] = i + j;
            B[i][j] = i - j;
        }
    for (int i = 0; i < 8; i++)
        for (int j = 0; j < 8; j++) {
            int32_t s = 0;
            for (int k = 0; k < 8; k++)
                s += A[i][k] * B[k][j];          /* software multiply: RV32I has no MUL */
            C[i][j] = s;
        }
    uint32_t sum = 0;
    for (int i = 0; i < 8; i++)
        for (int j = 0; j < 8; j++)
            sum += (uint32_t)C[i][j] * (uint32_t)(i + 1);
    return sum;
}

static uint32_t bench_sieve(void)
{
    static uint8_t composite[2000];
    uint32_t count = 0;
    for (int i = 2; i < 2000; i++) {
        if (composite[i])
            continue;
        count++;
        for (int j = i + i; j < 2000; j += i)
            composite[j] = 1;
    }
    return count;                                  /* 303 primes below 2000 */
}

struct bench { const char *name; uint32_t (*fn)(void); uint32_t expect; };

int main(void)
{
    static const struct bench suite[] = {
        {"fib(15) recursive ", bench_fib, 610},
        {"bubble sort 64    ", bench_sort, 0x00fab5e3},
        {"crc32 1 KB        ", bench_crc32, 0x5d3de8ed},
        {"matmul 8x8 (sw *) ", bench_matmul, 0x00002f40},
        {"sieve < 2000      ", bench_sieve, 303},
    };
    puts_("\nPulsar RV32I benchmark (5-stage pipeline, 50 MHz)\n");
    puts_("kernel               result      cycles     instret   CPI\n");
    uint32_t tc = 0, ti = 0;
    int bad = 0;
    for (unsigned i = 0; i < sizeof(suite) / sizeof(suite[0]); i++) {
        uint32_t c0 = CYCLE, i0 = INSTRET;
        uint32_t r = suite[i].fn();
        uint32_t c = CYCLE - c0, n = INSTRET - i0;
        tc += c;
        ti += n;
        puts_(suite[i].name);
        puts_("   ");
        put_hex(r);
        puts_("  ");
        put_dec(c);
        puts_("     ");
        put_dec(n);
        puts_("     ");
        put_ratio(c, n);
        if (suite[i].expect && r != suite[i].expect) {
            puts_("  WRONG");
            bad = 1;
        }
        puts_("\n");
    }
    puts_("total                           ");
    put_dec(tc);
    puts_("     ");
    put_dec(ti);
    puts_("     ");
    put_ratio(tc, ti);
    puts_("\n");
    return bad;
}
