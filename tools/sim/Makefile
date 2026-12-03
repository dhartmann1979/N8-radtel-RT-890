# N8-RT-890 screen simulator (PC). Usage: make -C tools/sim run
ROOT := ../..
CFLAGS := -std=c2x -Wall -Wno-unused-function -I. -I$(ROOT) \
	-I$(ROOT)/external/SDK/libraries/cmsis/cm4/device_support \
	-I$(ROOT)/external/SDK/libraries/cmsis/cm4/core_support \
	-I$(ROOT)/external/SDK/libraries/drivers/inc \
	-DAT32F421C8T7 -DENABLE_FM_RADIO -DN8_VERSION=\"$(shell sed -n 's/^N8_VERSION[^0-9]*//p' $(ROOT)/Makefile)\"

sim: sim.c simfont.h $(ROOT)/ui/aprs.c $(ROOT)/app/aprs.c
	$(CC) $(CFLAGS) -o $@ sim.c $(ROOT)/ui/aprs.c $(ROOT)/app/aprs.c

run: sim
	mkdir -p out && ./sim out

clean:
	rm -rf sim out
