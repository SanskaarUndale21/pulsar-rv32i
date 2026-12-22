# Pulsar RV32I
#   make test             official riscv-tests + directed pipeline tests
#   make sim PROG=bench   run a C program on the simulated SoC (hello, bench)
#   make plots            regenerate docs/images from simulation
#   make lint             Verilator lint
#   make modelsim         run the benchmark in ModelSim / Questa
#   make fpga             build the DE0-CV bitstream with Quartus Prime Lite

PROG   ?= bench
PYTHON ?= python3
QUARTUS_SH ?= quartus_sh
CORE   := rtl/pulsar_soc.v rtl/pulsar_core.v rtl/uart_tx.v
TB     := build/tb.vvp

test:
	./tests/run_riscv_tests.sh
	./tests/run_directed.sh

$(TB): sim/tb_soc.v $(CORE)
	mkdir -p build
	iverilog -g2012 -o $@ $^

prog:
	$(MAKE) -s -C sw PROG=$(PROG)

sim: $(TB) prog
	vvp -n $(TB) +imem=build/sw/$(PROG)/imem.hex +dmem=build/sw/$(PROG)/dmem.hex | tee build/$(PROG).log
	grep -q "PASS" build/$(PROG).log

plots: $(TB)
	$(MAKE) -s -C sw PROG=bench
	vvp -n $(TB) +imem=build/sw/bench/imem.hex +dmem=build/sw/bench/dmem.hex \
	    +trace=build/bench_trace.csv +vcd=build/bench.vcd > build/bench.log
	$(PYTHON) tools/plot_pipeline.py build/bench_trace.csv build/sw/bench/bench.dis docs/images/pipeline_diagram.png
	$(PYTHON) tools/plot_wave.py build/bench.vcd docs/images/core_waveform.png build/bench_trace.csv
	$(PYTHON) tools/plot_bench.py build/bench_trace.csv build/bench.log docs/images/cpi_breakdown.png

lint:
	verilator --lint-only -Wall -Wno-DECLFILENAME -Wno-PINCONNECTEMPTY -Wno-UNUSEDSIGNAL $(CORE) --top-module pulsar_soc

modelsim:
	$(MAKE) -s -C sw PROG=bench
	cd sim/modelsim && vsim -c -do run.do

fpga:
	$(MAKE) -s -C sw PROG=fpga_demo
	cp build/sw/fpga_demo/imem.hex build/sw/fpga_demo/dmem_b?.hex fpga/
	cd fpga && $(QUARTUS_SH) -t pulsar_de0cv.tcl

clean:
	rm -rf build

.PHONY: test prog sim plots lint modelsim fpga clean
