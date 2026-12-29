/*
 * Copyright (c) 2024 Your Name
 * SPDX-License-Identifier: Apache-2.0
 * Modified 2026-12-29: replace the sample adder with the host register interface.
 * Modified 2026-12-29: use SystemVerilog and match the file/module names.
 * Modified 2026-12-29: name the host I2C pin connections explicitly.
 * Modified 2026-12-29: add 64-byte mailboxes and the register read mux.
 */

`default_nettype none

module tt_um_protocol_emulator (
    input  logic [7:0] ui_in,    // Dedicated inputs
    output logic [7:0] uo_out,   // Dedicated outputs
    input  logic [7:0] uio_in,   // IOs: Input path
    output logic [7:0] uio_out,  // IOs: Output path
    output logic [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  logic       ena,      // Design select; Low resets this prototype.
    input  logic       clk,      // clock
    input  logic       rst_n     // reset_n - low to reset
);

  // Asynchronous assertion, synchronous release on the 60 MHz system clock.
  logic reset_request_n;
  logic core_rst_n;
  logic outputs_enabled;
  assign reset_request_n = rst_n & ena;
  (* async_reg = "true" *) logic [1:0] reset_sync;
  always_ff @(posedge clk or negedge reset_request_n) begin
    if (!reset_request_n)
      reset_sync <= 2'b00;
    else
      reset_sync <= {reset_sync[0], 1'b1};
  end
  assign core_rst_n = reset_sync[1];
  assign outputs_enabled = reset_request_n & core_rst_n;

  logic host_i2c_scl;
  logic host_i2c_sda;
  logic host_i2c_sda_drive_low;
  assign host_i2c_scl = ui_in[0];
  assign host_i2c_sda = uio_in[0];
  logic [7:0] reg_addr;
  logic [7:0] reg_wdata;
  logic reg_write;
  logic [7:0] reg_rdata;
  logic [7:0] gpio_rdata;
  logic [7:0] mailbox_rdata;
  logic [5:0] mailbox_status;
  logic mailbox_select;
  logic engine_start, engine_abort, engine_busy, engine_rx_ready;
  logic [6:0] engine_tx_length;
  logic [7:0] engine_tx_data;
  logic [7:0] gpio_out;
  logic [6:0] bidir_out;
  logic [6:0] bidir_oe;
  assign mailbox_select = (reg_addr >= 8'h0a && reg_addr <= 8'h0f) ||
                           reg_addr[7:6] == 2'b01 || reg_addr[7:6] == 2'b10;
  assign reg_rdata = mailbox_select ? mailbox_rdata : gpio_rdata;

  i2c_register_target #(.I2C_ADDRESS(7'h42)) u_host (
      .clk(clk),
      .rst_n(core_rst_n),
      .host_i2c_scl(host_i2c_scl),
      .host_i2c_sda(host_i2c_sda),
      .host_i2c_sda_drive_low(host_i2c_sda_drive_low),
      .reg_addr(reg_addr),
      .reg_wdata(reg_wdata),
      .reg_write(reg_write),
      .reg_rdata(reg_rdata)
  );

  host_registers u_registers (
      .clk(clk),
      .rst_n(core_rst_n),
      .reg_addr(reg_addr),
      .reg_wdata(reg_wdata),
      .reg_write(reg_write),
      .mailbox_status(mailbox_status),
      .reg_rdata(gpio_rdata),
      .gpio_in(ui_in[7:1]),
      .bidir_in(uio_in[7:1]),
      .gpio_out(gpio_out),
      .bidir_out(bidir_out),
      .bidir_oe(bidir_oe)
  );

  host_mailbox u_mailbox (
      .clk(clk),
      .rst_n(core_rst_n),
      .reg_addr(reg_addr),
      .reg_wdata(reg_wdata),
      .reg_write(reg_write),
      .reg_rdata(mailbox_rdata),
      .mailbox_status(mailbox_status),
      .engine_start(engine_start),
      .engine_abort(engine_abort),
      .busy(engine_busy),
      .tx_length(engine_tx_length),
      .engine_tx_address(6'd0),
      .engine_tx_data(engine_tx_data),
      .engine_rx_write(1'b0),
      .engine_rx_address(6'd0),
      .engine_rx_data(8'd0),
      .engine_rx_ready(engine_rx_ready),
      .engine_done(1'b0),
      .engine_rx_length(7'd0),
      .engine_error_flags(8'd0)
  );

  // Future programmable engine interface. Explicit LOOPBACK remains available.
  wire _unused = &{engine_start, engine_abort, engine_busy, engine_rx_ready,
                   engine_tx_length, engine_tx_data, 1'b0};

  // SDA can only pull Low. SCL is input-only: no clock stretching.
  assign uo_out = outputs_enabled ? gpio_out : 8'h00;
  assign uio_out = {bidir_out, 1'b0};
  assign uio_oe = outputs_enabled ? {bidir_oe, host_i2c_sda_drive_low} : 8'h00;

endmodule
