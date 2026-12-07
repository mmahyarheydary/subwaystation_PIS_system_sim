`timescale 1ns/1ps

// نمایشگر اطلاعات فنی و کنترلی برای اپراتور ایستگاه
// op_diag_code:
// [15:12] : station_state (4 = DELAYED)
// [11]    : safe_to_depart
// [10]    : comms_ok
// [9]     : door_open
// [8]     : obstacle_alert
// [7:0]   : corrupt_pkt_cnt

module operator_display (
    input  wire        clk,
    input  wire        rst,
    input  wire [2:0]  station_state,
    input  wire        safe_to_depart,
    input  wire        comms_ok,
    input  wire        door_open,
    input  wire        obstacle_alert,
    input  wire [7:0]  corrupt_pkt_cnt,
    input  wire [15:0] eta_seconds,
    input  wire [15:0] delay_elapsed_sec,
    output reg  [15:0] op_diag_code,
    output reg  [15:0] op_eta_view,
    output reg  [15:0] op_delay_view,
    output reg         op_warning_led
);
    wire is_delayed = (station_state == 3'd4);

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            op_diag_code   <= 16'd0;
            op_eta_view    <= 16'd0;
            op_delay_view  <= 16'd0;
            op_warning_led <= 1'b0;
        end else begin
            op_diag_code   <= {1'b0, station_state, safe_to_depart, comms_ok, door_open, obstacle_alert, corrupt_pkt_cnt};
            op_eta_view    <= eta_seconds;
            op_delay_view  <= delay_elapsed_sec;
            op_warning_led <= (~safe_to_depart) || (~comms_ok) || obstacle_alert || is_delayed || (corrupt_pkt_cnt != 8'd0);
        end
    end
endmodule
