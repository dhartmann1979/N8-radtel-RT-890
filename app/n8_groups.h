/* Generiert: Menügruppen des N8-Kachelmenüs (Reihenfolge = Kachel 1..9, 0). */
#define N8_GROUP_COUNT 10
static const N8_Group_t N8Groups[N8_GROUP_COUNT] = {
	{ MENU_FREQ_STEP, "Kanal", N8_ICON_KANAL },
	{ MENU_CTCSS_DCS, "CTCSS/DCS", N8_ICON_CODES },
	{ MENU_SQ_LEVEL, "Rauschsperre", N8_ICON_SQUELCH },
	{ MENU_TX_PRIORITY, "Senden", N8_ICON_SENDEN },
	{ MENU_SCAN_DIR, "Suchlauf", N8_ICON_SUCHLAUF },
	{ MENU_DUAL_DISPLAY, "Anzeige", N8_ICON_ANZEIGE },
	{ MENU_KEY_BEEP, "Ton", N8_ICON_TON },
	{ MENU_LOCK_TIMER, "Tasten", N8_ICON_TASTEN },
	{ MENU_DTMF_DELAY, "DTMF & ID", N8_ICON_DTMF },
#ifdef ENABLE_APRS
	{ MENU_RADIO_MODE, "System+APRS", N8_ICON_SYSTEM },
#else
	{ MENU_RADIO_MODE, "System", N8_ICON_SYSTEM },
#endif
};
