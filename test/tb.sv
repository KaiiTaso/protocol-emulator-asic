`default_nettype none
`timescale 1ns / 1fs

// Modified 2026-12-29: resolve open-drain SDA and model external GPIO drivers.
// Modified 2026-12-29: use SystemVerilog and instantiate tt_um_protocol_emulator.

/* This testbench just instantiates the module and makes some convenient wires
   that can be driven / tested by the cocotb test.py.
*/
module tb ();

  // Dump the signals to a FST file. You can view it with gtkwave or surfer.
  initial begin
    $dumpfile("tb.fst");
    $dumpvars(0, tb);
    #1;
  end

  // Wire up the inputs and outputs:
  logic clk;
  logic rst_n;
  logic ena;
  logic [7:0] ui_in;
  wire [7:0] uio_in;
  wire [7:0] uo_out;
  wire [7:0] uio_out;
  wire [7:0] uio_oe;

  logic host_sda_low;
  logic [7:0] external_uio_value;
  logic [7:0] external_uio_oe;
  tri1 [7:0] uio_bus;
  assign uio_bus[0] = host_sda_low ? 1'b0 : 1'bz;
  assign uio_in = uio_bus;
  genvar pin;
  generate
    for (pin = 0; pin < 8; pin = pin + 1) begin : pad_model
      assign uio_bus[pin] = uio_oe[pin] ? uio_out[pin] : 1'bz;
      if (pin > 0) begin : external_driver
        assign uio_bus[pin] = external_uio_oe[pin] ? external_uio_value[pin] : 1'bz;
      end
    end
  endgenerate

  tt_um_protocol_emulator user_project (
      .ui_in  (ui_in),    // Dedicated inputs
      .uo_out (uo_out),   // Dedicated outputs
      .uio_in (uio_in),   // IOs: Input path
      .uio_out(uio_out),  // IOs: Output path
      .uio_oe (uio_oe),   // IOs: Enable path (active high: 0=input, 1=output)
      .ena    (ena),      // enable - goes high when design is selected
      .clk    (clk),      // clock
      .rst_n  (rst_n)     // not reset
  );

endmodule
