.PHONY: setup project build run test kit-test secrets check
setup:                      ## one-time: enable the secret-scanning pre-commit hook
	git config core.hooksPath .githooks
project:
	xcodegen generate
build: project
	xcodebuild -project LHFinder.xcodeproj -scheme LHFinder -configuration Debug -derivedDataPath build -allowProvisioningUpdates build
run: build
	open build/Build/Products/Debug/LHFinder.app
kit-test:
	cd Packages/LHFinderKit && swift test
test: kit-test
secrets:                    ## scan every tracked file for secrets
	scripts/check-secrets.sh --all
check: secrets test         ## what must pass before a handoff or commit
