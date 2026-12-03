/* Host test for the N8-RT-890 APRS decoder: AX.25 frames are HDLC/NRZI
 * encoded into the raw tone-bit stream the BK4819 FSK FIFO delivers and
 * fed through APRS_PushToneBit, then the station table is checked.
 *
 *   cc -I../.. -DAPRS_HOST_TEST -o t test_aprs.c ../../app/aprs.c && ./t
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "app/aprs.h"

uint32_t gTimeSinceBoot;
char gTestLocator[6] = "JO42GG";

static int Fails;
#define CHECK(c, ...) do { if (!(c)) { printf("FAIL %s:%d: ", __FILE__, __LINE__); printf(__VA_ARGS__); printf("\n"); Fails++; } } while (0)

static uint8_t Bits[8192];
static int NBits;
static uint8_t Level;
static int Ones;

static void PutBit(int b, int stuff)
{
	if (!b) Level ^= 1;            // NRZI: 0 = change
	Bits[NBits++] = Level;
	if (stuff) {
		if (b) { if (++Ones == 5) { Level ^= 1; Bits[NBits++] = Level; Ones = 0; } }
		else Ones = 0;
	}
}
static void PutByte(uint8_t v, int stuff) { for (int i = 0; i < 8; i++) PutBit((v >> i) & 1, stuff); }

static int Addr(uint8_t *o, const char *call, int ssid, int last, int h)
{
	int i = 0;
	for (; i < 6 && call[i]; i++) o[i] = (uint8_t)(call[i] << 1);
	for (; i < 6; i++) o[i] = ' ' << 1;
	o[6] = (uint8_t)(0x60 | (ssid << 1) | (last ? 1 : 0) | (h ? 0x80 : 0));
	return 7;
}

static int Frame(uint8_t *f, const char *dst, const char *src, int ssid, int digi_h, const char *info)
{
	int n = 0;
	n += Addr(f + n, dst, 0, 0, 0);
	n += Addr(f + n, src, ssid, 0, 0);
	n += Addr(f + n, "WIDE1", 1, 1, digi_h);
	f[n++] = 0x03; f[n++] = 0xF0;
	memcpy(f + n, info, strlen(info)); n += (int)strlen(info);
	return n;
}

static void Encode(const uint8_t *f, int n, int noise)
{
	uint16_t fcs = APRS_Crc(f, (uint16_t)n);
	for (int i = 0; i < noise; i++) Bits[NBits++] = (uint8_t)(rand() & 1);
	for (int i = 0; i < 30; i++) PutByte(0x7E, 0);
	Ones = 0;
	for (int i = 0; i < n; i++) PutByte(f[i], 1);
	PutByte(fcs & 0xFF, 1); PutByte(fcs >> 8, 1);
	for (int i = 0; i < 4; i++) PutByte(0x7E, 0);
}

// Pack into FIFO words exactly as the chip does (low byte first, MSB first)
// and unpack the same way the firmware does, then decode.
static void Feed(APRS_Rx_t *rx)
{
	uint8_t bytes[1024] = {0};
	int nb = (NBits + 7) / 8;
	for (int i = 0; i < NBits; i++) if (Bits[i]) bytes[i >> 3] |= (uint8_t)(0x80 >> (i & 7));
	for (int i = 0; i < nb; i += 2) {
		uint16_t w = (uint16_t)(bytes[i] | (bytes[i + 1] << 8));
		uint8_t b2[2] = { (uint8_t)w, (uint8_t)(w >> 8) };
		for (int b = 0; b < 2; b++) for (int j = 7; j >= 0; j--) APRS_PushToneBit(rx, (b2[b] >> j) & 1);
	}
	NBits = 0;
}

static APRS_Station_t *Find(const char *call)
{
	for (int i = 0; i < gAprsStationCount; i++) if (!strcmp(gAprsStations[i].Call, call)) return &gAprsStations[i];
	return NULL;
}

int main(void)
{
	static APRS_Rx_t rx;
	uint8_t f[400];
	char line[200];
	APRS_Station_t *s;
	int n;

	APRS_RxReset(&rx);

	// 1. plain uncompressed position with comment, digipeated
	n = Frame(f, "APRS", "DB0ABC", 10, 1, "!5217.28N/00854.92E#N8schicht Digi Minden");
	Encode(f, n, 37); Feed(&rx);
	s = Find("DB0ABC-10");
	CHECK(s, "plain frame not decoded");
	if (s) {
		CHECK(s->Lat == 52 * 6000 + 1728, "lat %d", s->Lat);
		CHECK(s->Lon == 8 * 6000 + 5492, "lon %d", s->Lon);
		CHECK(s->Symbol == '#' && s->SymTable == '/', "symbol %c%c", s->SymTable, s->Symbol);
		CHECK(!strcmp(s->Comment, "N8schicht Digi Minden"), "comment '%s'", s->Comment);
		CHECK(!s->Direct, "should be digipeated");
		APRS_FormatStation(line, s, true);
		printf("ticker: %s\n", line);
	}

	// 2. timestamped position with course/speed, direct
	gTimeSinceBoot = 5000;
	n = Frame(f, "APDR16", "DL1ABC", 9, 0, "@031545z5230.00N/01323.50E>090/036Unterwegs");
	Encode(f, n, 11); Feed(&rx);
	s = Find("DL1ABC-9");
	CHECK(s, "timestamped frame not decoded");
	if (s) {
		CHECK(s->Lat == 52 * 6000 + 3000 && s->Lon == 13 * 6000 + 2350, "pos %d %d", s->Lat, s->Lon);
		CHECK(!strcmp(s->Comment, "Unterwegs"), "comment '%s'", s->Comment);
		CHECK(s->Direct, "should be direct");
		APRS_FormatStation(line, s, true);
		printf("ticker: %s\n", line);
	}

	// 3. compressed position (APRS spec example: 49 30' N, 72 45' W)
	n = Frame(f, "APRS", "W1XYZ", 0, 0, "!/5L!!<*e7>7P[Kompr.");
	Encode(f, n, 5); Feed(&rx);
	s = Find("W1XYZ");
	CHECK(s, "compressed frame not decoded");
	if (s) {
		CHECK(abs(s->Lat - (49 * 6000 + 3000)) <= 1 && abs(s->Lon + (72 * 6000 + 4500)) <= 1, "pos %d %d", s->Lat, s->Lon);
		CHECK(s->Symbol == '>', "symbol %c", s->Symbol);
	}

	// 4. Mic-E (APRS 1.0.1 example: 33 25.64' N, 112 07.74' W, dest "S32UVT")
	{
		uint8_t m[100]; int k = 0;
		k += Addr(m + k, "S32UVT", 0, 0, 0);   // V = digit 6 + longitude offset
		k += Addr(m + k, "N8MIC", 7, 1, 0);
		m[k++] = 0x03; m[k++] = 0xF0;
		// lon 112 deg: d+28 with +100 offset -> 112-100+28 = 40 = '('
		uint8_t inf[20] = { '`', 40, 7 + 28, 74 + 28, 28, 28, 28, '>', '/', '>', 'H', 'T' };
		memcpy(m + k, inf, 12); k += 12;
		Encode(m, k, 3); Feed(&rx);
		s = Find("N8MIC-7");
		CHECK(s, "Mic-E frame not decoded");
		if (s) {
			CHECK(s->Lat == 33 * 6000 + 2564, "mic-e lat %d", s->Lat);
			CHECK(s->Lon == -(112 * 6000 + 774), "mic-e lon %d", s->Lon);
			CHECK(!strcmp(s->Comment, "HT"), "mic-e comment '%s'", s->Comment);
		}
	}

	// 5. status packet keeps the earlier position
	n = Frame(f, "APRS", "DB0ABC", 10, 0, ">Digi in Betrieb");
	Encode(f, n, 0); Feed(&rx);
	s = Find("DB0ABC-10");
	CHECK(s && s->Packets == 2 && s->Lat == 52 * 6000 + 1728 && !strcmp(s->Comment, "Digi in Betrieb"), "status merge");
	CHECK(gAprsStations[0].Call[0] && !strcmp(gAprsStations[0].Call, "DB0ABC-10"), "most recent first");

	// 6. corrupted frame must not decode
	{
		int before = gAprsPackets;
		n = Frame(f, "APRS", "XX9BAD", 0, 0, "!5217.28N/00854.92E#bad");
		Encode(f, n, 0);
		Bits[300] ^= 1;
		Feed(&rx);
		CHECK(gAprsPackets == before && !Find("XX9BAD"), "corrupted frame accepted");
	}

	// 7. geography: JO42GG centre vs. Minden digi
	{
		int32_t la, lo; uint16_t b;
		CHECK(APRS_LocatorToPos("JO42GG", &la, &lo), "locator");
		CHECK(la == 52 * 6000 + 6 * 250 + 125 && lo == 8 * 6000 + 6 * 500 + 250, "locator pos %d %d", la, lo);
		uint32_t d = APRS_Distance(52 * 6000, 8 * 6000, 53 * 6000, 8 * 6000, &b);
		CHECK(d > 111000 && d < 111400 && b == 0, "1 deg north: %u m %u deg", d, b);
		d = APRS_Distance(52 * 6000, 8 * 6000, 52 * 6000, 9 * 6000, &b);
		CHECK(d > 68000 && d < 69000 && b == 90, "1 deg east: %u m %u deg", d, b);
		d = APRS_Distance(52 * 6000, 8 * 6000, 51 * 6000, 7 * 6000, &b);
		CHECK(b > 210 && b < 216, "south-west bearing %u", b);
		CHECK(!strcmp(APRS_Compass(b), "SW"), "compass %s", APRS_Compass(b));
		CHECK(!APRS_LocatorToPos("      ", &la, &lo), "empty locator");
	}

	// 7b. object with position
	n = Frame(f, "APRS", "DB0MDN", 0, 0, ";N8schicht*111111z5218.04N/00854.92Er430.050 MHz");
	Encode(f, n, 0); Feed(&rx);
	s = Find("DB0MDN");
	CHECK(s && s->Lat == 52 * 6000 + 1804 && !strcmp(s->Comment, "N8schicht: 430.050 MHz"), "object '%s'", s ? s->Comment : "-");

	// 7c. Kenwood Mic-E with trailing '='
	{
		uint8_t m[100]; int k = 0;
		k += Addr(m + k, "520Y42", 0, 0, 0);
		k += Addr(m + k, "DO7NW", 9, 1, 0);
		m[k++] = 0x03; m[k++] = 0xF0;
		const char *inf = "`$P:l!l>/]Auf dem Heimweg=";
		memcpy(m + k, inf, strlen(inf)); k += (int)strlen(inf);
		Encode(m, k, 0); Feed(&rx);
		s = Find("DO7NW-9");
		CHECK(s && s->Lat == 52 * 6000 + 942 && s->Lon == 8 * 6000 + 5230 && !strcmp(s->Comment, "Auf dem Heimweg"), "kenwood mic-e %d %d '%s'", s ? s->Lat : 0, s ? s->Lon : 0, s ? s->Comment : "-");
	}

	// 7d. message and broken position
	n = Frame(f, "APRS", "DL5XYZ", 0, 0, ":DL1ABC-9 :Hallo Welt{12");
	Encode(f, n, 0); Feed(&rx);
	s = Find("DL5XYZ");
	CHECK(s && !strcmp(s->Comment, "@DL1ABC-9: Hallo Welt{12") && s->Lat == APRS_NO_POS, "message '%s'", s ? s->Comment : "-");
	n = Frame(f, "APRS", "DL6BAD", 0, 0, "!52xx.00N/00854.92E#kaputt");
	Encode(f, n, 0); Feed(&rx);
	s = Find("DL6BAD");
	CHECK(s && s->Lat == APRS_NO_POS && !strcmp(s->Comment, "!52xx.00N/00854.92E#kaputt"), "broken pos '%s'", s ? s->Comment : "-");

	// 8. table overflow keeps the newest APRS_MAX_STATIONS
	for (int i = 0; i < 20; i++) {
		char call[8]; snprintf(call, sizeof call, "DL%dXX", i);
		n = Frame(f, "APRS", call, 0, 0, ">x");
		Encode(f, n, 0); Feed(&rx);
	}
	CHECK(gAprsStationCount == APRS_MAX_STATIONS && !strcmp(gAprsStations[0].Call, "DL19XX"), "overflow");

	printf("%d packets decoded, %s\n", gAprsPackets, Fails ? "FAILED" : "all tests passed");
	return Fails != 0;
}
