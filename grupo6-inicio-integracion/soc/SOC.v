// ============================================================================
// SOC.v : SoC de la consola (Grupo 6) = base del Lab 4 + panel HUB75 (Grupo 4)
// ----------------------------------------------------------------------------
// Base: SOC.v del Lab 4 (FemtoRV32 + RAM + UART + multiplicador + GPIO).
// Cambios de integración:
//   1. chip_select con dos bloques más: cs[7] framebuffer HUB75 (0x0048_0000)
//      y cs[8] control HUB75 (0x004C_0000), según el contrato del Grupo 5/6.
//   2. Periférico perip_hub75 (escritura de píxeles por bus) y panel hub75_panel.
//   3. Salidas HUB75 hacia el conector del panel (3,3 V; ver README y docs/).
//   Reloj de 27 MHz; el panel usa el mismo reloj.
// ============================================================================
module SOC (
    input             clk,        // reloj de 27 MHz
    input             resetn,     // reset (activo en bajo)
    input      [1:0]  botones,    // pulsadores, ya invertidos en top.v (1 = presionado)
    output     [5:0]  LEDS,       // LEDs del GPIO (lógica positiva, invertidos en top.v)
    input             RXD,        // UART recepción
    output            TXD,        // UART transmisión

    // ---- conector HUB75 del panel 64x64 ----
    output            hub_r1, hub_g1, hub_b1,
    output            hub_r2, hub_g2, hub_b2,
    output     [4:0]  hub_addr,   // A, B, C, D, E
    output            hub_clk,
    output            hub_lat,
    output            hub_oe,
    // Joystick MCP3008 (Grupo 2): SPI hacia el ADC y pulsadores SW (activos en bajo)
    output            mcp_cs_n,
    output            mcp_sck,
    output            mcp_mosi,
    input             mcp_miso,
    input      [1:0]  joy_sw_n,
    // Audio I2S hacia el MAX98357A (Grupo 3)
    output            audio_bclk,
    output            audio_lrck,
    output            audio_sdin,
    // EEPROM I2C 24LC256 (Grupo 1): drenador abierto, pull-up externo de 4,7 kOhm
    inout             i2c_scl,
    inout             i2c_sda
);

  //##########################
  //### DESCRIPCIÓN DE CPU ###
  //##########################
  wire [31:0] mem_addr;
  wire [31:0] mem_rdata;
  wire        mem_rstrb;
  wire [31:0] mem_wdata;
  wire [3:0]  mem_wmask;
  FemtoRV32 CPU (
      .clk(clk),
      .reset(resetn),
      .mem_addr(mem_addr),
      .mem_rdata(mem_rdata),
      .mem_rstrb(mem_rstrb),
      .mem_wdata(mem_wdata),
      .mem_wmask(mem_wmask),
      .mem_rbusy(1'b0),
      .mem_wbusy(1'b0)
  );

  //#################################
  //### DESCRIPCIÓN DE CHIPSELECT ###
  //#################################
  wire [8:0] cs;
  wire cs_uart  = cs[0];  // 0x0040_0000 UART
  wire cs_chip1 = cs[1];  // 0x0041_0000 GPIO (Lab 4)
  wire cs_mult  = cs[2];  // 0x0042_0000 multiplicador
  wire cs_chip3 = cs[3];  // 0x0043_0000 libre
  wire cs_chip4 = cs[4];  // 0x0044_0000 libre
  wire cs_i2c   = cs[5];  // 0x0046_0000 EEPROM I2C (Grupo 1)
  wire cs_ram   = cs[6];  // RAM (por defecto)
  wire cs_fb    = cs[7];  // 0x0048_0000 framebuffer HUB75
  wire cs_hctl  = cs[8];  // 0x004C_0000 control HUB75 (reservado)

  wire [31:0] uart_dout;
  wire [31:0] mult_dout;
  wire [31:0] gpio_dout;
  wire [31:0] fb_dout;
  wire [31:0] joy_dout;   // lectura del joystick hacia chip3_dout
  wire [31:0] audio_dout; // lectura del audio hacia chip4_dout
  wire [31:0] i2c_dout;   // lectura de la EEPROM hacia chip5_dout
  wire [31:0] RAM_rdata;

  chip_select chip_select (
      .mem_addr(mem_addr),
      .chip0_dout(uart_dout),   // 0x0040_0000
      .chip1_dout(gpio_dout),   // 0x0041_0000
      .chip2_dout(mult_dout),   // 0x0042_0000
      .chip3_dout(joy_dout),    // 0x0043_0000  joystick MCP3008 (Grupo 2)
      .chip4_dout(audio_dout),  // 0x0047_0000  audio I2S (Grupo 3)
      .chip5_dout(i2c_dout),    // 0x0046_0000  EEPROM I2C (Grupo 1)
      .chip6_dout(RAM_rdata),   // RAM por defecto
      .chip7_dout(fb_dout),     // 0x0048_0000  framebuffer HUB75
      .chip8_dout(32'b0),       // 0x004C_0000  control HUB75 (reservado)
      .cs(cs),
      .mem_rdata(mem_rdata)
  );

  //##########################
  //### DESCRIPCIÓN DE RAM ###
  //##########################
  wire wr = |mem_wmask;
  wire rd = mem_rstrb;
  Memory RAM (
      .clk(clk),
      .mem_addr(mem_addr),
      .mem_rdata(RAM_rdata),
      .mem_rstrb(cs_ram & rd),
      .mem_wdata(mem_wdata),
      .mem_wmask({4{cs_ram}} & mem_wmask)
  );

  //######################################################
  //### JOYSTICK MCP3008 (Grupo 2) en 0x0043_0000       ###
  //######################################################
  // El periférico no depende de la dirección base: solo de cs[3].
  // Reset: el SoC usa resetn activo en bajo; perip_joystick usa rst activo en alto.
  perip_joystick joy (
      .clk     (clk),
      .rst     (!resetn),
      .d_in    (mem_wdata),
      .cs      (cs_chip3),
      .addr    (mem_addr[4:0]),
      .rd      (rd),
      .wr      (wr),
      .d_out   (joy_dout),
      .mcp_cs_n(mcp_cs_n),
      .mcp_sck (mcp_sck),
      .mcp_mosi(mcp_mosi),
      .mcp_miso(mcp_miso),
      .btn_n   (joy_sw_n)
  );

  //######################################
  //######################################################
  //### AUDIO I2S (Grupo 3) en 0x0047_0000                ###
  //######################################################
  // Las melodías están en la ROM de la FPGA (pacman_songs.mem). El juego
  // solo escribe un ID de sonido en el registro (ver firmware/main.c).
  i2s_melody_peripheral #(
      .MEM_FILE("pacman_songs.mem")
  ) per_audio (
      .clk  (clk),
      .rst  (!resetn),
      .cs   (cs_chip4),
      .wr   (wr),
      .rd   (rd),
      .addr (mem_addr[3:0]),
      .d_in (mem_wdata),
      .d_out(audio_dout),
      .bclk (audio_bclk),
      .lrck (audio_lrck),
      .sdin (audio_sdin)
  );

  //######################################################
  //### EEPROM I2C 24LC256 (Grupo 1) en 0x0046_0000     ###
  //######################################################
  // Solo guarda los récords (un valor por juego). Reset activo en bajo -> !resetn.
  // CLK_DIV lo escribe el firmware (67 -> SCL ~99,3 kHz con 27 MHz).
  perip_i2c per_i2c (
      .clk    (clk),
      .rst    (!resetn),
      .cs     (cs_i2c),
      .rd     (rd),
      .wr     (wr),
      .addr   (mem_addr[4:0]),
      .d_in   (mem_wdata),
      .d_out  (i2c_dout),
      .i2c_scl(i2c_scl),
      .i2c_sda(i2c_sda)
  );

  //######################################
  //### DESCRIPCIÓN DE PERIFERICO UART ###
  //######################################
  wire uart_ledout;
  peripheral_uart #(
      .clk_freq(27000000),
      .baud    (57600)
  ) per_uart (
      .clk(clk),
      .rst(!resetn),
      .d_in(mem_wdata),
      .cs(cs_uart),
      .addr(mem_addr),
      .rd(rd),
      .wr(wr),
      .d_out(uart_dout),
      .uart_tx(TXD),
      .uart_rx(RXD),
      .ledout(uart_ledout)
  );

  //######################################
  //### DESCRIPCIÓN DE PERIFERICO MULT ###
  //######################################
  peripheral_mult mult1 (
      .clk(clk),
      .reset(!resetn),
      .d_in(mem_wdata),
      .cs(cs_mult),
      .addr(mem_addr),
      .rd(rd),
      .wr(wr),
      .d_out(mult_dout)
  );

  //######################################
  //### DESCRIPCIÓN DE PERIFERICO GPIO ###  (Lab 4)
  //######################################
  perip_gpio #(
      .N_LEDS(6),
      .N_BOT (2)
  ) gpio (
      .clk    (clk),
      .reset  (!resetn),
      .d_in   (mem_wdata),
      .cs     (cs_chip1),
      .addr   (mem_addr),
      .rd     (rd),
      .wr     (wr),
      .d_out  (gpio_dout),
      .botones(botones),
      .leds   (LEDS)
  );

  //######################################################
  //### PANEL HUB75 64x64 (Grupo 4) por MMIO (Grupo 6) ###
  //######################################################
  wire        fb_we;
  wire [11:0] fb_wa;
  wire [2:0]  fb_wd;

  perip_hub75 hub_bus (
      .clk   (clk),
      .reset (!resetn),
      .d_in  (mem_wdata),
      .addr  (mem_addr),
      .cs_fb (cs_fb),
      .wr    (wr),
      .rd    (rd),
      .d_out (fb_dout),
      .fb_we (fb_we),
      .fb_wa (fb_wa),
      .fb_wd (fb_wd)
  );

  hub75_panel panel (
      .clk     (clk),
      .rst     (!resetn),
      .fb_we   (fb_we),
      .fb_wa   (fb_wa),
      .fb_wd   (fb_wd),
      .r1      (hub_r1),
      .g1      (hub_g1),
      .b1      (hub_b1),
      .r2      (hub_r2),
      .g2      (hub_g2),
      .b2      (hub_b2),
      .addr    (hub_addr),
      .hub_clk (hub_clk),
      .hub_lat (hub_lat),
      .hub_oe  (hub_oe)
  );

endmodule
