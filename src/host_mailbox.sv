/*
 * Copyright (c) 2026 KaiiTaso
 * SPDX-License-Identifier: Apache-2.0
 */
`default_nettype none

// Single-request TX/RX mailboxes. LOOPBACK is an explicit memory diagnostic,
// not a protocol engine. Memory contents are hidden until their valid bits set.
module host_mailbox (
    input  logic clk,
    input  logic rst_n,
    input  logic [7:0] reg_addr,
    input  logic [7:0] reg_wdata,
    input  logic reg_write,
    output logic [7:0] reg_rdata,
    output logic [5:0] mailbox_status,
    output logic engine_start,
    output logic engine_abort,
    output logic busy,
    output logic [6:0] tx_length,
    input  logic [5:0] engine_tx_address,
    output logic [7:0] engine_tx_data,
    input  logic engine_rx_write,
    input  logic [5:0] engine_rx_address,
    input  logic [7:0] engine_rx_data,
    output logic engine_rx_ready,
    input  logic engine_done,
    input  logic [6:0] engine_rx_length,
    input  logic [7:0] engine_error_flags
);
  localparam logic [7:0] BAD_LENGTH = 8'h01, TX_UNDERRUN = 8'h02,
      RX_OVERRUN = 8'h04, BUSY_ACCESS = 8'h08, BAD_COMMAND = 8'h10,
      ENGINE_FAULT = 8'h20, RX_INCOMPLETE = 8'h40, ABORTED = 8'h80;
  localparam logic [7:0] COMMIT = 8'h01, RX_ACK = 8'h02,
      ABORT = 8'h04, CLEAR_DONE = 8'h08, LOOPBACK = 8'h10;

  logic [7:0] tx_memory [0:63];
  logic [7:0] rx_memory [0:63];
  logic [63:0] tx_written, rx_written;
  logic [6:0] rx_length;
  logic done, rx_valid, loopback_active;
  logic [5:0] loopback_index;
  logic [7:0] error_flags, new_errors, clear_errors;
  logic [63:0] tx_required, rx_required, rx_written_next;
  logic [5:0] window_index;
  logic tx_window, rx_window, command_write, start_request, abort_request;
  logic tx_write_accepted, rx_write_accepted, start_accepted, engine_failed;

  assign window_index = reg_addr[5:0];
  assign tx_window = reg_addr[7:6] == 2'b01;
  assign rx_window = reg_addr[7:6] == 2'b10;
  assign command_write = reg_write && reg_addr == 8'h0c;
  assign start_request = command_write && (reg_wdata == COMMIT || reg_wdata == LOOPBACK);
  assign abort_request = command_write && reg_wdata == ABORT;
  assign tx_write_accepted = reg_write && tx_window && !busy;
  assign engine_rx_ready = busy && !rx_valid && !loopback_active;
  assign rx_write_accepted = engine_rx_write && engine_rx_ready &&
                             !abort_request && engine_error_flags == 0;
  assign tx_required = 64'hffffffffffffffff >> (7'd64 - tx_length);
  assign rx_required = 64'hffffffffffffffff >> (7'd64 - engine_rx_length);
  assign rx_written_next = rx_written |
      (rx_write_accepted ? (64'h1 << engine_rx_address) : 64'h0);
  assign clear_errors = reg_write && reg_addr == 8'h0d ? reg_wdata : 8'h00;
  assign mailbox_status = {loopback_active, rx_valid, !busy, |error_flags, done, busy};
  assign engine_tx_data = busy && !loopback_active &&
      {1'b0, engine_tx_address} < tx_length ? tx_memory[engine_tx_address] : 8'h00;

  always_comb begin
    new_errors = engine_error_flags;
    if (reg_write && busy && (tx_window || reg_addr == 8'h0a))
      new_errors = new_errors | BUSY_ACCESS;
    if (reg_write && !busy && reg_addr == 8'h0a && reg_wdata > 8'd64)
      new_errors = new_errors | BAD_LENGTH;
    if (command_write) begin
      case (reg_wdata)
        8'h00, RX_ACK, CLEAR_DONE: begin end
        ABORT: if (busy) new_errors = new_errors | ABORTED;
        COMMIT, LOOPBACK: begin
          if (busy)
            new_errors = new_errors | BUSY_ACCESS;
          else if (rx_valid)
            new_errors = new_errors | RX_OVERRUN;
          else if (tx_length == 0)
            new_errors = new_errors | BAD_LENGTH;
          else if ((tx_written & tx_required) != tx_required)
            new_errors = new_errors | TX_UNDERRUN;
        end
        default: new_errors = new_errors | BAD_COMMAND;
      endcase
    end
    if (!abort_request) begin
      if (engine_rx_write && !engine_rx_ready)
        new_errors = new_errors | (rx_valid ? RX_OVERRUN : ENGINE_FAULT);
      if (engine_done) begin
        if (!busy || loopback_active)
          new_errors = new_errors | (rx_valid ? RX_OVERRUN : ENGINE_FAULT);
        else if (engine_rx_length > 7'd64)
          new_errors = new_errors | BAD_LENGTH;
        else if ((rx_written_next & rx_required) != rx_required)
          new_errors = new_errors | RX_INCOMPLETE;
      end
    end
  end

  assign start_accepted = start_request && !busy && !rx_valid &&
      error_flags == 0 && new_errors == 0;
  assign engine_failed = busy && !abort_request &&
      ((|engine_error_flags) || (engine_rx_write && !engine_rx_ready) ||
       (engine_done && (loopback_active || engine_rx_length > 7'd64 ||
        (rx_written_next & rx_required) != rx_required)));

  // No reset on data arrays: reset validity instead of 1024 data flip-flops.
  always_ff @(posedge clk) begin
    if (rst_n) begin
      if (tx_write_accepted)
        tx_memory[window_index] <= reg_wdata;
      if (loopback_active && busy && !abort_request && !engine_failed)
        rx_memory[loopback_index] <= tx_memory[loopback_index];
      else if (rx_write_accepted)
        rx_memory[engine_rx_address] <= engine_rx_data;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      tx_written <= '0;
      rx_written <= '0;
      tx_length <= '0;
      rx_length <= '0;
      busy <= 1'b0;
      done <= 1'b0;
      rx_valid <= 1'b0;
      loopback_active <= 1'b0;
      loopback_index <= '0;
      error_flags <= '0;
      engine_start <= 1'b0;
      engine_abort <= 1'b0;
    end else begin
      engine_start <= 1'b0;
      engine_abort <= 1'b0;
      // New events win over a simultaneous write-one-to-clear.
      error_flags <= (error_flags & ~clear_errors) | new_errors;
      if (tx_write_accepted)
        tx_written[window_index] <= 1'b1;
      if (reg_write && reg_addr == 8'h0a && !busy && reg_wdata <= 8'd64)
        tx_length <= reg_wdata[6:0];
      if (rx_write_accepted)
        rx_written <= rx_written_next;
      if (command_write && reg_wdata == RX_ACK && rx_valid) begin
        rx_valid <= 1'b0;
        rx_length <= '0;
        rx_written <= '0;
      end
      if (command_write && reg_wdata == CLEAR_DONE)
        done <= 1'b0;

      if ((abort_request && busy) || engine_failed) begin
        engine_abort <= 1'b1;
        busy <= 1'b0;
        done <= 1'b0;
        loopback_active <= 1'b0;
        tx_written <= '0;
        tx_length <= '0;
        rx_written <= '0;
        rx_length <= '0;
        rx_valid <= 1'b0;
      end else if (busy && loopback_active) begin
        rx_written[loopback_index] <= 1'b1;
        if ({1'b0, loopback_index} + 7'd1 == tx_length) begin
          busy <= 1'b0;
          done <= 1'b1;
          loopback_active <= 1'b0;
          rx_valid <= 1'b1;
          rx_length <= tx_length;
          tx_written <= '0;
          tx_length <= '0;
        end else begin
          loopback_index <= loopback_index + 1'b1;
        end
      end else if (busy && engine_done) begin
        busy <= 1'b0;
        done <= 1'b1;
        rx_valid <= engine_rx_length != 0;
        rx_length <= engine_rx_length;
        rx_written <= rx_written_next;
        tx_written <= '0;
        tx_length <= '0;
      end else if (start_accepted) begin
        busy <= 1'b1;
        done <= 1'b0;
        rx_written <= '0;
        rx_length <= '0;
        rx_valid <= 1'b0;
        loopback_index <= '0;
        loopback_active <= reg_wdata == LOOPBACK;
        engine_start <= reg_wdata == COMMIT;
      end
    end
  end

  always_comb begin
    reg_rdata = 8'h00;
    if (tx_window) begin
      if (tx_written[window_index]) reg_rdata = tx_memory[window_index];
    end else if (rx_window) begin
      if (rx_valid && {1'b0, window_index} < rx_length && rx_written[window_index])
        reg_rdata = rx_memory[window_index];
    end else begin
      case (reg_addr)
        8'h0a: reg_rdata = {1'b0, tx_length};
        8'h0b: reg_rdata = {1'b0, rx_length};
        8'h0d: reg_rdata = error_flags;
        8'h0e: reg_rdata = 8'd64;
        8'h0f: reg_rdata = {2'b0, mailbox_status};
        default: begin end
      endcase
    end
  end
endmodule
