`timescale 1ns/1ps

module pis_core (
    input  wire       clk,
    input  wire       rst,
    input  wire       station_pulse,
    input  wire       door_open,
    output reg  [3:0] station_id,
    output reg        door_alarm,
    output reg  [7:0] status_code
);
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            station_id  <= 4'd1;
            door_alarm  <= 1'b0;
            status_code <= 8'h10;
        end else begin
            if (station_pulse && !door_open) begin
                station_id <= (station_id == 4'd10) ? 4'd1 : (station_id + 4'd1);
            end

            if (door_open) begin
                door_alarm  <= 1'b1;
                status_code <= 8'h20;
            end else begin
                door_alarm  <= 1'b0;
                status_code <= 8'h30;
            end
        end
    end
endmodule
