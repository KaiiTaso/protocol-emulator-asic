# SPDX-License-Identifier: Apache-2.0
"""Exercise the real mailbox ports with a mock execution engine, without force."""
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, RisingEdge, Timer


async def tick(dut, **signals):
    await FallingEdge(dut.clk)
    for name in ('reg_write', 'engine_rx_write', 'engine_done', 'engine_error_flags'):
        getattr(dut, name).value = 0
    for name, value in signals.items():
        getattr(dut, name).value = value
    await RisingEdge(dut.clk)
    await Timer(1, unit='ps')


async def write(dut, address, data):
    await tick(dut, reg_write=1, reg_addr=address, reg_wdata=data)
    await tick(dut)


async def read(dut, address):
    await FallingEdge(dut.clk)
    dut.reg_write.value = 0
    dut.engine_rx_write.value = 0
    dut.engine_done.value = 0
    dut.engine_error_flags.value = 0
    dut.reg_addr.value = address
    await Timer(1, unit='ns')
    return int(dut.reg_rdata.value)


async def setup(dut):
    for name in ('clk', 'rst_n', 'reg_addr', 'reg_wdata', 'reg_write',
                 'engine_tx_address', 'engine_rx_write', 'engine_rx_address',
                 'engine_rx_data', 'engine_done', 'engine_rx_length', 'engine_error_flags'):
        getattr(dut, name).value = 0
    cocotb.start_soon(Clock(dut.clk, 16_666_666, unit='fs').start())
    await tick(dut)
    dut.rst_n.value = 1
    await tick(dut)
    assert await read(dut, 0x0F) == 8  # TX_READY


async def prepare(dut, data):
    for i, value in enumerate(data):
        await write(dut, 0x40 + i, value)
    await write(dut, 0x0A, len(data))


@cocotb.test()
async def test_engine_packet_and_ack(dut):
    await setup(dut)
    data = [(i * 53 + 7) & 255 for i in range(64)]
    await prepare(dut, data)
    await tick(dut, reg_write=1, reg_addr=0x0C, reg_wdata=1)
    assert int(dut.engine_start.value) == 1
    assert int(dut.busy.value) == 1
    for i, expected in enumerate(data):
        await tick(dut, engine_tx_address=i)
        assert int(dut.engine_tx_data.value) == expected
    assert await read(dut, 0x80) == 0  # RX is hidden until publication.
    for i, value in enumerate(data[:-1]):
        await tick(dut, engine_rx_write=1, engine_rx_address=i, engine_rx_data=value ^ 255)
    # Complete and write the last byte on the same edge.
    await tick(dut, engine_rx_write=1, engine_rx_address=63,
               engine_rx_data=data[-1] ^ 255, engine_done=1, engine_rx_length=64)
    assert int(dut.busy.value) == 0
    assert await read(dut, 0x0F) == 0x1A
    assert await read(dut, 0x0B) == 64
    for i, value in enumerate(data):
        assert await read(dut, 0x80+i) == value ^ 255
    await write(dut, 0x0C, 2)
    assert await read(dut, 0x0F) == 0x0A  # RX_ACK does not clear DONE.
    assert await read(dut, 0x80) == 0
    await write(dut, 0x0C, 8)
    assert await read(dut, 0x0F) == 8


@cocotb.test()
async def test_errors_ownership_and_set_wins(dut):
    await setup(dut)
    await write(dut, 0x0A, 65)
    assert await read(dut, 0x0D) == 1
    assert await read(dut, 0x0A) == 0
    await write(dut, 0x0D, 1)
    await write(dut, 0x0A, 2)
    await write(dut, 0x40, 0xA5)
    await write(dut, 0x0C, 1)
    assert await read(dut, 0x0D) == 2
    assert int(dut.busy.value) == 0
    await write(dut, 0x0D, 2)
    await write(dut, 0x41, 0x5A)
    await write(dut, 0x0C, 1)
    await write(dut, 0x40, 0)
    await write(dut, 0x0A, 1)
    assert await read(dut, 0x0D) == 8
    assert await read(dut, 0x40) == 0xA5
    assert await read(dut, 0x0A) == 2
    await tick(dut, engine_done=1, engine_rx_length=0)
    assert await read(dut, 0x0F) == 0x0E  # DONE and prior host ERROR coexist.
    await write(dut, 0x0D, 8)
    await tick(dut, reg_write=1, reg_addr=0x0D, reg_wdata=0x20, engine_error_flags=0x20)
    assert await read(dut, 0x0D) == 0x20  # New event wins over W1C.
    await write(dut, 0x0D, 0x20)
    await write(dut, 0x0C, 3)  # Combined commands are rejected.
    assert await read(dut, 0x0D) == 0x10


@cocotb.test()
async def test_bad_rx_and_overrun_preserve_data(dut):
    await setup(dut)
    await prepare(dut, [0x33])
    await write(dut, 0x0C, 1)
    await tick(dut, engine_done=1, engine_rx_length=65)
    assert await read(dut, 0x0D) == 1
    assert int(dut.busy.value) == 0
    await write(dut, 0x0D, 0xFF)
    await prepare(dut, [0x44])
    await write(dut, 0x0C, 1)
    await tick(dut, engine_done=1, engine_rx_length=1)  # RX byte missing.
    assert await read(dut, 0x0D) == 0x40
    await write(dut, 0x0D, 0xFF)
    await prepare(dut, [0x55])
    await write(dut, 0x0C, 1)
    await tick(dut, engine_rx_write=1, engine_rx_address=0, engine_rx_data=0xC7,
               engine_done=1, engine_rx_length=1)
    assert await read(dut, 0x80) == 0xC7
    await tick(dut, engine_rx_write=1, engine_rx_address=0, engine_rx_data=0xAA)
    assert await read(dut, 0x0D) == 4
    assert await read(dut, 0x80) == 0xC7


@cocotb.test()
async def test_abort_reset_and_loopback_lengths(dut):
    await setup(dut)
    for count in (1, 63, 64):
        data = [(i + count) & 255 for i in range(count)]
        await prepare(dut, data)
        await write(dut, 0x0C, 0x10)
        for _ in range(count + 2):
            await tick(dut)
        assert await read(dut, 0x0F) == 0x1A
        assert await read(dut, 0x0B) == count
        for i, value in enumerate(data):
            assert await read(dut, 0x80+i) == value
        await write(dut, 0x0C, 2)
    await prepare(dut, [0x66, 0x77])
    await write(dut, 0x0C, 1)
    await tick(dut, reg_write=1, reg_addr=0x0C, reg_wdata=4)
    assert int(dut.engine_abort.value) == 1
    assert await read(dut, 0x0D) == 0x80
    assert int(dut.busy.value) == 0
    dut.rst_n.value = 0
    await tick(dut)
    dut.rst_n.value = 1
    await tick(dut)
    assert await read(dut, 0x0F) == 8
    assert await read(dut, 0x0D) == 0
    for i in range(64):
        assert await read(dut, 0x40+i) == 0
        assert await read(dut, 0x80+i) == 0
