# PixelCraft: working notes

Read this before changing the app. Claude Code loads this file by itself in a fresh clone. What was learned the hard way is in `Notes/Lessons.md`.

- The Xcode project is `PixelCraft.xcodeproj`, the sources are in `PixelCraft/`. Paths in the tables below are relative to `PixelCraft/`.
- Keep these notes current: when a decision, a rule or the state of the app changes, change it here in the same commit.

## What it is

An original iOS photo and design app (SwiftUI, iPhone and iPad) with the feature set of Pixelcut.

- Copy no Pixelcut branding, strings, assets or demo media. The feature research stays outside this repository.
- CapcutCraft and LumiCraft are separate apps. PixelCraft depends on neither, and they don't wait for each other.

## Decisions the user made

- **AI backend: on-device first.** Generative tools are wired to fal.ai for now (on hold, see below), with a key the user enters in Settings. The key is stored in the Keychain only. Without a key these tools show a "Connect fal.ai" card (`CloudKeyCard`).
- **3D shadow: one real-time shadow, made on the device.** No generative shadow and no other paid service for it.
- **No platform features:** no sign-in, paywall, credits, teams, analytics, Discover community or referrals. Everything is unlocked.
- **No Swift packages.** All code is compiled directly in the app target as folders.
- **Quality over speed**, but take every speed-up that costs no quality. Measure before accepting a faster path.
- **Lots of templates:** the user asked for 100 to 1000 or more. There are 1,215 designs plus 10 originals.
- **These notes live in the repository**, so that work can continue from any clone.

## Project facts

- objectVersion 90 with a `PBXFileSystemSynchronizedRootGroup`: a file put under `PixelCraft/` is compiled or bundled without editing the pbxproj. Resources land flat in the bundle, so their names must be unique.
- New fonts also need an entry under `UIAppFonts` in `Info.plist` and their licence in `Fonts/FontLicenses.txt` (shown in Settings).
- `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, Swift 5 mode. Model, processing and AI types are `nonisolated`; UI and `@Observable` stores stay on the main actor. Heavy work goes through `inBackground {}` / `backgroundValue {}` in `Core/ImageKit.swift`.
- The deployment target is iOS 27.0 (the user's setting). Nothing in the app needs iOS 27, so builds for phones with iOS 26 pass `IPHONEOS_DEPLOYMENT_TARGET=26.0` on the command line. To run it on such a phone from Xcode, set Minimum Deployments to 26.0.
- MetalFX and Apple's video super resolution don't exist in the simulator; the app falls back to Lanczos there. Vision's cutouts don't work there either: test those on a phone.

## Where things are

| Folder | What it does |
|---|---|
| App/ | Entry point, tabs, tool and editor hand-off (`AppModel`), quick actions and files from other apps (`Arrivals`), and `Check` (see Testing) |
| Core/ | Image helpers, settings and Keychain, Photos and Files, `EdgeFinish` (refines Vision's coarse 512 × 512 masks along the photo's own edges) |
| AI/ | `OnDeviceAI` (cutout, straighten, repair, upscale, text, speech, Image Playground), `Tilt` (horizon), `FalClient` and `CloudAI` (all fal.ai calls; `AIModel.defaultID` is the source of truth) |
| ShadowKit/ | The user's 3D shadow engine: a shape model (`Shadow/ShadowShape.mlpackage`, 49 MB) reads the product once, then light changes are immediate |
| Shadow/ | `ShadowEngine` puts ShadowKit into layers, `LightControls` is the light pad |
| Document/ | The project format, stores (assets, projects, folders, 10-day trash, templates, library, brand kit), the 10 original templates, text styles, `ProductBuilder` (centres, sizes and pins cut-off subjects) |
| Render/ | Layer baking, filters, text and shapes, canvas composition, picture and video export |
| Templates/ | The template library (see below) |
| Fonts/ | 29 bundled fonts with open licences |
| Editor/ | Canvas with touches and guides, panels, export sheet, one-tap suggestions |
| Screens/ | Home, Templates, Projects, Batch, Library, Settings |
| Tools/ | One screen per tool. `ToolCatalog` lists them all. `Inpaint` fills erased areas and extends photos on the device. |

The first shadow renderer (SoftShadow) was replaced by ShadowKit and is not in the repository.

## Templates

405 texts, each laid out three times (most as a post, a story and a third shape) with its own layout, colours and fonts, make 1,215 designs in 93 layouts. Nothing is stored as a picture: a design is built as an ordinary project in under a millisecond, so everything in it can be edited.

| File | What it holds |
|---|---|
| `Briefs*.swift` | What the templates say, one line per text. The format is explained at the top of `BriefsShop.swift`. |
| `Catalog.swift` | `Layouts.pools` (which layouts suit which kind of text, on which shapes of canvas), `TemplateFormat` (those shapes), `Design` (one template: id, search words, project), and how layouts are dealt out so that neighbours differ |
| `*Layouts.swift` | The layouts. Each fills a `Board`. |
| `Board.swift` | The canvas a layout works on. It fits texts into boxes, so nothing leaves the canvas or collides. |
| `Palettes.swift` | Moods with their colours and fonts, holidays included |
| `ArtPen`, `ArtThings`, `TemplateArt` | The sample pictures, drawn by code. An asset id such as `art:bottle:E07A5F:F4F1DE` describes one completely. |
| `Pictures.swift` | The list pictures, drawn in the background and kept in the caches folder |

- **Add a text:** one more line in a `Briefs` file. Three designs appear by themselves. New words for things or scenes need a drawing in `ArtThings` or `TemplateArt`.
- **Add a layout:** a function on a `Board` in one of the `*Layouts` files plus an `Entry` in the lists behind `Layouts.pools`.
- Ids are `Category/Name/0…2`. Favourites are stored under them, so don't rename categories or texts without need.
- After any change run `Scripts/templates/templates.sh check` and look at the sheets it can draw. The one overlap it reports (Clearance, Tag Story: the big words on their tag) is harmless.
- The user's own thing takes the whole place of the sample: `EditorModel.replace` and `cutOut` remember the place. In frames a cutout keeps its position.

## Testing

| Script | What it does |
|---|---|
| `Scripts/typecheck.sh debug` and `release` | Checks all sources in about 20 seconds. Run both. |
| `Scripts/templates/templates.sh` | Checks and draws the template designs on the Mac, no simulator needed |
| `Scripts/phone.sh build Debug` | Builds for a connected phone and installs |
| `Scripts/phone.sh tour name "stops"` | Walks the app through its screens on the phone and fetches pictures |

Debug builds can walk through the app by themselves and write a picture of every stop to Documents/check (`App/Check.swift`; release builds ignore it):

`-tour "tab:batch,tool:retouch,panel:shadow,template:Summer Sale,make:erase" -wait 3 -photos a.jpg,b.jpg -video a.mp4`

- Stops: `tab:`, `tool:`, `panel:`, `template:` (an original's name or `Category_Name_0`), `templates`, `templates:Category`, `templates:?search words`, `text:`, `shape:`, `sticker:`, `symbol:`, `qr:`, `quick:` (an action from the app icon's menu), `icon:`.
- `make:` runs something to its end: `big`, `huge`, `restore`, `extend`, `erase`, `straight`, `batch`, `shadow`, `pin`, `circle`, `collage`, `templates`, `designs` (every 40th design with the given photo in it), `gallery` (every list picture), `design` (a moving template as a video; `design:Category_Name_0` for a certain one), `reel`, `motion`, `upscale`, `trim`.
- `-photos sample` uses the still life the app draws itself. `-pad 820x1180` lays the app out at an iPad's size on a phone. `-scroll 2500` scrolls the longest list of every stop and counts late refreshes.
- A tour deletes the projects it opened, and those named in `-tidy id,id`. It leaves all others alone.
- The phone may hold the user's own projects: never delete or open them. Take pictures with the tour, not with device screenshots, which can catch other apps.
- An optimised build with these checks: `-configuration Release SWIFT_ACTIVE_COMPILATION_CONDITIONS=DEBUG`. That is not a real release build. **Always finish with a plain `-configuration Release` build.**

## State (December 2026)

- The app is complete apart from the parts named under "On hold" and "Left out". Both builds are free of warnings.
- On an iPhone 15 Pro Max: all 1,215 list pictures drawn in 13 s, the Templates screen scrolls at 120 pictures a second, 200 MB at most.
- Never tested: taking photos with the camera, the 12 tools that need a service, a real iPad (only its size on a phone).
- Open, for the user to decide: which service or model runs the generative tools, and the app's name before an App Store release.

## On hold: everything that uses fal.ai

On 2026-12-24 the user decided to ignore the fal.ai features for now: that work may move onto the device, to another service or to the user's own model. Don't analyse, test or extend them unless the user asks.

- 30 of the 42 tools run on the device. These 12 only work with a service (`ToolID.isCloud`): Product Shots, Showcase, Try On, Ghost Mannequin, Swap Product, Mockups, Edit with Words, Blend Photos, Logo Maker, Portraits, Edit Video with Words, Presenter Video. They were never run, because that needs a key.
- A few device tools, such as New Background, Create Images and Photo to Video, offer a hosted variant next to their own.
- Every hosted call goes through `AI/CloudAI.swift` (what is asked for) and `AI/FalClient.swift` (how it is sent). A different backend only has to replace these two and the key sheet in `Tools/Common.swift`; the other screens stay.

## Left out

- Platform features (the user's choice): accounts, teams, credits, Discover, referrals.
- Stock photos, translations, notifications, a share extension, and the "how it was made" replay video.

## Rules

- Never commit, print or log the fal key. Never commit secrets.
- Keep personal details out of code, notes, requests and commits: no names, addresses, device or project ids, no paths from someone's computer.
- Pixelcut screenshots, frames and pictures of real people must not go into any repository.
- The repository holds the app, these notes and the scripts. Nothing else from the workflow folder belongs in it.
- Don't commit or push anything unless the user asks.
