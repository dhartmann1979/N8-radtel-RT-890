#!/usr/bin/env python3
"""Simulated RT-890 on a pseudo terminal for testing the N8 flasher.

  fake_radio.py bootloader OUT.bin   -> prints the pty path, stores the flashed image in OUT.bin
  fake_radio.py normal                -> answers SPI reads with a deterministic 4 MB pattern
"""
import os
import pty
import sys
import tty


def spi_block(i):
    return bytes(((i * 7 + k) ^ (i >> 8)) & 0xFF for k in range(128))


def main():
    mode = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else None
    master, slave = pty.openpty()
    tty.setraw(slave)
    print(os.ttyname(slave), flush=True)
    image = bytearray(0xEC00)
    erased = False
    buf = b""
    while True:
        try:
            chunk = os.read(master, 4096)
        except OSError:
            break
        if not chunk:
            break
        buf += chunk
        while buf:
            cmd = buf[0]
            need = {0x52: 4, 0x39: 5, 0x57: 132}.get(cmd)
            if need is None:
                buf = buf[1:]
                continue
            if len(buf) < need:
                break
            pkt, buf = buf[:need], buf[need:]
            if (sum(pkt[:-1]) & 0xFF) != pkt[-1]:
                continue  # bad checksum: no answer
            if cmd == 0x52:
                if mode == "bootloader":
                    os.write(master, b"\xFF")
                else:
                    blk = (pkt[1] << 8) | pkt[2]
                    body = bytes([0x52, pkt[1], pkt[2]]) + spi_block(blk)
                    os.write(master, body + bytes([sum(body) & 0xFF]))
            elif cmd == 0x39 and mode == "bootloader":
                erased = True
                os.write(master, b"\x06")
            elif cmd == 0x57 and mode == "bootloader" and erased:
                off = (pkt[1] << 8) | pkt[2]
                image[off:off + 128] = pkt[3:131]
                if off + 128 >= len(image):
                    with open(out, "wb") as f:
                        f.write(image)
                os.write(master, b"\x06")


if __name__ == "__main__":
    main()
