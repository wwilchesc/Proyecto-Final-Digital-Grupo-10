# Makefile de la prueba del menú 64x64 (Grupo 6 integra, Grupo 5 dibuja, Grupo 4 barrido)
# Ejecutar desde WSL, dentro de fpga/menu_test/:
#   make syn      sintetiza y genera build/menu_test.fs
#   make config   carga el bitstream en la Tang Nano 9K (SRAM)
#   make detect   comprueba que la placa responde por USB
SHELL  := /bin/bash
TOOLS  := $(HOME)/gitPackages/digital-logic-design-tools/oss-cad-suite-2026-07-24/environment
RUN    := source $(TOOLS) &&

DEVICE := GW1NR-LV9QN88PC6/I5
FAMILY := GW1N-9C

G6 := ../..
G5 := ../../../grupo5-juego-menu/rtl/menu

SRC := menu_test_top.v \
       $(G5)/menu_render.v $(G5)/menu_pixel.v $(G5)/menu_text.v \
       $(G6)/rtl/hub75/hub75_fb.v $(G6)/rtl/hub75/hub75_panel.v \
       $(G6)/rtl/hub75/hub75_datapath.v $(G6)/rtl/hub75/hub75_control.v

.PHONY: syn config detect clean

build/menu_test.fs: $(SRC) menu_test.cst
	mkdir -p build
	$(RUN) yosys -l build/yosys.log -p "read_verilog $(SRC); synth_gowin -top menu_test_top -json build/menu_test.json"
	$(RUN) nextpnr-himbaechel --json build/menu_test.json --write build/menu_test_pnr.json --device $(DEVICE) --vopt family=$(FAMILY) --vopt cst=menu_test.cst --freq 27 --log build/nextpnr.log
	$(RUN) gowin_pack -d $(FAMILY) -o build/menu_test.fs build/menu_test_pnr.json

syn: build/menu_test.fs

config: build/menu_test.fs
	$(RUN) openFPGALoader -b tangnano9k -m build/menu_test.fs

detect:
	$(RUN) openFPGALoader --detect

clean:
	rm -rf build
