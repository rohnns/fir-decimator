%% Fixed-point model + test-vector generator for the Verilog FIR decimator
% Outputs (hex, 16-bit two's complement, one value per line):
%   coeffs.hex  - Q1.15 FIR coefficients (121 taps)
%   x_in.hex    - Q1.15 two-tone input (2 kHz + 10 kHz)
%   y_exp.hex   - bit-exact expected output after filter + decimate-by-3
clear; clc; close all;

fs = 48e3;  M = 3;  fs2 = fs/M;
T  = 0.1;                       % 4800 samples (200 cycles of 2 kHz, coherent)
t  = (0:1/fs:T-1/fs)';

NT = 121;  N = NT-1;            % taps / order
fc = 5e3;
CF = 15;                        % fractional bits (Q1.15)

%% Input: same two tones, scaled so the sum (peak 0.8) fits in Q1.15
x  = 0.4*sin(2*pi*2e3*t) + 0.4*sin(2*pi*10e3*t);
sat = @(v) min(max(v, -32768), 32767);
xq = sat(round(x * 2^CF));

%% Coefficients
h  = fir1(N, fc/(fs/2), hamming(NT));
hq = sat(round(h(:) * 2^CF));

%% Bit-exact model of the RTL
% products 16x16 -> 32 bit, 121-term sum fits in 40 bit; doubles are exact here
acc    = filter(double(hq), 1, double(xq));   % zero initial state (as RTL)
acc    = acc(1:M:end);                        % keep n = 0, M, 2M, ... (RTL phase 0)
yq     = sat(floor((acc + 2^(CF-1)) / 2^CF)); % round half up, then saturate
assert(max(abs(acc)) < 2^39, 'accumulator would overflow 40 bits');

%% Quantisation check against the floating-point design
yf = filter(h, 1, x);  yf = yf(1:M:end);
err = yq/2^CF - yf;
fprintf('Samples in: %d, out: %d\n', numel(xq), numel(yq));
fprintf('Max |fixed - float| = %.2e (LSB = %.2e)\n', max(abs(err)), 2^-CF);

%% Write hex files
wr = @(fn, v) writehex(fn, v);
wr('coeffs.hex', hq);  wr('x_in.hex', xq);  wr('y_exp.hex', yq);

%% Spectra: input vs expected output (steady state part)
w  = hann(numel(yq)); Y = 20*log10(max(abs(fft(yq.*w))/(sum(w)/2),1e-9)/2^CF);
fy = (0:numel(yq)-1)'*fs2/numel(yq);
figure; plot(fy(1:end/2)/1e3, Y(1:end/2)); grid on; ylim([-140 0]);
xlabel('kHz'); ylabel('dBFS'); title('Fixed-point model output spectrum');

function writehex(fn, v)
    fid = fopen(fn, 'w');
    fprintf(fid, '%04X\n', mod(int32(v(:)), 65536));
    fclose(fid);
end
