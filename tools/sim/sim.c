/* N8-RT-890 – PC simulator for the APRS screens.
 *
 * Runs the real ui/aprs.c and app/aprs.c against a 160 x 96 frame buffer
 * and writes PPM images for the handbook. The VFO area and the status bar
 * of the main screen are drawn by a simplified stand-in, everything APRS
 * related (panel, ticker, station list, detail page, boot screen) is the
 * firmware code itself. The radio's own font lives in its SPI flash; a
 * DejaVu stand-in is used here, so letter shapes differ slightly.
 *
 *   make -C tools/sim && ./tools/sim/sim docs/screenshots
 */

#include <stdio.h>
#include <string.h>
#include "app/aprs.h"
#include "app/fm.h"
#include "app/radio.h"
#include "driver/key.h"
#include "helper/inputbox.h"
#include "misc.h"
#include "radio/scheduler.h"
#include "radio/settings.h"
#include "ui/aprs.h"
#include "ui/gfx.h"
#include "ui/helper.h"
#include "ui/n8.h"
#include "simfont.h"

// ---------------------------------------------------------------- firmware globals

gSettings_t gSettings;
gExtendedSettings_t gExtendedSettings;
FrequencyInfo_t gVfoInfo[2];
SCREEN_Mode_t gScreenMode;
uint8_t gRadioMode;
bool gSaveMode, gEnableBlink, gDTMF_InputMode, gFlashlightMode, gFrequencyDetectMode, gDataDisplay;
IDLE_Mode_t gIdleMode;
uint32_t gTimeSinceBoot;
uint8_t gSettingIndex;
uint16_t VOX_Timer;
uint8_t gInputBoxWriteIndex;
FM_Mode_t gFM_Mode;
uint16_t COLOR_BACKGROUND, COLOR_FOREGROUND, COLOR_RED, COLOR_GREEN, COLOR_BLUE, COLOR_GREY;
uint16_t gColorForeground, gColorBackground;

uint16_t BK4819_ReadRegister(uint8_t Reg) { (void)Reg; return 0; }
void BK4819_WriteRegister(uint8_t Reg, uint16_t Data) { (void)Reg; (void)Data; }
void RADIO_DisableSaveMode(void) {}
void RADIO_Tune(uint8_t Vfo) { (void)Vfo; }
void BEEP_Play(uint16_t f, uint8_t t, uint16_t d) { (void)f; (void)t; (void)d; }
void SCREEN_TurnOn(void) {}
void SETTINGS_SaveGlobals(void) {}

// ---------------------------------------------------------------- display

static uint16_t Fb[160][128];
static uint8_t Wx0, Wx1, Wy0, Wy1, Cx, Cy;

static void Px(int x, int y, uint16_t c)
{
	if (x >= 0 && x < 160 && y >= 0 && y < 128) {
		Fb[x][y] = c;
	}
}

void DISPLAY_Fill(uint8_t X0, uint8_t X1, uint8_t Y0, uint8_t Y1, uint16_t Color)
{
	for (int x = X0; x <= X1; x++) {
		for (int y = Y0; y <= Y1; y++) {
			Px(x, y, Color);
		}
	}
}

void ST7735S_SetAddrWindow(uint8_t x0, uint8_t y0, uint8_t x1, uint8_t y1)
{
	Wx0 = x0; Wx1 = x1; Wy0 = y0; Wy1 = y1; Cx = x0; Cy = y0;
}

void ST7735S_SendU16(uint16_t Data)
{
	Px(Cx, Cy, Data);
	if (++Cy > Wy1) {
		Cy = Wy0;
		Cx++;
	}
}

void SFLASH_Read(void *pBuffer, uint32_t Address, uint16_t Size)
{
	const uint32_t c = (Address - 0x0031A000) / 20;

	memcpy(pBuffer, SimFont[c < 95 ? c : 0], Size > 16 ? 16 : Size);
}

void UI_DrawString(uint8_t X, uint8_t Y, const char *String, uint8_t Size)
{
	for (uint8_t i = 0; i < Size; i++, X += 8) {
		const uint8_t c = (uint8_t)String[i] >= 32 && (uint8_t)String[i] < 127 ? (uint8_t)String[i] - 32 : 0;

		for (int col = 0; col < 8; col++) {
			for (int j = 0; j < 16; j++) {
				Px(X + col, Y - 16 + j, (SimFont[c][15 - j] & (0x80 >> col)) ? gColorForeground : gColorBackground);
			}
		}
	}
}

void UI_DrawSmallCharacter(uint8_t X, uint8_t Y, char Digit)
{
	uint8_t Base = 0;

	if (Digit >= '-' && Digit <= CHAR_TX_LOCK) {
		Base = (Digit - '-') + 1;
	}
	for (int i = 0; i < 5; i++) {
		uint8_t Pixel = FontSmall[Base][i];

		for (int j = 0; j < 8; j++) {
			Px(X + i, Y + j, (Pixel & 0x80) ? gColorForeground : gColorBackground);
			Pixel <<= 1;
		}
	}
}

static void DrawText(int X, int Y, const char *s, uint16_t Fg)
{
	gColorForeground = Fg;
	UI_DrawString((uint8_t)X, (uint8_t)Y, s, (uint8_t)strlen(s));
	gColorForeground = COLOR_FOREGROUND;
}

static void DrawSmallText(int X, int Y, const char *s, uint16_t Fg)
{
	gColorForeground = Fg;
	for (; *s; s++, X += 6) {
		UI_DrawSmallCharacter((uint8_t)X, (uint8_t)Y, *s);
	}
	gColorForeground = COLOR_FOREGROUND;
}

// Stand-in for the stock status bar and the upper VFO (not N8 code); logo, rule and S-meter are real.
static void DrawStatusBarSim(void)
{
	DISPLAY_Fill(0, 159, 84, 95, COLOR_BACKGROUND);
	DISPLAY_Fill(0, 159, 83, 83, COLOR_BLUE);
	N8_DrawStatusLogo();
	DrawSmallText(109, 86, "8.1V", COLOR_FOREGROUND);
	DISPLAY_Fill(142, 156, 86, 93, COLOR_GREEN);
	DISPLAY_Fill(139, 141, 88, 91, COLOR_FOREGROUND);
}

static void DrawVfoSim(int Vfo, const char *Name, const char *Freq, bool bRx)
{
	const int B = Vfo ? 41 : 0;

	DrawText(34, 83 - B, Name, COLOR_FOREGROUND);
	DrawSmallText(4, 72 - B, bRx ? "RX" : "  ", COLOR_BLUE);
	DrawSmallText(150, 72 - B, "N", COLOR_FOREGROUND);
	for (int i = 0, x = 22; Freq[i]; i++) {
		char c[2] = { Freq[i], 0 };

		if (Freq[i] == '.') {
			DISPLAY_Fill(x, x + 1, 52 - B, 53 - B, COLOR_FOREGROUND);
			x += 5;
			continue;
		}
		DrawText(x, 66 - B, c, COLOR_FOREGROUND);
		DrawText(x + 1, 66 - B, c, COLOR_FOREGROUND);
		x += 12;
	}
	DrawSmallText(126, 52 - B, "FM", COLOR_BLUE);
}

void UI_DrawMain(bool bSkipStatus)
{
	if (!bSkipStatus) {
		DrawStatusBarSim();
	}
	DISPLAY_Fill(0, 159, 0, 82, COLOR_BACKGROUND);
	DrawVfoSim(0, "DB0MDN    ", "438.80000", false);
#ifdef ENABLE_APRS
	if (gScreenMode == SCREEN_MAIN) {
		UI_AprsDrawPanel();
	}
#else
	DrawVfoSim(1, "APRS 2m   ", "144.80000", false);
#endif
}

#include "menu_names.h"

const char *MENU_Name(uint8_t Index)
{
	return MenuNames[Index];
}

uint8_t gMenuIndex;
uint8_t gSettingsCount = sizeof(MenuNames) / sizeof(MenuNames[0]);

static void Save(const char *Dir, const char *Name)
{
	char Path[256];
	FILE *f;

	snprintf(Path, sizeof(Path), "%s/%s.ppm", Dir, Name);
	f = fopen(Path, "wb");
	fprintf(f, "P6\n160 96\n255\n");
	for (int y = 95; y >= 0; y--) {
		for (int x = 0; x < 160; x++) {
			const uint16_t c = Fb[x][y];
			// COLOR_RGB(r, g, b) = r | g << 5 | b << 11
			const uint8_t rgb[3] = {
				(uint8_t)(((c >> 0) & 31) * 255 / 31),
				(uint8_t)(((c >> 5) & 63) * 255 / 63),
				(uint8_t)(((c >> 11) & 31) * 255 / 31),
			};
			fwrite(rgb, 1, 3, f);
		}
	}
	fclose(f);
	printf("%s\n", Path);
}

// ---------------------------------------------------------------- scenario

#ifdef ENABLE_APRS
static int Addr(uint8_t *o, const char *call, int ssid, int last, int h)
{
	int i = 0;

	for (; i < 6 && call[i]; i++) {
		o[i] = (uint8_t)(call[i] << 1);
	}
	for (; i < 6; i++) {
		o[i] = ' ' << 1;
	}
	o[6] = (uint8_t)(0x60 | (ssid << 1) | (last ? 1 : 0) | (h ? 0x80 : 0));
	return 7;
}

static void Heard(uint32_t AtMs, const char *Dest, const char *Src, int Ssid, int Digi, const char *Info)
{
	uint8_t f[300];
	int n = 0;

	n += Addr(f + n, Dest, 0, 0, 0);
	n += Addr(f + n, Src, Ssid, 0, 0);
	n += Addr(f + n, "WIDE1", 1, 1, Digi);
	f[n++] = 0x03;
	f[n++] = 0xF0;
	memcpy(f + n, Info, strlen(Info));
	n += (int)strlen(Info);
	gTimeSinceBoot = AtMs;
	APRS_OnFrame(f, (uint16_t)n);
}

#endif

static void Theme(bool bDark)
{
	COLOR_BACKGROUND = bDark ? COLOR_RGB(1, 3, 2) : COLOR_RGB(31, 63, 31);
	COLOR_FOREGROUND = bDark ? COLOR_RGB(31, 63, 31) : COLOR_RGB(1, 3, 2);
	COLOR_BLUE = bDark ? COLOR_RGB(11, 50, 31) : COLOR_RGB(1, 28, 26);
	COLOR_GREY = bDark ? COLOR_RGB(17, 39, 22) : COLOR_RGB(14, 30, 18);
	COLOR_RED = COLOR_RGB(31, 12, 7);
	COLOR_GREEN = COLOR_RGB(6, 52, 11);
	gColorBackground = COLOR_BACKGROUND;
	gColorForeground = COLOR_FOREGROUND;
}

// S-meter: let the real code run a few hundred 20 ms frames on a test signal
static void Smeter(uint16_t From, uint16_t To, int Frames)
{
	for (int i = 0; i < Frames; i++) {
		gTimeSinceBoot += 20;
		N8_SmeterSample((uint16_t)(From + (To - From) * (i + 1) / Frames), 0);
	}
}

int main(int argc, char **argv)
{
	const char *Dir = argc > 1 ? argv[1] : ".";

	Theme(true);
	gExtendedSettings.AprsMagic = 0xA5;
	gExtendedSettings.AprsEnabled = 1;
	memcpy(gExtendedSettings.AprsLocator, "JO42GG", 6);
	gVfoInfo[0].Frequency = 14480000;
	gSettings.CurrentVfo = 0;
	gSettings.bEnableDisplay = 1;
	gScreenMode = SCREEN_MAIN;

	UI_DrawN8Splash();
#ifdef ENABLE_APRS
	Save(Dir, "start-aprs");
#else
	Save(Dir, "start");
#endif

#ifndef ENABLE_APRS
	// main screen with a signal coming up: smooth S-meter with peak hold
	gTimeSinceBoot = 1000;
	UI_DrawMain(false);
	DrawSmallText(4, 72, "RX", COLOR_BLUE);
	Smeter(80, 250, 25);
	Smeter(250, 200, 30);
	DrawSmallText(105, 43, "-71 ", COLOR_FOREGROUND);
	DrawSmallText(112, 34, "S9", COLOR_BLUE);
	Save(Dir, "hauptbild");

	// menu: tiles, a group list, a setting
	gScreenMode = SCREEN_MENU;
	gN8Grid = true;
	gN8Group = 0;
	N8_DrawGrid();
	Save(Dir, "menue");
	gN8Group = 2;
	N8_DrawGrid();
	Save(Dir, "menue-auswahl");
	gN8Grid = false;
	gN8Group = 0;
	gMenuIndex = N8_GroupFirst(0) + 2;
	N8_DrawList();
	Save(Dir, "menue-kanal");
	gN8Group = 4;
	gMenuIndex = N8_GroupFirst(4) + 5;
	N8_DrawList();
	Save(Dir, "menue-suchlauf");
	gMenuIndex = N8_GroupFirst(2);
	N8_DrawSettingTitle();
	DISPLAY_Fill(0, 159, 0, 55, COLOR_BACKGROUND);
	DrawText(24, 48, " 3", COLOR_FOREGROUND);
	DrawText(24, 24, " 4", COLOR_FOREGROUND);
	DISPLAY_Fill(8, 16, 40, 41, COLOR_BLUE);
	Save(Dir, "einstellung");

	// System > Funkmodus: AFU / Freifunk
	gN8Group = 9;
	gMenuIndex = N8_GroupFirst(9);
	N8_DrawSettingTitle();
	DISPLAY_Fill(0, 159, 0, 55, COLOR_BACKGROUND);
	DrawText(24, 48, " AFU", COLOR_FOREGROUND);
	DrawText(24, 24, " Freifunk", COLOR_FOREGROUND);
	DISPLAY_Fill(8, 16, 16, 17, COLOR_BLUE);
	Save(Dir, "funkmodus");
	gN8Grid = false;
	N8_DrawList();
	Save(Dir, "menue-system");

	Theme(false);
	gScreenMode = SCREEN_MAIN;
	UI_DrawMain(false);
	Save(Dir, "hauptbild-hell");
#else
	gAprsActive = true;
	// waiting for the first packet
	gTimeSinceBoot = 1000;
	UI_DrawMain(false);
	Save(Dir, "warten");

	Heard(2000, "APRS", "DB0SDA", 10, 0, "!5213.18N/00855.03E#PHG5530 Digi Bad Salzuflen");
	Heard(20000, "520Y42", "DO7NW", 9, 1, "`$P:l!l>/]Auf dem Heimweg=");
	Heard(45000, "APRS", "DL2MK", 0, 1, "=5217.85N/00854.70E-QTH Minden, 438.800");
	Heard(65000, "APRS", "DB0MDN", 0, 0, ";N8schicht*111111z5218.04N/00854.92Er430.050 MHz");
	Heard(92000, "APRS", "DK3NE", 7, 0, "!5207.40N/00843.12E[Wandern im Teuto");
	gTimeSinceBoot = 104000;

	gAprsNewData = false;
	UI_DrawMain(false);
	Save(Dir, "ticker");
	for (int i = 0; i < 40; i++) {
		gTimeSinceBoot += 80;
		Task_AprsUi();
	}
	Save(Dir, "ticker-lauf");

	APRS_ListOpen();
	Save(Dir, "liste");
	APRS_ListKey(KEY_DOWN);
	APRS_ListKey(KEY_DOWN);
	Save(Dir, "liste-auswahl");
	APRS_ListKey(KEY_MENU);
	Save(Dir, "detail");
	APRS_ListKey(KEY_EXIT);
	APRS_ListKey(KEY_EXIT);

	gScreenMode = SCREEN_MENU;
	gN8Grid = true;
	gN8Group = 9;
	N8_DrawGrid();
	Save(Dir, "menue-aprs");
	gN8Grid = false;
	gMenuIndex = N8_GroupFirst(9) + 1;
	N8_DrawList();
	Save(Dir, "menue-system-aprs");
#endif
	return 0;
}
