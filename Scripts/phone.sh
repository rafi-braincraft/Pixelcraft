#!/bin/zsh
# phone.sh build [Debug|Release]            builds for a connected phone and installs the app
# phone.sh tour name stops [arguments…]     walks the installed Debug build through the stops and fetches the pictures it took of itself
#   ./phone.sh tour first "templates,templates:Food,template:Summer Sale,make:erase" -photos sample -wait 3
# PHONE = the phone's identifier (xcrun devicectl list devices), needed when more than one is connected. OUT = where everything goes.
O=${OUT:-${TMPDIR:-/tmp}/pixelcraft}; mkdir -p $O; cd ${0:A:h}/..
P=${PHONE:-$(xcrun devicectl list devices 2>/dev/null | grep -E "connected|available" | grep -i iphone | grep -oE '[0-9A-F]{8}-([0-9A-F]{4}-){3}[0-9A-F]{12}|[0-9A-F]{8}-[0-9A-F]{16}')}
[[ -z $P || $P == *$'\n'* ]] && { echo "Set PHONE to one of these:"; xcrun devicectl list devices; exit 1; }
if [[ $1 == build ]]; then c=${2:-Debug}
  # The project asks for iOS 27. Nothing in the app needs it, so phones with iOS 26 get a build of their own.
  xcodebuild -project PixelCraft.xcodeproj -scheme PixelCraft -configuration $c -destination generic/platform=iOS -derivedDataPath $O/build \
    IPHONEOS_DEPLOYMENT_TARGET=26.0 COMPILER_INDEX_STORE_ENABLE=NO > $O/build.log 2>&1
  grep -E "error:|warning:|BUILD " $O/build.log | grep -v AppIntents | sort -u | head -20 | cut -c1-300
  grep -q "BUILD SUCCEEDED" $O/build.log || exit 1
  xcrun devicectl device install app --device $P $O/build/Build/Products/$c-iphoneos/PixelCraft.app | grep -iE "error|installed"; exit
fi
[[ $1 == tour && -n $3 ]] || { sed -n 2,6p $0; exit 1; }
n=$2; stops=$3; shift 3; to=$O/$n; rm -rf $to; mkdir -p $to
B=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' $O/build/Build/Products/Debug-iphoneos/PixelCraft.app/Info.plist) || { echo "Run build first."; exit 1; }
xcrun devicectl device process launch --console --terminate-existing --device $P $B -- -tour "$stops" "$@" > $to/console.txt 2>&1 & l=$!
for i in {1..${SECONDS_MAX:-90}}; do sleep 1; grep -q terminated $to/console.txt && { echo "The app stopped."; break; }
  (( i % 3 == 0 )) && xcrun devicectl device copy from --device $P --domain-type appDataContainer --domain-identifier $B --source Documents/check/done --destination $to/done > /dev/null 2>&1 && break; done
kill $l 2>/dev/null
xcrun devicectl device copy from --device $P --domain-type appDataContainer --domain-identifier $B --source Documents/check --destination $to/pictures 2>&1 | grep -i error
grep -E "made|failed|nothing|scrolled|projects left" $to/console.txt | cut -c1-200
echo "most memory: $(grep -oE 'uses [0-9]+ MB' $to/console.txt | grep -oE '[0-9]+' | sort -n | tail -1) MB"; ls $to/pictures
