`timescale 1ns/1ps

// فرمت فریم 32 بیتی:
// [31:28] = 4'hA (Start Of Frame)
// [27:24] = src_id
// [23:20] = dst_id
// [19:16] = msg_type (1: TRAIN_DEPARTED, 2: HEARTBEAT)
// [15:8]  = eta_encoded (ETA به دقیقه یا واحد زمان تعریف‌شده)
// [7:0]   = xor_checksum

module station_link_tx (
    input  wire        clk,
    input  wire        rst,
    input  wire        send_req,
    input  wire [3:0]  src_id,
    input  wire [3:0]  dst_id,
    input  wire [3:0]  msg_type,
    input  wire [7:0]  eta_val,
    output reg         frame_valid,
    output reg  [31:0] frame_data
);
    wire [7:0] csum;
    assign csum = {4'hA, src_id} ^ {dst_id, msg_type} ^ eta_val;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            frame_valid <= 1'b0;
            frame_data  <= 32'd0;
        end else begin
            if (send_req) begin
                frame_valid <= 1'b1;
                frame_data  <= {4'hA, src_id, dst_id, msg_type, eta_val, csum};
            end else begin
                frame_valid <= 1'b0;
            end
        end
    end
endmodule

module station_link_rx #(
    parameter [3:0] MY_ID = 4'd2
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        frame_valid,
    input  wire [31:0] frame_data,
    output reg         pkt_accepted,
    output reg         pkt_corrupted,
    output reg  [3:0]  rx_src_id,
    output reg  [3:0]  rx_msg_type,
    output reg  [7:0]  rx_eta_val
);
    wire [3:0] sof      = frame_data[31:28];
    wire [3:0] src      = frame_data[27:24];
    wire [3:0] dst      = frame_data[23:20];
    wire [3:0] mtype    = frame_data[19:16];
    wire [7:0] eta_b    = frame_data[15:8];
    wire [7:0] rx_csum  = frame_data[7:0];
    wire [7:0] calc_csum = {4'hA, src} ^ {dst, mtype} ^ eta_b;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            pkt_accepted  <= 1'b0;
            pkt_corrupted <= 1'b0;
            rx_src_id     <= 4'd0;
            rx_msg_type   <= 4'd0;
            rx_eta_val    <= 8'd0;
        end else begin
            pkt_accepted  <= 1'b0;
            pkt_corrupted <= 1'b0;

            if (frame_valid) begin
                if ((sof == 4'hA) && (dst == MY_ID) && (rx_csum == calc_csum)) begin
                    pkt_accepted <= 1'b1;
                    rx_src_id    <= src;
                    rx_msg_type  <= mtype;
                    rx_eta_val   <= eta_b;
                end else begin
                    pkt_corrupted <= 1'b1;
                end
            end
        end
    end
endmodule
