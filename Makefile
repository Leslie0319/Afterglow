.PHONY: app test preview dmg
DMG_OUTPUT ?= build/Installer
app:
	swift build -c release --product Afterglow
	bash Scripts/package.sh Info.plist "$$(swift build -c release --show-bin-path)/Afterglow" "build/Afterglow.app"

test:
	swift test

preview: app
	open build/Afterglow.app --args --preview --show

# The packaging dependencies are isolated from the app and Swift tests.
build/installer-env/.ready: Scripts/Installer/requirements.txt
	python3 -m venv build/installer-env
	build/installer-env/bin/python3 -m pip install --only-binary=:all: -r "$<"
	touch "$@"

dmg: app build/installer-env/.ready
	build/installer-env/bin/python3 Scripts/Installer/build.py build/Afterglow.app "$(DMG_OUTPUT)"
