#!/usr/bin/env python3
# N8-RT-890 Flasher – Firmware flashen und SPI-Speicher sichern (Radtel RT-890)
# Copyright 2026 Die N8schicht
#
# Protokoll nach DualTachyons RT-890-Flasher (Apache-2.0).
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
"""N8-RT-890 Flasher.

Ohne Argumente startet die Oberfläche. Kommandozeile:

  n8_flasher.py --list
  n8_flasher.py --check firmware.bin
  n8_flasher.py --port /dev/ttyUSB0 --backup spi_backup.bin
  n8_flasher.py --port COM3 --flash firmware.bin [--yes]
  n8_flasher.py --port /dev/cu.usbserial-1410 --flash latest --variant Standard
"""

import argparse
import hashlib
import json
import os
import struct
import sys
import threading
import time
import urllib.request

APP_NAME = "N8-RT-890 Flasher"
APP_VERSION = "0.2.2"
GITHUB_REPO = "dhartmann1979/N8-radtel-RT-890"
VARIANTS = ("APRS", "Standard")


def asset_name(variant):
    return "N8-RT-890-%s-PCB2.0.bin" % variant

FW_MAX = 0xEC00            # 59 KB application area, 0x08001400..0x08010000
FLASH_BASE = 0x08001400
FLASH_END = 0x08010000
CHUNK = 128
SPI_BLOCKS = 32768         # 4 MB SPI flash in 128 byte blocks
BAUD = 115200

N8_BLUE = "#5AC8FA"
N8_YELLOW = "#5AC8FA"
N8_NIGHT = "#0A0E16"
N8_PANEL = "#111827"
N8_TEXT = "#FFFFFF"
N8_MUTED = "#9FB3CC"
N8_RED = "#FF453A"
N8_GREEN = "#30D158"

BOOT_HINT = ("Bootloader: Funkgerät ausschalten, Seitentaste 1 und Seitentaste 2 "
             "gedrückt halten und einschalten. Die grüne LED leuchtet, das Display bleibt dunkel.")
BACKUP_HINT = ("SPI-Backup: Funkgerät ganz normal einschalten (nicht im Bootloader), "
               "Programmierkabel fest einstecken.")


class FlashError(Exception):
    pass


# ---------------------------------------------------------------- firmware checks

def resource_path(*parts):
    base = getattr(sys, "_MEIPASS", os.path.dirname(os.path.abspath(__file__)))
    return os.path.join(base, *parts)


def bundled_firmware(variant):
    """Firmware shipped with the app (PyInstaller) or built with `make release`."""
    for path in (resource_path("firmware", asset_name(variant)),
                 os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "dist", asset_name(variant))):
        if os.path.isfile(path):
            return os.path.normpath(path)
    return None


def check_firmware(data):
    """Returns (info dict). Raises FlashError if the image cannot be an RT-890 firmware."""
    if len(data) < 1024:
        raise FlashError("Datei ist zu klein für eine RT-890-Firmware (%d Byte)." % len(data))
    if len(data) > FW_MAX:
        raise FlashError("Datei ist zu groß: %d Byte, erlaubt sind höchstens %d Byte." % (len(data), FW_MAX))
    sp, reset = struct.unpack_from("<II", data, 0)
    if not (0x20000000 < sp <= 0x20004000):
        raise FlashError("Ungültiger Stack-Zeiger 0x%08X – das ist keine RT-890-Firmware "
                         "(oder eine verschlüsselte Hersteller-Datei)." % sp)
    if not (reset & 1) or not (FLASH_BASE <= (reset & ~1) < FLASH_END):
        raise FlashError("Ungültiger Startvektor 0x%08X – die Datei passt nicht zum RT-890." % reset)
    info = {"size": len(data), "sha256": hashlib.sha256(data).hexdigest(), "n8": False, "version": None,
            "variant": None}
    pos = 0
    while True:
        marker = data.find(b"N8-RT-890 V", pos)
        if marker < 0:
            break
        end = marker + 11
        while end < len(data) and data[end] in b"0123456789.":
            end += 1
        info["n8"] = True
        info["version"] = data[marker + 11:end].decode("ascii", "replace")
        if data[end:end + 1] == b" ":
            word = data[end + 1:end + 12].split(b"\0")[0].decode("ascii", "replace")
            if word in VARIANTS:
                info["variant"] = word
                break
        pos = end
    return info


def describe(info):
    if info["n8"]:
        kind = "N8-RT-890 V%s %s" % (info["version"], info["variant"] or "")
    else:
        kind = "fremde Firmware (nicht N8)"
    return "%s, %d Byte, SHA-256 %s…" % (kind, info["size"], info["sha256"][:16])


def ssl_context():
    import ssl
    ctx = ssl.create_default_context()
    try:
        import certifi  # macOS/Windows builds bring their own CA list
        ctx.load_verify_locations(certifi.where())
    except Exception:
        pass
    return ctx


def download_latest(variant="APRS", log=print):
    """Downloads the latest release asset and checks its SHA-256 if published."""
    api = "https://api.github.com/repos/%s/releases/latest" % GITHUB_REPO
    req = urllib.request.Request(api, headers={"Accept": "application/vnd.github+json", "User-Agent": APP_NAME})
    try:
        with urllib.request.urlopen(req, timeout=20, context=ssl_context()) as r:
            release = json.load(r)
    except Exception as e:
        raise FlashError("GitHub nicht erreichbar oder noch kein Release vorhanden: %s" % e)
    name = asset_name(variant)
    assets = {a["name"]: a["browser_download_url"] for a in release.get("assets", [])}
    if name not in assets:
        raise FlashError("Im Release %s fehlt die Datei %s." % (release.get("tag_name"), name))
    log("Lade %s aus Release %s …" % (name, release.get("tag_name")))

    def get(url):
        q = urllib.request.Request(url, headers={"User-Agent": APP_NAME})
        with urllib.request.urlopen(q, timeout=60, context=ssl_context()) as r:
            return r.read()

    data = get(assets[name])
    if name + ".sha256" in assets:
        want = get(assets[name + ".sha256"]).decode().split()[0].lower()
        have = hashlib.sha256(data).hexdigest()
        if want != have:
            raise FlashError("Prüfsumme stimmt nicht – Download beschädigt.")
        log("SHA-256 geprüft.")
    return data, release.get("tag_name", "?")


# ---------------------------------------------------------------- serial port

def list_ports():
    try:
        from serial.tools import list_ports as lp
    except ImportError:
        raise FlashError("Python-Modul 'pyserial' fehlt: pip install pyserial")
    ports = []
    for p in sorted(lp.comports(), key=lambda p: p.device):
        dev = p.device
        if sys.platform == "darwin" and dev.startswith("/dev/tty."):
            continue  # macOS: the /dev/cu.* twin is the one to use
        if sys.platform.startswith("linux") and getattr(p, "hwid", "") == "n/a":
            continue  # built-in UARTs (/dev/ttyS*) without hardware behind them
        ports.append((dev, p.description or ""))
    return ports


def port_permission(port):
    """(ok, message, fix_command) – only Linux/BSD restrict serial ports by group."""
    if os.name == "nt" or sys.platform == "darwin" or not os.path.exists(port):
        return True, "", None
    if os.access(port, os.R_OK | os.W_OK):
        return True, "Zugriff auf %s ist in Ordnung." % port, None
    import grp
    import pwd
    try:
        group = grp.getgrgid(os.stat(port).st_gid).gr_name
    except KeyError:
        group = "dialout"
    user = pwd.getpwuid(os.getuid()).pw_name
    if group in ("root", ""):
        group = "dialout"
    msg = ("Keine Berechtigung für %s. Der Benutzer '%s' muss in der Gruppe '%s' sein "
           "(danach einmal ab- und wieder anmelden)." % (port, user, group))
    return False, msg, ["usermod", "-aG", group, user]


def fix_permission(cmd, log=print):
    """Adds the user to the serial group via pkexec (graphical) or sudo."""
    import shutil
    import subprocess
    for helper in ("pkexec", "sudo"):
        if shutil.which(helper):
            log("Führe aus: %s %s" % (helper, " ".join(cmd)))
            r = subprocess.run([helper] + cmd)
            if r.returncode == 0:
                log("Erledigt. Bitte einmal ab- und wieder anmelden, dann gilt die neue Gruppe.")
                return True
            log("Abgebrochen oder fehlgeschlagen (Rückgabe %d)." % r.returncode)
            return False
    log("Weder pkexec noch sudo gefunden. Bitte als root ausführen: %s" % " ".join(cmd))
    return False


class RT890:
    def __init__(self, port, timeout=2.0):
        try:
            import serial
        except ImportError:
            raise FlashError("Python-Modul 'pyserial' fehlt: pip install pyserial")
        ok, msg, _ = port_permission(port)
        if not ok:
            raise FlashError(msg)
        try:
            self.s = serial.Serial(port, BAUD, bytesize=8, parity="N", stopbits=1, timeout=timeout,
                                   write_timeout=timeout)
        except Exception as e:
            raise FlashError("Anschluss %s lässt sich nicht öffnen: %s" % (port, e))
        time.sleep(0.05)
        self.s.reset_input_buffer()

    def close(self):
        try:
            self.s.close()
        except Exception:
            pass

    @staticmethod
    def _sum(buf):
        buf[-1] = sum(buf[:-1]) & 0xFF
        return bytes(buf)

    def _ack(self, timeout=None):
        if timeout is not None:
            old, self.s.timeout = self.s.timeout, timeout
        b = self.s.read(1)
        if timeout is not None:
            self.s.timeout = old
        return b == b"\x06"

    def mode(self):
        """'bootloader', 'normal' – raises on silence."""
        self.s.reset_input_buffer()
        self.s.write(self._sum(bytearray([0x52, 0, 0, 0])))
        first = self.s.read(1)
        if not first:
            raise FlashError("Das Funkgerät antwortet nicht. Kabel, Anschluss und Modus prüfen.")
        if first == b"\xFF":
            time.sleep(0.05)
            self.s.reset_input_buffer()
            return "bootloader"
        self.s.read(CHUNK + 3)
        return "normal"

    def erase(self):
        self.s.write(self._sum(bytearray([0x39, 0, 0, 0x55, 0])))
        return self._ack(timeout=10.0)

    def write(self, offset, chunk):
        buf = bytearray(CHUNK + 4)
        buf[0] = 0x57
        buf[1] = (offset >> 8) & 0xFF
        buf[2] = offset & 0xFF
        buf[3:3 + len(chunk)] = chunk
        self.s.write(self._sum(buf))
        return self._ack()

    def read_spi(self, block):
        self.s.write(self._sum(bytearray([0x52, (block >> 8) & 0xFF, block & 0xFF, 0])))
        data = self.s.read(CHUNK + 4)
        if len(data) != CHUNK + 4 or data[0] == 0xFF or (sum(data[:-1]) & 0xFF) != data[-1]:
            return None
        return data[3:3 + CHUNK]


def flash(port, data, progress=lambda done, total: None, log=print, cancel=lambda: False):
    info = check_firmware(data)
    log("Firmware: " + describe(info))
    radio = RT890(port)
    try:
        if radio.mode() != "bootloader":
            raise FlashError("Das Funkgerät ist nicht im Bootloader. " + BOOT_HINT)
        log("Bootloader erkannt, lösche Flash …")
        if not radio.erase():
            raise FlashError("Löschen fehlgeschlagen.")
        total = len(data)
        for off in range(0, total, CHUNK):
            if cancel():
                raise FlashError("Abgebrochen – das Funkgerät bleibt im Bootloader, einfach neu flashen.")
            last = off + CHUNK >= total
            if not radio.write(off, data[off:off + CHUNK]):
                if last and total == FW_MAX:
                    break  # full image: the radio may reboot before acknowledging
                raise FlashError("Schreiben bei 0x%04X fehlgeschlagen. Neu starten im Bootloader und wiederholen." % off)
            progress(min(off + CHUNK, total), total)
        log("Fertig. %s" % ("Das Funkgerät startet neu." if total == FW_MAX
                            else "Funkgerät aus- und wieder einschalten."))
    finally:
        radio.close()
    return info


def backup(port, path, progress=lambda done, total: None, log=print, cancel=lambda: False):
    radio = RT890(port)
    tmp = path + ".part"
    try:
        if radio.mode() != "normal":
            raise FlashError("Das Funkgerät ist im Bootloader. " + BACKUP_HINT)
        log("Sichere 4 MB SPI-Speicher nach %s …" % path)
        h = hashlib.sha256()
        with open(tmp, "wb") as f:
            for block in range(SPI_BLOCKS):
                if cancel():
                    raise FlashError("Backup abgebrochen.")
                data = None
                for _ in range(3):
                    data = radio.read_spi(block)
                    if data is not None:
                        break
                    radio.s.reset_input_buffer()
                if data is None:
                    raise FlashError("Lesefehler bei Block %d." % block)
                f.write(data)
                h.update(data)
                if block % 64 == 0 or block == SPI_BLOCKS - 1:
                    progress(block + 1, SPI_BLOCKS)
        os.replace(tmp, path)
        with open(path + ".sha256", "w") as f:
            f.write("%s  %s\n" % (h.hexdigest(), os.path.basename(path)))
        log("Backup fertig (SHA-256 %s…). Datei gut aufheben: sie enthält die Kalibrierung dieses Geräts." %
            h.hexdigest()[:16])
    finally:
        radio.close()
        if os.path.exists(tmp):
            os.remove(tmp)


# ---------------------------------------------------------------- GUI

def run_gui():
    import tkinter as tk
    from tkinter import filedialog, messagebox, ttk

    root = tk.Tk()
    root.title("%s %s" % (APP_NAME, APP_VERSION))
    root.configure(bg=N8_NIGHT)
    root.minsize(640, 560)
    try:
        icon = tk.PhotoImage(file=resource_path("assets", "n8-rt-890-256.png"))
        root.iconphoto(True, icon)
    except Exception:
        pass

    style = ttk.Style(root)
    try:
        style.theme_use("clam")
    except tk.TclError:
        pass
    style.configure("N8.Horizontal.TProgressbar", troughcolor=N8_PANEL, background=N8_BLUE,
                    bordercolor=N8_NIGHT, lightcolor=N8_BLUE, darkcolor=N8_BLUE)
    style.configure("TCombobox", fieldbackground=N8_PANEL, background=N8_PANEL, foreground=N8_TEXT)

    state = {"busy": False, "cancel": False, "data": None, "src": None}

    head = tk.Frame(root, bg=N8_PANEL, highlightthickness=0)
    head.pack(fill="x")
    tk.Label(head, text="N8-RT-890 Flasher", bg=N8_PANEL, fg=N8_TEXT, font=("Helvetica", 18, "bold"),
             padx=16, pady=10).pack(side="left")
    tk.Label(head, text="Die N8schicht", bg=N8_PANEL, fg=N8_BLUE, font=("Helvetica", 11, "bold"),
             padx=16).pack(side="right")

    body = tk.Frame(root, bg=N8_NIGHT, padx=16, pady=10)
    body.pack(fill="both", expand=True)

    def section(title):
        f = tk.Frame(body, bg=N8_PANEL, padx=12, pady=8, highlightthickness=1, highlightbackground=N8_BLUE)
        f.pack(fill="x", pady=6)
        tk.Label(f, text=title, bg=N8_PANEL, fg=N8_YELLOW, font=("Helvetica", 11, "bold")).pack(anchor="w")
        return f

    def button(parent, text, cmd, accent=False):
        return tk.Button(parent, text=text, command=cmd, bg=N8_BLUE if accent else N8_NIGHT,
                         fg=N8_NIGHT if accent else N8_TEXT,
                         activebackground=N8_YELLOW, activeforeground=N8_NIGHT, relief="flat", padx=12, pady=5,
                         highlightthickness=0, font=("Helvetica", 10, "bold"))

    # 1 – port
    s1 = section("1  Anschluss")
    row = tk.Frame(s1, bg=N8_PANEL)
    row.pack(fill="x", pady=4)
    port_var = tk.StringVar()
    port_box = ttk.Combobox(row, textvariable=port_var, width=44, state="readonly")
    port_box.pack(side="left")
    perm_label = tk.Label(s1, text="", bg=N8_PANEL, fg=N8_MUTED, wraplength=580, justify="left")
    perm_label.pack(anchor="w")
    fix_btn = button(s1, "Berechtigung korrigieren", lambda: do_fix())

    def refresh_ports():
        try:
            ports = list_ports()
        except FlashError as e:
            log(str(e))
            ports = []
        port_box["values"] = ["%s  –  %s" % p for p in ports]
        if ports and not port_var.get():
            port_box.current(0)
        check_perm()

    def current_port():
        return port_var.get().split("  –  ")[0].strip()

    def check_perm(*_):
        port = current_port()
        fix_btn.pack_forget()
        if not port:
            perm_label.config(text="Kein serieller Anschluss gefunden. Programmierkabel einstecken und "
                                   "„Neu suchen“ drücken.", fg=N8_MUTED)
            return
        ok, msg, cmd = port_permission(port)
        perm_label.config(text=msg or "Anschluss bereit.", fg=N8_GREEN if ok else N8_RED)
        if not ok:
            state["fix"] = cmd
            fix_btn.pack(anchor="w", pady=4)

    def do_fix():
        if fix_permission(state.get("fix"), log):
            messagebox.showinfo(APP_NAME, "Gruppe ergänzt. Bitte einmal ab- und wieder anmelden "
                                          "(oder den Rechner neu starten) und den Flasher neu öffnen.")
        check_perm()

    port_box.bind("<<ComboboxSelected>>", check_perm)
    button(row, "Neu suchen", refresh_ports).pack(side="left", padx=8)

    # 2 – firmware
    s2 = section("2  Firmware")
    var_var = tk.StringVar(value="Standard")
    vrow = tk.Frame(s2, bg=N8_PANEL)
    vrow.pack(fill="x", pady=(2, 4))
    tk.Label(vrow, text="Variante:", bg=N8_PANEL, fg=N8_MUTED).pack(side="left", padx=(0, 8))
    for value, text in (("APRS", "APRS (Empfang + Laufschrift)"), ("Standard", "Standard (ohne APRS)")):
        tk.Radiobutton(vrow, text=text, value=value, variable=var_var, command=lambda: choose_source(),
                       bg=N8_PANEL, fg=N8_TEXT, selectcolor=N8_NIGHT, activebackground=N8_PANEL,
                       activeforeground=N8_YELLOW, highlightthickness=0).pack(side="left", padx=(0, 14))
    src_var = tk.StringVar(value="bundled")
    fw_label = tk.Label(s2, text="", bg=N8_PANEL, fg=N8_TEXT, wraplength=580, justify="left")
    radios = tk.Frame(s2, bg=N8_PANEL)
    radios.pack(fill="x")
    for value, text in (("bundled", "Mitgelieferte Firmware"), ("latest", "Neueste von GitHub"),
                        ("file", "Datei wählen …")):
        tk.Radiobutton(radios, text=text, value=value, variable=src_var, command=lambda: choose_source(),
                       bg=N8_PANEL, fg=N8_TEXT, selectcolor=N8_NIGHT, activebackground=N8_PANEL,
                       activeforeground=N8_YELLOW, highlightthickness=0).pack(side="left", padx=(0, 14))
    fw_label.pack(anchor="w", pady=(6, 0))

    def set_firmware(data, src):
        try:
            info = check_firmware(data)
        except FlashError as e:
            state["data"] = None
            fw_label.config(text=str(e), fg=N8_RED)
            return
        state["data"], state["src"] = data, src
        fw_label.config(text="%s\n%s" % (src, describe(info)), fg=N8_TEXT if info["n8"] else N8_YELLOW)

    def choose_source():
        src = src_var.get()
        if src == "bundled":
            path = bundled_firmware(var_var.get())
            if not path:
                fw_label.config(text="Keine mitgelieferte Firmware gefunden.", fg=N8_RED)
                state["data"] = None
                return
            with open(path, "rb") as f:
                set_firmware(f.read(), "Mitgeliefert: " + os.path.basename(path))
        elif src == "file":
            path = filedialog.askopenfilename(title="Firmware wählen",
                                              filetypes=[("Firmware", "*.bin"), ("Alle Dateien", "*")])
            if path:
                with open(path, "rb") as f:
                    set_firmware(f.read(), path)
        else:
            fw_label.config(text="Lade von GitHub …", fg=N8_MUTED)

            def work():
                try:
                    data, tag = download_latest(var_var.get(), lambda m: root.after(0, log, m))
                    root.after(0, set_firmware, data, "GitHub-Release " + tag)
                except FlashError as e:
                    root.after(0, lambda: fw_label.config(text=str(e), fg=N8_RED))
            threading.Thread(target=work, daemon=True).start()

    # 3 – actions
    s3 = section("3  Aktion")
    tk.Label(s3, text=BACKUP_HINT, bg=N8_PANEL, fg=N8_MUTED, wraplength=580, justify="left").pack(anchor="w")
    tk.Label(s3, text=BOOT_HINT, bg=N8_PANEL, fg=N8_MUTED, wraplength=580, justify="left").pack(anchor="w", pady=(2, 6))
    actions = tk.Frame(s3, bg=N8_PANEL)
    actions.pack(fill="x")
    progress = ttk.Progressbar(s3, style="N8.Horizontal.TProgressbar", maximum=100)
    progress.pack(fill="x", pady=(8, 0))

    logbox = tk.Text(body, height=9, bg="#050D1A", fg=N8_TEXT, insertbackground=N8_TEXT, relief="flat",
                     font=("Courier", 9))
    logbox.pack(fill="both", expand=True, pady=(6, 0))

    def log(msg):
        logbox.insert("end", msg + "\n")
        logbox.see("end")

    def set_progress(done, total):
        root.after(0, lambda: progress.config(value=100.0 * done / total))

    def run(job, done_msg):
        if state["busy"]:
            state["cancel"] = True
            return
        state["busy"], state["cancel"] = True, False
        for b in (backup_btn, flash_btn):
            b.config(state="disabled")
        stop_btn.pack(side="right")

        def work():
            try:
                job()
                root.after(0, lambda: messagebox.showinfo(APP_NAME, done_msg))
            except FlashError as e:
                err = str(e)
                root.after(0, log, "Fehler: " + err)
                root.after(0, lambda: messagebox.showerror(APP_NAME, err))
            except Exception as e:  # unexpected – keep the window alive
                err = "%s: %s" % (type(e).__name__, e)
                root.after(0, log, "Fehler: " + err)
            finally:
                def reset():
                    state["busy"] = False
                    for b in (backup_btn, flash_btn):
                        b.config(state="normal")
                    stop_btn.pack_forget()
                    progress.config(value=0)
                root.after(0, reset)
        threading.Thread(target=work, daemon=True).start()

    def do_backup():
        port = current_port()
        if not port:
            return messagebox.showwarning(APP_NAME, "Bitte zuerst einen Anschluss wählen.")
        path = filedialog.asksaveasfilename(title="SPI-Backup speichern", defaultextension=".bin",
                                            initialfile="RT-890-SPI-Backup-%s.bin" % time.strftime("%Y%m%d"))
        if path:
            run(lambda: backup(port, path, set_progress, lambda m: root.after(0, log, m),
                               lambda: state["cancel"]), "SPI-Backup gespeichert.")

    def do_flash():
        port = current_port()
        if not port:
            return messagebox.showwarning(APP_NAME, "Bitte zuerst einen Anschluss wählen.")
        if not state["data"]:
            return messagebox.showwarning(APP_NAME, "Bitte zuerst eine gültige Firmware wählen.")
        info = check_firmware(state["data"])
        if not messagebox.askyesno(APP_NAME, "Hast du ein SPI-Backup deines Funkgeräts?\n\n"
                                             "Es enthält die Kalibrierung und lässt sich nicht neu erzeugen."):
            return
        if not messagebox.askyesno(APP_NAME, "Das N8-RT-890-Abbild ist für die Platine PCB 2.0 gebaut.\n"
                                             "Hat dein Gerät PCB 2.0?"):
            return
        if not info["n8"] and not messagebox.askyesno(APP_NAME, "Die Datei ist keine N8-RT-890-Firmware. "
                                                                "Trotzdem flashen?", icon="warning"):
            return
        data = state["data"]
        run(lambda: flash(port, data, set_progress, lambda m: root.after(0, log, m),
                          lambda: state["cancel"]), "Firmware geflasht.")

    backup_btn = button(actions, "SPI-Backup erstellen", do_backup)
    backup_btn.pack(side="left")
    flash_btn = button(actions, "Firmware flashen", do_flash, accent=True)
    flash_btn.pack(side="left", padx=10)
    stop_btn = button(actions, "Abbrechen", lambda: state.update(cancel=True))

    log("%s %s – Linux, Windows, macOS" % (APP_NAME, APP_VERSION))
    refresh_ports()
    choose_source()
    root.mainloop()


# ---------------------------------------------------------------- CLI

def cli(args):
    last = [-1]

    def bar(done, total):
        pct = 100 * done // total
        if pct == last[0]:
            return
        last[0] = pct
        n = int(40 * done / total)
        sys.stdout.write("\r[%s%s] %3d%%" % ("#" * n, "." * (40 - n), 100 * done // total))
        sys.stdout.flush()
        if done == total:
            sys.stdout.write("\n")

    if args.list:
        for dev, desc in list_ports():
            ok, msg, _ = port_permission(dev)
            print("%-28s %s%s" % (dev, desc, "" if ok else "   [keine Berechtigung]"))
        return 0
    if args.check:
        with open(args.check, "rb") as f:
            print(describe(check_firmware(f.read())))
        return 0
    if not args.port:
        print("Bitte --port angeben (--list zeigt die Anschlüsse).")
        return 2
    ok, msg, cmd = port_permission(args.port)
    if not ok:
        print(msg)
        if args.fix_permissions:
            fix_permission(cmd)
        else:
            print("Korrigieren mit: --fix-permissions   (oder: sudo %s)" % " ".join(cmd))
        return 3
    if args.backup:
        print(BACKUP_HINT)
        backup(args.port, args.backup, bar)
        return 0
    if args.flash:
        if args.flash == "latest":
            data, _ = download_latest(args.variant)
        elif args.flash == "bundled":
            path = bundled_firmware(args.variant)
            if not path:
                raise FlashError("Keine mitgelieferte Firmware für die Variante %s gefunden." % args.variant)
            with open(path, "rb") as f:
                data = f.read()
        else:
            with open(args.flash, "rb") as f:
                data = f.read()
        info = check_firmware(data)
        print("Firmware: " + describe(info))
        print(BOOT_HINT)
        if not args.yes:
            answer = input("SPI-Backup vorhanden, Gerät hat PCB 2.0, Bootloader aktiv? [ja/nein] ")
            if answer.strip().lower() not in ("j", "ja", "y", "yes"):
                print("Abgebrochen.")
                return 1
        flash(args.port, data, bar)
        return 0
    print("Nichts zu tun: --flash oder --backup angeben.")
    return 2


def main():
    if len(sys.argv) == 1:
        run_gui()
        return 0
    p = argparse.ArgumentParser(description="%s %s" % (APP_NAME, APP_VERSION))
    p.add_argument("--list", action="store_true", help="serielle Anschlüsse anzeigen")
    p.add_argument("--port", help="Anschluss, z. B. /dev/ttyUSB0, COM3, /dev/cu.usbserial-…")
    p.add_argument("--flash", metavar="DATEI|latest|bundled",
                   help="Firmware flashen (latest = neuestes GitHub-Release, bundled = mitgeliefert)")
    p.add_argument("--variant", choices=VARIANTS, default="Standard", help="Variante für latest/bundled")
    p.add_argument("--backup", metavar="DATEI", help="4 MB SPI-Speicher sichern")
    p.add_argument("--check", metavar="DATEI", help="Firmware-Datei prüfen")
    p.add_argument("--yes", action="store_true", help="ohne Rückfrage flashen")
    p.add_argument("--fix-permissions", action="store_true", help="Linux: Benutzer zur Gruppe des Anschlusses hinzufügen")
    p.add_argument("--gui", action="store_true", help="Oberfläche starten")
    args = p.parse_args()
    if args.gui:
        run_gui()
        return 0
    try:
        return cli(args)
    except FlashError as e:
        print("\nFehler: %s" % e)
        return 1
    except KeyboardInterrupt:
        print("\nAbgebrochen.")
        return 1


if __name__ == "__main__":
    sys.exit(main())
