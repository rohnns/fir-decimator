# Fixed-Point FIR Audio Decimator

A 121-tap FIR decimator that converts 48 kHz audio samples to 16 kHz. MATLAB designs the anti-aliasing filter and generates a fixed-point reference. A self-checking Verilog testbench compares the RTL output against that reference in Icarus Verilog.

## Design

Downsampling by three lowers the Nyquist frequency from 24 kHz to 8 kHz. In the two-tone test, an unfiltered 10 kHz component aliases to 6 kHz. The low-pass FIR suppresses that component before downsampling and preserves the 2 kHz tone.

The RTL stores each input in a circular delay line and uses one multiply-accumulate unit to calculate only the outputs retained by decimation. Samples and coefficients are signed 16-bit Q1.15 values. Each output uses a 40-bit accumulator, then rounds and saturates back to Q1.15. The testbench sends inputs 50 clock cycles apart so the sequential MAC can finish each retained output.

## Run the simulation

Install Icarus Verilog and run these commands from the repository root. The included HEX files let you run the test without MATLAB.

~~~bash
iverilog -g2012 -s tb_fir_decim -o fir_sim.vvp fir_decim.v tb_fir_decim.v
vvp fir_sim.vvp
~~~

The testbench feeds 4,800 input samples and checks each output when `out_valid` is asserted. It fails on an overrun, an incorrect output count, or a sample mismatch.

~~~text
PASS: 1600/1600 outputs matched exactly
~~~

## Regenerate the test vectors

In MATLAB with Signal Processing Toolbox, set the current folder to the repository root and run:

~~~matlab
fir_gen_vectors
~~~

| File | Contents |
| --- | --- |
| `fir_decim.v` | FIR decimator RTL |
| `tb_fir_decim.v` | Self-checking Icarus Verilog testbench |
| `fir_gen_vectors.m` | MATLAB filter design, fixed-point reference, and vector generator |
| `coeffs.hex` | 121 quantized FIR coefficients |
| `x_in.hex` | 4,800 input samples containing 2 kHz and 10 kHz tones |
| `y_exp.hex` | 1,600 expected output samples from MATLAB |

<!-- To include the MATLAB spectral comparison, add spectrum.png at the repository root and uncomment the line below.
![MATLAB spectra before and after downsampling with the anti-aliasing filter](spectrum.png)
-->
