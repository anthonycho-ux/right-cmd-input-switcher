BINARY := .build/right-cmd-switcher
SIGN_ID ?= right-cmd-switcher-signer
SRC := Sources/main.swift

.PHONY: all build bench verify test-loop install uninstall clean

all: build

build: $(BINARY)

$(BINARY): $(SRC)
	@mkdir -p .build
	swiftc -O $(SRC) -o $(BINARY) -framework Cocoa -framework Carbon
	@codesign --force --sign "$(SIGN_ID)" --identifier "local.right-cmd-switcher" $(BINARY) 2>/dev/null || true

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

test-loop: $(BINARY)
	@mkdir -p .build
	swiftc -O scripts/test-loop.swift -o .build/test-loop -framework Cocoa -framework Carbon
	./.build/test-loop
