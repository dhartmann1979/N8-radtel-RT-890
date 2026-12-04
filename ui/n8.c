/* N8-RT-890 – N8-Design: Farben, Logo, Banner, Kachel-Menü, S-Meter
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

#include "app/menu.h"
#include "driver/st7735s.h"
#include "radio/scheduler.h"
#include "ui/gfx.h"
#include "ui/helper.h"
#include "ui/n8.h"
#include "ui/n8_bitmaps.h"
#include "app/n8_groups.h"

bool gN8Grid;
uint8_t gN8Group;

// ---------------------------------------------------------------- primitives

static uint8_t Isqrt(uint16_t v)
{
	uint8_t r = 0;

	while ((uint16_t)(r + 1) * (r + 1) <= v) {
		r++;
	}
	return r;
}

static uint8_t Len(const char *s, uint8_t Max)
{
	uint8_t n = 0;

	while (n < Max && s[n]) {
		n++;
	}
	while (n && s[n - 1] == ' ') {
		n--;
	}
	return n;
}

static void Text(uint8_t X, uint8_t Y, const char *s, uint8_t n, uint16_t Fg, uint16_t Bg)
{
	gColorForeground = Fg;
	gColorBackground = Bg;
	UI_DrawString(X, Y, s, n);
	gColorForeground = COLOR_FOREGROUND;
	gColorBackground = COLOR_BACKGROUND;
}

static void Small(uint8_t X, uint8_t Y, const char *s, uint16_t Fg, uint16_t Bg)
{
	gColorForeground = Fg;
	gColorBackground = Bg;
	for (; *s; s++, X += 6) {
		UI_DrawSmallCharacter(X, Y, *s);
	}
	gColorForeground = COLOR_FOREGROUND;
	gColorBackground = COLOR_BACKGROUND;
}

// 1-bit bitmap, rows top-down and MSB first; Top is the screen row of the first bitmap row.
void N8_DrawBitmap(uint8_t X, uint8_t Top, const uint8_t *pBits, uint8_t W, uint8_t H, uint16_t Fg, uint16_t Bg)
{
	const uint8_t Bpr = (W + 7) / 8;

	ST7735S_SetAddrWindow(X, Top - H + 1, X + W - 1, Top);
	for (uint8_t x = 0; x < W; x++) {
		for (int8_t r = H - 1; r >= 0; r--) {
			ST7735S_SendU16((pBits[r * Bpr + (x >> 3)] & (0x80 >> (x & 7))) ? Fg : Bg);
		}
	}
}

// 2-bit anti-aliased icon (N8_ICON_PX square, rows top-down, 4 pixels per byte, MSB first): the four levels are
// blended between background and foreground, so the Material symbols keep their soft edges on the 160x96 panel.
static uint16_t Blend(uint16_t Fg, uint16_t Bg, uint8_t a);	// a = 0..16, see S-meter below

void N8_DrawIcon(uint8_t X, uint8_t Top, const uint8_t *pIcon, uint16_t Fg, uint16_t Bg)
{
	const uint16_t Pal[4] = { Bg, Blend(Fg, Bg, 5), Blend(Fg, Bg, 11), Fg };

	ST7735S_SetAddrWindow(X, Top - N8_ICON_PX + 1, X + N8_ICON_PX - 1, Top);
	for (uint8_t x = 0; x < N8_ICON_PX; x++) {
		for (int8_t r = N8_ICON_PX - 1; r >= 0; r--) {
			const uint16_t i = (uint16_t)r * N8_ICON_PX + x;

			ST7735S_SendU16(Pal[(pIcon[i >> 2] >> (6 - 2 * (i & 3))) & 3]);
		}
	}
}

// Crescent of the N8 logo: a disc minus a smaller disc shifted to the upper right.
void N8_DrawCrescent(uint8_t Cx, uint8_t Cy, uint8_t R, uint16_t Color, uint16_t Bg)
{
	const int8_t Ox = (int8_t)((R * 7 + 8) / 16);	// ~0.42 R
	const int8_t Oy = (int8_t)((R * 7 + 8) / 16);
	const uint8_t R2 = (uint8_t)((R * 13 + 8) / 16);	// ~0.82 R

	for (int8_t dy = -(int8_t)R; dy <= (int8_t)R; dy++) {
		const int8_t w = (int8_t)Isqrt((uint16_t)(R * R - dy * dy));
		const int8_t dy2 = dy - Oy;
		int16_t L = Cx - w, Rr = Cx + w;
		const uint8_t Y = (uint8_t)(Cy + dy);

		DISPLAY_Fill((uint8_t)L, (uint8_t)Rr, Y, Y, Bg);
		if (dy2 >= -(int8_t)R2 && dy2 <= (int8_t)R2) {
			const int8_t ws = (int8_t)Isqrt((uint16_t)(R2 * R2 - dy2 * dy2));
			const int16_t sL = Cx + Ox - ws, sR = Cx + Ox + ws;

			if (sL > L) {
				DISPLAY_Fill((uint8_t)L, (uint8_t)(sL - 1 < Rr ? sL - 1 : Rr), Y, Y, Color);
			}
			if (sR < Rr) {
				DISPLAY_Fill((uint8_t)(sR + 1 > L ? sR + 1 : L), (uint8_t)Rr, Y, Y, Color);
			}
		} else {
			DISPLAY_Fill((uint8_t)L, (uint8_t)Rr, Y, Y, Color);
		}
	}
}

static void Star(uint8_t X, uint8_t Y, uint8_t S, uint16_t Color)
{
	DISPLAY_Fill(X - S, X + S, Y, Y, Color);
	DISPLAY_Fill(X, X, Y - S, Y + S, Color);
	if (S > 1) {
		DISPLAY_Fill(X - 1, X + 1, Y - 1, Y + 1, Color);
	}
}

// Crescent + "N8", 33 x 11 pixels, Y = vertical centre.
void N8_DrawLogoSmall(uint8_t X, uint8_t Y, uint16_t Fg, uint16_t Bg)
{
	N8_DrawCrescent(X + 5, Y, 5, COLOR_BLUE, Bg);
	N8_DrawBitmap(X + 12, Y + 5, N8_TEXT_SMALL, N8_TEXT_SMALL_W, N8_TEXT_SMALL_H, Fg, Bg);
}

void N8_DrawStatusLogo(void)
{
	N8_DrawLogoSmall(18, 90, COLOR_FOREGROUND, COLOR_BACKGROUND);
}

// Title band at the top (rows 80..95) with the N8 logo and a blue rule below.
void N8_DrawBanner(const char *pTitle)
{
	const uint8_t n = Len(pTitle, 12);

	DISPLAY_Fill(0, 159, 80, 95, N8_NIGHT);
	DISPLAY_Fill(0, 159, 79, 79, N8_BLUE);
	N8_DrawCrescent(8, 87, 5, N8_BLUE, N8_NIGHT);
	N8_DrawBitmap(15, 92, N8_TEXT_SMALL, N8_TEXT_SMALL_W, N8_TEXT_SMALL_H, N8_WHITE, N8_NIGHT);
	Text(38 + (98 - n * 8) / 2, 96, pTitle, n, N8_WHITE, N8_NIGHT);
}

// Boot screen like the N8-GD-88: crescent, stars, N8, model, segment bar, version.
void N8_DrawSplash(const char *pVariant, const char *pVersion)
{
	uint8_t n;

	DISPLAY_Fill(0, 159, 0, 96, N8_NIGHT);
	N8_DrawCrescent(44, 70, 17, N8_BLUE, N8_NIGHT);
	Star(60, 86, 3, N8_BLUE);
	Star(53, 64, 2, N8_BLUE);
	Star(66, 70, 2, N8_BLUE);
	N8_DrawBitmap(74, 85, N8_TEXT_BIG, N8_TEXT_BIG_W, N8_TEXT_BIG_H, N8_WHITE, N8_NIGHT);

	n = Len(pVariant, 19);
	Text((160 - n * 8) / 2, 51, pVariant, n, N8_BLUE, N8_NIGHT);
	for (uint8_t x = 8; x < 152; x += 4) {	// segment bar, the last quarter in N8 blue
		DISPLAY_Fill(x, x + 2, 30, 31, x < 116 ? N8_WHITE : N8_BLUE);
	}
	Small(40, 1, pVersion, N8_GREY, N8_NIGHT);
}

// ---------------------------------------------------------------- menu

uint8_t N8_GroupFirst(uint8_t Group)
{
	return N8Groups[Group].First;
}

uint8_t N8_GroupEnd(uint8_t Group)
{
	return Group + 1 < N8_GROUP_COUNT ? N8Groups[Group + 1].First : gSettingsCount;
}

const char *N8_GroupName(uint8_t Group)
{
	return N8Groups[Group].pName;
}

uint8_t N8_GroupOf(uint8_t Index)
{
	uint8_t g = N8_GROUP_COUNT - 1;

	while (g && Index < N8Groups[g].First) {
		g--;
	}
	return g;
}

void N8_DrawGrid(void)
{
	char Num[2] = { 0, 0 };
	uint8_t n;

	N8_DrawBanner("Menue");
	DISPLAY_Fill(0, 159, 0, 78, COLOR_BACKGROUND);
	for (uint8_t g = 0; g < N8_GROUP_COUNT; g++) {
		const uint8_t x0 = (g % 5) * 32;
		const uint8_t Top = g < 5 ? 77 : 46;
		const bool bSel = (g == gN8Group);
		const uint16_t Bg = bSel ? N8_BLUE : N8_DEEP;

		DISPLAY_Fill(x0 + 1, x0 + 30, Top - 29, Top, Bg);
		Num[0] = (char)('0' + (g + 1) % 10);
		Small(x0 + 3, Top - 8, Num, bSel ? N8_NIGHT : N8_GREY, Bg);
		N8_DrawIcon(x0 + 9, Top - 6, N8Groups[g].pIcon, bSel ? N8_NIGHT : N8_BLUE, Bg);
	}
	n = Len(N8Groups[gN8Group].pName, 14);
	Text(4, 16, N8Groups[gN8Group].pName, n, N8_WHITE, COLOR_BACKGROUND);
	Small(112, 4, "0-9 EXIT", N8_GREY, COLOR_BACKGROUND);
}

static void DrawNumber(uint8_t X, uint8_t Y, uint8_t v, uint16_t Fg, uint16_t Bg)
{
	char s[2];

	s[0] = v >= 10 ? (char)('0' + v / 10) : ' ';
	s[1] = (char)('0' + v % 10);
	Text(X, Y, s, 2, Fg, Bg);
}

void N8_DrawList(void)
{
	const uint8_t First = N8_GroupFirst(gN8Group);
	const uint8_t Count = N8_GroupEnd(gN8Group) - First;
	const uint8_t Sel = gMenuIndex - First;
	uint8_t Top = Sel > 1 ? Sel - 1 : 0;
	char Pos[6];

	if (Count > 4 && Top > Count - 4) {
		Top = Count - 4;
	}
	if (Count <= 4) {
		Top = 0;
	}
	N8_DrawBanner(N8Groups[gN8Group].pName);
	DISPLAY_Fill(0, 159, 0, 78, COLOR_BACKGROUND);
	for (uint8_t r = 0; r < 4 && Top + r < Count; r++) {
		const uint8_t i = Top + r;
		const uint8_t Y = 78 - r * 16;
		const bool bSel = (i == Sel);
		const uint16_t Bg = bSel ? N8_BLUE : COLOR_BACKGROUND;
		const char *pName = MENU_Name(First + i);

		if (bSel) {
			DISPLAY_Fill(0, 159, Y - 16, Y - 1, Bg);
		}
		DrawNumber(2, Y, i + 1, bSel ? N8_NIGHT : N8_BLUE, Bg);
		Text(24, Y, pName, Len(pName, 14), bSel ? N8_NIGHT : COLOR_FOREGROUND, Bg);
	}
	// position and scroll marks
	Pos[0] = Sel + 1 >= 10 ? (char)('0' + (Sel + 1) / 10) : ' ';
	Pos[1] = (char)('0' + (Sel + 1) % 10);
	Pos[2] = '/';
	Pos[3] = Count >= 10 ? (char)('0' + Count / 10) : (char)('0' + Count);
	Pos[4] = Count >= 10 ? (char)('0' + Count % 10) : 0;
	Pos[5] = 0;
	Small(2, 3, Pos, N8_GREY, COLOR_BACKGROUND);
	Small(76, 3, "MENU OK EXIT", N8_GREY, COLOR_BACKGROUND);
}

void N8_DrawSettingTitle(void)
{
	const char *pName = MENU_Name(gMenuIndex);

	gN8Group = N8_GroupOf(gMenuIndex);
	N8_DrawBanner(N8Groups[gN8Group].pName);
	DISPLAY_Fill(0, 159, 56, 78, COLOR_BACKGROUND);
	Text(24, 72, pName, Len(pName, 14), N8_BLUE, COLOR_BACKGROUND);
	DrawNumber(140, 72, gMenuIndex - N8_GroupFirst(gN8Group) + 1, N8_GREY, COLOR_BACKGROUND);
}

// ---------------------------------------------------------------- S-meter

#define BAR_X	20
#define BAR_W	80
#define BAR_S9	48	// columns up to S9 in N8 blue, above in white

static uint16_t Blend(uint16_t Fg, uint16_t Bg, uint8_t a)	// a = 0..16
{
	const uint16_t r = ((Fg & 31) * a + (Bg & 31) * (16 - a)) >> 4;
	const uint16_t g = (((Fg >> 5) & 63) * a + ((Bg >> 5) & 63) * (16 - a)) >> 4;
	const uint16_t b = (((Fg >> 11) & 31) * a + ((Bg >> 11) & 31) * (16 - a)) >> 4;

	return r | (g << 5) | (b << 11);
}

static uint16_t ColumnColor(uint8_t x, uint16_t Level)	// Level in 1/16 pixel
{
	const uint8_t Full = Level >> 4;
	const uint16_t c = x < BAR_S9 ? N8_BLUE : N8_WHITE;

	if (x < Full) {
		return c;
	}
	if (x == Full) {
		return Blend(c, COLOR_BACKGROUND, Level & 15);
	}
	return x % 8 == 0 ? Blend(N8_GREY, COLOR_BACKGROUND, 5) : COLOR_BACKGROUND;	// faint scale
}

static void Column(uint8_t x, uint8_t Y, uint16_t c)
{
	DISPLAY_Fill(BAR_X + x, BAR_X + x, Y, Y + 3, c);
}

static uint16_t Smooth, Drawn, Peak;
static uint32_t LastTime, LastFull, PeakTime;
static uint8_t PeakCol = 0xFF;

uint16_t N8_SmeterRssi(void)
{
	return Smooth >> 4;
}

// Called every 20 ms while receiving: smooths the raw RSSI and moves the bar with sub-pixel
// steps, only redrawing the columns that change. Returns the smoothed RSSI for the text.
void N8_SmeterSample(uint16_t Rssi, uint8_t Vfo)
{
	const uint32_t Now = gTimeSinceBoot;
	const uint8_t Y = 44 - (Vfo * 41);
	const uint16_t Target = Rssi << 4;
	uint16_t Level;
	int32_t v;
	uint8_t a, b, Full;

	if (Now - LastTime > 300) {	// new reception: start at the current value
		Smooth = Target;
		Drawn = 0xFFFF;
		Peak = 0;
		PeakCol = 0xFF;
	}
	LastTime = Now;
	if (Target > Smooth) {
		Smooth += (Target - Smooth + 2) / 3;	// quick rise
	} else if (Smooth > Target) {
		Smooth -= (Smooth - Target + 11) / 12;	// gentle fall
	}

	// RSSI 72..330 -> 0..80 pixels, in 1/16 pixel
	v = ((int32_t)Smooth - 72 * 16) * BAR_W / 258;
	Level = v < 0 ? 0 : v > BAR_W * 16 ? BAR_W * 16 : (uint16_t)v;

	if (Drawn == 0xFFFF || Now - LastFull > 1000) {
		LastFull = Now;
		a = 0;
		b = BAR_W - 1;
	} else {
		a = (Level < Drawn ? Level : Drawn) >> 4;
		b = (Level > Drawn ? Level : Drawn) >> 4;
		if (b >= BAR_W) {
			b = BAR_W - 1;
		}
	}
	for (uint8_t x = a; x <= b; x++) {
		Column(x, Y, ColumnColor(x, Level));
	}
	Drawn = Level;

	// peak hold: 0.7 s, then falls 0.5 pixel per frame
	if (Level >= Peak) {
		Peak = Level;
		PeakTime = Now;
	} else if (Now - PeakTime > 700) {
		Peak = Peak > Level + 8 ? Peak - 8 : Level;
	}
	Full = Peak >> 4;
	if (PeakCol != Full && PeakCol < BAR_W) {
		Column(PeakCol, Y, ColumnColor(PeakCol, Level));
	}
	PeakCol = 0xFF;
	if (Full > (Level >> 4) && Full < BAR_W) {
		Column(Full, Y, N8_WHITE);
		PeakCol = Full;
	}
}
