`timescale 1ns/1ps

module tb_pis_core;
    reg        clk = 0;
    reg        rst = 1;
    reg        station_pulse = 0;
    reg        door_open = 0;
    wire [3:0] station_id;
    wire       door_alarm;
    wire [7:0] status_code;

    pis_core uut (
        .clk(clk),
        .rst(rst),
        .station_pulse(station_pulse),
        .door_open(door_open),
        .station_id(station_id),
        .door_alarm(door_alarm),
        .status_code(status_code)
    );

    always #5 clk = ~clk;

    initial begin
        #12 rst = 0;
        #10 station_pulse = 1; #10 station_pulse = 0;
        #20 door_open = 1;
        #20 station_pulse = 1; #10 station_pulse = 0;
        #20 door_open = 0;
        #10 station_pulse = 1; #10 station_pulse = 0;
        #20 $finish;
    end

    initial begin
        $monitor("t=%0t | rst=%b door=%b pulse=%b -> st=%0d alarm=%b code=%h",
                 $time, rst, door_open, station_pulse, station_id, door_alarm, status_code);
    end
endmodule
