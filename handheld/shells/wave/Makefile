# The compiled shaders are committed; rebuild them after editing a .frag.
QSB ?= $(shell command -v qsb || echo /usr/lib64/qt6/bin/qsb)

shaders/%.frag.qsb: shaders/%.frag
	$(QSB) --glsl "100es,120,150" --hlsl 50 --msl 12 -o $@ $<

all: shaders/wave.frag.qsb
.PHONY: all
