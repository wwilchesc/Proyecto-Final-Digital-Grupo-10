// ============================================================================
// chip_select.v : decodificador de direcciones del SoC (Grupo 6)
// ----------------------------------------------------------------------------
// Base: chip_select.v del Lab 4. Se añaden dos bloques del panel HUB75:
//   cs[7] 0x0048_0000  framebuffer HUB75 (Grupo 4)
//   cs[8] 0x004C_0000  control de pantalla HUB75 (reservado)
// La decodificación usa mem_addr[31:16]. Cualquier dirección no asignada
// cae en la RAM (cs[6]), como en el Lab 4.
// ============================================================================
module chip_select (
    input  wire [31:0] mem_addr,
    input  wire [31:0] chip0_dout,   // 0x0040_0000 UART
    input  wire [31:0] chip1_dout,   // 0x0041_0000 GPIO
    input  wire [31:0] chip2_dout,   // 0x0042_0000 multiplicador
    input  wire [31:0] chip3_dout,   // 0x0043_0000 libre
    input  wire [31:0] chip4_dout,   // 0x0044_0000 libre
    input  wire [31:0] chip5_dout,   // 0x0046_0000 EEPROM I2C (Grupo 1)
    input  wire [31:0] chip6_dout,   // RAM (por defecto)
    input  wire [31:0] chip7_dout,   // 0x0048_0000 framebuffer HUB75
    input  wire [31:0] chip8_dout,   // 0x004C_0000 control HUB75
    output reg  [8:0]  cs,
    output reg  [31:0] mem_rdata
);

  localparam [15:0] CHIP0ADDR = 16'h0040;
  localparam [15:0] CHIP1ADDR = 16'h0041;
  localparam [15:0] CHIP2ADDR = 16'h0042;
  localparam [15:0] CHIP3ADDR = 16'h0043;
  localparam [15:0] CHIP4ADDR = 16'h0047;  // audio I2S (Grupo 3), antes libre
  localparam [15:0] CHIP5ADDR = 16'h0046;  // EEPROM I2C 24LC256 (Grupo 1), antes libre en 0x0045
  localparam [15:0] CHIP7ADDR = 16'h0048;
  localparam [15:0] CHIP8ADDR = 16'h004C;

  localparam [8:0] CHIP0CS = 9'b000000001;
  localparam [8:0] CHIP1CS = 9'b000000010;
  localparam [8:0] CHIP2CS = 9'b000000100;
  localparam [8:0] CHIP3CS = 9'b000001000;
  localparam [8:0] CHIP4CS = 9'b000010000;
  localparam [8:0] CHIP5CS = 9'b000100000;
  localparam [8:0] CHIP6CS = 9'b001000000;
  localparam [8:0] CHIP7CS = 9'b010000000;
  localparam [8:0] CHIP8CS = 9'b100000000;

  // ============== Chip_Select (decodificador de dirección) ============
  always @(*) begin
    case (mem_addr[31:16])
      CHIP0ADDR: cs = CHIP0CS;   // UART
      CHIP1ADDR: cs = CHIP1CS;   // GPIO
      CHIP2ADDR: cs = CHIP2CS;   // multiplicador
      CHIP3ADDR: cs = CHIP3CS;   // libre
      CHIP4ADDR: cs = CHIP4CS;   // audio I2S (Grupo 3)
      CHIP5ADDR: cs = CHIP5CS;   // EEPROM I2C (Grupo 1)
      CHIP7ADDR: cs = CHIP7CS;   // framebuffer HUB75
      CHIP8ADDR: cs = CHIP8CS;   // control HUB75
      default:   cs = CHIP6CS;   // RAM
    endcase
  end

  // ============== MUX de lectura hacia el RV32 ========================
  always @(*) begin
    case (cs)
      CHIP0CS: mem_rdata = chip0_dout;
      CHIP1CS: mem_rdata = chip1_dout;
      CHIP2CS: mem_rdata = chip2_dout;
      CHIP3CS: mem_rdata = chip3_dout;
      CHIP4CS: mem_rdata = chip4_dout;
      CHIP5CS: mem_rdata = chip5_dout;
      CHIP6CS: mem_rdata = chip6_dout;
      CHIP7CS: mem_rdata = chip7_dout;
      CHIP8CS: mem_rdata = chip8_dout;
      default: mem_rdata = 32'h66666666;
    endcase
  end

endmodule
