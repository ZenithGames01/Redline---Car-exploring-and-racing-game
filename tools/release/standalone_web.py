"""Bundle the pinned Godot web export as one offline file for ChromeOS."""

import argparse
import base64
import gzip
import json
from pathlib import Path


# Godot normally fetches the WASM and project pack relative to index.html.
# Chrome's file origin cannot fetch sibling files, so serve the inline bytes.
INLINE_FETCH = r"""
const fetchAsset = window.fetch.bind(window);
window.fetch = async (input, options) => {
  const match = typeof input === "string" && /^index\.(wasm|pck)$/.exec(input);
  if (!match) return fetchAsset(input, options);
  const element = document.getElementById("redline-" + match[1]);
  const encoded = element.textContent;
  const bytes = typeof Uint8Array.fromBase64 === "function" ? Uint8Array.fromBase64(encoded) :
    Uint8Array.from(atob(encoded), c => c.charCodeAt(0));
  const body = new Blob([bytes]).stream().pipeThrough(new DecompressionStream("gzip"));
  element.remove();
  return new Response(body, { headers: {
    "Content-Type": match[1] === "wasm" ? "application/wasm" : "application/octet-stream",
    "Content-Length": element.dataset.size
  }});
};
"""


def replace_once(source, old, new):
    if source.count(old) != 1:
        raise ValueError(f"Unexpected Godot template; expected exactly one {old!r}")
    return source.replace(old, new)


def embed_engine(source):
    engine = (source / "index.js").read_text(encoding="utf-8")
    for name in ("audio.worklet.js", "audio.position.worklet.js"):
        script = (source / f"index.{name}").read_bytes()
        uri = "data:text/javascript;base64," + base64.b64encode(script).decode("ascii")
        # Godot uses these URL expressions for live AudioContext worklets.
        engine = replace_once(engine, 'return `${loadPath}.' + name + '`;', f"return {json.dumps(uri)};")

    # A file URL has no service-worker registration. Guard Godot's PWA hook,
    # which otherwise asks Chrome for the registration while initializing.
    pwa = 'function _godot_js_pwa_cb(p_update_cb){if("serviceWorker"in navigator)'
    engine = replace_once(engine, pwa, pwa.replace('if(', 'if(location.protocol!=="file:"&&'))
    if "</script" in engine.lower():
        raise ValueError("Unescaped script tag in Godot JS")
    return f"<script>\n{INLINE_FETCH}\n{engine}\n</script>"


def embed_binary(source, ext):
    raw = (source / f"index.{ext}").read_bytes()
    encoded = base64.b64encode(gzip.compress(raw, compresslevel=6, mtime=0)).decode("ascii")
    return (
        f'<script type="application/octet-stream" id="redline-{ext}" '
        f'data-size="{len(raw)}">{encoded}</script>'
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("export", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    page = (args.export / "index.html").read_text(encoding="utf-8")
    page = page.replace('  <link rel="manifest" href="redline.webmanifest">\n', "")
    page = page.replace('  <script src="install-web.js"></script>\n', "")
    page = replace_once(page, ">Play in browser<", ">Play offline<")
    assets = [embed_binary(args.export, ext) for ext in ("wasm", "pck")]
    assets.append(embed_engine(args.export))
    page = replace_once(page, '  <script src="index.js"></script>', "\n".join(assets))
    args.destination.write_text(page, encoding="utf-8")


if __name__ == "__main__":
    main()
