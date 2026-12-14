// ============================================================================
// tb_menu_pixel.v : dibuja la pantalla de menú 64x64 como texto en la consola
// ----------------------------------------------------------------------------
// Caracteres: '.' negro, '#' blanco, '*' amarillo, 'c' cian, 'r' rojo, '|' azul.
// Recorre los 64x64 píxeles con (menu_col, menu_row, exit_selected) fijos.
// ============================================================================
`timescale 1ns/1ps

module tb_menu_pixel;

    reg  [5:0] x, y;
    reg        menu_col;
    reg  [2:0] menu_row;
    reg        exit_selected;
    wire [2:0] color;
    integer    i, j, k;

    menu_pixel dut (
        .x(x), .y(y),
        .menu_col(menu_col),
        .menu_row(menu_row),
        .exit_selected(exit_selected),
        .color(color)
    );

    task dump;
        begin
            for (j = 0; j < 64; j = j + 1) begin
                for (i = 0; i < 64; i = i + 1) begin
                    x = i; y = j;
                    #1;
                    case (color)
                        3'd0: $write(".");
                        3'd7: $write("#");
                        3'd6: $write("*");
                        3'd3: $write("c");
                        3'd4: $write("r");
                        3'd1: $write("|");
                        default: $write("?");
                    endcase
                end
                $write("\n");
            end
        end
    endtask

    initial begin
        // Caso 1: CONFIG/JOY seleccionado
        menu_col = 0; menu_row = 0; exit_selected = 0;
        $display("=== menu_col=0 row=0 ===");
        dump;

        // Caso 2: JUEGOS / SNAKE seleccionado
        menu_col = 1; menu_row = 1; exit_selected = 0;
        $display("=== menu_col=1 row=1 ===");
        dump;

        // Caso 3: EXIT seleccionado
        menu_col = 1; menu_row = 0; exit_selected = 1;
        $display("=== EXIT ===");
        dump;

        $finish;
    end

endmodule
