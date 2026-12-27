#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>

static int32_t pack(uint32_t x) {
    // Casting a value above INT32_MAX directly is implementation-defined in C11.
    return x <= INT32_MAX ? (int32_t)x : -1 - (int32_t)(UINT32_MAX - x);
}

static int32_t mix(int32_t a, int32_t b, int32_t n) {
    uint32_t x = (uint32_t)a + (uint32_t)b;
    uint32_t k = (uint32_t)n & 31u;
    // A shift by 32 is undefined in C, including when k is zero.
    return pack((x << k) | (x >> ((0u - k) & 31u)));
}

int main(void) {
    int32_t a, b, n;
    int rc;
    while ((rc = scanf("%" SCNd32 " %" SCNd32 " %" SCNd32, &a, &b, &n)) == 3)
        printf("%" PRId32 "\n", mix(a, b, n));
    if (rc != EOF || !feof(stdin) || ferror(stdin) || fflush(stdout) == EOF || ferror(stdout))
        return 1;
    return 0;
}
