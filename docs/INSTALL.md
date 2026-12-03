# REDLINE 0.2.0 release candidate

## macOS

Unzip the universal archive and open REDLINE.app. The same app supports Apple silicon and Intel Macs. The preview has an ad hoc signature and has no Apple notarization. macOS may block the first launch. For your own copy of this preview, use **System Settings → Privacy & Security → Open Anyway** if macOS offers it.

## ChromeOS

Open the hosted game link in Chrome. Choose **Install REDLINE** on the game's start screen or use **Chrome menu → Cast, save and share → Install page as app**. REDLINE opens in its own window and appears in the Chromebook launcher. Linux and Developer Mode are unnecessary.

On the first online visit, wait for **Ready for offline play** before closing REDLINE or disconnecting. That downloads the game into Chrome's offline storage. You can also play directly in Chrome without installing the app. Some managed Chromebooks restrict app installation, so use **Play in browser** if that option is available and the install option is missing.

## Host the browser build

1. Extract the website ZIP and upload its contents together to a directory on your HTTPS website, for example `/play/redline/`.
2. Serve the `.wasm` file as `application/wasm`. Serve `.js` files as JavaScript and `.webmanifest` as `application/manifest+json`. Serve `offline-worker.js` from the same folder and allow browsers to revalidate it. Keep the export filenames and directory layout.
3. Link to `/play/redline/`. Players can install REDLINE from Chrome or click **Play in browser** and use a keyboard or controller. The single-threaded build needs a WebGL 2 browser. It works with standard static hosting.

To preview locally from the extracted folder, run `python3 -m http.server 9000` and visit `http://localhost:9000`. Browser saves are stored on that browser and site. Opening the game through private browsing, clearing site data, or changing sites can affect access to saves. The public website ZIP includes REDLINE's original models and scenery. The private desktop previews and private website ZIP include the supplied packs. Use the public website ZIP when publishing a site accessible to other people.

To reproduce the archives on Linux, install Godot 4.7.2 and its release export templates, then run `bash tools/release/package.sh` from the checkout. The archives appear in `build/release`. To regenerate just the browser and Chromebook archives, run `bash tools/release/package-web.sh` after importing the Godot project.
