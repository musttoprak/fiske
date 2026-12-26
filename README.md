<div align="center">
  <img src="docs/icon.png" width="128" alt="">
  <h1>Fiske</h1>
  <p>Extra gestures for the Magic Mouse, in a small menu bar app.</p>
  <p>
    <a href="https://github.com/musttoprak/fiske/actions/workflows/ci.yml"><img src="https://github.com/musttoprak/fiske/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
    <img src="https://img.shields.io/badge/macOS-14%2B-black" alt="macOS 14 or later">
    <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-black" alt="MIT license"></a>
  </p>
  <p>English · <a href="README.tr.md">Türkçe</a></p>
</div>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/en/gestures-dark.png">
  <img src="docs/en/gestures-light.png" alt="Fiske settings: a live view of the mouse on the left, gestures and their actions on the right">
</picture>

The Magic Mouse can sense every finger, but macOS only uses a few gestures. Fiske adds the missing ones. The gestures macOS already has keep working.

*Fiske* is Turkish for a flick of the finger.

## What it does

| On the mouse | By default |
| --- | --- |
| Tap with three fingers | Middle click |
| Swipe left or right with three fingers | Previous or next tab |
| Swipe up with three fingers | Mission Control |
| Swipe down with three fingers | Show desktop |
| Hold <kbd>⌥</kbd> and scroll | Change the volume |

You can also set up one- and two-finger taps, two- and three-finger clicks, and scrolling with <kbd>⌃</kbd> or <kbd>⌘</kbd>. These are off until you choose an action.

- **More than 20 actions:** clicks, tabs, back and forward, media, screenshots, any keyboard shortcut, any app, any Shortcut.
- **Settings per app:** give a gesture a different job in Safari, or pause Fiske in a game.
- **Its own scroll direction and speed:** reverse the mouse without reversing the trackpad.
- **Battery in the menu bar:** with a warning before it runs out, because a Magic Mouse can't be used while charging.
- **Live view:** see your fingers on the mouse and which gesture was recognised.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/en/scrolling-dark.png">
  <img src="docs/en/scrolling-light.png" alt="Scrolling settings: direction, speed and modifier keys">
</picture>

## Install

You need macOS 14 or later and Xcode 15 or later.

```bash
git clone https://github.com/musttoprak/fiske.git
cd fiske
scripts/build.sh
cp -R build/Fiske.app /Applications/
open /Applications/Fiske.app
```

Then allow Fiske in **System Settings → Privacy & Security → Accessibility**. The app takes you there.

After you rebuild, macOS may ask for this permission again. To avoid that, sign with your own certificate: `SIGN_IDENTITY="Apple Development" scripts/build.sh`.

## Privacy

Fiske makes no network connections and collects nothing. It needs Accessibility access to change clicks and scrolling and to press shortcuts for you. It listens only to mouse clicks, dragging and scrolling, never to your typing.

## Good to know

- **It uses a private Apple framework.** macOS has no public way to read fingers on a mouse, so Fiske loads `MultitouchSupport`. A macOS update could break gestures, and the app can't be on the Mac App Store.
- **Resting fingers count as clicks.** If you hold the mouse with two or three fingers, leave the two- and three-finger click gestures off.
- **Brightness** works on Apple displays only.
- **Tested with** a Magic Mouse 2 on macOS 27. Other Magic Mouse models should work; please open an issue if yours doesn't.

## How it works

```mermaid
flowchart LR
    A[Fingers on the mouse] --> B[TouchMonitor]
    B --> C[GestureRecognizer]
    D[Clicks and scrolling] --> E[Engine]
    C --> E
    E --> F[ActionRunner]
    E --> G[Changed click or scroll]
```

| Folder | Contents |
| --- | --- |
| `Sources/FiskeCore` | Gesture recognition and settings, with no system dependencies |
| `Sources/Fiske` | The app: event handling, actions and interface |
| `Sources/CMultitouch` | Loads Apple's private frameworks safely |

Run the tests with `swift test`. Redraw the pictures on this page with `build/Fiske.app/Contents/MacOS/Fiske --snapshots docs/en`.

Issues and pull requests are welcome.

## License

[MIT](LICENSE). Fiske is not affiliated with Apple. Magic Mouse and macOS are trademarks of Apple Inc.
