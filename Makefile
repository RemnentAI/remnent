PROJECT = App/Remnent.xcodeproj
SIMULATOR ?= iPhone 17
# Keeps Xcode's build output inside the repo (build/ is ignored by git).
DERIVED = -derivedDataPath build/DerivedData
# Same for the Python that uv downloads and its cache (.cache/ is ignored too).
export UV_CACHE_DIR = $(CURDIR)/.cache/uv
export UV_PYTHON_INSTALL_DIR = $(CURDIR)/.cache/python

.PHONY: test ui-test device-build lint format search-eval

test:            ## Unit tests, on the Mac
	swift test --package-path Packages/Core

ui-test:         ## UI tests, in the simulator
	xcodebuild test -project $(PROJECT) -scheme Remnent -destination 'platform=iOS Simulator,name=$(SIMULATOR)' $(DERIVED)

device-build:    ## Compile for a real iPhone, without signing
	xcodebuild build -project $(PROJECT) -scheme Remnent -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO $(DERIVED)

lint:
	swift format lint --strict --recursive --configuration .swift-format App Packages tools

format:
	swift format --in-place --recursive --configuration .swift-format App Packages tools

search-eval:     ## Downloads the 1.3 GB pack on first run
	uv run --project tools tools/search_prototype.py
