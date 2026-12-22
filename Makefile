BINARY := .build/right-cmd-switcher
SRC := Sources/main.swift

.PHONY: all build bench verify install uninstall clean

all: build

build: $(BINARY)

$(BINARY): $(SRC)
	@mkdir -p .build
	swiftc -O $(SRC) -o $(BINARY) -framework Cocoa -framework Carbon

bench: $(BINARY)
	./$(BINARY) --bench 5

verify: $(BINARY)
	./scripts/verify.sh

install: $(BINARY)
	./scripts/install.sh

uninstall:
	./scripts/uninstall.sh

clean:
	rm -rf .build
