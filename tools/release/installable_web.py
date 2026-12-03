"""Add Chrome install and offline support to a Godot web export."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil


HERE = Path(__file__).resolve().parent
ICONS = {size: f"icon-{size}.png" for size in (192, 512)}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("export", type=Path)
    output = parser.parse_args().export
    index = output / "index.html"
    marker = '  <link rel="manifest" href="redline.webmanifest">'
    html = index.read_text(encoding="utf-8")
    if marker not in html:
        html = html.replace("</head>", marker + '\n  <meta name="theme-color" content="#0f151e">\n</head>')
        html = html.replace("</body>", '  <script src="install-web.js"></script>\n</body>')
        index.write_text(html, encoding="utf-8")

    for icon in ICONS.values():
        shutil.copyfile(HERE / icon, output / icon)
    shutil.copyfile(HERE / "install-web.js", output / "install-web.js")
    manifest = {
        "id": "./",
        "name": "REDLINE",
        "short_name": "REDLINE",
        "description": "Drive and explore Cinder Coast.",
        "start_url": "./",
        "scope": "./",
        "display": "standalone",
        "background_color": "#0f151e",
        "theme_color": "#0f151e",
        "icons": [
            {"src": icon, "sizes": f"{size}x{size}", "type": "image/png", "purpose": "any"}
            for size, icon in ICONS.items()
        ],
    }
    (output / "redline.webmanifest").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")

    exports = sorted(path.name for path in output.glob("index.*") if path.is_file())
    files = exports + ["install-web.js", "redline.webmanifest", *ICONS.values()]
    worker = (HERE / "offline.js").read_bytes()
    digest = hashlib.sha256(worker)
    for filename in files:
        digest.update(filename.encode())
        digest.update((output / filename).read_bytes())
    definitions = (
        f"const BUILD_ID = {json.dumps(digest.hexdigest()[:20])};\n"
        f"const BUILD_FILES = {json.dumps(files)};\n"
    )
    (output / "offline-worker.js").write_bytes(definitions.encode() + worker)


if __name__ == "__main__":
    main()
