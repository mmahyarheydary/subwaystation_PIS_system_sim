`timescale 1ns/1ps

module tb_pis_full_axi;
    reg        clk = 0;
    reg        rst = 1;
    reg        sec_tick = 0;

    reg        st1_depart_noisy  = 0;
    reg        st1_fault_noisy   = 0;
    reg        st2_arrived_noisy = 0;
    reg        st2_depart_noisy  = 0;
    reg        st2_door_noisy    = 0;
    reg        st2_obs_noisy     = 0;
    reg        door_closing_p    = 0;

    reg  [7:0]  awaddr  = 8'd0;
    reg         awvalid = 1'b0;
    wire        awready;
    reg  [31:0] wdata   = 32'd0;
    reg  [3:0]  wstrb   = 4'hF;
    reg         wvalid  = 1'b0;
    wire        wready;
    wire [1:0]  bresp;
    wire        bvalid;
    reg         bready  = 1'b0;

    reg  [7:0]  araddr  = 8'd0;
    reg         arvalid = 1'b0;
    wire        arready;
    wire [31:0] rdata;
    wire [1:0]  rresp;
    wire        rvalid;
    reg         rready  = 1'b0;

    wire        link12_valid;
    wire [31:0] link12_frame;
    wire        st1_dispatched;

    wire        link23_valid;
    wire [31:0] link23_frame;
    wire [2:0]  st2_state;
    wire [15:0] st2_eta;
    wire [15:0] st2_delay_sec;
    wire        st2_safe;
    wire        st2_comms_ok;
    wire [7:0]  st2_bad_cnt;
    wire [7:0]  st2_disp;

    wire        st3_active;
    wire [15:0] st3_eta;
    wire [7:0]  st3_disp;

    wire        manual_pa_en;
    wire        pax_override_en;
    wire [7:0]  manual_pa_id;
    wire [7:0]  pax_override_msg;
    wire        force_delay_en;

    wire        pa_active;
    wire [7:0]  announcement_id;
    wire        speaker_pwm;

    wire [7:0]  pax_msg_code;
    wire [15:0] pax_display_val;
    wire        pax_alert_blink;

    wire [15:0] op_diag_code;
    wire [15:0] op_eta_view;
    wire [15:0] op_delay_view;
    wire        op_warning_led;

    station1_node #(.ETA_TO_ST2_SEC(900), .HB_PERIOD_SEC(60)) s1 (
        .clk(clk), .rst(rst), .sec_tick(sec_tick),
        .depart_btn_raw(st1_depart_noisy),
        .safety_fault_raw(st1_fault_noisy),
        .tx_valid(link12_valid),
        .tx_frame(link12_frame),
        .train_dispatched(st1_dispatched)
    );

    station2_node #(.DEFAULT_ETA_SEC(900), .ETA_TO_ST3_SEC(900), .WD_TIMEOUT_SEC(180)) s2 (
        .clk(clk), .rst(rst), .sec_tick(sec_tick),
        .rx_from_st1_valid(link12_valid),
        .rx_from_st1_frame(link12_frame),
        .arrived_raw(st2_arrived_noisy),
        .depart_to_st3_raw(st2_depart_noisy),
        .door_open_raw(st2_door_noisy),
        .obstacle_raw(st2_obs_noisy),
        .force_delay_en(force_delay_en),
        .tx_to_st3_valid(link23_valid),
        .tx_to_st3_frame(link23_frame),
        .state(st2_state),
        .eta_seconds(st2_eta),
        .delay_elapsed_sec(st2_delay_sec),
        .safe_to_depart(st2_safe),
        .comms_ok(st2_comms_ok),
        .corrupt_pkt_cnt(st2_bad_cnt),
        .disp_status(st2_disp)
    );

    station3_node #(.DEFAULT_ETA_SEC(900)) s3 (
        .clk(clk), .rst(rst), .sec_tick(sec_tick),
        .rx_from_st2_valid(link23_valid),
        .rx_from_st2_frame(link23_frame),
        .inbound_train_active(st3_active),
        .st3_eta_seconds(st3_eta),
        .st3_disp_code(st3_disp)
    );

    passenger_speaker #(.TONE_HALF_PERIOD(2)) spk_u (
        .clk(clk),
        .rst(rst),
        .station_state(st2_state),
        .door_open(st2_door_noisy),
        .door_closing_pulse(door_closing_p),
        .obstacle_alert(st2_obs_noisy),
        .comms_ok(st2_comms_ok),
        .manual_pa_en(manual_pa_en),
        .manual_pa_id(manual_pa_id),
        .pa_active(pa_active),
        .announcement_id(announcement_id),
        .speaker_pwm(speaker_pwm)
    );

    passenger_led_display pax_disp_u (
        .clk(clk),
        .rst(rst),
        .station_state(st2_state),
        .eta_seconds(st2_eta),
        .door_open(st2_door_noisy),
        .obstacle_alert(st2_obs_noisy),
        .comms_ok(st2_comms_ok),
        .override_en(pax_override_en),
        .override_msg(pax_override_msg),
        .pax_msg_code(pax_msg_code),
        .pax_display_val(pax_display_val),
        .pax_alert_blink(pax_alert_blink)
    );

    operator_display op_disp_u (
        .clk(clk),
        .rst(rst),
        .station_state(st2_state),
        .safe_to_depart(st2_safe),
        .comms_ok(st2_comms_ok),
        .door_open(st2_door_noisy),
        .obstacle_alert(st2_obs_noisy),
        .corrupt_pkt_cnt(st2_bad_cnt),
        .eta_seconds(st2_eta),
        .delay_elapsed_sec(st2_delay_sec),
        .op_diag_code(op_diag_code),
        .op_eta_view(op_eta_view),
        .op_delay_view(op_delay_view),
        .op_warning_led(op_warning_led)
    );

    axi4_lite_pis_regs #(.ADDR_WIDTH(8), .DATA_WIDTH(32)) axi_u (
        .S_AXI_ACLK(clk),
        .S_AXI_ARESETN(~rst),
        .S_AXI_AWADDR(awaddr),
        .S_AXI_AWVALID(awvalid),
        .S_AXI_AWREADY(awready),
        .S_AXI_WDATA(wdata),
        .S_AXI_WSTRB(wstrb),
        .S_AXI_WVALID(wvalid),
        .S_AXI_WREADY(wready),
        .S_AXI_BRESP(bresp),
        .S_AXI_BVALID(bvalid),
        .S_AXI_BREADY(bready),
        .S_AXI_ARADDR(araddr),
        .S_AXI_ARVALID(arvalid),
        .S_AXI_ARREADY(arready),
        .S_AXI_RDATA(rdata),
        .S_AXI_RRESP(rresp),
        .S_AXI_RVALID(rvalid),
        .S_AXI_RREADY(rready),
        .station_state(st2_state),
        .safe_to_depart(st2_safe),
        .comms_ok(st2_comms_ok),
        .pa_active(pa_active),
        .op_warning_led(op_warning_led),
        .eta_seconds(st2_eta),
        .delay_elapsed_sec(st2_delay_sec),
        .corrupt_pkt_cnt(st2_bad_cnt),
        .pax_msg_code(pax_msg_code),
        .announcement_id(announcement_id),
        .manual_pa_en(manual_pa_en),
        .pax_override_en(pax_override_en),
        .manual_pa_id(manual_pa_id),
        .pax_override_msg(pax_override_msg),
        .force_delay_en(force_delay_en)
    );

    always #5 clk = ~clk;

    task one_sec;
        begin
            @(posedge clk) sec_tick = 1;
            @(posedge clk) sec_tick = 0;
        end
    endtask

    task axi_write(input [7:0] addr, input [31:0] data);
        begin
            @(posedge clk);
            awaddr  <= addr;
            awvalid <= 1'b1;
            wdata   <= data;
            wstrb   <= 4'hF;
            wvalid  <= 1'b1;
            bready  <= 1'b1;

            @(posedge clk);
            while (!(awready && wready)) @(posedge clk);
            awvalid <= 1'b0;
            wvalid  <= 1'b0;

            while (!bvalid) @(posedge clk);
            if (bresp !== 2'b00) begin
                $fatal(1, "AXI write failed with BRESP=%0d at t=%0t", bresp, $time);
            end
            @(posedge clk);
            bready <= 1'b0;
        end
    endtask

    task axi_read(input [7:0] addr, output [31:0] out_val);
        begin
            @(posedge clk);
            araddr  <= addr;
            arvalid <= 1'b1;
            rready  <= 1'b1;

            @(posedge clk);
            while (!arready) @(posedge clk);
            arvalid <= 1'b0;

            while (!rvalid) @(posedge clk);
            out_val = rdata;
            if (rresp !== 2'b00) begin
                $fatal(1, "AXI read failed with RRESP=%0d at t=%0t", rresp, $time);
            end
            $display("[AXI READ] addr=0x%02h -> data=0x%08h (resp=%0d) at t=%0t", addr, rdata, rresp, $time);
            @(posedge clk);
            rready <= 1'b0;
        end
    endtask

    reg [31:0] rd_tmp;

    initial begin
        $dumpfile("pis_full_wave.vcd");
        $dumpvars(0, tb_pis_full_axi);

        #12 rst = 0;
        #20;

        // 1) اعزام قطار از ایستگاه 1
        st1_depart_noisy = 1;
        repeat (5) @(posedge clk);
        st1_depart_noisy = 0;
        #30;
        axi_read(8'h08, rd_tmp);
        if (rd_tmp[15:0] !== 16'd900) begin
            $fatal(1, "Expected ETA=900, got %0d at t=%0t", rd_tmp[15:0], $time);
        end

        // 2) فعال کردن سناریوی تاخیر از طریق AXI (bit18 = 1 -> 32'h0004_0000)
        axi_write(8'h00, 32'h0004_0000);
        #30;
        if (st2_state !== 3'd4 || announcement_id !== 8'h07 || pax_msg_code !== 8'h50 || !pax_alert_blink) begin
            $fatal(1, "Delay mode failed: st2=%0d pa_id=0x%02h pax=0x%02h blink=%b",
                   st2_state, announcement_id, pax_msg_code, pax_alert_blink);
        end

        // گذر 3 ثانیه در حالت تاخیر و بررسی شمارنده delay_elapsed_sec
        one_sec();
        one_sec();
        one_sec();
        axi_read(8'h14, rd_tmp);
        if (rd_tmp[15:0] !== 16'd3) begin
            $fatal(1, "Expected delay_elapsed_sec=3, got %0d at t=%0t", rd_tmp[15:0], $time);
        end

        // 3) رفع تاخیر و ورود قطار به ایستگاه 2 + باز شدن درها
        axi_write(8'h00, 32'h0000_0000);
        #20;
        st2_arrived_noisy = 1;
        st2_door_noisy    = 1;
        repeat (4) @(posedge clk);
        st2_arrived_noisy = 0;
        #40;
        axi_read(8'h10, rd_tmp);
        if (rd_tmp[15:8] !== 8'h02) begin
            $fatal(1, "Expected announcement_id=0x02 when door is open, got 0x%02h at t=%0t", rd_tmp[15:8], $time);
        end

        // 4) بسته شدن در و حرکت به سمت ایستگاه 3
        st2_door_noisy = 0;
        repeat (5) @(posedge clk);
        @(posedge clk) door_closing_p = 1;
        @(posedge clk) door_closing_p = 0;
        #30;

        st2_depart_noisy = 1;
        repeat (5) @(posedge clk);
        st2_depart_noisy = 0;
        #50;
        if (st3_active !== 1'b1 || st3_eta !== 16'd900) begin
            $fatal(1, "Station 3 did not receive valid train departure (active=%b eta=%0d)", st3_active, st3_eta);
        end

        // 5) تست نوشتن روی رجیستر کنترل AXI برای اعلام دستی پیام صوتی (کد 0x03)
        axi_write(8'h00, 32'h0000_000D);
        #40;
        if (announcement_id !== 8'h03 || !pa_active) begin
            $fatal(1, "Manual PA via AXI failed: pa_active=%b announcement_id=0x%02h", pa_active, announcement_id);
        end

        axi_read(8'h04, rd_tmp);
        $display("ALL SELF-CHECKS INCLUDING DELAY SCENARIO PASSED SUCCESSFULLY at t=%0t!", $time);
        #30 $finish;
    end
endmodule
