/* N8-RT-890 – APRS-Anzeige (Ticker, Stationsliste, Startbild)
 * Copyright 2026 Die N8schicht
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 *     Unless required by applicable law or agreed to in writing, software
 *     distributed under the License is distributed on an "AS IS" BASIS,
 *     WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 *     See the License for the specific language governing permissions and
 *     limitations under the License.
 */

#include <string.h>
#include "app/aprs.h"
#ifdef ENABLE_FM_RADIO
	#include "app/fm.h"
#endif
#include "app/radio.h"
#include "driver/battery.h"
#include "driver/key.h"
#include "driver/serial-flash.h"
#include "driver/st7735s.h"
#include "helper/helper.h"
#include "helper/inputbox.h"
#include "misc.h"
#include "radio/scheduler.h"
#include "radio/settings.h"
#include "ui/aprs.h"
#include "ui/gfx.h"
#include "ui/helper.h"
#include "ui/main.h"

#ifdef ENABLE_APRS

#define TICKER_MAX	240
#define TICKER_X0	2
#define TICKER_W	156
#define TICKER_STEP	4	// pixels per frame
#define TICKER_FRAME	80	// ms per frame -> 50 px/s

static char Ticker[TICKER_MAX];
static uint8_t TickerAttr[TICKER_MAX];	// 0 text, 1 callsign, 2 separator
static uint16_t TickerLen;
static uint16_t TickerOffset;
static uint32_t TickerTime;
static uint32_t InfoTime;
bool gAprsPanelDirty;
static uint8_t ListSel;
static uint8_t ListTop;
static bool bListDetail;

static uint8_t PanelBase(void)
{
	return gSettings.CurrentVfo ? 42 : 1;	// the area of the other VFO
}

bool UI_AprsPanelWanted(uint8_t Vfo)
{
	return gAprsActive && gScreenMode == SCREEN_MAIN && Vfo != gSettings.CurrentVfo;
}

// Small 5x8 font only knows '-'..'[' (digits, capitals): fold the rest.
static void DrawSmall(uint8_t X, uint8_t Y, const char *s, uint16_t Fg, uint16_t Bg)
{
	gColorForeground = Fg;
	gColorBackground = Bg;
	for (; *s; s++, X += 6) {
		char c = *s;

		if (c >= 'a' && c <= 'z') {
			c -= 32;
		}
		UI_DrawSmallCharacter(X, Y, c);
	}
	gColorForeground = COLOR_FOREGROUND;
	gColorBackground = COLOR_BACKGROUND;
}

static void DrawBig(uint8_t X, uint8_t Y, const char *s, uint16_t Fg, uint16_t Bg)
{
	gColorForeground = Fg;
	gColorBackground = Bg;
	UI_DrawString(X, Y, s, APRS_StrLen(s));
	gColorForeground = COLOR_FOREGROUND;
	gColorBackground = COLOR_BACKGROUND;
}

static char *Put(char *p, const char *s)
{
	while (*s) {
		*p++ = *s++;
	}
	*p = 0;
	return p;
}

static char *PutU(char *p, uint32_t v)
{
	char Tmp[10];
	uint8_t n = 0;

	do {
		Tmp[n++] = (char)('0' + v % 10);
		v /= 10;
	} while (v);
	while (n) {
		*p++ = Tmp[--n];
	}
	*p = 0;
	return p;
}

// "12S" / "5M" / "2H" (age of the last packet)
static char *PutAge(char *p, uint32_t Ms)
{
	uint32_t s = Ms / 1000;

	if (s < 60) {
		p = PutU(p, s);
		*p++ = 's';
	} else if (s < 3600) {
		p = PutU(p, s / 60);
		*p++ = 'm';
	} else {
		p = PutU(p, s / 3600);
		*p++ = 'h';
	}
	*p = 0;
	return p;
}

// ---------------------------------------------------------------- ticker

static void BuildTicker(void)
{
	char Line[APRS_CALL_LEN + APRS_COMMENT_LEN + 32];
	uint16_t n = 0;
	uint8_t i;

	if (gAprsStationCount == 0) {
		char *p = Put(Line, "N8-RT-890 APRS  warte auf Pakete ");
		const uint32_t f = gVfoInfo[gSettings.CurrentVfo].Frequency;

		p = PutU(p, f / 100000);
		*p++ = '.';
		p = PutU(p, 1000 + f % 100000 / 100);	// 3 digits with leading zeros
		p[-4] = p[-3];
		p[-3] = p[-2];
		p[-2] = p[-1];
		Put(p - 1, " MHz");
		n = (uint16_t)APRS_StrLen(Line);
		memcpy(Ticker, Line, n);
		memset(TickerAttr, 0, n);
	}
	for (i = 0; i < gAprsStationCount && i < 4; i++) {
		const APRS_Station_t *pSt = &gAprsStations[i];
		const uint16_t CallLen = (uint16_t)APRS_StrLen(pSt->Call);
		uint16_t Len;

		APRS_FormatStation(Line, pSt, true);
		Len = (uint16_t)APRS_StrLen(Line);
		if (n + Len + 7 > TICKER_MAX) {
			break;
		}
		memcpy(&Ticker[n], Line, Len);
		memset(&TickerAttr[n], 0, Len);
		memset(&TickerAttr[n], 1, CallLen);
		n += Len;
		memcpy(&Ticker[n], "  +++  ", 7);
		memset(&TickerAttr[n], 2, 7);
		n += 7;
	}
	if (gAprsStationCount == 0) {
		memcpy(&Ticker[n], "  +++  ", 7);
		memset(&TickerAttr[n], 2, 7);
		n += 7;
	}
	TickerLen = n;
	if (TickerOffset >= TickerLen * 8) {
		TickerOffset = 0;
	}
}

// Draws the 156 x 16 pixel window of the ticker at pixel offset TickerOffset.
static void DrawTicker(uint8_t Y)
{
	uint8_t Glyph[16];
	uint16_t Cached = 0xFFFF;
	const uint16_t Width = TickerLen * 8;
	uint16_t Pos = TickerOffset;

	if (!Width) {
		return;
	}
	ST7735S_SetAddrWindow(TICKER_X0, Y - 16, TICKER_X0 + TICKER_W - 1, Y - 1);
	for (uint8_t x = 0; x < TICKER_W; x++, Pos++) {
		uint16_t Fg;
		uint16_t ci;
		uint8_t Mask;

		if (Pos >= Width) {
			Pos = 0;
		}
		ci = Pos >> 3;
		if (ci != Cached) {
			char c = Ticker[ci];

			if (c < ' ' || c > '~') {
				c = ' ';
			}
			Cached = ci;
			SFLASH_Read(Glyph, 0x0031A000 + ((c - ' ') * 20), 16);
		}
		Fg = TickerAttr[ci] == 1 ? N8_BLUE : TickerAttr[ci] == 2 ? COLOR_GREY : COLOR_FOREGROUND;
		Mask = 0x80 >> (Pos & 7);
		for (uint8_t j = 0; j < 16; j++) {
			ST7735S_SendU16((Glyph[15 - j] & Mask) ? Fg : COLOR_BACKGROUND);
		}
		if ((x & 31) == 31) {
			APRS_Poll();	// keep the FSK FIFO drained while drawing
		}
	}
}

static void DrawInfoLine(uint8_t B)
{
	char Line[28];
	char *p;

	DISPLAY_Fill(1, 158, B, B + 9, COLOR_BACKGROUND);
	p = Put(Line, "QTH ");
	if (APRS_HaveQth()) {
		memcpy(p, gExtendedSettings.AprsLocator, 6);
		p[6] = 0;
	} else {
		Put(p, "-");
	}
	DrawSmall(4, B + 1, Line, COLOR_GREY, COLOR_BACKGROUND);
	if (gAprsStationCount) {
		p = Put(Line, "VOR ");
		PutAge(p, APRS_Now() - gAprsStations[0].HeardMs);
		DrawSmall(156 - APRS_StrLen(Line) * 6, B + 1, Line, COLOR_GREY, COLOR_BACKGROUND);
	}
}

void UI_AprsDrawPanel(void)
{
	const uint8_t B = PanelBase();
	char Line[28];
	char *p;

	// title bar
	DISPLAY_Fill(1, 158, B + 28, B + 39, N8_NIGHT);
	DrawSmall(4, B + 30, "APRS", N8_YELLOW, N8_NIGHT);
	p = Put(Line, "STN ");
	p = PutU(p, gAprsStationCount);
	p = Put(p, "  PKT ");
	PutU(p, gAprsPackets);
	DrawSmall(34, B + 30, Line, COLOR_RGB(31, 63, 31), N8_NIGHT);

	DISPLAY_Fill(1, 158, B + 10, B + 27, COLOR_BACKGROUND);
	BuildTicker();
	DrawTicker(B + 27);
	DrawInfoLine(B);
}

// ---------------------------------------------------------------- station list

static void DrawListTitle(void)
{
	char Line[24];
	char *p;

	DISPLAY_Fill(0, 136, 84, 95, N8_NIGHT);
	p = Put(Line, bListDetail ? "APRS " : "APRS STATIONEN ");
	if (bListDetail) {
		Put(p, gAprsStations[ListSel].Call);
	} else if (gAprsStationCount) {
		p = PutU(p, ListSel + 1);
		*p++ = '/';
		PutU(p, gAprsStationCount);
	}
	DrawSmall(3, 86, Line, N8_YELLOW, N8_NIGHT);
}

static void DrawList(void)
{
	char Line[APRS_CALL_LEN + APRS_COMMENT_LEN + 32];

	DrawListTitle();
	DISPLAY_Fill(0, 159, 0, 82, COLOR_BACKGROUND);
	if (!gAprsStationCount) {
		DrawBig(8, 57, "Noch keine", COLOR_FOREGROUND, COLOR_BACKGROUND);
		DrawBig(8, 41, "Station gehoert", COLOR_FOREGROUND, COLOR_BACKGROUND);
		return;
	}
	if (ListSel < ListTop) {
		ListTop = ListSel;
	} else if (ListSel >= ListTop + 5) {
		ListTop = ListSel - 4;
	}
	for (uint8_t r = 0; r < 5 && ListTop + r < gAprsStationCount; r++) {
		const uint8_t i = ListTop + r;
		const uint8_t Y = 81 - r * 16;
		const bool bSel = (i == ListSel);
		const uint16_t Bg = bSel ? N8_BLUE : COLOR_BACKGROUND;

		APRS_FormatStation(Line, &gAprsStations[i], false);
		Line[19] = 0;
		if (bSel) {
			DISPLAY_Fill(0, 159, Y - 16, Y - 1, Bg);
		}
		DrawBig(4, Y, Line, bSel ? COLOR_RGB(31, 63, 31) : COLOR_FOREGROUND, Bg);
		if (!bSel) {	// callsign in N8 blue
			Line[APRS_StrLen(gAprsStations[i].Call)] = 0;
			DrawBig(4, Y, Line, N8_BLUE, Bg);
		}
	}
}

static void DrawDetail(void)
{
	const APRS_Station_t *pSt = &gAprsStations[ListSel];
	char Line[48];
	char *p;
	uint8_t Len;

	DrawListTitle();
	DISPLAY_Fill(0, 159, 0, 82, COLOR_BACKGROUND);

	if (pSt->Lat != APRS_NO_POS) {
		p = APRS_FormatDegrees(Line, pSt->Lat, 'N', 'S');
		*p++ = ' ';
		APRS_FormatDegrees(p, pSt->Lon, 'E', 'W');
	} else {
		Put(Line, "ohne Position");
	}
	DrawBig(4, 81, Line, N8_BLUE, COLOR_BACKGROUND);

	if (pSt->Lat != APRS_NO_POS && APRS_HaveQth()) {
		int32_t Lat, Lon;
		uint16_t Bearing;

		APRS_LocatorToPos(gExtendedSettings.AprsLocator, &Lat, &Lon);
		p = APRS_FormatDistance(Line, APRS_Distance(Lat, Lon, pSt->Lat, pSt->Lon, &Bearing));
		*p++ = ' ';
		p = PutU(p, Bearing);
		p = Put(p, "Grad ");
		Put(p, APRS_Compass(Bearing));
	} else {
		Put(Line, "QTH im Menue setzen");
	}
	DrawBig(4, 65, Line, COLOR_FOREGROUND, COLOR_BACKGROUND);

	p = Put(Line, "vor ");
	p = PutAge(p, APRS_Now() - pSt->HeardMs);
	p = Put(p, "  ");
	p = PutU(p, pSt->Packets);
	Put(p, pSt->Direct ? " Pkt dir" : " Pkt dig");
	DrawBig(4, 49, Line, COLOR_FOREGROUND, COLOR_BACKGROUND);

	Len = APRS_StrLen(pSt->Comment);
	memcpy(Line, pSt->Comment, 19);
	Line[Len < 19 ? Len : 19] = 0;
	DrawBig(4, 33, Line, COLOR_GREY, COLOR_BACKGROUND);
	if (Len > 19) {
		memcpy(Line, pSt->Comment + 19, 19);
		Line[Len - 19 < 19 ? Len - 19 : 19] = 0;
		DrawBig(4, 17, Line, COLOR_GREY, COLOR_BACKGROUND);
	}
}

void APRS_ListOpen(void)
{
	gScreenMode = SCREEN_APRS;
	gInputBoxWriteIndex = 0;
	ListSel = 0;
	ListTop = 0;
	bListDetail = false;
	DrawList();
}

void APRS_ListKey(uint8_t Key)
{
	switch (Key) {
	case KEY_UP:
		if (ListSel) {
			ListSel--;
		}
		break;

	case KEY_DOWN:
		if (ListSel + 1 < gAprsStationCount) {
			ListSel++;
		}
		break;

	case KEY_MENU:
		if (gAprsStationCount) {
			bListDetail = !bListDetail;
		}
		break;

	case KEY_EXIT:
		if (bListDetail) {
			bListDetail = false;
			break;
		}
		gScreenMode = SCREEN_MAIN;
		UI_DrawMain(false);
		return;

	default:
		return;
	}
	if (bListDetail) {
		DrawDetail();
	} else {
		DrawList();
	}
}

// ---------------------------------------------------------------- task

void Task_AprsUi(void)
{
	const uint32_t Now = APRS_Now();
	const bool bNew = gAprsNewData;

	if (!gAprsActive || gEnableBlink || !gSettings.bEnableDisplay) {
		return;
	}

	if (gScreenMode == SCREEN_APRS) {
		if (bNew || Now - InfoTime > 5000) {
			gAprsNewData = false;
			InfoTime = Now;
			if (bNew && !bListDetail) {
				ListSel = 0;	// the newest station moved to the top
			}
			if (bListDetail) {
				DrawDetail();
			} else {
				DrawList();
			}
		}
		return;
	}

	if (gScreenMode != SCREEN_MAIN || VOX_Timer || gDTMF_InputMode || gFlashlightMode || gFrequencyDetectMode || gDataDisplay
#ifdef ENABLE_FM_RADIO
			|| gFM_Mode != FM_MODE_OFF
#endif
	) {
		return;
	}

	if (bNew || gAprsPanelDirty) {
		gAprsNewData = false;
		gAprsPanelDirty = false;
		UI_AprsDrawPanel();
		TickerTime = Now;
		InfoTime = Now;
		return;
	}
	if (Now - TickerTime >= TICKER_FRAME) {
		TickerTime = Now;
		TickerOffset += TICKER_STEP;
		if (TickerOffset >= TickerLen * 8) {
			TickerOffset -= TickerLen * 8;
		}
		DrawTicker(PanelBase() + 27);
	}
	if (Now - InfoTime > 1000) {
		InfoTime = Now;
		DrawInfoLine(PanelBase());
	}
}

#endif	// ENABLE_APRS

// ---------------------------------------------------------------- boot

static void SplashText(uint8_t X, uint8_t Y, const char *s, uint16_t Fg, uint16_t Bg)
{
	gColorForeground = Fg;
	gColorBackground = Bg;
	uint8_t n = 0;

	while (s[n]) {
		n++;
	}
	UI_DrawString(X, Y, s, n);
}

void UI_DrawN8Splash(void)
{
	DISPLAY_Fill(0, 159, 0, 96, N8_NIGHT);
	DISPLAY_Fill(0, 159, 78, 96, N8_BLUE);
	SplashText(44, 94, "N8schicht", COLOR_RGB(31, 63, 31), N8_BLUE);
	SplashText(44, 66, "N8-RT-890", N8_YELLOW, N8_NIGHT);
	DISPLAY_Fill(44, 115, 47, 48, N8_YELLOW);
#ifdef ENABLE_APRS
	SplashText(28, 42, "APRS-Empfang", COLOR_RGB(31, 63, 31), N8_NIGHT);
#else
	SplashText(52, 42, "Standard", COLOR_RGB(31, 63, 31), N8_NIGHT);
#endif
	SplashText(56, 20, "V" N8_VERSION, COLOR_GREY, N8_NIGHT);
	gColorForeground = COLOR_FOREGROUND;
	gColorBackground = COLOR_BACKGROUND;
}
