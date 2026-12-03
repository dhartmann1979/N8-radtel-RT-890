/* N8-RT-890 – APRS-Anzeige (Ticker, Stationsliste)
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

#ifndef UI_APRS_H
#define UI_APRS_H

#include <stdbool.h>
#include <stdint.h>

#define N8_BLUE		COLOR_RGB( 1, 33, 31)	// #0A84FF
#define N8_YELLOW	COLOR_RGB(31, 53,  1)	// #FFD60A
#define N8_NIGHT	COLOR_RGB( 1,  8,  9)	// night blue title bars

void UI_DrawN8Splash(void);

#ifdef ENABLE_APRS
extern bool gAprsPanelDirty;	// the panel area was wiped: redraw it from Task_AprsUi

bool UI_AprsPanelWanted(uint8_t Vfo);
void UI_AprsDrawPanel(void);
void Task_AprsUi(void);
void APRS_ListOpen(void);
void APRS_ListKey(uint8_t Key);
#else
	static inline bool UI_AprsPanelWanted(uint8_t Vfo) { (void)Vfo; return false; }
	static inline void Task_AprsUi(void) {}
#endif

#endif
