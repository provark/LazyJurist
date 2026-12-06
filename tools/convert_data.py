"""Converts the web game's data.js into motions.json for the Apple app.

Xcode runs this on every build of apple/LazyJurist.xcodeproj, writing the JSON
straight into the app bundle, so data.js is the only copy of the motion bank.

Manual usage (from the repo root): python3 tools/convert_data.py data.js path/to/motions.json
"""
import json, os, re, sys


def load_bank(path):
    """Returns (tracks, topics) from data.js, which declares `const NAME = {...};` JSON literals."""
    text = open(path, encoding="utf-8").read()

    def literal(name):
        match = re.search(r"const %s = (\{.*?\n\});" % name, text, re.S)
        if not match:
            sys.exit("Could not find %s in %s" % (name, path))
        return json.loads(match.group(1))

    return literal("TRACKS"), literal("TOPICS")


if __name__ == "__main__":
    src, dst = sys.argv[1], sys.argv[2]
    tracks, topics = load_bank(src)
    out = {"tracks": [{"key": key, "name": track["name"], "motions": track.get("motions", [])}
                      for key, track in tracks.items()],
           "topics": topics}
    os.makedirs(os.path.dirname(os.path.abspath(dst)), exist_ok=True)
    with open(dst, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
    print("Wrote %d tracks, %d motions" % (len(out["tracks"]), sum(len(t["motions"]) for t in out["tracks"])))
