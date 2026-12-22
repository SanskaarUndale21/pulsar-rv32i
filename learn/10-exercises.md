# Lesson 10: Exercises

Run `make test` after every change.

1. **Hello, you.** Change `sw/programs/hello/main.c` and run `make sim PROG=hello`.
2. **Break forwarding.** Make `fwd_a` always 0. Which directed test fails first? Explain why.
3. **Remove the stall.** Tie `stall` to 0. Which tests notice?
4. **Count branches.** Add a memory-mapped counter that increments when `redirect` is high, and print it from the benchmark.
5. **Reorder by hand.** Write an assembly loop with a load-use stall, then move an unrelated instruction into the gap. Measure both.
6. **Add multiplication.** Implement `MUL` in EX, build the software with `-march=rv32im`, and compare the matrix benchmark. Keep in mind that this option also lets the compiler emit divide instructions.
7. **Predict branches.** Predict backward branches as taken, since loops usually repeat. How much does CPI improve?
8. **Add a UART receiver** and write a small command line that sets the LEDs.
