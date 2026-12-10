// ============================================================================
// perip_gpio.v : Periférico GPIO mapeado en memoria (Lab 4)
// ----------------------------------------------------------------------------
// Dirección base del bloque : 0x0041_0000 (cs[1] en chip_select)
//
// Tabla de registros (desplazamiento respecto a la base, 5 bits):
//   0x04  LEDS     L/E  bits [N_LEDS-1:0]  reset = 0   escritura guarda d_in
//   0x08  BOTONES  L    bits [N_BOT-1:0]   lectura de pulsadores sincronizados
//   otro  --       --   lectura = 0, escritura ignorada
//
// Reset : activo en ALTO (reset = 1 reinicia el periférico).
// Bus   : escritura  -> wr=1 y cs=1 durante un flanco de subida de clk.
//         lectura    -> rd=1 y cs=1; d_out se registra en el flanco siguiente
//                       (1 ciclo de latencia, como la RAM y perip_mult).
// ============================================================================
module perip_gpio #(
    parameter N_LEDS = 8,   // número de LEDs de salida   (8 en la guía; 6 en la Tang Nano 9K)
    parameter N_BOT  = 4    // número de pulsadores de entrada (4 en la guía; 2 en la Tang Nano 9K)
) (
    input  wire              clk,
    input  wire              reset,     // activo en alto
    input  wire [31:0]       d_in,      // dato de escritura (mem_wdata)
    input  wire              cs,        // selección del bloque (cs[1])
    input  wire [31:0]       addr,      // dirección completa (mem_addr)
    input  wire              rd,        // lectura del bus
    input  wire              wr,        // escritura del bus
    output reg  [31:0]       d_out,     // dato de lectura hacia el bus
    input  wire [N_BOT-1:0]  botones,   // pines BOTONES (asíncronos)
    output wire [N_LEDS-1:0] leds       // pines LEDS_EXT
);

    // ------------------------------------------------------------------
    // 1. Decodificador de direcciones
    // ------------------------------------------------------------------
    localparam [4:0] OFS_LEDS    = 5'h04;
    localparam [4:0] OFS_BOTONES = 5'h08;

    wire [4:0] ofs        = addr[4:0];
    wire       sel_leds    = cs & (ofs == OFS_LEDS);
    wire       sel_botones = cs & (ofs == OFS_BOTONES);

    // ------------------------------------------------------------------
    // 2. Escritura del registro LEDS y sincronizador de pulsadores
    // ------------------------------------------------------------------
    reg [N_LEDS-1:0] leds_reg;
    reg [N_BOT-1:0]  bot_ff1;   // primera etapa del sincronizador (puede ser metaestable)
    reg [N_BOT-1:0]  bot_ff2;   // segunda etapa: valor estable usado por el bus

    always @(posedge clk) begin
        if (reset) begin
            leds_reg <= {N_LEDS{1'b0}};
            bot_ff1  <= {N_BOT{1'b0}};
            bot_ff2  <= {N_BOT{1'b0}};
        end else begin
            if (wr && sel_leds)
                leds_reg <= d_in[N_LEDS-1:0];   // solo se guardan los bits que existen
            bot_ff1 <= botones;
            bot_ff2 <= bot_ff1;
        end
    end

    // ------------------------------------------------------------------
    // 3. Lectura: multiplexor de 32 bits, registrado en el flanco de reloj.
    //    El dato aparece en d_out un ciclo después de la petición de lectura,
    //    igual que la RAM y los periféricos del curso (perip_mult.v).
    // ------------------------------------------------------------------
    always @(posedge clk) begin
        if (reset)
            d_out <= 32'b0;
        else if (rd && sel_leds)
            d_out <= {{(32-N_LEDS){1'b0}}, leds_reg};
        else if (rd && sel_botones)
            d_out <= {{(32-N_BOT){1'b0}}, bot_ff2};
        else if (rd)
            d_out <= 32'b0;     // dirección sin registro: devuelve 0
    end

    assign leds = leds_reg;

endmodule
