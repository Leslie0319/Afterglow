.PHONY: app test preview
app:
	swift build -c release --product Afterglow
	bash Scripts/package.sh Info.plist "$$(swift build -c release --show-bin-path)/Afterglow" "build/Afterglow.app"

test:
	swift test

preview: app
	open build/Afterglow.app --args --preview --show
