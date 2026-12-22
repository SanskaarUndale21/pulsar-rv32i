# Build a program into IMEM/DMEM images:  make PROG=bench
CROSS  ?= riscv64-unknown-elf-
CC     := $(CROSS)gcc
PROG   ?= hello
OUT    := ../build/sw/$(PROG)
CFLAGS := -march=rv32i -mabi=ilp32 -O2 -ffreestanding -nostdlib -nostartfiles -static \
          -Wall -Wextra -Icommon -T common/link.ld

all: $(OUT)/imem.hex

$(OUT)/$(PROG).elf: common/crt0.S programs/$(PROG)/main.c common/pulsar.h common/link.ld
	mkdir -p $(OUT)
	$(CC) $(CFLAGS) common/crt0.S programs/$(PROG)/main.c -lgcc -o $@
	$(CROSS)objdump -d $@ > $(OUT)/$(PROG).dis
	$(CROSS)size $@

$(OUT)/imem.hex: $(OUT)/$(PROG).elf
	python3 ../tools/elf2hex.py $< $(OUT)/imem.hex $(OUT)/dmem.hex

.PHONY: all
