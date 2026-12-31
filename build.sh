set -eu
cd "$(dirname "$0")"
a=DeckWake.app
mkdir -p "$a/Contents/MacOS"
cp Info.plist "$a/Contents/"
mkdir -p "$a/Contents/Resources"
cp DeckWake.icns "$a/Contents/Resources/"
clang -Os -Wall -fobjc-arc -framework Cocoa -framework IOBluetooth main.m -o "$a/Contents/MacOS/DeckWake"
codesign --force --sign - "$a"
codesign --verify --strict --deep "$a"
"$a/Contents/MacOS/DeckWake" --self-test
ditto -c -k --norsrc --keepParent "$a" DeckWake-0.4-Mac.zip
unzip -tq DeckWake-0.4-Mac.zip
