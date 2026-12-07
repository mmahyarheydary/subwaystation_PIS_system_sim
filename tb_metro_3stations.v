`timescale 1ns/1ps

module tb_metro_3stations;
    reg        clk = 0;
    reg        rst = 1;
    reg        sec_tick = 0;

    // ورودی‌های نویزی ایستگاه 1 و ایستگاه 2
    reg        st1_depart_noisy = 0;
    reg        st1_fault_noisy  = 0;
    reg        st2_arrived_noisy = 0;
    reg        st2_depart_noisy  = 0;
    reg        st2_door_noisy    = 0;
    reg        st2_obs_noisy     = 0;

    // تزریق دستی فریم نویزی برای تست رد شدن Checksum
    reg        inject_bad_valid = 0;
    reg [31:0] inject_bad_frame = 32'd0;

    wire       link12_valid;
    wire [31:0] link12_frame;
    wire       st1_dispatched;

    wire       mux12_valid  = link12_valid | inject_bad_valid;
    wire [31:0] mux12_frame = inject_bad_valid ? inject_bad_frame : link12_frame;

    wire       link23_valid;
    wire [31:0] link23_frame;
    wire [2:0]  st2_state;
    wire [15:0] st2_eta;
    wire        st2_safe;
    wire        st2_comms_ok;
    wire [7:0]  st2_bad_cnt;
    wire [7:0]  st2_disp;

    wire        st3_active;
    wire [15:0] st3_eta;
    wire [7:0]  st3_disp;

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
        .rx_from_st1_valid(mux12_valid),
        .rx_from_st1_frame(mux12_frame),
        .arrived_raw(st2_arrived_noisy),
        .depart_to_st3_raw(st2_depart_noisy),
        .door_open_raw(st2_door_noisy),
        .obstacle_raw(st2_obs_noisy),
        .tx_to_st3_valid(link23_valid),
        .tx_to_st3_frame(link23_frame),
        .state(st2_state),
        .eta_seconds(st2_eta),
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

    always #5 clk = ~clk; // 100MHz

    task one_sec;
        begin
            @(posedge clk) sec_tick = 1;
            @(posedge clk) sec_tick = 0;
        end
    endtask

    initial begin
        #12 rst = 0;
        #20;

        // 1) تزریق فریم خراب/نویزی -> باید رد شود و corrupt_pkt_cnt بالا برود
        @(posedge clk) inject_bad_valid = 1; inject_bad_frame = 32'hA1210F99;
        @(posedge clk) inject_bad_valid = 0;
        #20;

        // 2) نویز کوتاه (فقط 1 کلاک) روی دکمه اعزام ایستگاه 1 -> باید توسط debounce فیلتر شود
        @(posedge clk) st1_depart_noisy = 1;
        @(posedge clk) st1_depart_noisy = 0;
        #30;

        // 3) فرمان واقعی و پایدار حرکت قطار از ایستگاه 1 به ایستگاه 2 (900s = 15 min)
        st1_depart_noisy = 1;
        repeat (5) @(posedge clk);
        st1_depart_noisy = 0;

        // گذر 2 ثانیه شبیه‌سازی‌شده
        one_sec();
        one_sec();

        // 4) رسیدن قطار به ایستگاه 2 و باز بودن در
        st2_arrived_noisy = 1;
        st2_door_noisy    = 1;
        repeat (4) @(posedge clk);
        st2_arrived_noisy = 0;

        // تلاش برای حرکت وقتی در باز است -> باید به دلیل Fail-Safe انجام نشود
        st2_depart_noisy = 1;
        repeat (4) @(posedge clk);
        #20;

        // 5) بسته شدن در و حرکت به سمت ایستگاه 3 -> ارسال پیام به ایستگاه 3
        st2_door_noisy = 0;
        repeat (5) @(posedge clk);
        #30;
        st2_depart_noisy = 0;

        one_sec();
        #30 $finish;
    end

    initial begin
        $monitor("t=%0t | S2_st=%0d eta=%0d safe=%b bad_pkt=%0d disp=0x%h | link23=%b | S3_act=%b S3_eta=%0d S3_disp=0x%h",
                 $time, st2_state, st2_eta, st2_safe, st2_bad_cnt, st2_disp, link23_valid, st3_active, st3_eta, st3_disp);
    end
endmodule
