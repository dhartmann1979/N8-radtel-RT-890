#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Die N8schicht
#
# Installiert den N8 RT-890 CPS für den aktuellen Nutzer (~/.local) oder systemweit (sudo: /opt) und prüft dabei die
# Berechtigungen: Ausführungsrechte der App, Lesbarkeit der Dateien und den Zugriff auf das Programmierkabel (Gruppe
# dialout bzw. uucp für /dev/ttyUSB*). Fehlendes wird korrigiert, soweit es ohne Rückfrage geht.
#
#   ./install.sh             für dich (~/.local/share/n8-rt890-cps)
#   sudo ./install.sh        für alle (/opt/n8-rt890-cps)
#   ./install.sh --uninstall entfernen
set -eu

here=$(cd "$(dirname "$0")" && pwd)
if [ "$(id -u)" = 0 ]; then
	dest=/opt/n8-rt890-cps; apps=/usr/share/applications; bin=/usr/local/bin; user=${SUDO_USER:-}
else
	dest="$HOME/.local/share/n8-rt890-cps"; apps="$HOME/.local/share/applications"; bin="$HOME/.local/bin"; user=$(id -un)
fi

if [ "${1:-}" = "--uninstall" ]; then
	rm -rf "$dest" "$apps/n8-rt890-cps.desktop" "$bin/n8-rt890-cps"
	echo "N8 RT-890 CPS entfernt. Die Datenbank bleibt unter ~/.local/share/de.n8schicht.n8_rt890_cps."
	exit 0
fi

[ -x "$here/n8_rt890_cps" ] || chmod +x "$here/n8_rt890_cps" 2>/dev/null || true
[ -f "$here/n8_rt890_cps" ] || { echo "n8_rt890_cps nicht gefunden: install.sh im entpackten Ordner aufrufen." >&2; exit 1; }

echo "Installiere nach $dest"
rm -rf "$dest"
mkdir -p "$dest" "$apps" "$bin"
cp -r "$here"/. "$dest"/

# Berechtigungen prüfen und korrigieren: Verzeichnisse 755, Dateien 644, die App und Bibliotheken ausführbar
find "$dest" -type d -exec chmod 755 {} +
find "$dest" -type f -exec chmod 644 {} +
chmod 755 "$dest/n8_rt890_cps" "$dest/install.sh"
find "$dest/lib" -type f -name '*.so*' -exec chmod 755 {} + 2>/dev/null || true
[ "$(id -u)" = 0 ] && chown -R root:root "$dest"

ln -sf "$dest/n8_rt890_cps" "$bin/n8-rt890-cps"
sed "s#@DEST@#$dest#g" "$here/n8-rt890-cps.desktop" > "$apps/n8-rt890-cps.desktop"
chmod 644 "$apps/n8-rt890-cps.desktop"
command -v update-desktop-database > /dev/null 2>&1 && update-desktop-database "$apps" 2>/dev/null || true

# Zugriff auf das Programmierkabel: /dev/ttyUSB* gehört der Gruppe dialout (Debian, Ubuntu, Fedora) oder uucp (Arch)
group=""
for g in dialout uucp; do
	if getent group "$g" > /dev/null 2>&1; then group=$g; break; fi
done
if [ -n "$group" ] && [ -n "$user" ]; then
	if id -nG "$user" | tr ' ' '\n' | grep -qx "$group"; then
		echo "Kabelzugriff: $user ist in der Gruppe $group."
	elif [ "$(id -u)" = 0 ]; then
		usermod -aG "$group" "$user" && echo "Kabelzugriff: $user zur Gruppe $group hinzugefügt (ab der nächsten Anmeldung)."
	else
		echo "Kabelzugriff fehlt: bitte einmal 'sudo usermod -aG $group $user' ausführen und neu anmelden."
	fi
fi
echo "Fertig. Start über das Menü oder mit: n8-rt890-cps"
