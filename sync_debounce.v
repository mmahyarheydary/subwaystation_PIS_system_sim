`timescale 1ns/1ps

// همگام‌ساز دو مرحله‌ای + فیلتر دی‌بونس ضدنویز با تاخیر قطعی چند کلاکه
module sync_debounce #(
    parameter integer STABLE_CYCLES = 3
)(
    input  wire clk,
    input  wire rst,
    input  wire noisy_in,
    output reg  clean_out
);
    reg sync_ff1, sync_ff2;
    reg [$clog2(STABLE_CYCLES+1)-1:0] stable_cnt;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            sync_ff1   <= 1'b0;
            sync_ff2   <= 1'b0;
            stable_cnt <= 0;
            clean_out  <= 1'b0;
        end else begin
            sync_ff1 <= noisy_in;
            sync_ff2 <= sync_ff1;

            if (sync_ff2 == clean_out) begin
                stable_cnt <= 0;
            end else begin
                if (stable_cnt == (STABLE_CYCLES - 1)) begin
                    clean_out  <= sync_ff2;
                    stable_cnt <= 0;
                end else begin
                    stable_cnt <= stable_cnt + 1'b1;
                end
            end
        end
    end
endmodule
