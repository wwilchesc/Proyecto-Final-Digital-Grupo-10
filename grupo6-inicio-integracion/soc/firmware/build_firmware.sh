#!/bin/bash
# build_firmware.sh : compila firmware/main.c + motor del Grupo 5 y genera soc/firmware.hex
#   - motor de juego: copia del Grupo 5 en firmware/motor-g5/ (origen: grupo5-juego-menu/firmware,
#     commit e537320). La copia se modifica aquí (seguidores de PAC-MAN); ver motor-g5/LEEME.md
#   - 8192 palabras de 32 bits (una por línea), que carga Memory.v con $readmemh
#   - ejecutar desde WSL:  bash firmware/build_firmware.sh   (dentro de soc/)
set -e
cd "$(dirname "$0")/.."
PREFIX=riscv64-unknown-elf
G5=firmware/motor-g5
G1=../../grupo1-memoria-externa/integracion/firmware   # i2c_eeprom.h (Grupo 1)
mkdir -p build

ENGINE="$G5/console.c $G5/controls.c $G5/maze.c $G5/snake.c $G5/draw.c $G5/services.c $G5/platform.c"

# -lgcc: divisiones/módulos (__udivsi3, ...) que usa el motor en RV32I
${PREFIX}-gcc -march=rv32i -mabi=ilp32 -ffreestanding -nostdlib -Os -fno-pic \
    -fno-stack-protector -Wl,--no-relax -std=c11 -Wall -Wextra \
    -I"$G5" -I"$G1" \
    -T firmware/linker.ld firmware/crt0.S firmware/main.c firmware/unal_menu.c firmware/minilib.c $ENGINE \
    -o build/firmware.elf -lgcc

${PREFIX}-objcopy -O binary build/firmware.elf build/firmware.bin

SIZE=$(stat -c %s build/firmware.bin)
if [ "$SIZE" -gt 32768 ]; then
    echo "ERROR: el programa ocupa $SIZE bytes; la RAM solo tiene 32768" >&2
    exit 1
fi

truncate -s 32768 build/firmware.bin
od -An -v -tx4 -w4 build/firmware.bin | tr -d ' ' > firmware.hex

echo "OK: programa de $SIZE bytes -> firmware.hex ($(wc -l < firmware.hex) palabras)"
