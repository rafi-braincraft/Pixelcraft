#!/bin/zsh
# typecheck.sh [debug|release] [ios version] : checks all sources in about 20 seconds, without a build.
# Run both kinds: the test code only exists in debug, and some mistakes only show in release.
cd ${0:A:h}/../PixelCraft; k=${1:-debug}; v=${2:-26.0}; l=${TMPDIR:-/tmp}/pixelcraft-$k.log
if [[ $k == debug ]]; then sdk=iphonesimulator; t=arm64-apple-ios$v-simulator; more=(-D DEBUG); else sdk=iphoneos; t=arm64-apple-ios$v; more=(); fi
xcrun swiftc -typecheck -sdk $(xcrun --sdk $sdk --show-sdk-path) -target $t -swift-version 5 -default-isolation MainActor \
 -enable-upcoming-feature NonisolatedNonsendingByDefault -enable-upcoming-feature InferIsolatedConformances -enable-upcoming-feature MemberImportVisibility \
 -enable-upcoming-feature DisableOutwardActorInference -enable-upcoming-feature GlobalActorIsolatedTypesUsability -enable-upcoming-feature InferSendableFromCaptures \
 $more -module-name PixelCraft -parse-as-library **/*.swift > $l 2>&1; r=$?
grep -E '^[^ ].*(error|warning):' $l | sort -u | head -60
[[ $r == 0 ]] && echo "$k: fine" || { echo "$k: failed, see $l"; exit 1; }
