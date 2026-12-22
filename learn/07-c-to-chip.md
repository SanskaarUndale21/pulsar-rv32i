# Lesson 7: From C to a running chip

```
main.c --compiler--> assembly --assembler--> object --linker--> program.elf
                                                                    |
                       block RAM contents <-- imem.hex, dmem.hex <--+
```

1. **Cross-compiler.** `riscv64-unknown-elf-gcc` runs on your PC but produces RISC-V code. `-march=rv32i` limits it to instructions this processor has.
2. **Linker script.** `sw/common/link.ld` says which addresses hold code and which hold data, matching the hardware.
3. **Start-up code.** `sw/common/crt0.S` runs before `main`. It sets the stack pointer, clears uninitialised variables, calls `main`, then reports the return value.
4. **Hex files.** `tools/elf2hex.py` turns the program into text files that Verilog can load into its memories.

## No operating system, no library

There is no `printf`. `sw/common/pulsar.h` prints a number by finding its digits itself.

RV32I has no multiply or divide instruction either. For `a * b`, the compiler calls a small library function that shifts and adds. That is a big part of the matrix benchmark's running time.

## Look at your own code

After `make sim PROG=bench`, open `build/sw/bench/bench.dis`. It lists every instruction next to its address. The pipeline picture in lesson 4 uses these addresses.

Next: [Testing hardware](08-testing.md)
