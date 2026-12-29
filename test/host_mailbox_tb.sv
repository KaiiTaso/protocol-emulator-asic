// SPDX-License-Identifier: Apache-2.0
`default_nettype none
`timescale 1ns / 1fs
module host_mailbox_tb;
  logic clk, rst_n;
  logic [7:0] reg_addr, reg_wdata;
  logic reg_write;
  wire [7:0] reg_rdata;
  wire [5:0] mailbox_status;
  wire engine_start, engine_abort, busy;
  wire [6:0] tx_length;
  logic [5:0] engine_tx_address;
  wire [7:0] engine_tx_data;
  logic engine_rx_write;
  logic [5:0] engine_rx_address;
  logic [7:0] engine_rx_data;
  wire engine_rx_ready;
  logic engine_done;
  logic [6:0] engine_rx_length;
  logic [7:0] engine_error_flags;

  host_mailbox dut (.*);
  initial begin
    $dumpfile("host_mailbox.fst");
    $dumpvars(0, host_mailbox_tb);
  end
endmodule
