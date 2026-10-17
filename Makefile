PROJECT=Vienna.xcodeproj
DERIVED=Build.noindex
SIGNING=CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER=

# Release build: Build.noindex/Build/Products/Deployment/Vienna.app
release:
	xcodebuild -project $(PROJECT) -scheme Vienna -configuration Deployment -derivedDataPath $(DERIVED) $(SIGNING) build

# Debug build: Build.noindex/Build/Products/Development/Vienna.app
debug:
	xcodebuild -project $(PROJECT) -scheme Vienna -configuration Development -derivedDataPath $(DERIVED) $(SIGNING) build

clean:
	rm -fr $(DERIVED)

.PHONY: release debug clean
