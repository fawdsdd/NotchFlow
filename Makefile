.PHONY: build run bundle clean

build:
	swift build

run:
	swift run NotchFlow

bundle:
	chmod +x Scripts/bundle_app.sh
	./Scripts/bundle_app.sh

clean:
	swift package clean
	rm -rf dist
