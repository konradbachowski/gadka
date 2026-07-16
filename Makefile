-include Config/local.xcconfig

CONFIGURATION = Release
BUILD_DIR = build
PRODUCTS_DIR = Products
APP_NAME = gadka

.PHONY: all run test build generate-project app install clean

# Dev: zbuduj bibliotekę (szybka kompilacja logiki). Aplikacja = `make app`.
build:
	swift build

test:
	swift test

# Alias: pełny build .app + uruchom.
run: install

generate-project:
	xcodegen generate

# Zbuduj i ad-hoc podpisany .app (jedyna wersja z działającymi uprawnieniami TCC).
app: generate-project
	xcodebuild -project Gadka.xcodeproj \
		-scheme Gadka \
		-configuration $(CONFIGURATION) \
		-derivedDataPath $(BUILD_DIR) \
		ONLY_ACTIVE_ARCH=YES \
		build
	@mkdir -p $(PRODUCTS_DIR)
	@rm -rf "$(PRODUCTS_DIR)/$(APP_NAME).app"
	@cp -R "$(BUILD_DIR)/Build/Products/$(CONFIGURATION)/$(APP_NAME).app" "$(PRODUCTS_DIR)/"
	@codesign --force --sign - \
		--entitlements Sources/Gadka/Gadka.entitlements \
		--options runtime \
		"$(PRODUCTS_DIR)/$(APP_NAME).app"
	@echo "Zbudowano i podpisano: $(PRODUCTS_DIR)/$(APP_NAME).app"

# Zainstaluj do /Applications i odpal.
install: app
	@rm -rf "/Applications/$(APP_NAME).app"
	@cp -R "$(PRODUCTS_DIR)/$(APP_NAME).app" /Applications/
	@open "/Applications/$(APP_NAME).app"
	@echo "Zainstalowano i uruchomiono $(APP_NAME)."

clean:
	rm -rf $(BUILD_DIR) $(PRODUCTS_DIR) Gadka.xcodeproj .build
