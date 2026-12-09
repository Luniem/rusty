// Times the workloads of bench.st. Each case runs in a loop that is calibrated to take at least
// MIN_SAMPLE_NS; the result is the median and the minimum of REPETITIONS samples per call.

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

#define REPETITIONS 21
#define MIN_SAMPLE_NS 20000000.0

int32_t chain_plain(int32_t depth, int32_t x);
int32_t chain_throw(int32_t depth, int32_t x);
int32_t chain_status(int32_t depth, int32_t x, int32_t *status);
int32_t catch_throw(int32_t depth, int32_t x);
int32_t catch_status(int32_t depth, int32_t x);
int32_t try_none(int32_t x);
int32_t try_catch(int32_t x);
int32_t try_finally(int32_t x);
int __exception_take(void *target);

typedef int64_t (*Loop)(int32_t depth, int64_t iterations);

static volatile int64_t sink;

// The loops, one per case. A positive x takes the normal path, a negative x the failure path.
#define VALID(i) ((int32_t)((i) & 0xff))
#define FAILING(i) (-1 - (int32_t)((i) & 0xff))

static int64_t loop_plain(int32_t depth, int64_t n) {
    int64_t sum = 0;
    for (int64_t i = 0; i < n; i++) sum += chain_plain(depth, VALID(i));
    return sum;
}

static int64_t loop_throw(int32_t depth, int64_t n) {
    int64_t sum = 0;
    for (int64_t i = 0; i < n; i++) sum += chain_throw(depth, VALID(i));
    return sum;
}

static int64_t loop_status(int32_t depth, int64_t n) {
    int64_t sum = 0;
    for (int64_t i = 0; i < n; i++) {
        int32_t status = 0;
        sum += chain_status(depth, VALID(i), &status) + status;
    }
    return sum;
}

static int64_t loop_catch_throw(int32_t depth, int64_t n) {
    int64_t sum = 0;
    for (int64_t i = 0; i < n; i++) sum += catch_throw(depth, FAILING(i));
    return sum;
}

static int64_t loop_catch_status(int32_t depth, int64_t n) {
    int64_t sum = 0;
    for (int64_t i = 0; i < n; i++) sum += catch_status(depth, FAILING(i));
    return sum;
}

static int64_t loop_try_none(int32_t depth, int64_t n) {
    (void)depth;
    int64_t sum = 0;
    for (int64_t i = 0; i < n; i++) sum += try_none(VALID(i));
    return sum;
}

static int64_t loop_try_catch(int32_t depth, int64_t n) {
    (void)depth;
    int64_t sum = 0;
    for (int64_t i = 0; i < n; i++) sum += try_catch(VALID(i));
    return sum;
}

static int64_t loop_try_finally(int32_t depth, int64_t n) {
    (void)depth;
    int64_t sum = 0;
    for (int64_t i = 0; i < n; i++) sum += try_finally(VALID(i));
    return sum;
}

// Timing
static double now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1e9 + (double)ts.tv_nsec;
}

static double sample(Loop loop, int32_t depth, int64_t iterations) {
    double start = now_ns();
    sink = loop(depth, iterations);
    return now_ns() - start;
}

static int compare(const void *a, const void *b) {
    double x = *(const double *)a, y = *(const double *)b;
    return (x > y) - (x < y);
}

static void measure(const char *name, Loop loop, int32_t depth) {
    int64_t iterations = 1000;
    while (sample(loop, depth, iterations) < MIN_SAMPLE_NS) iterations *= 2;

    double per_call[REPETITIONS];
    for (int r = 0; r < REPETITIONS; r++) per_call[r] = sample(loop, depth, iterations) / iterations;
    qsort(per_call, REPETITIONS, sizeof(double), compare);

    if (__exception_take(NULL)) {
        fprintf(stderr, "%s: an exception escaped\n", name);
        exit(1);
    }
    printf("%-14s %6d %10.2f %10.2f\n", name, depth, per_call[REPETITIONS / 2], per_call[0]);
}

int main(void) {
    static const int32_t depths[] = {0, 1, 4, 16, 64};
    static const struct { const char *name; Loop loop; } chains[] = {
        {"plain", loop_plain},
        {"throw", loop_throw},
        {"status", loop_status},
        {"catch_throw", loop_catch_throw},
        {"catch_status", loop_catch_status},
    };
    static const struct { const char *name; Loop loop; } entries[] = {
        {"try_none", loop_try_none},
        {"try_catch", loop_try_catch},
        {"try_finally", loop_try_finally},
    };

    printf("%-14s %6s %10s %10s\n", "case", "depth", "median_ns", "min_ns");
    for (size_t c = 0; c < sizeof(chains) / sizeof(chains[0]); c++)
        for (size_t d = 0; d < sizeof(depths) / sizeof(depths[0]); d++)
            measure(chains[c].name, chains[c].loop, depths[d]);
    for (size_t e = 0; e < sizeof(entries) / sizeof(entries[0]); e++)
        measure(entries[e].name, entries[e].loop, 0);
    return 0;
}
