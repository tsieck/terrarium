# Terrarium

A living ASCII garden under glass on your Mac desktop. Fireflies drift through the leaves while droplets gather and slide down the glass. Check back over the coming weeks for new mushrooms and flowers.

![A small snail, red mushrooms and ferns grow inside a round glass terrarium on a wooden table.](docs/terrarium.png)

**[Download Terrarium for Mac](https://github.com/tsieck/terrarium/releases/latest/download/Terrarium-macOS.zip)** · [20-second preview with sound](https://github.com/tsieck/terrarium/releases/download/v1.0.0/Terrarium-Preview.mp4) · [Release notes](https://github.com/tsieck/terrarium/releases/latest)

## Get started

The download runs on **Apple silicon Macs with macOS 13 or later**. It’s signed with Developer ID and notarized by Apple. The notarization ticket is included for offline verification.

Unzip the download and move **Terrarium.app** to Applications. macOS may ask you to [confirm the first launch](https://support.apple.com/en-us/102445).

Open Terrarium and click the **sprout icon** in the menu bar. If the icon is hidden, open the app again from Finder to bring up the controls. Sound starts on first launch.

## Watch the garden grow

The garden follows your Mac’s local time for daylight. It remembers when you first opened Terrarium and uses the elapsed days to grow, even while the app is closed.

- **Breeze** changes the pace of motion from 0.60× to 1.40×. The garden still ages in real time.
- **Fireflies** adjusts the lights moving through the garden.
- Mix **Wildlife** and **Brook** independently. For a quiet stream without the insect chorus, turn Wildlife down to zero.

## Wallpaper and sound

- Adjust **Brightness** to make desktop icons easier to read. The wallpaper lets clicks pass through to Finder.
- Pause the picture with the button on the preview, or turn off **Live wallpaper** to keep only the sound. **Sound** mutes or restores the mix without changing the picture.
- In **Settings**, choose Coarse, Balanced or Fine ASCII detail. Turn off **All displays** to use just the main screen. **Open at login** is optional and starts off.
- The scene normally runs at 30 fps. **Save energy at 15 fps** or macOS Low Power Mode reduces the frame rate. Rendering pauses when the scene is fully covered and the controls are closed.

Terrarium saves your settings locally. Right-click the menu bar icon for quick controls. **Quit Terrarium** stops playback and removes the scene. Your system wallpaper stays unchanged.

## Build on a Mac

Use Xcode or its Command Line Tools for the Swift compiler and macOS SDK. After cloning, the included artwork and sound files let you build offline.

```sh
git clone https://github.com/tsieck/terrarium.git
cd terrarium
./build.sh build
open "build/Terrarium.app"
```

The script builds for the current Mac architecture, applies an ad hoc signature for local use, and creates `build/Terrarium-macOS.zip` alongside the app. Use a fresh output folder for another build, such as `./build.sh build/next`.

Public releases go through a separate [signing and notarization process](docs/releasing.md).

## Edit the scene and sound

`Scene/art.js` draws the garden, glass and moving wildlife. `Scene/renderer.js` supplies the local time of day and the garden’s age. The WebGL shader in `Scene/glyphs.glsl` converts the scene to ASCII. `Audio.swift` plays one stereo mix across all displays.

Regenerate only the assets you changed, then rebuild the app. The first two commands need Node.js. No additional packages are required.

- `node Scene/build.mjs` rebuilds `Resources/Scene.html`. Open it in a browser to preview the picture.
- `node Sound/render.mjs` regenerates the stereo files in `Resources/audio/`.
- `swift Icon.swift` redraws the app icon and menu bar symbol.

## Native checks

Quit Terrarium and run these commands in a logged-in Mac desktop session from the source folder.

```sh
./build.sh checks check
mkdir -p captures
cd captures
"../checks/Terrarium.app/Contents/MacOS/Terrarium" --verify-wallpaper
```

The diagnostic app uses separate settings, opens the controls and plays quiet audio. It checks the desktop view, preview, animation, firefly activity, brightness, pause and audio controls. It writes snapshots of its own scene and controls into `captures/`, prints its results and exits automatically.
