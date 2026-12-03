# PyInstaller spec for the N8-RT-890 Flasher (Linux, Windows, macOS).
# Build: make release && pyinstaller tools/flasher/n8-flasher.spec
import os, sys
root = os.path.abspath(os.path.join(SPECPATH, "..", ".."))
datas = [(os.path.join(SPECPATH, "assets", "n8-rt-890-256.png"), "assets")]
for v in ("APRS", "Standard"):
    f = os.path.join(root, "dist", "N8-RT-890-%s-PCB2.0.bin" % v)
    if os.path.isfile(f):
        datas.append((f, "firmware"))
icon = os.path.join(root, "assets", "brand", "favicon.ico") if sys.platform == "win32" else None
if sys.platform == "darwin" and os.path.isfile(os.path.join(SPECPATH, "n8-rt-890.icns")):
    icon = os.path.join(SPECPATH, "n8-rt-890.icns")

a = Analysis([os.path.join(SPECPATH, "n8_flasher.py")], datas=datas,
             hiddenimports=["serial.tools.list_ports", "certifi"])
pyz = PYZ(a.pure)
exe = EXE(pyz, a.scripts, a.binaries, a.datas, name="N8-RT-890-Flasher", console=False, icon=icon)
if sys.platform == "darwin":
    app = BUNDLE(exe, name="N8-RT-890-Flasher.app", icon=icon, bundle_identifier="de.n8schicht.rt890flasher")
