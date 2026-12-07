`timescale 1ns/1ps

// ماژول اعلام صوتی مسافران (بلندگو) - نسخه هم‌گام و سنتزپذیر
// کدهای پیام:
// 8'h00 : خاموش / سکوت
// 8'h01 : رسیدن قطار به ایستگاه
// 8'h02 : باز شدن درهای قطار
// 8'h03 : دور بودن از خطوط ریل و لبه سکو
// 8'h04 : بسته شدن درهای قطار
// 8'h05 : حرکت قطار به سمت ایستگاه بعدی
// 8'h06 : هشدار ایمنی / مانع
// 8'h07 : اعلام تاخیر قطار

module passenger_speaker #(
    parameter integer TONE_HALF_PERIOD = 4
)(
    input  wire       clk,
    input  wire       rst,
    input  wire [2:0] station_state,
    input  wire       door_open,
    input  wire       door_closing_pulse,
    input  wire       obstacle_alert,
    input  wire       comms_ok,
    input  wire       manual_pa_en,
    input  wire [7:0] manual_pa_id,
    output reg        pa_active,
    output reg  [7:0] announcement_id,
    output reg        speaker_pwm
);
    reg [15:0] tone_cnt;
    reg [7:0]  auto_id;
    reg [7:0]  next_id;
    reg        next_active;

    always @(*) begin
        if (obstacle_alert || !comms_ok) begin
            auto_id = 8'h06;
        end else if (door_closing_pulse) begin
            auto_id = 8'h04;
        end else if (door_open) begin
            auto_id = 8'h02;
        end else begin
            case (station_state)
                3'd1:    auto_id = 8'h01;
                3'd2:    auto_id = 8'h03;
                3'd3:    auto_id = 8'h05;
                3'd4:    auto_id = 8'h07;
                3'd5:    auto_id = 8'h06;
                default: auto_id = 8'h00;
            endcase
        end

        next_id     = manual_pa_en ? manual_pa_id : auto_id;
        next_active = (next_id != 8'h00);
    end

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            tone_cnt        <= 16'd0;
            announcement_id <= 8'h00;
            pa_active       <= 1'b0;
            speaker_pwm     <= 1'b0;
        end else begin
            announcement_id <= next_id;
            pa_active       <= next_active;

            if (next_active) begin
                if (tone_cnt >= (TONE_HALF_PERIOD - 1)) begin
                    tone_cnt    <= 16'd0;
                    speaker_pwm <= ~speaker_pwm;
                end else begin
                    tone_cnt <= tone_cnt + 16'd1;
                end
            end else begin
                tone_cnt    <= 16'd0;
                speaker_pwm <= 1'b0;
            end
        end
    end
endmodule
