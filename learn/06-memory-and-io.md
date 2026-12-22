# Lesson 6: Memory and talking to the outside world

## Two memories

This processor has one memory for instructions and another for data (a **Harvard** arrangement). That way it can fetch an instruction and load data in the same cycle.

Memory is addressed in bytes, but the RAM is 32 bits wide. To store a single byte without disturbing its neighbours, each of the four bytes has its own write-enable signal, called a **byte strobe**. Loading a byte reads the whole word and picks out the right part.

## Memory-mapped I/O

How does a program switch on an LED? There is no LED instruction. Instead, some addresses are wired to hardware rather than to RAM:

```c
#define LEDR (*(volatile uint32_t *)0x80000000)
LEDR = 0x3FF;      /* all ten LEDs on */
```

`volatile` tells the compiler that every read and write matters and must not be optimised away.

In `rtl/pulsar_soc.v`, bit 31 of the address decides: 0 goes to RAM, 1 goes to devices.

## UART: text over one wire

A UART sends a byte one bit after another on a single wire. The line rests at 1. A 0 announces a new byte, then come eight data bits (lowest first), then a 1. Both sides must agree on the speed, here 115200 bits per second. At 50 MHz each bit lasts 434 clock cycles.

Because that is slow compared with the processor, software checks a busy flag before sending the next byte.

**See it in the code:** `rtl/uart_tx.v`, and `putc_` in `sw/common/pulsar.h`.

Next: [From C to a running chip](07-c-to-chip.md)
