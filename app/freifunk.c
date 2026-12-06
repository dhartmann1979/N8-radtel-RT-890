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

#include "app/freifunk.h"
#include "radio/settings.h"

// Freenet (Deutschland): 149,0250 / 149,0375 / 149,0500 / 149,0875 / 149,1000 / 149,1125 MHz
static const uint16_t Freenet[6] = { 2500, 3750, 5000, 8750, 10000, 11250 };	// offset from 149.000 MHz, 10 Hz

void FREIFUNK_Init(void)
{
	if (gExtendedSettings.FfMagic != FF_MAGIC) {
		gExtendedSettings.FfMagic = FF_MAGIC;
		gExtendedSettings.FfMode = 0;
		gExtendedSettings.FfUnused = 0;
		gExtendedSettings.FfPmrPercent = FF_PMR_DEFAULT;
		gExtendedSettings.FfFreenetPercent = FF_FREENET_DEFAULT;
	}
}

uint8_t FREIFUNK_Band(uint32_t Frequency)
{
	uint8_t i;

	// PMR446: 446,00625 MHz + n x 12,5 kHz, n = 0..15 (exakt auf dem Kanalraster)
	if (Frequency >= 44600625 && Frequency <= 44619375 && (Frequency - 44600625) % 1250 == 0) {
		return FF_BAND_PMR446;
	}
	for (i = 0; i < 6; i++) {
		if (Frequency == 14900000U + Freenet[i]) {
			return FF_BAND_FREENET;
		}
	}

	return FF_BAND_NONE;
}

uint8_t FREIFUNK_LimitBias(uint8_t Bias, uint8_t Band)
{
	uint8_t Percent = Band == FF_BAND_PMR446 ? gExtendedSettings.FfPmrPercent : gExtendedSettings.FfFreenetPercent;

	if (Percent == 0 || Percent > 100) {
		Percent = Band == FF_BAND_PMR446 ? FF_PMR_DEFAULT : FF_FREENET_DEFAULT;
	}

	return (uint8_t)(((uint16_t)Bias * Percent) / 100);
}
