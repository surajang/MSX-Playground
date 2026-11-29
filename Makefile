SJASMPLUS ?= $(if $(wildcard build/sjasmplus-src/sjasmplus),build/sjasmplus-src/sjasmplus,sjasmplus)

.PHONY: all
.DELETE_ON_ERROR:

all: build/hello.rom build/starfield.rom

build/%.rom: src/%.z80.asm
	mkdir -p build
	"$(SJASMPLUS)" --raw="$@" "$<"
