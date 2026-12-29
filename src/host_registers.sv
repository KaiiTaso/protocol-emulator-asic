/*
 * Copyright (c) 2026 KaiiTaso
 * SPDX-License-Identifier: Apache-2.0
 * Modified 2026-12-29: use SystemVerilog logic, always_ff, and always_comb.
 * Modified 2026-12-29: expose mailbox status and interface revision 2.
 */
`default_nettype none

// GPIO registers and shared status. CPU execution is not implemented yet.
module host_registers (
    input logic clk,
    input logic rst_n,
    input logic [7:0] reg_addr,
    input logic [7:0] reg_wdata,
    input logic reg_write,
    input logic [5:0] mailbox_status,
    output logic [7:0] reg_rdata,
    input logic [6:0] gpio_in,
    input logic [6:0] bidir_in,
    output logic [7:0] gpio_out,
    output logic [6:0] bidir_out,
    output logic [6:0] bidir_oe
);
  logic gpio_enable;
  logic [7:0] gpio_output;
  logic [6:0] bidir_output;
  logic [6:0] bidir_direction;
  logic [7:0] scratch;
  (* async_reg = "true" *) logic [6:0] gpio_meta, gpio_sample;
  (* async_reg = "true" *) logic [6:0] bidir_meta, bidir_sample;

  assign gpio_out = gpio_enable ? gpio_output : 8'h00;
  assign bidir_out = bidir_output;
  assign bidir_oe = gpio_enable ? bidir_direction : 7'h00;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      gpio_meta <= 7'h00;
      gpio_sample <= 7'h00;
      bidir_meta <= 7'h00;
      bidir_sample <= 7'h00;
      gpio_enable <= 1'b0;
      gpio_output <= 8'h00;
      bidir_output <= 7'h00;
      bidir_direction <= 7'h00;
      scratch <= 8'h00;
    end else begin
      gpio_meta <= gpio_in;
      gpio_sample <= gpio_meta;
      bidir_meta <= bidir_in;
      bidir_sample <= bidir_meta;
      if (reg_write) begin
        case (reg_addr)
          8'h02: gpio_enable <= reg_wdata[0];
          8'h04: gpio_output <= reg_wdata;
          8'h06: bidir_output <= reg_wdata[7:1];
          8'h07: bidir_direction <= reg_wdata[7:1];
          8'h09: scratch <= reg_wdata;
          default: begin end
        endcase
      end
    end
  end

  always_comb begin
    case (reg_addr)
      8'h00: reg_rdata = 8'h50; // Project-local ID, not an assigned vendor ID.
      8'h01: reg_rdata = 8'h02; // Register interface revision.
      8'h02: reg_rdata = {7'b0, gpio_enable};
      8'h03: reg_rdata = {mailbox_status, gpio_enable, 1'b1};
      8'h04: reg_rdata = gpio_output;
      8'h05: reg_rdata = {gpio_sample, 1'b0};
      8'h06: reg_rdata = {bidir_output, 1'b0};
      8'h07: reg_rdata = {bidir_direction, 1'b0};
      8'h08: reg_rdata = {bidir_sample, 1'b0};
      8'h09: reg_rdata = scratch;
      default: reg_rdata = 8'h00;
    endcase
  end
endmodule
