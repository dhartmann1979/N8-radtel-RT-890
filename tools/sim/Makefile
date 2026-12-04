# N8-RT-890 screen simulator (PC). Usage: make -C tools/sim run
ROOT := ../..
FLAGS := -DENABLE_FM_RADIO -DENABLE_SPECTRUM_PRESETS
CFLAGS := -std=c2x -Wall -Wno-unused-function -I. -I$(ROOT) \
	-I$(ROOT)/external/SDK/libraries/cmsis/cm4/device_support \
	-I$(ROOT)/external/SDK/libraries/cmsis/cm4/core_support \
	-I$(ROOT)/external/SDK/libraries/drivers/inc \
	-DAT32F421C8T7 $(FLAGS) -DN8_VERSION=\"$(shell sed -n 's/^N8_VERSION[^0-9]*//p' $(ROOT)/Makefile)\"
SRC := sim.c $(ROOT)/ui/n8.c $(ROOT)/ui/aprs.c

all: sim-std sim-aprs

sim-std: $(SRC) simfont.h
	python3 gen_names.py $(ROOT)/app/menu.c menu_names.h $(FLAGS)
	$(CC) $(CFLAGS) -DN8_VARIANT=\"Standard\" -o $@ $(SRC)

sim-aprs: $(SRC) simfont.h
	python3 gen_names.py $(ROOT)/app/menu.c menu_names.h $(FLAGS) -DENABLE_APRS
	$(CC) $(CFLAGS) -DENABLE_APRS -DN8_VARIANT=\"APRS\" -o $@ $(SRC) $(ROOT)/app/aprs.c

run: all
	mkdir -p out && ./sim-std out && ./sim-aprs out
	python3 -c "import glob;from PIL import Image;[Image.open(f).resize((480,288),Image.NEAREST).save(f[:-4]+'.png') for f in glob.glob('out/*.ppm')]"

clean:
	rm -rf sim sim-std sim-aprs out menu_names.h
