`timescale 1ns/1ps

// ایستگاه 1: ارسال پیام حرکت قطار به سمت ایستگاه 2 و ارسال Heartbeat دوره‌ای
module station1_node #(
    parameter integer ETA_TO_ST2_SEC = 900,
    parameter integer HB_PERIOD_SEC  = 60
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        sec_tick,
    input  wire        depart_btn_raw,
    input  wire        safety_fault_raw,
    output wire        tx_valid,
    output wire [31:0] tx_frame,
    output reg         train_dispatched
);
    wire depart_clean, fault_clean;
    reg  send_req;
    reg  [3:0] mtype_reg;
    reg  [7:0] eta_min_reg;
    reg  [15:0] hb_cnt;

    sync_debounce #(.STABLE_CYCLES(3)) db_dep (
        .clk(clk), .rst(rst), .noisy_in(depart_btn_raw), .clean_out(depart_clean)
    );
    sync_debounce #(.STABLE_CYCLES(3)) db_flt (
        .clk(clk), .rst(rst), .noisy_in(safety_fault_raw), .clean_out(fault_clean)
    );

    station_link_tx tx_u (
        .clk(clk),
        .rst(rst),
        .send_req(send_req),
        .src_id(4'd1),
        .dst_id(4'd2),
        .msg_type(mtype_reg),
        .eta_val(eta_min_reg),
        .frame_valid(tx_valid),
        .frame_data(tx_frame)
    );

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            send_req         <= 1'b0;
            mtype_reg        <= 4'd2;
            eta_min_reg      <= 8'd0;
            hb_cnt           <= 16'd0;
            train_dispatched <= 1'b0;
        end else begin
            send_req <= 1'b0;

            if (sec_tick) begin
                if (hb_cnt >= (HB_PERIOD_SEC - 1)) begin
                    hb_cnt      <= 16'd0;
                    mtype_reg   <= 4'd2; // HEARTBEAT
                    eta_min_reg <= 8'd0;
                    send_req    <= 1'b1;
                end else begin
                    hb_cnt <= hb_cnt + 16'd1;
                end
            end

            // اعزام قطار فقط وقتی خطای ایمنی فعال نباشد
            if (depart_clean && !fault_clean && !train_dispatched) begin
                train_dispatched <= 1'b1;
                mtype_reg        <= 4'd1; // TRAIN_DEPARTED
                eta_min_reg      <= (ETA_TO_ST2_SEC / 60); // 15 دقیقه
                send_req         <= 1'b1;
            end else if (!depart_clean && train_dispatched) begin
                train_dispatched <= 1'b0;
            end
        end
    end
endmodule
