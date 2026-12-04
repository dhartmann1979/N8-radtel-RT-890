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

#ifndef UI_N8_H
#define UI_N8_H

#include <stdbool.h>
#include <stdint.h>

// N8 palette (same as N8-GD-88): night, N8 blue #5ac8fa, white, grey
#define N8_NIGHT	COLOR_RGB( 1,  3,  2)	// #0a0e16
#define N8_BLUE		COLOR_RGB(11, 50, 31)	// #5ac8fa
#define N8_WHITE	COLOR_RGB(31, 63, 31)
#define N8_GREY		COLOR_RGB(17, 39, 22)	// #8a9bb0
#define N8_DEEP		COLOR_RGB( 2,  9,  7)	// #12243a – unselected tiles

typedef struct {
	uint8_t First;		// first menu index of the group
	const char *pName;
	const uint8_t *pIcon;	// N8_ICON_PX square, 2 bit (anti-aliased)
} N8_Group_t;

#define N8_GROUP_COUNT_ 10

extern bool gN8Grid;		// menu shows the tile grid (else the item list of gN8Group)
extern uint8_t gN8Group;

// drawing primitives
void N8_DrawBitmap(uint8_t X, uint8_t Top, const uint8_t *pBits, uint8_t W, uint8_t H, uint16_t Fg, uint16_t Bg);
void N8_DrawIcon(uint8_t X, uint8_t Top, const uint8_t *pIcon, uint16_t Fg, uint16_t Bg);
void N8_DrawCrescent(uint8_t Cx, uint8_t Cy, uint8_t R, uint16_t Color, uint16_t Bg);
void N8_DrawLogoSmall(uint8_t X, uint8_t Y, uint16_t Fg, uint16_t Bg);
void N8_DrawBanner(const char *pTitle);
void N8_DrawSplash(const char *pVariant, const char *pVersion);
void N8_DrawStatusLogo(void);

// menu
uint8_t N8_GroupOf(uint8_t MenuIndex);
uint8_t N8_GroupFirst(uint8_t Group);
uint8_t N8_GroupEnd(uint8_t Group);
const char *N8_GroupName(uint8_t Group);
void N8_DrawGrid(void);
void N8_DrawList(void);
void N8_DrawSettingTitle(void);

// S-meter
void N8_SmeterSample(uint16_t Rssi, uint8_t Vfo);
uint16_t N8_SmeterRssi(void);	// smoothed RSSI for the dBm / S text

// supplied by app/menu.c
const char *MENU_Name(uint8_t Index);
extern uint8_t gMenuIndex;
extern uint8_t gSettingsCount;

#endif
