# Running on the DE0-CV

Needs Quartus Prime Lite with Cyclone V support (20.1 was used).

```bash
make fpga QUARTUS_SH=/path/to/quartus/bin/quartus_sh
quartus_pgm -c USB-Blaster -m jtag -o "p;fpga/output_files/pulsar_de0cv.sof"
```

If the cable has a different name, `quartus_pgm -l` lists it.

What `sw/programs/fpga_demo` should do:

- The red LEDs sweep back and forth. SW3 to SW0 set the speed.
- The six displays show how many primes have been found, in hexadecimal.
- KEY0 restarts the count. RESET_N resets the processor.
- Status text leaves on `GPIO_0[0]` at 115200 baud, 8N1, 3.3 V. Connect it to the RX pin of a 3.3 V USB-serial adapter and share ground.

To run your own program, add `sw/programs/<name>/main.c`, change `PROG` in the `fpga` target, and rebuild. The memories are initialised from the hex files inside the bitstream.
