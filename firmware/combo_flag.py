#!/usr/bin/env python3
# /// script
# requires-python = ">=3.9"
# dependencies = ["bleak"]
# ///
"""
Switch the footswitch combos of custom firmware 151/152 (build.py --combo-switch) on or off over Bluetooth.
(On the pedal itself, 152: hold D while powering on until the greeting ends.)

    uv run combo_flag.py            # show the current setting (uv installs bleak; or: pip install bleak, python ...)
    python combo_flag.py off        # combos off: A, B, C, D each send their own press/release at once
    python combo_flag.py on         # combos on (stock): A+B = E, C+D = F, A+D 5 s = reset, B+C 2 s = Bluetooth

The setting is byte 0x5c60 of the pedal's settings (DEV memory): 0 = on, 1 = off. The pedal saves it about 5 s
after the write; keep it powered for that long. A factory reset sets it back to 0 (combos on).
The pedal takes one Bluetooth connection at a time: disconnect it from the phone/computer MIDI app first.

Sinco control protocol (see CubeSuite_analysis.md): 00 59 | cmd | len u24 | payload | ~sum(payload) & 0xff
  0x22 write: type u8 (4 = DEV), addr u32, n u24, data      0x23 read: type u8, addr u32, n u24
"""
import asyncio, re, struct, sys

from bleak import BleakClient, BleakScanner

NAME = 'FootCtrlPlus'
WRITE = '0000ae41-0000-1000-8000-00805f9b34fb'
NOTIFY = '0000ae42-0000-1000-8000-00805f9b34fb'
DEV, FLAG = 4, 0x5c60

async def connected_pedal():
    """macOS: a pedal paired with the Mac stays connected to it and stops advertising, so a scan can't find it.
    Ask CoreBluetooth for peripherals the system already has connected (bleak has no API for this)."""
    if sys.platform != 'darwin':
        return None
    from bleak.backends.corebluetooth.CentralManagerDelegate import CentralManagerDelegate
    from bleak.backends.device import BLEDevice
    from CoreBluetooth import CBUUID
    m = CentralManagerDelegate()
    await m.wait_until_ready()
    for svc in ('AE40', '1812', '03B80E5A-EDE8-4B33-A751-6CE34EC4C700'):   # Sinco, HID, BLE-MIDI
        for p in m.central_manager.retrieveConnectedPeripheralsWithServices_([CBUUID.UUIDWithString_(svc)]) or []:
            if (p.name() or '').startswith(NAME):
                return BLEDevice(p.identifier().UUIDString(), p.name(), (p, m))
    return None

def frame(cmd, payload):
    return bytes([0x00, 0x59, cmd]) + len(payload).to_bytes(3, 'little') + payload + bytes([~sum(payload) & 0xff])

async def main(arg):
    dev = await connected_pedal() or await BleakScanner.find_device_by_name(NAME, timeout=10)
    if not dev:
        print(f'{NAME} not found (is it on, and not connected to something else?)'); return 1
    replies = asyncio.Queue()
    async with BleakClient(dev) as c:
        await c.start_notify(NOTIFY, lambda _, data: replies.put_nowait(bytes(data)))
        # ae41 allows only write-without-response (a write request fails with 'Write Not Permitted')
        response = 'write-without-response' not in c.services.get_characteristic(WRITE).properties
        async def cmd(code, payload):
            await c.write_gatt_char(WRITE, frame(code, payload), response=response)
            return await asyncio.wait_for(replies.get(), 3)
        # firmware version: must be the combo-switch build, else byte 0x5c60 means nothing
        name = (await cmd(0x11, b''))[6:].split(b'\0')[0].decode(errors='replace')
        print('pedal:', name)
        if not re.search(r'_15[1-9]', name) and arg:
            print('not a combo-switch firmware (151 or later dev build): nothing written'); return 1
        if arg:
            await cmd(0x22, struct.pack('<BI', DEV, FLAG) + (1).to_bytes(3, 'little') + bytes([arg == 'off']))
        r = await cmd(0x23, struct.pack('<BI', DEV, FLAG) + (1).to_bytes(3, 'little'))
        v = r[14] if len(r) > 14 else None
        print('combos:', {0: 'on', None: '?'}.get(v, 'off'), f'(byte {FLAG:#x} = {v})')
        if arg:
            print('saved by the pedal in about 5 s: keep it powered')
    return 0

if __name__ == '__main__':
    a = sys.argv[1].lower() if len(sys.argv) > 1 else None
    if a not in (None, 'on', 'off'):
        print(__doc__); sys.exit(2)
    sys.exit(asyncio.run(main(a)))
