# crt0.S : arranque mínimo del FemtoRV32 (Lab 4)
# El procesador empieza en la dirección 0 (inicio de la RAM).
# Solo prepara la pila en el tope de la RAM (32 KB) y llama a main().

    .section .text.init
    .globl _start
_start:
    li   sp, 0x8000        # pila al final de la RAM de 32 KB
    call main
1:  j    1b                # si main() retorna, quedar en un bucle
