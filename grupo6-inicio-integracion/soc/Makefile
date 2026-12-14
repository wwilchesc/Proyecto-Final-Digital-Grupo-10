# Makefile del SoC de la consola (Grupo 6): base Lab 4 + panel HUB75 (Grupo 4)
# + juego y menú (Grupo 5). Ejecutar desde WSL, dentro de soc/:
#   make firmware                  compila firmware/main.c + motor del Grupo 5 -> firmware.hex
#   make sim CICLOS=2000000        simula el SoC con el juego y comprueba el framebuffer
#   make syn                       sintetiza, hace place&route y genera build/top.fs
#   make config                    programa la tarjeta (requiere USB visible en WSL)
#   make clean                     borra build/
SHELL  := /bin/bash
TOOLS  := $(HOME)/gitPackages/digital-logic-design-tools/oss-cad-suite-2026-07-24/environment
RUN    := source $(TOOLS) &&

DEVICE := GW1NR-LV9QN88PC6/I5
FAMILY := GW1N-9C
BOTONES ?= 0
CICLOS  ?= 2000000

# Motor del juego: copia del Grupo 5 en firmware/motor-g5 (ver motor-g5/LEEME.md)
G5_DIR := firmware/motor-g5
G5_SRC := $(addprefix $(G5_DIR)/,console.c controls.c maze.c snake.c draw.c services.c platform.c)

# EEPROM I2C del Grupo 1 (fuente única en su carpeta, como el motor del Grupo 5)
G1_RTL := ../../grupo1-memoria-externa/integracion/rtl/perip_i2c.v \
          ../../grupo1-memoria-externa/integracion/rtl/i2c_control.v \
          ../../grupo1-memoria-externa/integracion/rtl/i2c_datapath.v

# Diseño (el panel HUB75 se toma de rtl/ del Grupo 6; el GPIO del Lab 4)
CORE := SOC.v chip_select.v cores/cpu/femtorv32_quark.v cores/memory/Memory.v \
        cores/uart/perip_uart.v cores/uart/uart.v cores/mult/perip_mult.v \
        cores/mult/mult.v ../rtl/perip_gpio.v ../rtl/perip_hub75.v ../rtl/perip_joystick.v ../rtl/perip_audio.v ../rtl/perip_i2s_core.v ../rtl/song_rom_audio.v \
        ../rtl/hub75/hub75_fb.v ../rtl/hub75/hub75_panel.v \
        ../rtl/hub75/hub75_datapath.v ../rtl/hub75/hub75_control.v \
        $(G1_RTL)

.PHONY: firmware sim sim-eeprom syn config clean

# Igual que sim, pero con la EEPROM del Grupo 1 conectada al bus I2C (récords)
sim-eeprom: build/SOC_flat.v sim/SOC_tb_eeprom.v
	$(RUN) iverilog -g2005 -DBENCH -o build/SOC_tb_eeprom.vvp -s SOC_tb_eeprom sim/SOC_tb_eeprom.v build/SOC_flat.v ../../grupo1-memoria-externa/sim/eeprom_model.v
	$(RUN) vvp -n build/SOC_tb_eeprom.vvp +ciclos=$(CICLOS)

firmware: firmware.hex

firmware.hex: firmware/main.c firmware/unal_menu.c firmware/unal_menu.h firmware/minilib.c firmware/crt0.S firmware/linker.ld firmware/build_firmware.sh $(G5_SRC)
	bash firmware/build_firmware.sh

# Aplanar el SoC en un solo archivo (Yosys resuelve referencias hacia adelante
# que Icarus no acepta). Se regenera si cambian las fuentes o el firmware.
build/SOC_flat.v: $(CORE) firmware.hex
	mkdir -p build
	# tribuf: conserva el 'z' de las líneas I2C (drenador abierto); sin él opt lo vuelve 0 y la simulación no ve el bus libre
	$(RUN) yosys -l build/yosys_flat.log -p "read_verilog -DBENCH $(CORE); prep -top SOC; hierarchy -check; tribuf; proc; opt -full; write_verilog -noattr -nodec build/SOC_flat.v"

sim: build/SOC_flat.v sim/SOC_tb_juego.v
	$(RUN) iverilog -g2005 -DBENCH -o build/SOC_tb_juego.vvp -s SOC_tb_juego sim/SOC_tb_juego.v build/SOC_flat.v
	$(RUN) vvp -n build/SOC_tb_juego.vvp +botones=$(BOTONES) +ciclos=$(CICLOS)

build/top.fs: top.v $(CORE) top.cst firmware.hex
	mkdir -p build
	$(RUN) yosys -l build/yosys-top.log -p "read_verilog top.v $(CORE); synth_gowin -top top -json build/top.json"
	$(RUN) nextpnr-himbaechel --json build/top.json --write build/top_pnr.json --device $(DEVICE) --vopt family=$(FAMILY) --vopt cst=top.cst --log build/nextpnr-top.log
	$(RUN) gowin_pack -d $(FAMILY) -o build/top.fs build/top_pnr.json

syn: build/top.fs

config: build/top.fs
	$(RUN) openFPGALoader -b tangnano9k -m build/top.fs

clean:
	rm -rf build
