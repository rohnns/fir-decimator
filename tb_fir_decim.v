`timescale 1ns/1ps

module tb_fir_decim;
    localparam INPUT_COUNT = 4800;
    localparam DECIMATION = 3;
    localparam OUTPUT_COUNT = (INPUT_COUNT + DECIMATION - 1) / DECIMATION;
    localparam TAP_COUNT = 121;
    localparam CLOCKS_PER_SAMPLE = 50;

    reg clk = 0;
    reg rst_n = 0;
    reg in_valid = 0;
    reg signed [15:0] din = 0;
    wire out_valid;
    wire signed [15:0] dout;
    wire overrun;

    reg signed [15:0] input_samples [0:INPUT_COUNT-1];
    reg signed [15:0] expected_samples [0:OUTPUT_COUNT-1];
    integer input_index;
    integer output_count = 0;

    fir_decim #(.NTAPS(TAP_COUNT), .M(DECIMATION)) dut (
        .clk(clk), .rst_n(rst_n), .in_valid(in_valid), .din(din),
        .out_valid(out_valid), .dout(dout), .overrun(overrun)
    );

    always #5 clk = ~clk;

    // Check the registered outputs after the DUT updates them.
    always @(posedge clk) begin
        #1;
        if (rst_n) begin
            if (overrun !== 1'b0)
                $fatal(1, "Unexpected overrun at output %0d", output_count);
            if (out_valid === 1'b1) begin
                if (output_count >= OUTPUT_COUNT)
                    $fatal(1, "Unexpected extra output: %0d", dout);
                if ((^expected_samples[output_count] === 1'bx) ||
                    (dout !== expected_samples[output_count]))
                    $fatal(1, "Output %0d: got %04h, expected %04h",
                           output_count, dout, expected_samples[output_count]);
                output_count = output_count + 1;
            end
        end
    end

    initial begin
        $readmemh("x_in.hex", input_samples);
        $readmemh("y_exp.hex", expected_samples);

        repeat (4) @(negedge clk);
        rst_n = 1;

        // Drive on falling edges so the DUT can sample on rising edges.
        for (input_index = 0; input_index < INPUT_COUNT; input_index = input_index + 1) begin
            if (^input_samples[input_index] === 1'bx)
                $fatal(1, "Missing or invalid input vector at index %0d", input_index);
            din = input_samples[input_index];
            in_valid = 1;
            @(negedge clk);
            in_valid = 0;
            repeat (CLOCKS_PER_SAMPLE - 1) @(negedge clk);
        end

        repeat (TAP_COUNT + 1) @(negedge clk);
        if (output_count != OUTPUT_COUNT)
            $fatal(1, "Received %0d outputs, expected %0d", output_count, OUTPUT_COUNT);
        $display("PASS: %0d/%0d outputs matched exactly", output_count, OUTPUT_COUNT);
        $finish;
    end
endmodule
