# SPDX-FileCopyrightText: © 2024 Tiny Tapeout
# SPDX-License-Identifier: Apache-2.0
# Modified 2026-12-29: test the I2C host registers using external pin transactions.

import random
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, RisingEdge, ReadOnly, Timer


class I2CHost:
    """Independent pin-level controller. SDA High always means release."""

    address = 0x42

    def __init__(self, dut, frequency_khz=100):
        self.dut = dut
        self.half_ns = 500_000 // frequency_khz

    def scl(self, value):
        self.dut.ui_in.value = (int(self.dut.ui_in.value) & 0xFE) | value

    def sda(self, drive_low):
        self.dut.host_sda_low.value = int(drive_low)

    async def delay(self):
        await Timer(self.half_ns, unit="ns")

    async def start(self):
        self.scl(0)
        self.sda(False)
        await self.delay()
        self.scl(1)
        await self.delay()
        self.sda(True)
        await self.delay()
        self.scl(0)
        await self.delay()

    async def stop(self):
        self.scl(0)
        self.sda(True)
        await self.delay()
        self.scl(1)
        await self.delay()
        self.sda(False)
        await self.delay()

    async def write_byte(self, value):
        for bit in range(7, -1, -1):
            self.sda(not ((value >> bit) & 1))
            await self.delay()
            self.scl(1)
            await self.delay()
            self.scl(0)
        self.sda(False)
        await self.delay()
        self.scl(1)
        await self.delay()
        acknowledged = int(self.dut.uio_in.value) & 1 == 0
        self.scl(0)
        await self.delay()
        return acknowledged

    async def read_byte(self, acknowledge=False):
        value = 0
        self.sda(False)
        for _ in range(8):
            await self.delay()
            self.scl(1)
            await self.delay()
            value = (value << 1) | (int(self.dut.uio_in.value) & 1)
            self.scl(0)
        self.sda(acknowledge)
        await self.delay()
        self.scl(1)
        await self.delay()
        self.scl(0)
        self.sda(False)
        await self.delay()
        return value

    async def write(self, pointer, values):
        await self.start()
        assert await self.write_byte(self.address << 1), "write address NACK"
        assert await self.write_byte(pointer), "register pointer NACK"
        for value in values:
            assert await self.write_byte(value), "data NACK"
        await self.stop()

    async def read(self, pointer, count=1, repeated_start=True):
        await self.start()
        assert await self.write_byte(self.address << 1)
        assert await self.write_byte(pointer)
        if not repeated_start:
            await self.stop()
        await self.start()
        assert await self.write_byte((self.address << 1) | 1), "read address NACK"
        result = [await self.read_byte(i < count - 1) for i in range(count)]
        await self.stop()
        return result


async def check_open_drain(dut):
    while True:
        await RisingEdge(dut.clk)
        await ReadOnly()
        assert int(dut.uio_out.value) & 1 == 0, "SDA must never be driven High"


async def setup(dut, frequency_khz=100):
    dut.rst_n.value = 0
    dut.ena.value = 1
    dut.ui_in.value = 1  # SCL idle High; other inputs Low.
    dut.host_sda_low.value = 0
    dut.external_uio_value.value = 0
    dut.external_uio_oe.value = 0
    # Nominal 60 MHz; 1 fs resolution gives a 16.666666 ns period.
    cocotb.start_soon(Clock(dut.clk, 16_666_666, unit="fs").start())
    await ClockCycles(dut.clk, 10)
    dut.rst_n.value = 1
    await Timer(137, unit="ns")  # I2C edges do not align with the system clock.
    assert int(dut.uo_out.value) == 0
    assert int(dut.uio_oe.value) == 0
    cocotb.start_soon(check_open_drain(dut))
    return I2CHost(dut, frequency_khz)


@cocotb.test(timeout_time=50, timeout_unit="ms")
async def test_reset_and_register_access(dut):
    host = await setup(dut)
    assert await host.read(0x00, 10) == [0x50, 1, 0, 1, 0, 0, 0, 0, 0xFE, 0]
    for address in (0x00, 0x01, 0x03, 0x05, 0x08, 0x80):
        await host.write(address, [0xFF])
    assert await host.read(0x00, 4) == [0x50, 1, 0, 1]
    assert await host.read(0x80) == [0]
    await host.write(0x09, [0xA5])
    assert await host.read(0x09, repeated_start=False) == [0xA5]
    await host.start()
    assert not await host.write_byte(0x43 << 1), "other device address must NACK"
    assert not await host.write_byte(0x09), "unselected device must remain silent"
    await host.stop()
    assert await host.read(0x09) == [0xA5]


@cocotb.test(timeout_time=50, timeout_unit="ms")
async def test_fast_mode_gpio_and_bursts(dut):
    host = await setup(dut, 400)
    dut.ui_in.value = 0xA7  # seven GPIO inputs = 0xA6, SCL = 1
    await Timer(100, unit="ns")
    await host.write(0x04, [0x96, 0xFF, 0xA5, 0x55])
    assert await host.read(0x04, 4) == [0x96, 0xA6, 0xA4, 0x54]
    assert int(dut.uo_out.value) == 0, "GPIO must stay disabled after writes"
    assert int(dut.uio_oe.value) == 0
    await host.write(0x02, [0xFF])  # Only bit 0 is implemented.
    assert await host.read(0x02, 2) == [1, 3]
    assert int(dut.uo_out.value) == 0x96
    assert int(dut.uio_oe.value) == 0x54
    assert int(dut.uio_out.value) == 0xA4
    expected_pins = ((0xA4 & 0x54) | (0xFE & ~0x54)) & 0xFE
    assert await host.read(0x08) == [expected_pins]
    await host.write(0x02, [0])
    assert int(dut.uo_out.value) == 0
    assert int(dut.uio_oe.value) == 0
    # Pointer increments across the 8-bit boundary, including a final NACK.
    assert await host.read(0xFE, 4) == [0, 0, 0x50, 1]
    await host.start()
    assert await host.write_byte((host.address << 1) | 1)
    assert await host.read_byte() == 0  # pointer is now 0x02
    await host.stop()


@cocotb.test(timeout_time=50, timeout_unit="ms")
async def test_abort_reset_and_deselect(dut):
    host = await setup(dut)
    await host.write(0x09, [0x3C])
    await host.start()
    assert await host.write_byte(host.address << 1)
    assert await host.write_byte(0x09)
    for bit in (1, 0, 1):  # Abort an incomplete data byte.
        host.sda(not bit)
        await host.delay()
        host.scl(1)
        await host.delay()
        host.scl(0)
    await host.stop()
    assert await host.read(0x09) == [0x3C]

    # Reset while the target is actively driving the first zero bit of ID.
    await host.start()
    assert await host.write_byte(host.address << 1)
    assert await host.write_byte(0x00)
    await host.start()
    assert await host.write_byte((host.address << 1) | 1)
    assert int(dut.uio_oe.value) & 1
    dut.rst_n.value = 0
    await Timer(100, unit="ns")
    assert int(dut.uio_oe.value) == 0
    assert int(dut.uio_in.value) & 1
    dut.rst_n.value = 1
    await Timer(200, unit="ns")
    await host.stop()
    assert await host.read(0x09) == [0]
    assert await host.read(0x00) == [0x50]

    await host.write(0x04, [0xFF])
    await host.write(0x07, [0xFE])
    await host.write(0x02, [1])
    dut.ena.value = 0
    await Timer(100, unit="ns")
    assert int(dut.uo_out.value) == 0
    assert int(dut.uio_oe.value) == 0
    await host.start()
    assert not await host.write_byte(host.address << 1)
    await host.stop()
    dut.ena.value = 1
    await Timer(200, unit="ns")
    assert await host.read(0x02, 3) == [0, 1, 0]


@cocotb.test(timeout_time=50, timeout_unit="ms")
async def test_seeded_gpio_patterns(dut):
    host = await setup(dut, 400)
    rng = random.Random(0x6042)
    for _ in range(8):
        output = rng.randrange(256)
        bidir = rng.randrange(256) & 0xFE
        direction = rng.randrange(256) & 0xFE
        external = rng.randrange(256) & 0xFE
        inputs = rng.randrange(256) & 0xFE
        await host.write(0x02, [0])
        dut.external_uio_oe.value = 0
        await host.write(0x04, [output])
        await host.write(0x06, [bidir, direction])
        dut.external_uio_value.value = external
        dut.external_uio_oe.value = ~direction & 0xFE
        dut.ui_in.value = inputs | (int(dut.ui_in.value) & 1)
        await Timer(100, unit="ns")
        await host.write(0x02, [1])
        assert int(dut.uo_out.value) == output
        expected = (bidir & direction) | (external & ~direction & 0xFE)
        assert await host.read(0x05, 4) == [inputs, bidir, direction, expected]
