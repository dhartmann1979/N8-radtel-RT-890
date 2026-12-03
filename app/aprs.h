/* N8-RT-890 – APRS-Empfang für das Radtel RT-890
 * Copyright 2026 Die N8schicht
 *
 * Empfangsverfahren (BK4819-FSK-Einheit als Bit-Schieber, Dekodierung in
 * Software) und Positions-Parser nach nsnw/uv-k5-aprs (Apache-2.0).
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

#ifndef APP_APRS_H
#define APP_APRS_H

#include <stdbool.h>
#include <stdint.h>

#define APRS_MAX_STATIONS	12
#define APRS_CALL_LEN		10	// "DB0ABC-15" + NUL
#define APRS_COMMENT_LEN	40
#define APRS_MAX_FRAME		330

// Positions in hundredths of an arc minute (1 degree = 6000), N/E positive.
#define APRS_NO_POS		INT32_MIN

typedef struct {
	char     Call[APRS_CALL_LEN];
	char     Comment[APRS_COMMENT_LEN];
	int32_t  Lat;
	int32_t  Lon;
	uint32_t HeardMs;	// gTimeSinceBoot at the last packet
	uint16_t Packets;
	char     SymTable;
	char     Symbol;
	bool     Direct;	// last packet not digipeated
} APRS_Station_t;

typedef struct {
	uint8_t  PrevTone;
	uint8_t  Pattern;
	int16_t  BitCount;
	uint8_t  Acc;
	uint16_t Len;
	uint8_t  Frame[APRS_MAX_FRAME];
} APRS_Rx_t;

extern APRS_Station_t gAprsStations[APRS_MAX_STATIONS];
extern uint8_t gAprsStationCount;
extern uint16_t gAprsPackets;
#if defined(ENABLE_APRS) || defined(APRS_HOST_TEST)
extern bool gAprsActive;
#endif
extern bool gAprsNewData;	// set on every decoded packet, cleared by the UI

// --- decoder / parser (also built on the PC for tests) ---
uint16_t APRS_Crc(const uint8_t *p, uint16_t n);
void APRS_RxReset(APRS_Rx_t *rx);
void APRS_PushToneBit(APRS_Rx_t *rx, uint8_t Tone);
void APRS_OnFrame(const uint8_t *pFrame, uint16_t Len);	// valid frame, FCS stripped
void APRS_ParseFrame(const uint8_t *pFrame, uint16_t Len, APRS_Station_t *pSt);
bool APRS_LocatorToPos(const char *pLoc, int32_t *pLat, int32_t *pLon);
uint32_t APRS_Distance(int32_t Lat0, int32_t Lon0, int32_t Lat1, int32_t Lon1, uint16_t *pBearing);
const char *APRS_Compass(uint16_t Bearing);
char *APRS_FormatDistance(char *p, uint32_t Metres);
char *APRS_FormatDegrees(char *p, int32_t Value, char Pos, char Neg);
char *APRS_FormatStation(char *p, const APRS_Station_t *pSt, bool bWithComment);
bool APRS_HaveQth(void);
uint32_t APRS_Now(void);
uint8_t APRS_StrLen(const char *s);

// --- radio side ---
#if defined(ENABLE_APRS) || defined(APRS_HOST_TEST)
void APRS_Init(void);
void APRS_Enable(bool bEnable);
void APRS_Poll(void);
void Task_APRS(void);
#else
	#define gAprsActive false
	static inline void APRS_Init(void) {}
	static inline void APRS_Enable(bool bEnable) { (void)bEnable; }
	static inline void APRS_Poll(void) {}
	static inline void Task_APRS(void) {}
#endif

#endif
