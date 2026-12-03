/* N8-RT-890 – APRS-Empfang für das Radtel RT-890
 * Copyright 2026 Die N8schicht
 *
 * Empfangsverfahren (BK4819-FSK-Einheit als Bit-Schieber, Dekodierung in
 * Software), HDLC-Empfänger und Positions-Parser nach nsnw/uv-k5-aprs
 * (Apache-2.0), dort wiederum nach dem Vorbild von Dire Wolf (hdlc_rec.c).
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

#ifndef APRS_HOST_TEST
	#include "app/radio.h"
	#include "driver/beep.h"
	#include "driver/bk4819.h"
	#include "helper/helper.h"
	#include "misc.h"
	#include "radio/scheduler.h"
	#include "radio/settings.h"
	#include "task/keyaction.h"
#else
	extern uint32_t gTimeSinceBoot;
	extern char gTestLocator[6];
#endif

APRS_Station_t gAprsStations[APRS_MAX_STATIONS];
uint8_t gAprsStationCount;
uint16_t gAprsPackets;
bool gAprsActive;
bool gAprsNewData;

// Small replacements: newlib's strlen/strcmp/memmove cost over 1 kB of flash.
uint8_t APRS_StrLen(const char *s)
{
	uint8_t n = 0;

	while (s[n]) {
		n++;
	}
	return n;
}

static bool StrEq(const char *a, const char *b)
{
	while (*a && *a == *b) {
		a++;
		b++;
	}
	return *a == *b;
}

uint32_t APRS_Now(void)
{
	return gTimeSinceBoot;
}

// ---------------------------------------------------------------- HDLC / AX.25

uint16_t APRS_Crc(const uint8_t *p, uint16_t n)
{
	uint16_t Crc = 0xFFFF;

	while (n--) {
		Crc ^= *p++;
		for (uint8_t i = 0; i < 8; i++) {
			Crc = (Crc & 1) ? (Crc >> 1) ^ 0x8408 : Crc >> 1;
		}
	}

	return Crc ^ 0xFFFF;
}

void APRS_RxReset(APRS_Rx_t *rx)
{
	rx->PrevTone = 0;
	rx->Pattern = 0;
	rx->BitCount = -1;
	rx->Acc = 0;
	rx->Len = 0;
}

// One raw tone bit (before NRZI decoding) from the BK4819 FSK FIFO.
void APRS_PushToneBit(APRS_Rx_t *rx, uint8_t Tone)
{
	uint8_t Bit;

	Tone &= 1;
	Bit = (Tone == rx->PrevTone);		// NRZI: no change = 1
	rx->PrevTone = Tone;
	rx->Pattern = (uint8_t)((rx->Pattern >> 1) | (Bit << 7));

	if (rx->Pattern == 0x7E) {		// flag: end of a frame, start of the next
		// The flag's first 7 bits are already in Acc: a byte-aligned frame leaves exactly 7.
		if (rx->BitCount == 7 && rx->Len >= 17) {
			const uint16_t Body = rx->Len - 2;
			const uint16_t Fcs = rx->Frame[Body] | (rx->Frame[Body + 1] << 8);

			if (APRS_Crc(rx->Frame, Body) == Fcs) {
				APRS_OnFrame(rx->Frame, Body);
			}
		}
		rx->BitCount = 0;
		rx->Acc = 0;
		rx->Len = 0;
		return;
	}
	if (rx->Pattern == 0xFE) {		// seven ones: abort / noise
		rx->BitCount = -1;
		rx->Len = 0;
		return;
	}
	if ((rx->Pattern & 0xFC) == 0x7C) {	// zero after five ones: stuffed bit
		return;
	}
	if (rx->BitCount < 0) {
		return;
	}

	rx->Acc = (uint8_t)((rx->Acc >> 1) | (Bit << 7));
	if (++rx->BitCount == 8) {
		rx->BitCount = 0;
		if (rx->Len < APRS_MAX_FRAME) {
			rx->Frame[rx->Len++] = rx->Acc;
		} else {
			rx->BitCount = -1;
			rx->Len = 0;
		}
	}
}

// ---------------------------------------------------------------- APRS parsing

static bool IsDigit(uint8_t c)
{
	return c >= '0' && c <= '9';
}

static int32_t Digits(const uint8_t *p, uint8_t n)
{
	int32_t v = 0;

	while (n--) {
		uint8_t c = *p++;

		if (c == ' ') {		// position ambiguity
			c = '0';
		}
		if (!IsDigit(c)) {
			return -1;
		}
		v = v * 10 + (c - '0');
	}

	return v;
}

static int32_t Base91(const uint8_t *p)
{
	int32_t v = 0;

	for (uint8_t i = 0; i < 4; i++) {
		if (p[i] < 33 || p[i] > 123) {
			return -1;
		}
		v = v * 91 + (p[i] - 33);
	}

	return v;
}

// "DDMM.hhN/DDDMM.hhE>" (19 bytes)
static bool ParsePlain(const uint8_t *p, const uint8_t *pEnd, APRS_Station_t *pSt)
{
	int32_t a, b, c, d, e, f;

	if (pEnd - p < 19 || p[4] != '.' || p[14] != '.') {
		return false;
	}
	a = Digits(p, 2);
	b = Digits(p + 2, 2);
	c = Digits(p + 5, 2);
	d = Digits(p + 9, 3);
	e = Digits(p + 12, 2);
	f = Digits(p + 15, 2);
	if ((a | b | c | d | e | f) < 0) {
		return false;
	}
	if ((p[7] != 'N' && p[7] != 'S') || (p[17] != 'E' && p[17] != 'W')) {
		return false;
	}
	pSt->Lat = a * 6000 + b * 100 + c;
	pSt->Lon = d * 6000 + e * 100 + f;
	if (p[7] == 'S') {
		pSt->Lat = -pSt->Lat;
	}
	if (p[17] == 'W') {
		pSt->Lon = -pSt->Lon;
	}
	pSt->SymTable = (char)p[8];
	pSt->Symbol = (char)p[18];

	return true;
}

// table + YYYY + XXXX (base 91) + symbol + cs + T (13 bytes)
static bool ParseCompressed(const uint8_t *p, const uint8_t *pEnd, APRS_Station_t *pSt)
{
	int32_t y, x;

	if (pEnd - p < 13) {
		return false;
	}
	y = Base91(p + 1);
	x = Base91(p + 5);
	if (y < 0 || x < 0) {
		return false;
	}
	// lat = 90 - y / 380926 deg, lon = -180 + x / 190463 deg (32-bit safe split)
	pSt->Lat = 90 * 6000 - ((y / 380926) * 6000 + ((y % 380926) * 6000 + 190463) / 380926);
	pSt->Lon = -180 * 6000 + (x / 190463) * 6000 + ((x % 190463) * 6000 + 95231) / 190463;
	pSt->SymTable = (char)p[0];
	pSt->Symbol = (char)p[9];

	return true;
}

// Mic-E: latitude in the destination address, longitude in the info field.
static bool ParseMicE(const uint8_t *pDest, const uint8_t *p, const uint8_t *pEnd, APRS_Station_t *pSt)
{
	uint8_t Lat[6];
	bool bNorth = false, bOffset = false, bWest = false;
	int32_t LonDeg, LonMin, LonHun;

	if (pEnd - p < 8) {
		return false;
	}
	for (uint8_t i = 0; i < 6; i++) {
		const char c = (char)(pDest[i] >> 1);
		bool bHigh = false;
		uint8_t d;

		if (c >= '0' && c <= '9') {
			d = c - '0';
		} else if (c >= 'A' && c <= 'J') {
			d = c - 'A';
		} else if (c >= 'P' && c <= 'Y') {
			d = c - 'P';
			bHigh = true;
		} else if (c == 'K' || c == 'L') {
			d = 0;
		} else if (c == 'Z') {
			d = 0;
			bHigh = true;
		} else {
			return false;
		}
		Lat[i] = d;
		if (i == 3) {
			bNorth = bHigh;
		} else if (i == 4) {
			bOffset = bHigh;
		} else if (i == 5) {
			bWest = bHigh;
		}
	}
	if (Lat[0] * 10 + Lat[1] > 90 || Lat[2] * 10 + Lat[3] > 59) {
		return false;
	}

	LonDeg = p[0] - 28 + (bOffset ? 100 : 0);
	if (LonDeg >= 180 && LonDeg <= 189) {
		LonDeg -= 80;
	} else if (LonDeg >= 190 && LonDeg <= 199) {
		LonDeg -= 190;
	}
	LonMin = p[1] - 28;
	if (LonMin >= 60) {
		LonMin -= 60;
	}
	LonHun = p[2] - 28;
	if (LonDeg < 0 || LonDeg > 179 || LonMin < 0 || LonMin > 59 || LonHun < 0 || LonHun > 99) {
		return false;
	}

	pSt->Lat = (Lat[0] * 10 + Lat[1]) * 6000 + (Lat[2] * 10 + Lat[3]) * 100 + Lat[4] * 10 + Lat[5];
	pSt->Lon = LonDeg * 6000 + LonMin * 100 + LonHun;
	if (!bNorth) {
		pSt->Lat = -pSt->Lat;
	}
	if (bWest) {
		pSt->Lon = -pSt->Lon;
	}
	pSt->Symbol = (char)p[6];
	pSt->SymTable = (char)p[7];

	return true;
}

static void CopyText(const uint8_t *p, const uint8_t *pEnd, char *pOut, uint8_t Max)
{
	uint8_t n = 0;

	while (p < pEnd && *p == ' ') {
		p++;
	}
	for (; p < pEnd && n < Max - 1; p++) {
		if (*p >= 0x20 && *p < 0x7F) {
			pOut[n++] = (char)*p;
		}
	}
	while (n && pOut[n - 1] == ' ') {
		n--;
	}
	pOut[n] = 0;
}

static void FormatCall(const uint8_t *pAddr, char *pOut)
{
	uint8_t Ssid;

	for (uint8_t i = 0; i < 6; i++) {
		const char c = (char)(pAddr[i] >> 1);

		if (c > ' ') {
			*pOut++ = c;
		}
	}
	Ssid = (pAddr[6] >> 1) & 0x0F;
	if (Ssid) {
		*pOut++ = '-';
		if (Ssid >= 10) {
			*pOut++ = '1';
		}
		*pOut++ = (char)('0' + Ssid % 10);
	}
	*pOut = 0;
}

void APRS_ParseFrame(const uint8_t *pFrame, uint16_t Len, APRS_Station_t *pSt)
{
	uint16_t Pos = 0;
	const uint8_t *pInfo;
	const uint8_t *pEnd = pFrame + Len;
	const uint8_t *p;
	const uint8_t *pRest;
	bool bPos = false;

	memset(pSt, 0, sizeof(*pSt));
	pSt->Lat = APRS_NO_POS;
	pSt->Lon = APRS_NO_POS;
	pSt->Direct = true;
	if (Len < 16) {
		return;
	}
	FormatCall(pFrame + 7, pSt->Call);

	// address field: destination, source, up to 8 digipeaters
	while (Pos + 7 <= Len && !(pFrame[Pos + 6] & 1)) {
		Pos += 7;
		if (Pos >= 14 && Pos + 7 <= Len && (pFrame[Pos + 6] & 0x80)) {	// H bit: repeated by a digi
			pSt->Direct = false;
		}
	}
	Pos += 7 + 2;		// last address, control, PID
	if (Pos >= Len) {
		return;
	}

	pInfo = pFrame + Pos;
	p = pInfo + 1;
	pRest = pInfo;

	switch (pInfo[0]) {
	case '!': case '=': case '/': case '@':
		if (pInfo[0] == '/' || pInfo[0] == '@') {	// 7-char timestamp
			p += 7;
		}
		if (p < pEnd && (IsDigit(*p) || *p == ' ')) {
			bPos = ParsePlain(p, pEnd, pSt);
			pRest = p + 19;
			if (bPos && pEnd - pRest >= 7 && pRest[3] == '/') {	// skip course/speed
				pRest += 7;
			}
		} else {
			bPos = ParseCompressed(p, pEnd, pSt);
			pRest = p + 13;
		}
		break;

	case '`': case '\'': case 0x1C: case 0x1D:
		bPos = ParseMicE(pFrame, p, pEnd, pSt);
		pRest = p + 8;
		if (bPos && pRest < pEnd && (*pRest == '>' || *pRest == ']')) {
			pRest++;	// Kenwood marker, trailing '=' / '^'
			if (pEnd[-1] == '=' || pEnd[-1] == '^') {
				pEnd--;
			}
		}
		if (bPos && pEnd - pRest >= 4 && pRest[3] == '}') {	// Mic-E altitude
			pRest += 4;
		}
		break;

	case ';':		// object: name, live flag, timestamp, position
		if (pEnd - p >= 17 + 13) {
			pSt->Comment[0] = 0;
			bPos = (IsDigit(p[17]) || p[17] == ' ') ? ParsePlain(p + 17, pEnd, pSt) : ParseCompressed(p + 17, pEnd, pSt);
			if (bPos) {
				uint8_t n = 0;
				const uint8_t *q;

				pRest = p + 17 + (IsDigit(p[17]) || p[17] == ' ' ? 19 : 13);
				for (q = p; q < p + 9 && *q != ' '; q++) {
					pSt->Comment[n++] = (char)*q;
				}
				pSt->Comment[n++] = ':';
				pSt->Comment[n++] = ' ';
				CopyText(pRest, pEnd, pSt->Comment + n, APRS_COMMENT_LEN - n);
				return;
			}
		}
		break;

	case ':':		// message / bulletin ":ADDRESSEE:text" -> "@ADDRESSEE: text"
		if (pEnd - p >= 10 && p[9] == ':') {
			uint8_t n = 0;

			pSt->Comment[n++] = '@';
			for (const uint8_t *q = p; q < p + 9 && *q != ' '; q++) {
				pSt->Comment[n++] = (char)*q;
			}
			pSt->Comment[n++] = ':';
			pSt->Comment[n++] = ' ';
			CopyText(p + 10, pEnd, pSt->Comment + n, APRS_COMMENT_LEN - n);
			return;
		}
		// fall through
	case '>':		// status
		pRest = p;
		break;

	default:
		break;
	}

	if (!bPos) {
		pSt->Lat = APRS_NO_POS;
		pSt->Lon = APRS_NO_POS;
		if (pRest != p) {	// unparsable position: show the raw info field
			pRest = pInfo;
		}
	}
	if (pRest <= pEnd) {
		CopyText(pRest, pEnd, pSt->Comment, APRS_COMMENT_LEN);
	}
}

void APRS_OnFrame(const uint8_t *pFrame, uint16_t Len)
{
	APRS_Station_t St;
	uint8_t i;
	bool bNew;

	APRS_ParseFrame(pFrame, Len, &St);
	if (!St.Call[0]) {
		return;
	}

	for (i = 0; i < gAprsStationCount; i++) {
		if (StrEq(gAprsStations[i].Call, St.Call)) {
			break;
		}
	}
	bNew = (i == gAprsStationCount);
	if (bNew) {
		if (gAprsStationCount < APRS_MAX_STATIONS) {
			gAprsStationCount++;
		} else {
			i = APRS_MAX_STATIONS - 1;	// drop the oldest
		}
		St.Packets = 1;
	} else {
		St.Packets = gAprsStations[i].Packets + 1;
		if (St.Lat == APRS_NO_POS) {	// status / message: keep the last position
			St.Lat = gAprsStations[i].Lat;
			St.Lon = gAprsStations[i].Lon;
			St.SymTable = gAprsStations[i].SymTable;
			St.Symbol = gAprsStations[i].Symbol;
		}
		if (!St.Comment[0]) {
			memcpy(St.Comment, gAprsStations[i].Comment, APRS_COMMENT_LEN);
		}
	}
	St.HeardMs = APRS_Now();

	// most recently heard first
	for (; i > 0; i--) {
		gAprsStations[i] = gAprsStations[i - 1];
	}
	gAprsStations[0] = St;
	gAprsPackets++;
	gAprsNewData = true;

#ifndef APRS_HOST_TEST
	if (bNew && gExtendedSettings.AprsBeep) {
		SCREEN_TurnOn();
		BEEP_Play(1200, 2, 60);
	}
#endif
}

// ---------------------------------------------------------------- geography

bool APRS_LocatorToPos(const char *pLoc, int32_t *pLat, int32_t *pLon)
{
	char c[6];

	for (uint8_t i = 0; i < 6; i++) {
		c[i] = pLoc[i];
		if (c[i] >= 'a' && c[i] <= 'z') {
			c[i] -= 32;
		}
	}
	if (c[0] < 'A' || c[0] > 'R' || c[1] < 'A' || c[1] > 'R' || !IsDigit(c[2]) || !IsDigit(c[3])) {
		return false;
	}
	*pLon = ((c[0] - 'A') * 20 + (c[2] - '0') * 2 - 180) * 6000;
	*pLat = ((c[1] - 'A') * 10 + (c[3] - '0') - 90) * 6000;
	if (c[4] >= 'A' && c[4] <= 'X' && c[5] >= 'A' && c[5] <= 'X') {
		*pLon += (c[4] - 'A') * 500 + 250;	// 5' sub-squares, centre
		*pLat += (c[5] - 'A') * 250 + 125;	// 2.5'
	} else {
		*pLon += 6000;		// centre of the 2 x 1 degree square
		*pLat += 3000;
	}

	return true;
}

bool APRS_HaveQth(void)
{
	int32_t a, b;

#ifndef APRS_HOST_TEST
	return APRS_LocatorToPos(gExtendedSettings.AprsLocator, &a, &b);
#else
	return APRS_LocatorToPos(gTestLocator, &a, &b);
#endif
}

// cos(d) for d = 0..90 degrees in steps of 5, Q15
static const uint16_t CosTable[19] = {
	32768, 32643, 32270, 31651, 30792, 29698, 28378, 26842, 25102, 23170,
	21063, 18795, 16384, 13848, 11207,  8481,  5690,  2856,     0,
};

static uint32_t Isqrt(uint64_t v)
{
	uint64_t r = 0, Bit = (uint64_t)1 << 62;

	while (Bit > v) {
		Bit >>= 2;
	}
	while (Bit) {
		if (v >= r + Bit) {
			v -= r + Bit;
			r = (r >> 1) + Bit;
		} else {
			r >>= 1;
		}
		Bit >>= 2;
	}

	return (uint32_t)r;
}

// Flat-earth approximation, plenty for VHF ranges. Returns metres.
uint32_t APRS_Distance(int32_t Lat0, int32_t Lon0, int32_t Lat1, int32_t Lon1, uint16_t *pBearing)
{
	int32_t dLat = Lat1 - Lat0;
	int32_t dLon = Lon1 - Lon0;
	int32_t Mean = (Lat0 + Lat1) / 2;
	uint32_t Deg, Cos, ax, ay, a;
	int32_t x, y;

	if (dLon > 180 * 6000) {
		dLon -= 360 * 6000;
	} else if (dLon < -180 * 6000) {
		dLon += 360 * 6000;
	}
	if (Mean < 0) {
		Mean = -Mean;
	}
	Deg = (uint32_t)Mean / 30000;		// 5 degree steps
	if (Deg >= 18) {
		Cos = 0;
	} else {
		Cos = CosTable[Deg] - (CosTable[Deg] - CosTable[Deg + 1]) * ((uint32_t)Mean % 30000) / 30000;
	}

	// 0.01' of latitude = 18.52 m
	y = dLat * 463 / 25;
	x = (int32_t)(((int64_t)(dLon * 463 / 25) * Cos) >> 15);
	ax = (uint32_t)(x < 0 ? -x : x);
	ay = (uint32_t)(y < 0 ? -y : y);

	if (pBearing) {
		uint32_t sx = ax, sy = ay, z;

		while (sx > 0xFFFF || sy > 0xFFFF) {
			sx >>= 1;
			sy >>= 1;
		}
		// atan(z) ~ 45 z + 15.64 z (1 - z) degrees for 0 <= z <= 1 (Q15)
		if (sx == 0 && sy == 0) {
			a = 0;
		} else if (sx >= sy) {
			z = (sy << 15) / sx;
			a = 9000 - ((4500 * z + ((1564 * z) >> 15) * (32768 - z)) >> 15);
		} else {
			z = (sx << 15) / sy;
			a = (4500 * z + ((1564 * z) >> 15) * (32768 - z)) >> 15;
		}
		if (y < 0) {
			a = 18000 - a;
		}
		if (x < 0) {
			a = 36000 - a;
		}
		*pBearing = (uint16_t)(((a + 50) / 100) % 360);
	}

	return Isqrt((uint64_t)ax * ax + (uint64_t)ay * ay);
}

const char *APRS_Compass(uint16_t Bearing)
{
	static const char Names[8][3] = { "N", "NO", "O", "SO", "S", "SW", "W", "NW" };

	return Names[((Bearing % 360) * 2 + 45) / 90 % 8];
}

static char *PutNum(char *p, uint32_t v)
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

	return p;
}

char *APRS_FormatDistance(char *p, uint32_t m)
{
	if (m < 1000) {
		p = PutNum(p, m);
		*p++ = 'm';
		return p;
	}
	if (m < 99950) {	// 1,0 .. 99,9 km
		const uint32_t Tenths = (m + 50) / 100;

		p = PutNum(p, Tenths / 10);
		*p++ = ',';
		*p++ = (char)('0' + Tenths % 10);
	} else {
		p = PutNum(p, (m + 500) / 1000);
	}
	*p++ = 'k';
	*p++ = 'm';

	return p;
}

// 5217.28 hundredths of a minute -> "52.288N"
char *APRS_FormatDegrees(char *p, int32_t v, char Pos, char Neg)
{
	const char Hemi = v < 0 ? Neg : Pos;
	uint32_t Milli;

	if (v < 0) {
		v = -v;
	}
	Milli = ((uint32_t)v * 10 + 30) / 60;	// thousandths of a degree
	p = PutNum(p, Milli / 1000);
	*p++ = '.';
	Milli %= 1000;
	*p++ = (char)('0' + Milli / 100);
	*p++ = (char)('0' + Milli / 10 % 10);
	*p++ = (char)('0' + Milli % 10);
	*p++ = Hemi;

	return p;
}

// "DB0ABC-10 12,3km NO Kommentar" (or the position without a QTH)
char *APRS_FormatStation(char *p, const APRS_Station_t *pSt, bool bWithComment)
{
	int32_t Lat, Lon;
	const char *s;

	for (s = pSt->Call; *s; s++) {
		*p++ = *s;
	}
	if (pSt->Lat != APRS_NO_POS) {
		*p++ = ' ';
#ifndef APRS_HOST_TEST
		if (APRS_LocatorToPos(gExtendedSettings.AprsLocator, &Lat, &Lon)) {
#else
		if (APRS_LocatorToPos(gTestLocator, &Lat, &Lon)) {
#endif
			uint16_t Bearing;

			p = APRS_FormatDistance(p, APRS_Distance(Lat, Lon, pSt->Lat, pSt->Lon, &Bearing));
			*p++ = ' ';
			for (s = APRS_Compass(Bearing); *s; s++) {
				*p++ = *s;
			}
		} else {
			p = APRS_FormatDegrees(p, pSt->Lat, 'N', 'S');
			*p++ = ' ';
			p = APRS_FormatDegrees(p, pSt->Lon, 'E', 'W');
		}
	}
	if (bWithComment && pSt->Comment[0]) {
		*p++ = ' ';
		for (s = pSt->Comment; *s; s++) {
			*p++ = *s;
		}
	}
	*p = 0;

	return p;
}

// ---------------------------------------------------------------- BK4819 side

#if !defined(APRS_HOST_TEST) && defined(ENABLE_APRS)

#define IRQ_FSK_RX_SYNC		(1U << 1)
#define IRQ_FIFO_ALMOST_FULL	(1U << 12)
#define IRQ_FSK_RX_FINISHED	(1U << 13)
#define IRQ_MASK		(IRQ_FSK_RX_SYNC | IRQ_FIFO_ALMOST_FULL | IRQ_FSK_RX_FINISHED)
#define REG_58_APRS		0x33C3	// TX mode 1, RX mode 4, RX gain 3, preamble 3, RX BW 1, FSK on

static APRS_Rx_t Rx;
static bool bReceiving;
static uint32_t LastActivity;
static uint32_t LastCheck;

static void Arm(void)
{
	BK4819_WriteRegister(0x59, 0x4068);	// clear RX FIFO
	BK4819_WriteRegister(0x59, 0x1068);	// FSK RX on, no scrambler, 4 sync bytes
	bReceiving = false;
}

static void Configure(void)
{
	BK4819_WriteRegister(0x3F, 0x0000);
	BK4819_WriteRegister(0x58, REG_58_APRS);
	BK4819_WriteRegister(0x72, 0x3065);	// 1200 Bd
	BK4819_WriteRegister(0x5A, 0xFEFE);	// sync word = NRZI image of 0x7E flags
	BK4819_WriteRegister(0x5B, 0xFEFE);
	BK4819_WriteRegister(0x5C, 0xAA30);	// chip CRC off
	BK4819_WriteRegister(0x5D, 0xFF00);	// 256 byte packets
	Arm();
	BK4819_WriteRegister(0x02, 0x0000);
	BK4819_WriteRegister(0x3F, IRQ_MASK);
	APRS_RxReset(&Rx);
}

static void ReadFifo(void)
{
	for (uint8_t i = 0; i < 4; i++) {
		const uint16_t Word = BK4819_ReadRegister(0x5F);
		const uint8_t Bytes[2] = { (uint8_t)Word, (uint8_t)(Word >> 8) };

		// low byte first, MSB first within each byte
		for (uint8_t b = 0; b < 2; b++) {
			for (int8_t j = 7; j >= 0; j--) {
				APRS_PushToneBit(&Rx, (Bytes[b] >> j) & 1);
			}
		}
	}
	LastActivity = APRS_Now();
}

void APRS_Init(void)
{
	if (gExtendedSettings.AprsMagic != 0xA5) {
		gExtendedSettings.AprsMagic = 0xA5;
		gExtendedSettings.AprsEnabled = 0;
		gExtendedSettings.AprsBeep = 1;
		memset(gExtendedSettings.AprsLocator, ' ', sizeof(gExtendedSettings.AprsLocator));
		gExtendedSettings.KeyShortcut[12] = ACTION_APRS_LIST;	// MENU long: station list
		SETTINGS_SaveGlobals();
	}
	if (gExtendedSettings.AprsEnabled) {
		APRS_Enable(true);
	}
}

void APRS_Enable(bool bEnable)
{
	gAprsActive = bEnable;
	if (bEnable) {
		gIdleMode = IDLE_MODE_OFF;
		RADIO_DisableSaveMode();
		RADIO_Tune(gSettings.CurrentVfo);
		Configure();
	} else {
		BK4819_WriteRegister(0x3F, 0x0000);
		BK4819_WriteRegister(0x58, 0x0000);
		BK4819_WriteRegister(0x59, 0x0028);
		RADIO_Tune(gSettings.CurrentVfo);
	}
	gAprsNewData = true;
}

void APRS_Poll(void)
{
	uint8_t n;

	if (!gAprsActive || gRadioMode == RADIO_MODE_TX || gSaveMode) {
		return;
	}

	for (n = 0; n < 4 && (BK4819_ReadRegister(0x0C) & 1); n++) {
		uint16_t Status;

		BK4819_WriteRegister(0x02, 0);
		Status = BK4819_ReadRegister(0x02);

		if (Status & IRQ_FSK_RX_SYNC) {
			APRS_RxReset(&Rx);
			bReceiving = true;
			LastActivity = APRS_Now();
		}
		if (Status & IRQ_FIFO_ALMOST_FULL) {
			ReadFifo();
		}
		if (Status & IRQ_FSK_RX_FINISHED) {
			Arm();
		}
	}
}

void Task_APRS(void)
{
	uint32_t Now;

	if (!gAprsActive || gRadioMode == RADIO_MODE_TX) {
		return;
	}
	APRS_Poll();

	Now = APRS_Now();
	// The byte counter can stall when the carrier drops: flush and re-arm.
	if (bReceiving && Now - LastActivity > 700) {
		ReadFifo();
		Arm();
	}
	// Other code (beeps, DTMF, roger ID, retuning) may touch the FSK registers.
	if (Now - LastCheck > 500) {
		LastCheck = Now;
		// Every writer of REG_59 (DTMF, roger ID, reset) also rewrites REG_3F.
		if (BK4819_ReadRegister(0x58) != REG_58_APRS
				|| BK4819_ReadRegister(0x72) != 0x3065
				|| (BK4819_ReadRegister(0x3F) & IRQ_MASK) != IRQ_MASK) {
			Configure();
		}
	}
}

#endif
