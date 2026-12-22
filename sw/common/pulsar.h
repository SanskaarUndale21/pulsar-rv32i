/* Pulsar SoC: memory-mapped I/O and tiny runtime (no libc needed) */
#ifndef PULSAR_H
#define PULSAR_H
#include <stdint.h>

#define MMIO(off)   (*(volatile uint32_t *)(0x80000000u + (off)))
#define LEDR        MMIO(0x00)
#define HEX         MMIO(0x04)
#define SW          MMIO(0x08)
#define KEY         MMIO(0x0C)
#define UART_TX     MMIO(0x10)
#define UART_STATUS MMIO(0x14)
#define CYCLE       MMIO(0x18)
#define INSTRET     MMIO(0x1C)

static inline void putc_(char c)
{
    while (UART_STATUS & 1u)
        ;
    UART_TX = (uint8_t)c;
}

static inline void puts_(const char *s)
{
    while (*s) {
        if (*s == '\n')
            putc_('\r');
        putc_(*s++);
    }
}

/* RV32I has no divide instruction: print using repeated subtraction of powers of 10 */
static inline void put_dec(uint32_t v)
{
    static const uint32_t p10[] = {1000000000u, 100000000u, 10000000u, 1000000u, 100000u,
                                   10000u, 1000u, 100u, 10u, 1u};
    int started = 0;
    for (int i = 0; i < 10; i++) {
        char d = '0';
        while (v >= p10[i]) {
            v -= p10[i];
            d++;
        }
        if (d != '0' || started || i == 9) {
            putc_(d);
            started = 1;
        }
    }
}

static inline void put_hex(uint32_t v)
{
    for (int i = 28; i >= 0; i -= 4)
        putc_("0123456789abcdef"[(v >> i) & 0xF]);
}

/* print "x.yz" for a ratio a/b (used for CPI), two decimals, without division */
static inline void put_ratio(uint32_t a, uint32_t b)
{
    uint32_t whole = 0;
    while (a >= b) { a -= b; whole++; }
    put_dec(whole);
    putc_('.');
    for (int i = 0; i < 2; i++) {
        a = (a << 3) + (a << 1);           /* a *= 10 */
        uint32_t d = 0;
        while (a >= b) { a -= b; d++; }
        putc_((char)('0' + d));
    }
}
#endif
