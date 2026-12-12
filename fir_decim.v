// Sequential FIR decimator: y[k] = sum h[i]*x[kM - i], Q1.15 in/out.
// One MAC, computes only every M-th output. Needs >= NTAPS/M clocks
// between input samples (121/3 -> 41 clocks).
module fir_decim #(
    parameter NTAPS     = 121,
    parameter M         = 3,
    parameter DW        = 16,
    parameter CF        = 15,                // fractional bits
    parameter AW        = 40,                // accumulator width
    parameter PTR       = 8,                 // delay-line depth = 2^PTR (> NTAPS + samples arriving during a MAC)
    parameter COEF_FILE = "coeffs.hex"
)(
    input  wire                 clk,
    input  wire                 rst_n,
    input  wire                 in_valid,    // one-cycle strobe with din
    input  wire signed [DW-1:0] din,
    output reg                  out_valid,   // one-cycle strobe with dout
    output reg  signed [DW-1:0] dout,
    output reg                  overrun      // sticky: input arrived while MAC busy
);
    localparam DEPTH = 1 << PTR;
    localparam CW    = $clog2(NTAPS);
    localparam PW    = $clog2(M);

    reg signed [DW-1:0] coef [0:NTAPS-1];
    reg signed [DW-1:0] dl   [0:DEPTH-1];
    initial begin
        $readmemh(COEF_FILE, coef);
    end
    integer j;
    initial for (j = 0; j < DEPTH; j = j + 1) dl[j] = 0;   // zero initial state

    reg [PTR-1:0]  wp;          // next write slot
    reg [PW-1:0]   phase;       // input sample counter modulo M
    reg            busy;
    reg [CW-1:0]   k;           // tap index
    reg [PTR-1:0]  rp;          // delay-line read pointer (walks backwards)
    reg signed [AW-1:0] acc;

    wire signed [2*DW-1:0] prod = dl[rp] * coef[k];
    wire signed [AW-1:0]   sum  = acc + prod;
    wire signed [AW-1:0]   rnd  = sum + (1 <<< (CF-1));
    wire signed [AW-1:0]   shr  = rnd >>> CF;
    localparam signed [AW-1:0] MAXV =  (1 <<< (DW-1)) - 1;
    localparam signed [AW-1:0] MINV = -(1 <<< (DW-1));

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wp <= 0; phase <= 0; busy <= 0; k <= 0; rp <= 0; acc <= 0;
            out_valid <= 0; dout <= 0; overrun <= 0;
        end else begin
            out_valid <= 1'b0;

            if (in_valid) begin
                dl[wp] <= din;
                wp     <= wp + 1'b1;
                if (phase == M-1) phase <= 0; else phase <= phase + 1'b1;
                if (phase == 0) begin
                    if (busy) overrun <= 1'b1;
                    else begin
                        busy <= 1'b1;
                        k    <= 0;
                        acc  <= 0;
                        rp   <= wp;              // newest sample = slot being written
                    end
                end
            end

            if (busy) begin
                if (k == NTAPS-1) begin
                    dout      <= (shr > MAXV) ? MAXV[DW-1:0] :
                                 (shr < MINV) ? MINV[DW-1:0] : shr[DW-1:0];
                    out_valid <= 1'b1;
                    busy      <= 1'b0;
                end else begin
                    acc <= sum;
                    k   <= k + 1'b1;
                    rp  <= rp - 1'b1;
                end
            end
        end
    end
endmodule
