`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Pulse sensor -> XADC -> PicoBlaze -> heart rate and waveform on a PmodOLED,
// with the raw samples also sent to an Arduino for its serial plotter.
//
// Needs OledInit.v, SpiCtrl.v and Delay.v from Digilent's PmodOLED reference
// design, charLib (see README), kcpsm6.v and an xadc_wiz_0 IP core.
//////////////////////////////////////////////////////////////////////////////////
module top_heart_rate #(
    parameter MS_COUNT = 17'd99999   // clocks per ms tick, minus 1 (100 MHz)
)(
    input CLK,
    input RST,
    // OLED pins (JB header)
    output CS,
    output SDIN,
    output SCLK,
    output DC,
    output RES,
    output VBAT,
    output VDD,
    // LEDs
    output [15:0] led,
    // Analog input
    input vauxp6,
    input vauxn6,
    // Arduino SPI output (JC header)
    output spi_mosi,
    output spi_ss,
    output spi_sck
);

    // ==================== OLED Init Block ====================
    wire init_en, init_done;
    wire init_cs, init_sdo, init_sclk, init_dc;

    OledInit Init(
        .CLK(CLK),
        .RST(RST),
        .EN(init_en),
        .CS(init_cs),
        .SDO(init_sdo),
        .SCLK(init_sclk),
        .DC(init_dc),
        .RES(RES),
        .VBAT(VBAT),
        .VDD(VDD),
        .FIN(init_done)
    );

    // ==================== PicoBlaze SPI Controller (for OLED) ====================
    wire pb_spi_cs, pb_spi_sdo, pb_spi_sclk, pb_spi_fin;
    reg pb_spi_en;
    reg pb_dc;
    reg [7:0] pb_spi_data;

    SpiCtrl PB_SPI(
        .CLK(CLK),
        .RST(RST),
        .SPI_EN(pb_spi_en),
        .SPI_DATA(pb_spi_data),
        .CS(pb_spi_cs),
        .SDO(pb_spi_sdo),
        .SCLK(pb_spi_sclk),
        .SPI_FIN(pb_spi_fin)
    );

    // ==================== Top-Level State Machine ====================
    reg [1:0] top_state;
    localparam S_IDLE = 2'd0;
    localparam S_INIT = 2'd1;
    localparam S_PB   = 2'd2;

    assign init_en = (top_state == S_INIT) ? 1'b1 : 1'b0;

    always @(posedge CLK) begin
        if (RST) begin
            top_state <= S_IDLE;
        end else begin
            case (top_state)
                S_IDLE: top_state <= S_INIT;
                S_INIT: begin
                    if (init_done)
                        top_state <= S_PB;
                end
                S_PB: top_state <= S_PB;
                default: top_state <= S_IDLE;
            endcase
        end
    end

    // MUX SPI outputs between Init and PicoBlaze
    assign CS   = (top_state == S_INIT) ? init_cs   : pb_spi_cs;
    assign SDIN = (top_state == S_INIT) ? init_sdo  : pb_spi_sdo;
    assign SCLK = (top_state == S_INIT) ? init_sclk : pb_spi_sclk;
    assign DC   = (top_state == S_INIT) ? init_dc   : pb_dc;

    // ==================== XADC ====================
    wire xadc_eoc, xadc_drdy;
    wire [15:0] xadc_do;
    wire [4:0] xadc_channel;

    xadc_wiz_0 xadc_inst (
        .di_in(16'h0000),
        .daddr_in(8'h16),
        .den_in(xadc_eoc),
        .dwe_in(1'b0),
        .drdy_out(xadc_drdy),
        .do_out(xadc_do),
        .dclk_in(CLK),
        .reset_in(RST),
        .vp_in(1'b0),
        .vn_in(1'b0),
        .vauxp6(vauxp6),
        .vauxn6(vauxn6),
        .channel_out(xadc_channel),
        .eoc_out(xadc_eoc),
        .alarm_out(),
        .eos_out(),
        .busy_out()
    );

    reg [15:0] xadc_latched;
    always @(posedge CLK) begin
        if (xadc_drdy)
            xadc_latched <= xadc_do;
    end

    // ==================== Hardware Timer (1ms tick) ====================
    reg [16:0] ms_counter;
    reg ms_tick;
    always @(posedge CLK) begin
        if (RST) begin
            ms_counter <= 0;
            ms_tick <= 0;
        end else if (ms_counter == MS_COUNT) begin
            ms_counter <= 0;
            ms_tick <= 1;
        end else begin
            ms_counter <= ms_counter + 1;
            ms_tick <= 0;
        end
    end

    // Timer register readable by PicoBlaze (counts ms, wraps at 255)
    reg [7:0] timer_reg;
    always @(posedge CLK) begin
        if (RST)
            timer_reg <= 0;
        else if (ms_tick)
            timer_reg <= timer_reg + 1;
    end

    // ==================== PicoBlaze ====================
    wire [11:0] pb_address;
    wire [17:0] pb_instruction;
    wire pb_bram_enable;
    wire [7:0] pb_port_id;
    wire [7:0] pb_out_port;
    wire [7:0] pb_in_port;
    wire pb_write_strobe;
    wire pb_k_write_strobe;
    wire pb_read_strobe;
    wire pb_interrupt_ack;

    kcpsm6 #(.hwbuild(8'h00),
             .interrupt_vector(12'hFFF),
             .scratch_pad_memory_size(64))
    processor(
        .address(pb_address),
        .instruction(pb_instruction),
        .bram_enable(pb_bram_enable),
        .port_id(pb_port_id),
        .write_strobe(pb_write_strobe),
        .k_write_strobe(pb_k_write_strobe),
        .out_port(pb_out_port),
        .read_strobe(pb_read_strobe),
        .in_port(pb_in_port),
        .interrupt(1'b0),
        .interrupt_ack(pb_interrupt_ack),
        .sleep(1'b0),
        .reset(RST),
        .clk(CLK)
    );

    // Program ROM - assembled from firmware_heart_rate.psm
    firmware_heart_rate #(
        .C_FAMILY             ("7S"),
        .C_RAM_SIZE_KWORDS    (1),
        .C_JTAG_LOADER_ENABLE (0))
    program_rom (
        .rdl        (),
        .enable     (pb_bram_enable),
        .address    (pb_address),
        .instruction(pb_instruction),
        .clk        (CLK)
    );

    // ==================== CharLib ROM for PicoBlaze ====================
    reg [10:0] char_addr;
    wire [7:0] char_data;

    charLib char_rom(
        .clka(CLK),
        .addra(char_addr),
        .douta(char_data)
    );

    // ==================== PicoBlaze I/O ====================
    // Output ports
    reg [7:0] led_low, led_high;

    always @(posedge CLK) begin
        if (RST) begin
            pb_spi_data <= 8'h00;
            pb_spi_en   <= 1'b0;
            pb_dc       <= 1'b0;
            led_low     <= 8'h00;
            led_high    <= 8'h00;
            char_addr   <= 11'h000;
        end else if (pb_write_strobe) begin
            case (pb_port_id)
                8'h00: pb_spi_data <= pb_out_port;   // SPI data to send
                8'h01: begin                          // Control register
                    pb_spi_en <= pb_out_port[0];      // bit 0 = SPI enable
                    pb_dc     <= pb_out_port[1];      // bit 1 = DC pin
                end
                8'h02: led_low  <= pb_out_port;       // LED[7:0]
                8'h03: led_high <= pb_out_port;       // LED[15:8]
                8'h04: char_addr[7:0] <= pb_out_port; // charLib addr low
                8'h05: char_addr[10:8] <= pb_out_port[2:0]; // charLib addr high
            endcase
        end
    end

    assign led = {led_high, led_low};

    // Input ports
    reg [7:0] pb_in_port_reg;
    always @(*) begin
        case (pb_port_id)
            8'h00: pb_in_port_reg = xadc_latched[15:8];  // XADC high byte
            8'h01: pb_in_port_reg = xadc_latched[7:0];   // XADC low byte
            8'h02: pb_in_port_reg = {6'b0, (top_state == S_PB), pb_spi_fin}; // status
            8'h03: pb_in_port_reg = timer_reg;            // ms timer
            8'h04: pb_in_port_reg = char_data;            // charLib data out
            default: pb_in_port_reg = 8'h00;
        endcase
    end
    assign pb_in_port = pb_in_port_reg;

    // ==================== Arduino SPI Transmitter ====================
    // Continuously sends XADC high byte to Arduino for serial plotter
    reg [7:0] ardu_tx_data;
    reg [3:0] ardu_bit_cnt;
    reg [11:0] ardu_clk_div;
    reg [1:0] ardu_state;
    reg ardu_mosi_reg, ardu_ss_reg, ardu_sck_reg;

    localparam ARDU_IDLE  = 2'd0;
    localparam ARDU_LOAD  = 2'd1;
    localparam ARDU_SHIFT = 2'd2;
    localparam ARDU_DONE  = 2'd3;

    assign spi_mosi = ardu_mosi_reg;
    assign spi_ss   = ardu_ss_reg;
    assign spi_sck  = ardu_sck_reg;

    always @(posedge CLK) begin
        if (RST) begin
            ardu_state    <= ARDU_IDLE;
            ardu_ss_reg   <= 1'b1;
            ardu_sck_reg  <= 1'b1;
            ardu_mosi_reg <= 1'b0;
            ardu_clk_div  <= 12'd0;
            ardu_bit_cnt  <= 4'd0;
            ardu_tx_data  <= 8'd0;
        end else begin
            ardu_clk_div <= ardu_clk_div + 1'b1;
            if (ardu_clk_div == 12'd0) begin  // ~24.4 kHz tick
                case (ardu_state)
                    ARDU_IDLE: begin
                        ardu_ss_reg  <= 1'b1;
                        ardu_sck_reg <= 1'b1;
                        ardu_state   <= ARDU_LOAD;
                    end
                    ARDU_LOAD: begin
                        ardu_tx_data <= xadc_latched[15:8];
                        ardu_ss_reg  <= 1'b0;
                        ardu_sck_reg <= 1'b1;
                        ardu_bit_cnt <= 4'd0;
                        ardu_state   <= ARDU_SHIFT;
                    end
                    ARDU_SHIFT: begin
                        if (ardu_sck_reg == 1'b1) begin
                            // Falling edge: put data on MOSI
                            ardu_sck_reg  <= 1'b0;
                            ardu_mosi_reg <= ardu_tx_data[7];
                        end else begin
                            // Rising edge: Arduino samples
                            ardu_sck_reg <= 1'b1;
                            ardu_tx_data <= {ardu_tx_data[6:0], 1'b0};
                            ardu_bit_cnt <= ardu_bit_cnt + 1'b1;
                            if (ardu_bit_cnt == 4'd7)
                                ardu_state <= ARDU_DONE;
                        end
                    end
                    ARDU_DONE: begin
                        ardu_ss_reg  <= 1'b1;
                        ardu_sck_reg <= 1'b1;
                        ardu_state   <= ARDU_IDLE;
                    end
                endcase
            end
        end
    end

endmodule
