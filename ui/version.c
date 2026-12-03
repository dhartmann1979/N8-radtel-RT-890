/* Copyright 2023 Dual Tachyon
 * https://github.com/DualTachyon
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
#include "ui/gfx.h"
#include "ui/helper.h"
#include "ui/version.h"

// Read by the N8 flasher to tell version and variant apart.
const char gN8Id[] __attribute__((used)) = "N8-RT-890 V" N8_VERSION " " N8_VARIANT;

void UI_DrawVersion(void)
{
	char Version[10];

	memset(Version, ' ', sizeof(Version));
	if (sizeof(GIT_HASH) > 0) {
		memcpy(Version, GIT_HASH, sizeof(GIT_HASH) - 1);
	}
	DISPLAY_Fill(0, 159, 1, 55, COLOR_BACKGROUND);
	UI_DrawString(24, 48, "N8-RT-890 V" N8_VERSION, sizeof("N8-RT-890 V" N8_VERSION) - 1);
	UI_DrawString(24, 24, N8_VARIANT, sizeof(N8_VARIANT) - 1);
	UI_DrawString(96, 24, Version, 7);
}

