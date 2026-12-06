// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Die N8schicht
// Funkmodus Freifunk am PC: welche Frequenzen dürfen senden, wie stark wird der PA-Bias begrenzt.
// cc -I. -Itests/freifunk_host -o t tests/freifunk_host/test_freifunk.c app/freifunk.c && ./t
#include <stdio.h>
#include "app/freifunk.h"

gExtendedSettings_t gExtendedSettings;
static int Fail;
#define CHECK(c) do { if (!(c)) { printf("FEHLER Zeile %d: %s\n", __LINE__, #c); Fail++; } } while (0)

int main(void)
{
	CHECK(!FREIFUNK_ACTIVE());	// frisch: kein Magic -> AFU
	gExtendedSettings.FfMode = 1;
	CHECK(!FREIFUNK_ACTIVE());	// ohne Magic nie Freifunk (ungelöschter Flash = 0xFF)
	FREIFUNK_Init();
	CHECK(!FREIFUNK_ACTIVE() && gExtendedSettings.FfPmrPercent == 50 && gExtendedSettings.FfFreenetPercent == 100);
	gExtendedSettings.FfMode = 1;
	CHECK(FREIFUNK_ACTIVE());

	for (int n = 0; n < 16; n++) {
		CHECK(FREIFUNK_Band(44600625 + n * 1250) == FF_BAND_PMR446);
	}
	CHECK(FREIFUNK_Band(44600000) == FF_BAND_NONE);
	CHECK(FREIFUNK_Band(44620625) == FF_BAND_NONE);	// PMR-Kanal 17 gibt es nicht
	CHECK(FREIFUNK_Band(44600625 + 625) == FF_BAND_NONE);	// neben dem Raster
	const unsigned fn[6] = { 14902500, 14903750, 14905000, 14908750, 14910000, 14911250 };
	for (int i = 0; i < 6; i++) {
		CHECK(FREIFUNK_Band(fn[i]) == FF_BAND_FREENET);
	}
	CHECK(FREIFUNK_Band(14906250) == FF_BAND_NONE);
	CHECK(FREIFUNK_Band(14550000) == FF_BAND_NONE);	// 2 m Amateurfunk
	CHECK(FREIFUNK_Band(43350000) == FF_BAND_NONE);	// 70 cm Amateurfunk

	CHECK(FREIFUNK_LimitBias(40, FF_BAND_PMR446) == 20);
	CHECK(FREIFUNK_LimitBias(40, FF_BAND_FREENET) == 40);
	gExtendedSettings.FfPmrPercent = 0;	// ungültig -> Vorgabe
	CHECK(FREIFUNK_LimitBias(40, FF_BAND_PMR446) == 20);
	gExtendedSettings.FfFreenetPercent = 200;
	CHECK(FREIFUNK_LimitBias(40, FF_BAND_FREENET) == 40);
	gExtendedSettings.FfFreenetPercent = 25;
	CHECK(FREIFUNK_LimitBias(40, FF_BAND_FREENET) == 10);

	printf(Fail ? "%d Fehler\n" : "Freifunk: alle Prüfungen bestanden\n", Fail);
	return Fail != 0;
}
