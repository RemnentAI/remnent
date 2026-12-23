PROJECT = App/Remnent.xcodeproj
SIMULATOR ?= iPhone 17
# Keeps Xcode's build output inside the repo (build/ is ignored by git).
DERIVED = -derivedDataPath build/DerivedData
# Same for the Python that uv downloads and its cache (.cache/ is ignored too).
export UV_CACHE_DIR = $(CURDIR)/.cache/uv
export UV_PYTHON_INSTALL_DIR = $(CURDIR)/.cache/python

# TestFlight needs a new number for every upload; GitHub's release workflow numbers them the same way.
BUILD_NUMBER := $(shell date -u +%Y%m%d%H%M)
ARCHIVE = build/Remnent.xcarchive

.PHONY: test ui-test device-build archive testflight lint format search-eval

test:            ## Unit tests, on the Mac
	swift test --package-path Packages/Core

ui-test:         ## UI tests, in the simulator
	xcodebuild test -project $(PROJECT) -scheme Remnent -destination 'platform=iOS Simulator,name=$(SIMULATOR)' $(DERIVED)

device-build:    ## Compile for a real iPhone, without signing
	xcodebuild build -project $(PROJECT) -scheme Remnent -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO $(DERIVED)

archive:         ## Signed release build; needs your team in App/Local.xcconfig
	xcodebuild archive -project $(PROJECT) -scheme Remnent -destination 'generic/platform=iOS' -archivePath $(ARCHIVE) -allowProvisioningUpdates $(DERIVED) CURRENT_PROJECT_VERSION=$(BUILD_NUMBER)

testflight: test archive  ## Upload to TestFlight from this Mac
	xcodebuild -exportArchive -archivePath $(ARCHIVE) -exportOptionsPlist App/ExportOptions.plist -exportPath build/export -allowProvisioningUpdates

lint:
	swift format lint --strict --recursive --configuration .swift-format App Packages tools

format:
	swift format --in-place --recursive --configuration .swift-format App Packages tools

search-eval:     ## Downloads the 1.3 GB pack on first run
	uv run --project tools tools/search_prototype.py

# The model test on a connected iPhone (find PHONE with: xcrun devicectl list devices), in this order:
#   make eval-questions    && make eval-phone PHONE=<id> && make eval-fetch PHONE=<id> TASK=prepare
#   make eval-input        && make eval-phone PHONE=<id> && make eval-fetch PHONE=<id> TASK=answer
#   python3 tools/grading_sheet.py
# `make eval-qwen SIZE=2B` (or 4B) answers the same cases with Qwen on this Mac.
BUNDLE_ID = $(shell sed -n 's/^APP_BUNDLE_ID = //p' App/Config.xcconfig)
CONTAINER = --device $(PHONE) --domain-type appDataContainer --domain-identifier $(BUNDLE_ID)

eval-questions:  ## The questions for the phone to rewrite and flag
	python3 tools/make_eval_input.py --questions

eval-qwen:       ## Answer the same cases with Qwen on the Mac
	HF_HOME=$(CURDIR)/.cache/huggingface uv run --project tools --extra qwen tools/qwen_answers.py $(SIZE)

eval-input:      ## Pick each question's passages, on the Mac
	uv run --project tools --extra rerank tools/make_eval_input.py

eval-phone:      ## Install the app, copy the input over and start the test
	xcodebuild build -project $(PROJECT) -scheme Remnent -destination 'id=$(PHONE)' -allowProvisioningUpdates $(DERIVED) -quiet
	xcrun devicectl device install app --device $(PHONE) build/DerivedData/Build/Products/Debug-iphoneos/Remnent.app
	xcrun devicectl device copy to $(CONTAINER) --source .cache/eval/input.json --destination Documents/eval/input.json
	xcrun devicectl device process launch --terminate-existing --device $(PHONE) -- $(BUNDLE_ID) -runEval

eval-fetch:      ## Copy TASK's results back (safe to run while the test is going)
	xcrun devicectl device copy from $(CONTAINER) --source Documents/eval/$(TASK).json --destination .cache/eval/$(TASK).json
