`timescale 1ns/1ps

// نمایشگر LED ویژه مسافران
// pax_msg_code:
// 8'h10 : آماده / انتظار قطار بعدی
// 8'h20 : قطار در راه ایستگاه (نمایش ETA به ثانیه/دقیقه)
// 8'h30 : قطار در ایستگاه - درها باز (از ریل و لبه سکو فاصله بگیرید)
// 8'h31 : قطار در ایستگاه - درها بسته
// 8'h40 : حرکت به سمت ایستگاه بعدی
// 8'h50 : تاخیر قطار - لطفاً شکیبا باشید
// 8'hE0 : توقف ایمنی / احتیاط

module passenger_led_display (
    input  wire        clk,
    input  wire        rst,
    input  wire [2:0]  station_state,
    input  wire [15:0] eta_seconds,
    input  wire        door_open,
    input  wire        obstacle_alert,
    input  wire        comms_ok,
    input  wire        override_en,
    input  wire [7:0]  override_msg,
    output reg  [7:0]  pax_msg_code,
    output reg  [15:0] pax_display_val,
    output reg         pax_alert_blink
);
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            pax_msg_code    <= 8'h10;
            pax_display_val <= 16'd0;
            pax_alert_blink <= 1'b0;
        end else if (override_en) begin
            pax_msg_code    <= override_msg;
            pax_display_val <= eta_seconds;
            pax_alert_blink <= obstacle_alert || door_open;
        end else if (obstacle_alert || !comms_ok) begin
            pax_msg_code    <= 8'hE0;
            pax_display_val <= 16'hFFFF;
            pax_alert_blink <= 1'b1;
        end else begin
            case (station_state)
                3'd1: begin // APPROACH
                    pax_msg_code    <= 8'h20;
                    pax_display_val <= eta_seconds;
                    pax_alert_blink <= 1'b0;
                end
                3'd2: begin // PLATFORM
                    pax_msg_code    <= door_open ? 8'h30 : 8'h31;
                    pax_display_val <= 16'd0;
                    pax_alert_blink <= door_open;
                end
                3'd3: begin // DEPART_S3
                    pax_msg_code    <= 8'h40;
                    pax_display_val <= 16'd3; // مقصد: ایستگاه 3
                    pax_alert_blink <= 1'b0;
                end
                3'd4: begin // DELAYED
                    pax_msg_code    <= 8'h50;
                    pax_display_val <= 16'd0;
                    pax_alert_blink <= 1'b1;
                end
                3'd5: begin // FAILSAFE
                    pax_msg_code    <= 8'hE0;
                    pax_display_val <= 16'hFFFF;
                    pax_alert_blink <= 1'b1;
                end
                default: begin // IDLE
                    pax_msg_code    <= 8'h10;
                    pax_display_val <= 16'd0;
                    pax_alert_blink <= 1'b0;
                end
            endcase
        end
    end
endmodule
