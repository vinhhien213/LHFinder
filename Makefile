.PHONY: project build test kit-test run
project:
	xcodegen generate
build: project
	xcodebuild -project LHFinder.xcodeproj -scheme LHFinder -configuration Debug -derivedDataPath build -allowProvisioningUpdates build
kit-test:
	cd Packages/LHFinderKit && swift test
test: kit-test
run: build
	open build/Build/Products/Debug/LHFinder.app
