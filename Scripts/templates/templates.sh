#!/bin/zsh
# The template designs as pictures, on the Mac and without a simulator (Mac Catalyst, about 15 seconds to build).
#   ./templates.sh check                     builds, then looks for text outside the canvas, overlaps, small print, weak contrast, missing fonts and pictures
#   ./templates.sh letters                   where every font really draws its letters, against where the layouts expect them
#   ./templates.sh category sale.jpg Sale    one category on one sheet      [designs per row] [height]
#   ./templates.sh range all.jpg 0 100       designs 0 to 99                [designs per row] [height]
#   ./templates.sh layouts x.jpg Bento,Halo  every format of some layouts   [designs per row] [height]
# Always look at the sheets too: the check finds collisions, not ugly ones.
A=${0:A:h}/../../PixelCraft; h=${0:A:h}; o=${TMPDIR:-/tmp}/pixelcraft-templates; mkdir -p $o; k=$(xcrun --sdk macosx --show-sdk-path); i=$k/System/iOSSupport
if [[ ! -x $o/designs || -n $(find $A $h -name '*.swift' -newer $o/designs | head -1) ]]; then
  xcrun swiftc -Onone -wmo -num-threads 4 -sdk $k -target arm64-apple-ios26.0-macabi -Fsystem $i/System/Library/Frameworks -I $i/usr/lib/swift -L $i/usr/lib/swift \
    -swift-version 5 -default-isolation MainActor -enable-upcoming-feature NonisolatedNonsendingByDefault -enable-upcoming-feature MemberImportVisibility \
    -parse-as-library -module-name Designs -o $o/designs $h/main.swift $h/stubs.swift \
    $A/Core/ImageKit.swift $A/Document/{Project,Templates,TextStyles}.swift $A/Render/*.swift $A/Tools/StudioSets.swift $A/Templates/*.swift > $o/build.log 2>&1 || { grep error: $o/build.log | sort -u | head -30; exit 1; }
fi
$o/designs $A/Fonts ${@:-check}
