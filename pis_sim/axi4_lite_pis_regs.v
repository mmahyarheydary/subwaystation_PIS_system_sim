`timescale 1ns/1ps

// باس AXI4-Lite Slave برای کنترل و خواندن وضعیت سیستم PIS ایستگاه
// نقشه رجیسترها (آدرس بایتی):
// 0x00 (R/W) : CTRL_REG      -> bit0: manual_pa_en, bit1: pax_override_en, [9:2]: manual_pa_id, [17:10]: pax_override_msg, bit18: force_delay_en
// 0x04 (R)   : STATUS_REG    -> [2:0]: station_state, bit3: safe_to_depart, bit4: comms_ok, bit5: pa_active, bit6: op_warning_led
// 0x08 (R)   : ETA_REG       -> [15:0]: eta_seconds
// 0x0C (R)   : ERR_CNT_REG   -> [7:0]: corrupt_pkt_cnt
// 0x10 (R)   : DISP_CODE_REG -> [7:0]: pax_msg_code, [15:8]: announcement_id
// 0x14 (R)   : DELAY_REG     -> [15:0]: delay_elapsed_sec

module axi4_lite_pis_regs #(
    parameter integer ADDR_WIDTH = 8,
    parameter integer DATA_WIDTH = 32
)(
    input  wire                  S_AXI_ACLK,
    input  wire                  S_AXI_ARESETN,

    input  wire [ADDR_WIDTH-1:0] S_AXI_AWADDR,
    input  wire                  S_AXI_AWVALID,
    output reg                   S_AXI_AWREADY,

    input  wire [DATA_WIDTH-1:0] S_AXI_WDATA,
    input  wire [(DATA_WIDTH/8)-1:0] S_AXI_WSTRB,
    input  wire                  S_AXI_WVALID,
    output reg                   S_AXI_WREADY,

    output reg  [1:0]            S_AXI_BRESP,
    output reg                   S_AXI_BVALID,
    input  wire                  S_AXI_BREADY,

    input  wire [ADDR_WIDTH-1:0] S_AXI_ARADDR,
    input  wire                  S_AXI_ARVALID,
    output reg                   S_AXI_ARREADY,

    output reg  [DATA_WIDTH-1:0] S_AXI_RDATA,
    output reg  [1:0]            S_AXI_RRESP,
    output reg                   S_AXI_RVALID,
    input  wire                  S_AXI_RREADY,

    input  wire [2:0]            station_state,
    input  wire                  safe_to_depart,
    input  wire                  comms_ok,
    input  wire                  pa_active,
    input  wire                  op_warning_led,
    input  wire [15:0]           eta_seconds,
    input  wire [15:0]           delay_elapsed_sec,
    input  wire [7:0]            corrupt_pkt_cnt,
    input  wire [7:0]            pax_msg_code,
    input  wire [7:0]            announcement_id,

    output reg                   manual_pa_en,
    output reg                   pax_override_en,
    output reg  [7:0]            manual_pa_id,
    output reg  [7:0]            pax_override_msg,
    output reg                   force_delay_en
);
    localparam [1:0] RESP_OKAY   = 2'b00;
    localparam [1:0] RESP_SLVERR = 2'b10;

    reg [DATA_WIDTH-1:0] ctrl_reg;
    reg [ADDR_WIDTH-1:0] aw_addr_latched;
    reg [ADDR_WIDTH-1:0] ar_addr_latched;
    reg                  aw_captured;
    reg                  w_captured;

    wire [DATA_WIDTH-1:0] status_reg_val = {
        25'd0,
        op_warning_led,
        pa_active,
        comms_ok,
        safe_to_depart,
        station_state
    };

    wire [DATA_WIDTH-1:0] disp_code_reg_val = {
        16'd0,
        announcement_id,
        pax_msg_code
    };

    always @(posedge S_AXI_ACLK or negedge S_AXI_ARESETN) begin
        if (!S_AXI_ARESETN) begin
            S_AXI_AWREADY    <= 1'b0;
            S_AXI_WREADY     <= 1'b0;
            S_AXI_BVALID     <= 1'b0;
            S_AXI_BRESP      <= RESP_OKAY;
            aw_addr_latched  <= {ADDR_WIDTH{1'b0}};
            aw_captured      <= 1'b0;
            w_captured       <= 1'b0;
            ctrl_reg         <= {DATA_WIDTH{1'b0}};
            manual_pa_en     <= 1'b0;
            pax_override_en  <= 1'b0;
            manual_pa_id     <= 8'd0;
            pax_override_msg <= 8'd0;
            force_delay_en   <= 1'b0;
        end else begin
            if (!S_AXI_AWREADY && S_AXI_AWVALID && !aw_captured) begin
                S_AXI_AWREADY   <= 1'b1;
                aw_addr_latched <= S_AXI_AWADDR;
                aw_captured     <= 1'b1;
            end else begin
                S_AXI_AWREADY <= 1'b0;
            end

            if (!S_AXI_WREADY && S_AXI_WVALID && !w_captured) begin
                S_AXI_WREADY <= 1'b1;
                w_captured   <= 1'b1;
            end else begin
                S_AXI_WREADY <= 1'b0;
            end

            if (aw_captured && w_captured && !S_AXI_BVALID) begin
                if (aw_addr_latched[7:0] == 8'h00) begin
                    if (S_AXI_WSTRB[0]) ctrl_reg[7:0]   <= S_AXI_WDATA[7:0];
                    if (S_AXI_WSTRB[1]) ctrl_reg[15:8]  <= S_AXI_WDATA[15:8];
                    if (S_AXI_WSTRB[2]) ctrl_reg[23:16] <= S_AXI_WDATA[23:16];
                    if (S_AXI_WSTRB[3]) ctrl_reg[31:24] <= S_AXI_WDATA[31:24];

                    manual_pa_en     <= S_AXI_WDATA[0];
                    pax_override_en  <= S_AXI_WDATA[1];
                    manual_pa_id     <= S_AXI_WDATA[9:2];
                    pax_override_msg <= S_AXI_WDATA[17:10];
                    force_delay_en   <= S_AXI_WDATA[18];
                    S_AXI_BRESP      <= RESP_OKAY;
                end else begin
                    S_AXI_BRESP <= RESP_SLVERR;
                end
                S_AXI_BVALID <= 1'b1;
                aw_captured  <= 1'b0;
                w_captured   <= 1'b0;
            end else if (S_AXI_BVALID && S_AXI_BREADY) begin
                S_AXI_BVALID <= 1'b0;
            end
        end
    end

    always @(posedge S_AXI_ACLK or negedge S_AXI_ARESETN) begin
        if (!S_AXI_ARESETN) begin
            S_AXI_ARREADY   <= 1'b0;
            S_AXI_RVALID    <= 1'b0;
            S_AXI_RDATA     <= {DATA_WIDTH{1'b0}};
            S_AXI_RRESP     <= RESP_OKAY;
            ar_addr_latched <= {ADDR_WIDTH{1'b0}};
        end else begin
            if (!S_AXI_ARREADY && S_AXI_ARVALID && !S_AXI_RVALID) begin
                S_AXI_ARREADY   <= 1'b1;
                ar_addr_latched <= S_AXI_ARADDR;
            end else begin
                S_AXI_ARREADY <= 1'b0;
            end

            if (S_AXI_ARREADY && S_AXI_ARVALID) begin
                S_AXI_RVALID <= 1'b1;
                case (ar_addr_latched[7:0])
                    8'h00: begin
                        S_AXI_RDATA <= ctrl_reg;
                        S_AXI_RRESP <= RESP_OKAY;
                    end
                    8'h04: begin
                        S_AXI_RDATA <= status_reg_val;
                        S_AXI_RRESP <= RESP_OKAY;
                    end
                    8'h08: begin
                        S_AXI_RDATA <= {16'd0, eta_seconds};
                        S_AXI_RRESP <= RESP_OKAY;
                    end
                    8'h0C: begin
                        S_AXI_RDATA <= {24'd0, corrupt_pkt_cnt};
                        S_AXI_RRESP <= RESP_OKAY;
                    end
                    8'h10: begin
                        S_AXI_RDATA <= disp_code_reg_val;
                        S_AXI_RRESP <= RESP_OKAY;
                    end
                    8'h14: begin
                        S_AXI_RDATA <= {16'd0, delay_elapsed_sec};
                        S_AXI_RRESP <= RESP_OKAY;
                    end
                    default: begin
                        S_AXI_RDATA <= 32'hDEAD_BEEF;
                        S_AXI_RRESP <= RESP_SLVERR;
                    end
                endcase
            end else if (S_AXI_RVALID && S_AXI_RREADY) begin
                S_AXI_RVALID <= 1'b0;
            end
        end
    end
endmodule
