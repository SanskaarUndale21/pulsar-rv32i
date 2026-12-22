# ModelSim / Questa: run a program on the Pulsar SoC
#   cd sim/modelsim && vsim -c -do run.do
#   (GUI: vsim -do run.do, then use the Wave window)
# Build the benchmark first: make -C ../../sw PROG=bench
if {[file exists work]} { vdel -lib work -all }
vlib work
vlog -quiet ../../rtl/pulsar_core.v ../../rtl/uart_tx.v ../../rtl/pulsar_soc.v ../tb_soc.v
vsim -quiet -c tb_soc +imem=../../build/sw/bench/imem.hex +dmem=../../build/sw/bench/dmem.hex
if {![batch_mode]} {
    add wave -group pipeline sim:/tb_soc/dut/core/dbg_pc_id sim:/tb_soc/dut/core/dbg_pc_ex \
        sim:/tb_soc/dut/core/dbg_pc_mem sim:/tb_soc/dut/core/dbg_pc_wb \
        sim:/tb_soc/dut/core/dbg_stall sim:/tb_soc/dut/core/dbg_flush \
        sim:/tb_soc/dut/core/dbg_fwd_a sim:/tb_soc/dut/core/dbg_fwd_b
}
run -all
quit -f
