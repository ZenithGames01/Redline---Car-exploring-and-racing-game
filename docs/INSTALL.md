# REDLINE 0.2.0 release candidate

## macOS

Unzip the universal archive and open REDLINE.app. The same app supports Apple silicon and Intel Macs. The preview has an ad hoc signature and has no Apple notarization. macOS may block the first launch. For your own copy of this preview, use **System Settings → Privacy & Security → Open Anyway** if macOS offers it.

## ChromeOS

Use a Chromebook with **Settings → Developers → Linux development environment** enabled. Open the matching .deb in Files and choose **Install with Linux**. Launch **REDLINE** from the app launcher under **Linux apps**. To check the architecture, run `dpkg --print-architecture` in the Linux Terminal. Choose **amd64** for Intel/AMD or **arm64** for ARM. The browser build works on compatible devices where Linux apps are unavailable.

## Host the browser build

1. Extract the website ZIP and upload its contents together to a directory on your HTTPS website, for example `/play/redline/`.
2. Serve the `.wasm` file as `application/wasm`. Serve the `.js` files as JavaScript. Keep the export filenames and directory layout.
3. Link to `/play/redline/index.html`. Players click **Play in browser** and use a keyboard or controller. The single-threaded build needs a WebGL 2 browser. It works with standard static hosting.

To preview locally from the extracted folder, run `python3 -m http.server 9000` and visit `http://localhost:9000`. Browser saves are stored on that browser and site. Opening the game through private browsing, clearing site data, or changing sites can affect access to saves. The public website ZIP includes REDLINE's original models and scenery. The private desktop previews and private website ZIP include the supplied packs. Use the public website ZIP when publishing a site accessible to other people.

To reproduce the archives on Linux, install Godot 4.7.2 and its release export templates, then run `bash tools/release/package.sh` from the checkout. The archives appear in `build/release`.
