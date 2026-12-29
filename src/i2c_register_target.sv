/*
 * Copyright (c) 2026 KaiiTaso
 * SPDX-License-Identifier: Apache-2.0
 * Modified 2026-12-29: use SystemVerilog types, enum states, and always_ff.
 * Modified 2026-12-29: identify the host I2C pins in the port names.
 */
`default_nettype none

// 7-bit I2C target, one-byte register pointer, sequential reads/writes.
// All logic runs from clk; neither SCL nor SDA is used as a clock.
module i2c_register_target #(
    parameter logic [6:0] I2C_ADDRESS = 7'h42
) (
    input logic clk,
    input logic rst_n,
    input logic host_i2c_scl,
    input logic host_i2c_sda,
    output logic host_i2c_sda_drive_low,
    output logic [7:0] reg_addr,
    output logic [7:0] reg_wdata,
    output logic reg_write,
    input logic [7:0] reg_rdata
);
  (* async_reg = "true" *) logic [1:0] scl_sync;
  (* async_reg = "true" *) logic [1:0] sda_sync;
  logic scl_previous;
  logic sda_previous;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      scl_sync <= 2'b11;
      sda_sync <= 2'b11;
      scl_previous <= 1'b1;
      sda_previous <= 1'b1;
    end else begin
      scl_sync <= {scl_sync[0], host_i2c_scl};
      sda_sync <= {sda_sync[0], host_i2c_sda};
      scl_previous <= scl_sync[1];
      sda_previous <= sda_sync[1];
    end
  end

  logic scl_rise;
  logic scl_fall;
  logic start_seen;
  logic stop_seen;
  assign scl_rise = scl_sync[1] & ~scl_previous;
  assign scl_fall = ~scl_sync[1] & scl_previous;
  assign start_seen = scl_sync[1] & sda_previous & ~sda_sync[1];
  assign stop_seen = scl_sync[1] & ~sda_previous & sda_sync[1];

  typedef enum logic [3:0] {
    IDLE, ADDRESS, POINTER, WRITE_DATA, ACK_BYTE,
    READ_DATA, READ_RELEASE, READ_ACK, READ_NEXT
  } state_t;
  state_t state;
  state_t after_ack;
  logic ack_low;
  logic ack_started;
  logic [2:0] bit_index;
  logic [7:0] rx_shift;
  logic [7:0] tx_byte;
  logic [7:0] pointer;
  logic [7:0] write_addr;
  logic [7:0] received_byte;
  assign received_byte = {rx_shift[6:0], sda_sync[1]};

  // Hold the just-received write address for the one-cycle write pulse.
  assign reg_addr = reg_write ? write_addr : pointer;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state <= IDLE;
      after_ack <= IDLE;
      ack_low <= 1'b0;
      ack_started <= 1'b0;
      bit_index <= 3'd7;
      rx_shift <= 8'h00;
      tx_byte <= 8'h00;
      pointer <= 8'h00;
      write_addr <= 8'h00;
      reg_wdata <= 8'h00;
      reg_write <= 1'b0;
      host_i2c_sda_drive_low <= 1'b0;
    end else begin
      reg_write <= 1'b0;
      if (start_seen) begin
        state <= ADDRESS;
        bit_index <= 3'd7;
        rx_shift <= 8'h00;
        ack_started <= 1'b0;
        host_i2c_sda_drive_low <= 1'b0;
      end else if (stop_seen) begin
        state <= IDLE;
        host_i2c_sda_drive_low <= 1'b0;
      end else begin
        case (state)
          ADDRESS, POINTER, WRITE_DATA: begin
            if (scl_rise) begin
              rx_shift <= received_byte;
              if (bit_index != 0) begin
                bit_index <= bit_index - 1'b1;
              end else begin
                state <= ACK_BYTE;
                ack_started <= 1'b0;
                ack_low <= 1'b1;
                if (state == ADDRESS) begin
                  if (received_byte[7:1] == I2C_ADDRESS) begin
                    if (received_byte[0])
                      after_ack <= READ_DATA;
                    else
                      after_ack <= POINTER;
                  end else begin
                    ack_low <= 1'b0;
                    after_ack <= IDLE;
                  end
                end else if (state == POINTER) begin
                  pointer <= received_byte;
                  after_ack <= WRITE_DATA;
                end else begin
                  // A complete data byte commits here, before its ACK.
                  // An incomplete byte never changes a register.
                  write_addr <= pointer;
                  reg_wdata <= received_byte;
                  reg_write <= 1'b1;
                  pointer <= pointer + 1'b1;
                  after_ack <= WRITE_DATA;
                end
              end
            end
          end
          ACK_BYTE: begin
            if (scl_fall) begin
              if (!ack_started) begin
                host_i2c_sda_drive_low <= ack_low;
                ack_started <= 1'b1;
              end else begin
                state <= after_ack;
                bit_index <= 3'd7;
                host_i2c_sda_drive_low <= 1'b0;
                if (after_ack == READ_DATA) begin
                  tx_byte <= reg_rdata;
                  host_i2c_sda_drive_low <= ~reg_rdata[7];
                end
              end
            end
          end
          READ_DATA: begin
            if (scl_rise) begin
              if (bit_index == 0)
                state <= READ_RELEASE;
              else
                bit_index <= bit_index - 1'b1;
            end
            if (scl_fall)
              host_i2c_sda_drive_low <= ~tx_byte[bit_index];
          end
          READ_RELEASE: begin
            if (scl_fall) begin
              host_i2c_sda_drive_low <= 1'b0;
              state <= READ_ACK;
            end
          end
          READ_ACK: begin
            if (scl_rise) begin
              pointer <= pointer + 1'b1;
              // NACK terminates transmission until the next START.
              if (sda_sync[1])
                state <= IDLE;
              else
                state <= READ_NEXT;
            end
          end
          READ_NEXT: begin
            if (scl_fall) begin
              tx_byte <= reg_rdata;
              bit_index <= 3'd7;
              host_i2c_sda_drive_low <= ~reg_rdata[7];
              state <= READ_DATA;
            end
          end
          default: begin
            state <= IDLE;
            host_i2c_sda_drive_low <= 1'b0;
          end
        endcase
      end
    end
  end
endmodule
