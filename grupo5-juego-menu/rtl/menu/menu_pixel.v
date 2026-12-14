// ============================================================================
// menu_pixel.v : color de un píxel de la pantalla de menú 64x64 (Grupo 5)
// ----------------------------------------------------------------------------
// Adaptación de menu_screen.v del Lab 3 (480x272, RGB565) a 64x64 con la
// paleta de 3 bits {R,G,B} del Grupo 5.
//
// Diseño (x, y en 0..63, origen arriba a la izquierda):
//   fila 0-7   : título "MENU" centrado
//   columna x=31-32 : divisor vertical azul
//   izquierda  : CONFIG  -> JOY, INFO
//   derecha    : JUEGOS  -> PAC, SNAKE, TONO
//   abajo der. : EXIT
//   marcador ">" junto al elemento seleccionado; seleccionado = amarillo.
//
// Colores (3 bits): 0 negro, 1 azul, 2 verde, 3 cian, 4 rojo, 5 magenta,
//                   6 amarillo, 7 blanco.
// ============================================================================
module menu_pixel (
    input  wire [5:0] x,
    input  wire [5:0] y,
    input  wire       menu_col,        // 0 = CONFIG (izq.), 1 = JUEGOS (der.)
    input  wire [2:0] menu_row,        // fila seleccionada (0..2)
    input  wire       exit_selected,   // 1 = EXIT seleccionado
    output reg  [2:0] color
);

    localparam [2:0] C_NEGRO = 3'd0, C_AZUL = 3'd1, C_CIAN = 3'd3,
                     C_ROJO  = 3'd4, C_AMAR = 3'd6, C_BLANCO = 3'd7;

    // Cadenas (5 bits por carácter, ver menu_text.v)
    // El primer carácter va en la posición más significativa
    localparam [39:0] T_MENU   = {5'd9,  5'd3,  5'd10, 5'd15};          // MENU
    localparam [39:0] T_CONFIG = {5'd2,  5'd11, 5'd10, 5'd4, 5'd6, 5'd5}; // CONFIG
    localparam [39:0] T_JUEGOS = {5'd7,  5'd15, 5'd3,  5'd5, 5'd11, 5'd13}; // JUEGOS
    localparam [39:0] T_JOY    = {5'd7,  5'd11, 5'd17};                 // JOY
    localparam [39:0] T_INFO   = {5'd6,  5'd10, 5'd4,  5'd11};          // INFO
    localparam [39:0] T_PAC    = {5'd12, 5'd1,  5'd2};                  // PAC
    localparam [39:0] T_SNAKE  = {5'd13, 5'd10, 5'd1,  5'd8, 5'd3};     // SNAKE
    localparam [39:0] T_TONO   = {5'd14, 5'd11, 5'd10, 5'd11};          // TONO
    localparam [39:0] T_EXIT   = {5'd3,  5'd16, 5'd6,  5'd14};          // EXIT
    localparam [39:0] T_FLECHA = 40'd31;                                // >

    // Posiciones de fila (Y) de los elementos
    localparam [5:0] Y_TITULO = 6'd1, Y_HDR = 6'd10;
    localparam [5:0] Y_R0 = 6'd18, Y_R1 = 6'd27, Y_R2 = 6'd36, Y_EXIT = 6'd56;

    // ---- texto ----
    wire t_menu,  h_conf, h_jue;
    wire l_joy, l_info, r_pac, r_snake, r_tono, t_exit;
    wire m_l0, m_l1, m_r0, m_r1, m_r2, m_exit;

    menu_text #(.S(T_MENU),   .N(4), .X0(24), .Y0(Y_TITULO)) u_menu (.x(x), .y(y), .lit(t_menu));
    menu_text #(.S(T_CONFIG), .N(6), .X0(5),  .Y0(Y_HDR))    u_conf (.x(x), .y(y), .lit(h_conf));
    menu_text #(.S(T_JUEGOS), .N(6), .X0(39), .Y0(Y_HDR))    u_jue  (.x(x), .y(y), .lit(h_jue));

    menu_text #(.S(T_JOY),   .N(3), .X0(5),  .Y0(Y_R0))  u_joy   (.x(x), .y(y), .lit(l_joy));
    menu_text #(.S(T_INFO),  .N(4), .X0(5),  .Y0(Y_R1))  u_info  (.x(x), .y(y), .lit(l_info));
    menu_text #(.S(T_PAC),   .N(3), .X0(39), .Y0(Y_R0))  u_pac   (.x(x), .y(y), .lit(r_pac));
    menu_text #(.S(T_SNAKE), .N(5), .X0(39), .Y0(Y_R1))  u_snake (.x(x), .y(y), .lit(r_snake));
    menu_text #(.S(T_TONO),  .N(4), .X0(39), .Y0(Y_R2))  u_tono  (.x(x), .y(y), .lit(r_tono));
    menu_text #(.S(T_EXIT),  .N(4), .X0(44), .Y0(Y_EXIT)) u_exit (.x(x), .y(y), .lit(t_exit));

    // ---- marcadores ">" ----
    menu_text #(.S(T_FLECHA), .N(1), .X0(1),  .Y0(Y_R0))   k_l0 (.x(x), .y(y), .lit(m_l0));
    menu_text #(.S(T_FLECHA), .N(1), .X0(1),  .Y0(Y_R1))   k_l1 (.x(x), .y(y), .lit(m_l1));
    menu_text #(.S(T_FLECHA), .N(1), .X0(35), .Y0(Y_R0))   k_r0 (.x(x), .y(y), .lit(m_r0));
    menu_text #(.S(T_FLECHA), .N(1), .X0(35), .Y0(Y_R1))   k_r1 (.x(x), .y(y), .lit(m_r1));
    menu_text #(.S(T_FLECHA), .N(1), .X0(35), .Y0(Y_R2))   k_r2 (.x(x), .y(y), .lit(m_r2));
    menu_text #(.S(T_FLECHA), .N(1), .X0(40), .Y0(Y_EXIT)) k_ex (.x(x), .y(y), .lit(m_exit));

    // ---- selección ----
    wire sel_l0 = !exit_selected && !menu_col && (menu_row == 3'd0);
    wire sel_l1 = !exit_selected && !menu_col && (menu_row == 3'd1);
    wire sel_r0 = !exit_selected &&  menu_col && (menu_row == 3'd0);
    wire sel_r1 = !exit_selected &&  menu_col && (menu_row == 3'd1);
    wire sel_r2 = !exit_selected &&  menu_col && (menu_row == 3'd2);

    // ---- divisor ----
    wire divisor = (x >= 6'd31) && (x <= 6'd32) && (y >= 6'd9) && (y <= 6'd60);

    always @(*) begin
        color = C_NEGRO;
        if (divisor)                    color = C_AZUL;
        if (t_menu || h_conf || h_jue)  color = C_CIAN;
        if (t_menu)                     color = C_BLANCO;
        if (l_joy)   color = sel_l0 ? C_AMAR : C_BLANCO;
        if (l_info)  color = sel_l1 ? C_AMAR : C_BLANCO;
        if (r_pac)   color = sel_r0 ? C_AMAR : C_BLANCO;
        if (r_snake) color = sel_r1 ? C_AMAR : C_BLANCO;
        if (r_tono)  color = sel_r2 ? C_AMAR : C_BLANCO;
        if (t_exit)  color = exit_selected ? C_AMAR : C_ROJO;
        if (m_l0 && sel_l0) color = C_AMAR;
        if (m_l1 && sel_l1) color = C_AMAR;
        if (m_r0 && sel_r0) color = C_AMAR;
        if (m_r1 && sel_r1) color = C_AMAR;
        if (m_r2 && sel_r2) color = C_AMAR;
        if (m_exit && exit_selected) color = C_AMAR;
    end

endmodule
