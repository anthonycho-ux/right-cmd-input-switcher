BINARY := .build/right-cmd-switcher
SRC := Sources/main.swift

.PHONY: all build bench verify clean

all: build

build: $(BINARY)

$(BINARY): $(SRC)
	@mkdir -p .build
	swiftc -O $(SRC) -o $(BINARY) -framework Cocoa -framework Carbon

bench: $(BINARY)
	./$(BINARY) --bench 5

verify: $(BINARY)
	./scripts/verify.sh

clean:
	rm -rf .build
