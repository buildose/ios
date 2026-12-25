PROJECT := Buildose.xcodeproj
SCHEME := Buildose
DESTINATION ?= generic/platform=iOS Simulator
DERIVED_DATA := build/DerivedData
DEVELOPER_DIR ?= $(shell [ -d /Applications/Xcode.app/Contents/Developer ] && echo /Applications/Xcode.app/Contents/Developer || xcode-select -p)

.PHONY: help generate open resolve build test clean apollo lint format ci

help: ## Show available Make targets
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'

generate: ## Generate Buildose.xcodeproj from project.yml using XcodeGen
	xcodegen generate

open: generate ## Generate and open project in Xcode
	open $(PROJECT)

resolve: generate ## Resolve Swift Package Manager dependencies
	DEVELOPER_DIR="$(DEVELOPER_DIR)" xcodebuild -resolvePackageDependencies \
		-project $(PROJECT) \
		-scheme $(SCHEME) \
		-derivedDataPath $(DERIVED_DATA)

build: generate ## Build Debug app and test bundle for iOS Simulator
	DEVELOPER_DIR="$(DEVELOPER_DIR)" xcodebuild \
		-project $(PROJECT) \
		-scheme $(SCHEME) \
		-destination "$(DESTINATION)" \
		-configuration Debug \
		-derivedDataPath $(DERIVED_DATA) \
		build-for-testing \
		CODE_SIGNING_ALLOWED=NO

test: generate ## Run unit tests on an available iOS Simulator
	DEVELOPER_DIR="$(DEVELOPER_DIR)" xcodebuild \
		-project $(PROJECT) \
		-scheme $(SCHEME) \
		-destination "platform=iOS Simulator,name=iPhone 16" \
		-configuration Debug \
		-derivedDataPath $(DERIVED_DATA) \
		test \
		CODE_SIGNING_ALLOWED=NO

apollo: ## Generate typed Apollo iOS GraphQL models (requires apollo-ios-cli)
	apollo-ios-cli generate --path apollo-codegen-config.json

clean: ## Remove generated Xcode project and build artifacts
	rm -rf $(DERIVED_DATA) build $(PROJECT)

lint: ## Run SwiftLint and SwiftFormat checks
	DYLD_FRAMEWORK_PATH="$(DEVELOPER_DIR)/Toolchains/XcodeDefault.xctoolchain/usr/lib" swiftlint lint --config .swiftlint.yml
	swiftformat . --config .swiftformat --cache ignore --lint

format: ## Format Swift files using SwiftFormat
	swiftformat . --config .swiftformat

ci: lint build ## Run CI verification locally
