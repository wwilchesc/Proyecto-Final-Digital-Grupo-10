// ============================================================================
// menu_text.v : texto 3x5 para la pantalla 64x64 (Grupo 5)
// ----------------------------------------------------------------------------
// Dibuja una cadena de N caracteres a partir de (X0, Y0). Cada carácter ocupa
// 3 píxeles de ancho y 5 de alto, con 1 píxel de separación.
// Códigos de carácter (5 bits): 0 = espacio, 1..17 = letras, 31 = flecha ">".
// Las plantillas 3x5 son las mismas que usa draw.c del Grupo 5.
// Salida combinacional: lit = 1 si el píxel (x, y) pertenece al texto.
// ============================================================================
module menu_text #(
    parameter [39:0] S  = 40'd0,  // cadena: 5 bits por carácter, primero el más a la izquierda
    parameter        N  = 1,      // número de caracteres
    parameter        X0 = 0,
    parameter        Y0 = 0
) (
    input  wire [5:0] x,
    input  wire [5:0] y,
    output wire       lit
);

    // Plantilla 3x5: bit (14 - (fila*3 + columna)) = 1 si el píxel está encendido
    function [14:0] glyph15;
        input [4:0] code;
        begin
            case (code)
                5'd1:  glyph15 = 15'b010_101_111_101_101; // A
                5'd2:  glyph15 = 15'b011_100_100_100_011; // C
                5'd3:  glyph15 = 15'b111_100_110_100_111; // E
                5'd4:  glyph15 = 15'b111_100_110_100_100; // F
                5'd5:  glyph15 = 15'b011_100_101_101_011; // G
                5'd6:  glyph15 = 15'b111_010_010_010_111; // I
                5'd7:  glyph15 = 15'b001_001_001_101_010; // J
                5'd8:  glyph15 = 15'b101_101_110_101_101; // K
                5'd9:  glyph15 = 15'b101_111_111_101_101; // M
                5'd10: glyph15 = 15'b101_111_111_111_101; // N
                5'd11: glyph15 = 15'b010_101_101_101_010; // O
                5'd12: glyph15 = 15'b110_101_110_100_100; // P
                5'd13: glyph15 = 15'b011_100_010_001_110; // S
                5'd14: glyph15 = 15'b111_010_010_010_010; // T
                5'd15: glyph15 = 15'b101_101_101_101_111; // U
                5'd16: glyph15 = 15'b101_101_010_101_101; // X
                5'd17: glyph15 = 15'b101_101_010_010_010; // Y
                5'd31: glyph15 = 15'b100_010_001_010_100; // >
                default: glyph15 = 15'b0;
            endcase
        end
    endfunction

    wire [5:0] rx = x - X0;
    wire [5:0] ry = y - Y0;
    wire       in_box = (x >= X0) && (x < X0 + 4*N - 1) && (y >= Y0) && (y < Y0 + 5);

    wire [2:0] idx = rx[5:2];          // índice del carácter (rx / 4)
    wire [1:0] cx  = rx[1:0];          // columna dentro de la celda (rx % 4)

    wire [5:0] shift = 5*(N-1-idx);
    wire [39:0] sh   = S >> shift;
    wire [4:0] code  = sh[4:0];

    wire [14:0] g = glyph15(code);
    wire [3:0]  bit_pos = ry[2:0]*3 + cx;  // fila*3 + columna (0..14)
    wire        on = (cx < 3) && g[14 - bit_pos];

    assign lit = in_box && on;

endmodule
