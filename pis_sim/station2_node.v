`timescale 1ns/1ps

// ایستگاه 2 (ایستگاه اصلی): دریافت از ایستگاه 1، شمارش 15 دقیقه، مدیریت تاخیر، ایمنی و ارسال به ایستگاه 3
module station2_node #(
    parameter integer DEFAULT_ETA_SEC = 900,
    parameter integer ETA_TO_ST3_SEC  = 900,
    parameter integer WD_TIMEOUT_SEC  = 180
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        sec_tick,
    input  wire        rx_from_st1_valid,
    input  wire [31:0] rx_from_st1_frame,
    input  wire        arrived_raw,
    input  wire        depart_to_st3_raw,
    input  wire        door_open_raw,
    input  wire        obstacle_raw,
    input  wire        force_delay_en,

    output wire        tx_to_st3_valid,
    output wire [31:0] tx_to_st3_frame,
    output reg  [2:0]  state,           // 0:IDLE, 1:APPROACH, 2:PLATFORM, 3:DEPART_S3, 4:DELAYED, 5:FAILSAFE
    output reg  [15:0] eta_seconds,
    output reg  [15:0] delay_elapsed_sec,
    output reg         safe_to_depart,
    output reg         comms_ok,
    output reg  [7:0]  corrupt_pkt_cnt,
    output reg  [7:0]  disp_status
);
    localparam [2:0] S_IDLE      = 3'd0;
    localparam [2:0] S_APPROACH  = 3'd1;
    localparam [2:0] S_PLATFORM  = 3'd2;
    localparam [2:0] S_DEPART_S3 = 3'd3;
    localparam [2:0] S_DELAYED   = 3'd4;
    localparam [2:0] S_FAILSAFE  = 3'd5;

    wire arrived_clean, depart_clean, door_clean, obs_clean;
    wire pkt_ok, pkt_bad;
    wire [3:0] rx_src, rx_mtype;
    wire [7:0] rx_eta_min;

    reg        tx_req;
    reg [3:0]  tx_mtype;
    reg [7:0]  tx_eta_min;
    reg [15:0] wd_cnt;

    sync_debounce #(.STABLE_CYCLES(3)) db_arr (
        .clk(clk), .rst(rst), .noisy_in(arrived_raw), .clean_out(arrived_clean)
    );
    sync_debounce #(.STABLE_CYCLES(3)) db_dep (
        .clk(clk), .rst(rst), .noisy_in(depart_to_st3_raw), .clean_out(depart_clean)
    );
    sync_debounce #(.STABLE_CYCLES(3)) db_dor (
        .clk(clk), .rst(rst), .noisy_in(door_open_raw), .clean_out(door_clean)
    );
    sync_debounce #(.STABLE_CYCLES(3)) db_obs (
        .clk(clk), .rst(rst), .noisy_in(obstacle_raw), .clean_out(obs_clean)
    );

    station_link_rx #(.MY_ID(4'd2)) rx_u (
        .clk(clk),
        .rst(rst),
        .frame_valid(rx_from_st1_valid),
        .frame_data(rx_from_st1_frame),
        .pkt_accepted(pkt_ok),
        .pkt_corrupted(pkt_bad),
        .rx_src_id(rx_src),
        .rx_msg_type(rx_mtype),
        .rx_eta_val(rx_eta_min)
    );

    station_link_tx tx_u (
        .clk(clk),
        .rst(rst),
        .send_req(tx_req),
        .src_id(4'd2),
        .dst_id(4'd3),
        .msg_type(tx_mtype),
        .eta_val(tx_eta_min),
        .frame_valid(tx_to_st3_valid),
        .frame_data(tx_to_st3_frame)
    );

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state             <= S_IDLE;
            eta_seconds       <= 16'd0;
            delay_elapsed_sec <= 16'd0;
            safe_to_depart    <= 1'b0;
            comms_ok          <= 1'b1;
            corrupt_pkt_cnt   <= 8'd0;
            disp_status       <= 8'h10;
            tx_req            <= 1'b0;
            tx_mtype          <= 4'd2;
            tx_eta_min        <= 8'd0;
            wd_cnt            <= 16'd0;
        end else begin
            tx_req <= 1'b0;

            if (pkt_bad) begin
                corrupt_pkt_cnt <= corrupt_pkt_cnt + 8'd1;
            end

            if (pkt_ok && (rx_src == 4'd1)) begin
                wd_cnt   <= 16'd0;
                comms_ok <= 1'b1;
            end else if (sec_tick) begin
                if (wd_cnt >= WD_TIMEOUT_SEC) begin
                    comms_ok <= 1'b0;
                end else begin
                    wd_cnt <= wd_cnt + 16'd1;
                end
            end

            safe_to_depart <= (~door_clean) & (~obs_clean) & comms_ok & (state != S_DELAYED);

            if (pkt_ok && (rx_src == 4'd1) && (rx_mtype == 4'd1)) begin
                if (obs_clean || !comms_ok) begin
                    state             <= S_FAILSAFE;
                    delay_elapsed_sec <= 16'd0;
                    disp_status       <= 8'hE0;
                end else begin
                    state             <= S_APPROACH;
                    eta_seconds       <= (rx_eta_min > 8'd0) ? ({8'd0, rx_eta_min} * 16'd60) : DEFAULT_ETA_SEC[15:0];
                    delay_elapsed_sec <= 16'd0;
                    disp_status       <= 8'h21;
                end
            end else if (obs_clean) begin
                state       <= S_FAILSAFE;
                disp_status <= 8'hE1;
            end else begin
                case (state)
                    S_IDLE: begin
                        delay_elapsed_sec <= 16'd0;
                        if (force_delay_en) begin
                            state       <= S_DELAYED;
                            disp_status <= 8'h40;
                        end else begin
                            disp_status <= comms_ok ? 8'h10 : 8'hE2;
                        end
                    end

                    S_APPROACH: begin
                        if (force_delay_en) begin
                            state       <= S_DELAYED;
                            disp_status <= 8'h40;
                        end else begin
                            disp_status <= 8'h21;
                            if (arrived_clean) begin
                                state             <= S_PLATFORM;
                                eta_seconds       <= 16'd0;
                                delay_elapsed_sec <= 16'd0;
                                disp_status       <= door_clean ? 8'h32 : 8'h31;
                            end else if (sec_tick) begin
                                if (eta_seconds > 16'd1) begin
                                    eta_seconds <= eta_seconds - 16'd1;
                                end else begin
                                    eta_seconds <= 16'd0;
                                    state       <= S_DELAYED;
                                    disp_status <= 8'h40; // تاخیر خودکار پس از اتمام ETA
                                end
                            end
                        end
                    end

                    S_DELAYED: begin
                        disp_status <= 8'h40;
                        if (sec_tick) begin
                            delay_elapsed_sec <= delay_elapsed_sec + 16'd1;
                        end

                        if (arrived_clean) begin
                            state             <= S_PLATFORM;
                            eta_seconds       <= 16'd0;
                            delay_elapsed_sec <= 16'd0;
                            disp_status       <= door_clean ? 8'h32 : 8'h31;
                        end else if (!force_delay_en && (eta_seconds > 16'd0)) begin
                            state             <= S_APPROACH;
                            delay_elapsed_sec <= 16'd0;
                            disp_status       <= 8'h21;
                        end
                    end

                    S_PLATFORM: begin
                        delay_elapsed_sec <= 16'd0;
                        disp_status       <= door_clean ? 8'h32 : 8'h31;
                        if (depart_clean && safe_to_depart && !force_delay_en) begin
                            state       <= S_DEPART_S3;
                            tx_mtype    <= 4'd1;
                            tx_eta_min  <= (ETA_TO_ST3_SEC / 60);
                            tx_req      <= 1'b1;
                            disp_status <= 8'h50;
                        end
                    end

                    S_DEPART_S3: begin
                        disp_status <= 8'h50;
                        if (sec_tick) begin
                            state       <= S_IDLE;
                            disp_status <= 8'h10;
                        end
                    end

                    S_FAILSAFE: begin
                        disp_status <= 8'hE1;
                        if (!obs_clean && comms_ok) begin
                            state       <= S_IDLE;
                            disp_status <= 8'h10;
                        end
                    end
                endcase
            end
        end
    end
endmodule
