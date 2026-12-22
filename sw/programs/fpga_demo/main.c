/*
 * Board demo for the DE0-CV:
 *   - LEDs run a "Knight Rider" scanner; SW[3:0] sets the speed
 *   - HEX displays count primes found so far (in hex)
 *   - KEY0 resets the count; a status line goes out on the UART (GPIO_0[0], 115200 8N1)
 */
#include "pulsar.h"

static int is_prime(uint32_t n)
{
    if (n < 2) return 0;
    for (uint32_t d = 2; d * d <= n; d++) {
        uint32_t r = n;
        while (r >= d) r -= d;
        if (r == 0) return 0;
    }
    return 1;
}

int main(void)
{
    uint32_t pos = 0, dir = 1, n = 2, primes = 0;
    puts_("Pulsar RV32I on DE0-CV: knight rider + prime counter\n");
    for (;;) {
        if (KEY & 1u) { n = 2; primes = 0; }
        if (is_prime(n)) primes++;
        n++;
        HEX = primes;
        LEDR = 1u << pos;
        pos += dir ? 1 : (uint32_t)-1;
        if (pos == 9) dir = 0;
        if (pos == 0) dir = 1;
        uint32_t wait = (16u - (SW & 0xFu)) * 150000u;
        uint32_t t0 = CYCLE;
        while (CYCLE - t0 < wait)
            ;
        if ((n & 0xFF) == 0) {
            puts_("n=");
            put_dec(n);
            puts_(" primes=");
            put_dec(primes);
            puts_("\n");
        }
    }
}
