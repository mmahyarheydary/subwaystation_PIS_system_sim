`timescale 1ns/1ps

// ایستگاه 3: دریافت پیام حرکت قطار از ایستگاه 2 و شمارش زمان رسیدن
module station3_node #(
    parameter integer DEFAULT_ETA_SEC = 900
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        sec_tick,
    input  wire        rx_from_st2_valid,
    input  wire [31:0] rx_from_st2_frame,
    output reg         inbound_train_active,
    output reg  [15:0] st3_eta_seconds,
    output reg  [7:0]  st3_disp_code
);
    wire pkt_ok, pkt_bad;
    wire [3:0] rx_src, rx_mtype;
    wire [7:0] rx_eta_min;

    station_link_rx #(.MY_ID(4'd3)) rx_u (
        .clk(clk),
        .rst(rst),
        .frame_valid(rx_from_st2_valid),
        .frame_data(rx_from_st2_frame),
        .pkt_accepted(pkt_ok),
        .pkt_corrupted(pkt_bad),
        .rx_src_id(rx_src),
        .rx_msg_type(rx_mtype),
        .rx_eta_val(rx_eta_min)
    );

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            inbound_train_active <= 1'b0;
            st3_eta_seconds      <= 16'd0;
            st3_disp_code        <= 8'h10;
        end else begin
            if (pkt_ok && (rx_src == 4'd2) && (rx_mtype == 4'd1)) begin
                inbound_train_active <= 1'b1;
                st3_eta_seconds      <= (rx_eta_min > 8'd0) ? ({8'd0, rx_eta_min} * 16'd60) : DEFAULT_ETA_SEC[15:0];
                st3_disp_code        <= 8'h21; // قطار از ایستگاه 2 حرکت کرد و در راه ایستگاه 3 است
            end else if (inbound_train_active && sec_tick && (st3_eta_seconds > 16'd0)) begin
                st3_eta_seconds <= st3_eta_seconds - 16'd1;
            end
        end
    end
endmodule
