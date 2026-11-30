SHELL := /bin/bash
CROSS ?= riscv64-unknown-elf-
REPO ?= ../Proyecto-Final-Digital-Grupo-10
PORT ?= /dev/ttyUSB1
STEP_CYCLES ?= 4050000
CFLAGS := -march=rv32i -mabi=ilp32 -Os -ffreestanding -fno-builtin -msmall-data-limit=0 -mno-relax -ffunction-sections -fdata-sections -Wall -Wextra
GAME := firmware/retro.c
RTL := $(wildcard rtl/*.v)
IV_RELAX := $(shell iverilog -gno-strict-declaration -E -o /dev/null /dev/null >/dev/null 2>&1 && echo -gno-strict-declaration -Wno-declaration-after-use)
.PHONY: fuentes firmware sim sim-teclado syn config stats teclado clean check-src
fuentes:
	python3 tools/importar_fuentes.py "$(REPO)"
check-src:
	@test -f rtl/femtorv32_quark.v && test -f firmware/retro.h && test -f firmware/retro.c || { echo 'Ejecuta primero make fuentes REPO=/ruta/al/repositorio'; exit 1; }
build:
	mkdir -p build
# Siempre recompilar para que STEP_CYCLES nunca quede obsoleto.
firmware: check-src | build
	$(CROSS)gcc $(CFLAGS) -nostdlib -T firmware/linker.ld -Wl,--gc-sections,--no-relax,-Map=build/firmware.map firmware/crt0.S firmware/main.c firmware/libc_min.c $(GAME) -lgcc -o build/firmware.elf
	$(CROSS)size build/firmware.elf
	$(CROSS)objcopy -O binary build/firmware.elf build/firmware.bin
	python3 tools/bin2hex.py build/firmware.bin build/firmware.hex
sim-teclado: | build
	iverilog -g2012 -s tb_teclado -o build/tb_teclado sim/tb_teclado.v rtl/perip_teclado.v rtl/uart_keyboard_rx.v
	vvp build/tb_teclado
sim: firmware
	iverilog -g2012 $(IV_RELAX) -DBENCH -s tb_soc -o build/tb_soc sim/tb_soc.v $(RTL)
	vvp build/tb_soc
syn: firmware
	yosys -p 'read_verilog $(RTL); synth_gowin -top top -json build/top.json' -l build/yosys.log
	nextpnr-himbaechel --device GW1NR-LV9QN88PC6/I5 --vopt family=GW1N-9C --vopt cst=top.cst --freq 27 --json build/top.json --write build/top_pnr.json -l build/nextpnr.log
	gowin_pack -d GW1N-9C -o build/top.fs build/top_pnr.json
config:
	@test -s build/top.fs || { echo 'Ejecuta make syn primero'; exit 1; }
	openFPGALoader -b tangnano9k -m build/top.fs
stats:
	grep -A25 'Device utilisation' build/nextpnr.log
	grep 'Max frequency' build/nextpnr.log
teclado:
	python3 teclado.py --port "$(PORT)"
clean:
	rm -rf build
