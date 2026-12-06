/* Copyright 2026 Die N8schicht
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

#ifndef APP_FREIFUNK_H
#define APP_FREIFUNK_H

#include <stdbool.h>
#include <stdint.h>
#include "radio/settings.h"

// Funkmodus: AFU = Amateurfunk, Senden wie bisher (nur durch die Bandfreigaben des Geräts begrenzt).
// Freifunk = Senden nur auf den 16 PMR446- und 6 Freenet-Kanälen, nur FM schmal, Leistung begrenzt.
// Das RT-890 kann nur analog senden (Funkchip BK4819), DMR gibt es auf diesem Gerät in keinem Modus.

#define FF_MAGIC		0x5A
#define FF_PMR_DEFAULT		50	// % of the calibrated "Niedrig" PA bias
#define FF_FREENET_DEFAULT	100

enum {
	FF_BAND_NONE = 0,
	FF_BAND_PMR446,
	FF_BAND_FREENET,
};

#define FREIFUNK_ACTIVE() (gExtendedSettings.FfMagic == FF_MAGIC && gExtendedSettings.FfMode)

void FREIFUNK_Init(void);
uint8_t FREIFUNK_Band(uint32_t Frequency);	// 10 Hz units
uint8_t FREIFUNK_LimitBias(uint8_t Bias, uint8_t Band);

#endif
