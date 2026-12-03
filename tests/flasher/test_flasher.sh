#!/bin/sh
# End-to-end test of tools/flasher/n8_flasher.py against fake_radio.py
set -e
cd "$(dirname "$0")"
PY=${PYTHON:-python3}
FW=../../dist/N8-RT-890-APRS-PCB2.0.bin
T=$(mktemp -d)

$PY fake_radio.py bootloader "$T/flashed.bin" > "$T/port" & PID=$!
sleep 0.5
$PY ../../tools/flasher/n8_flasher.py --port "$(cat "$T/port")" --flash "$FW" --yes
sleep 0.3; kill $PID 2>/dev/null || true
cmp "$FW" "$T/flashed.bin" && echo "OK: geflashtes Abbild identisch"

$PY fake_radio.py normal > "$T/port" & PID=$!
sleep 0.5
$PY ../../tools/flasher/n8_flasher.py --port "$(cat "$T/port")" --backup "$T/spi.bin"
kill $PID 2>/dev/null || true
$PY -c "
import sys; sys.path.insert(0,'.')
from fake_radio import spi_block
d=open('$T/spi.bin','rb').read()
assert len(d)==4*1024*1024, len(d)
assert all(d[i*128:(i+1)*128]==spi_block(i) for i in range(32768))
print('OK: SPI-Backup 4 MB korrekt')"

# wrong mode must be refused
$PY fake_radio.py normal > "$T/port" & PID=$!
sleep 0.5
if $PY ../../tools/flasher/n8_flasher.py --port "$(cat "$T/port")" --flash "$FW" --yes; then echo "FEHLER: Normalmodus nicht erkannt"; exit 1; fi
kill $PID 2>/dev/null || true
echo "OK: Flashen im Normalmodus abgelehnt"
rm -rf "$T"
