# Lessons

Things that cost time once. Each was seen in this app or its sister apps, not read somewhere.

## Swift and SwiftUI

- **Swift 6.4 / Xcode 27 bug:** one `let` or `var` that declares two or more *properties or globals* whose values contain closures (also hidden ones: `??`, `&&`, `||`, `.map {}`) silently gives the second one the first one's closure. Declare them one by one. Inside functions it is fine.
- With `NonisolatedNonsendingByDefault` a `nonisolated async` function runs on its caller's actor. For real background work use `@concurrent`, an actor, or `inBackground {}`.
- `State(initialValue: Model())` runs every time the parent looks at the view, so a model's `init` must not start anything. The editor begins drawing in `start()`.
- View-builder closures that are stored and run later read old `@State`. Evaluate builders in `init` and keep the views.
- A `ZStack` grows to its largest child. Use `alignment: .topLeading` when children hang over the edge.
- A `ScrollView` whose content is empty is only as wide as nothing. Give it `.frame(maxWidth: .infinity, maxHeight: .infinity)` before measuring it, or a grid that waits for a width stays empty for ever.
- A file-level helper named like a `View` member (`tag`, for example) calls itself without end on the phone.
- Escaping closures can't hold an `inout Board`. Layouts use nested functions that aren't escaping.
- iPhones only refresh 120 times a second if `CADisableMinimumFrameDurationOnPhone` is in Info.plist.
- `setAlternateIconName` fails before the app is active.
- The type check doesn't catch everything. Build, and look at the screen on a phone.
- `Check.log` takes its text as an autoclosure in release builds, so an `await` inside its text only fails there.

## Pictures

- Vision finds subjects on a grid of 512 × 512, which leaves steps of several pixels along edges in large photos. `EdgeFinish` follows the photo's own edges and only works on tiles that contain one.
- For adding light use `CILinearDodgeBlendMode`. `CIAdditionCompositing` also adds opacity, and the picture gets too bright further on.
- `MTKTextureLoader` mixes up the colour channels of some library photos. Upload pixels from an own RGBA8 context.
- The first use of every new chain of Core Image filters makes iOS compile it (0.1 to 0.3 s). Checks that draw hundreds of new chains are slow only the first time.
- Never call `AVAssetReader.cancelReading()` while another thread is in `copyNextSampleBuffer()`: it waits for ever.
- JPEG quality in ImageIO moves in steps. The app writes 0.95.

## Text and templates

- Fonts round their line heights at small sizes. Set text at the size of the canvas and scale the drawing, or lists and export break lines differently.
- Some fonts (Poppins, Archivo Black, Bangers, Special Elite …) keep extra room above the first line. Work out where letters are from the bottom line upwards. `templates.sh letters` shows how far off each font is.
- Photos need a place of their own next to cards and blocks: a card over a full photo covers faces. On wide canvases `Board.sidePhoto` puts the photo to one side.
- An automatic check finds collisions, small print and weak contrast. It doesn't find ugly. All 1,215 designs were looked at on sheets, and many faults showed only there.
- After a cutout the subject has to grow back into the sample's place. Before that, every replaced product came out tiny.

## Testing

- `drawHierarchy` pictures don't show what AVPlayer plays, and search fields in Liquid Glass show ghost text. Both are fine on the real screen.
- Files and projects in other people's phones aren't test material. A tour removes only what it opened itself.
- `devicectl` can copy files to and from the app's folder but can't delete there.
- A Mac with 8 GB can do one `xcodebuild` at a time. A freshly started simulator slows everything else down.
