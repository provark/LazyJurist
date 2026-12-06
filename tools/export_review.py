"""Exports the motion bank as Markdown for legal review by a lawyer or an AI model.

Usage (from the repo root): python3 tools/export_review.py data.js review

Writes one file with every track plus one file per track (for chat tools with
upload limits). Each file starts with review instructions and a template for
proposing new motions in the bank's JSON format. The review/ folder is ignored
by Git; regenerate it whenever data.js changes.
"""
import os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from convert_data import load_bank

src, out_dir = sys.argv[1], sys.argv[2]
all_tracks, topics = load_bank(src)
tracks = [dict(track, key=key) for key, track in all_tracks.items() if track.get("motions")]
os.makedirs(out_dir, exist_ok=True)

INSTRUCTIONS = """# Lazy Jurist — Motion Bank Legal Review

Lazy Jurist is a study game. The player is a judge who rules GRANT or DENY on a
motion based on a short record. Each card has one correct ruling, or is marked
SPLIT when either ruling is defensible. The game covers U.S. federal law and is
meant to reflect controlling authority. Some close issues are simplified for
gameplay, but the stated answer and explanation must be right under the
majority/controlling rule.

Conventions:
- "Party" is whose counsel brings the motion; GRANT gives that party what it asks for.
- SPLIT cards must have a genuine, explainable disagreement (circuit split, open
  question, or fact-bound standard), not just a hard question.

## Task 1 — Verify every motion

For each motion below, check:
1. **Ruling:** Is the stated answer correct under current federal law? Consider
   any decisions or rule amendments after the card was written.
2. **Explanation:** Is it accurate, and does it state the rule that actually decides the facts?
3. **Citation:** Do the rule numbers, case names, years, and pin cites exist and support the point?
4. **Facts:** Do the facts give enough to decide? Is anything missing or misleading?
5. **Split label:** Should a card marked SPLIT have a single answer, or the reverse?

Reply with a table. Include only motions that need attention, plus a one-line
count of the motions you confirmed:

| ID | Verdict | Problem | Suggested fix | Source |
|---|---|---|---|---|

Verdict is one of: INCORRECT ANSWER, INACCURATE EXPLANATION, BAD CITATION,
OUTDATED, FACTS UNCLEAR, SHOULD BE SPLIT, SHOULD NOT BE SPLIT.
Cite real authority for every fix. If you are unsure, say so rather than guess.

## Task 2 — Propose new motions (optional)

Propose new motions as JSON objects in exactly this format. Use the next unused
ID for the track; the last IDs in use are listed under each track heading.

```json
{
  "id": "evidence-033",
  "title": "Motion to Exclude ... — Short Theory",
  "difficulty": "easy | medium | hard",
  "party": "plaintiff | defendant | prosecution | government | ...",
  "flavor": "2–4 sentence record with the facts needed to decide.",
  "explanation": "1–2 sentences stating the controlling rule and why it decides these facts.",
  "citation": "Fed. R. Evid. 403; Case v. Name, 123 U.S. 456 (2000)",
  "correctRuling": "grant | deny | either",
  "ruling": { "grant": "short outcome, e.g. evidence excluded", "deny": "short outcome" },
  "consequence": {
    "grant": "One sentence describing the result of granting.",
    "deny": "One sentence describing the result of denying."
  },
  "repEffect": { "grant": 10, "deny": -12 },
  "legacyTitles": ["(same as title)"],
  "topic": "(one of the track's topic keys)",
  "jurisdiction": "U.S. federal",
  "lastReviewed": null,
  "ambiguous": false,
  "ambiguityReason": null,
  "authorities": [ { "label": "Evidence Rule 403", "url": "https://www.law.cornell.edu/rules/fre/rule_403" } ]
}
```

Rules for new motions:
- repEffect: the correct ruling gets +8 to +14 and the wrong one gets −10 to −18.
  Harder cards may have larger swings. SPLIT cards use +5 / +5, with
  "ambiguous": true and an "ambiguityReason".
- Keep each track roughly balanced between GRANT and DENY answers. Avoid cue
  words in the title or facts that give the answer away.
- Authority URLs must be real, stable https links (Cornell LII, supremecourt.gov, Justia).
- Don't duplicate an existing card's issue unless the facts change the outcome.
"""


def motion_md(m):
    answer = "SPLIT (either)" if m["correctRuling"] == "either" else m["correctRuling"].upper()
    lines = [
        f"### {m['id']} — {m['title']}",
        f"- **Topic:** {m['topic']} · **Difficulty:** {m['difficulty']} · **Moving party:** {m['party']}",
        f"- **Facts:** {m['flavor']}",
        f"- **Options:** GRANT = {m['ruling']['grant']} · DENY = {m['ruling']['deny']}",
        f"- **Answer:** {answer}",
    ]
    if m.get("ambiguityReason"):
        lines.append(f"- **Why split:** {m['ambiguityReason']}")
    lines += [
        f"- **Explanation:** {m['explanation']}",
        f"- **Citation:** {m['citation']}",
        "- **Links:** " + " · ".join(f"{a['label']} <{a['url']}>" for a in m["authorities"]),
    ]
    return "\n".join(lines)


def track_md(track):
    ms = track["motions"]
    counts = {r: sum(m["correctRuling"] == r for m in ms) for r in ("grant", "deny", "either")}
    keys = ", ".join(t["key"] for t in topics.get(track["key"], []))
    header = (f"## Track: {track['name']} (`{track['key']}`)\n\n"
              f"{len(ms)} motions · {counts['grant']} GRANT / {counts['deny']} DENY / {counts['either']} SPLIT · "
              f"last ID `{ms[-1]['id']}` · topic keys: {keys}\n")
    return header + "\n" + "\n\n".join(motion_md(m) for m in ms) + "\n"


def write(name, body):
    path = os.path.join(out_dir, name)
    with open(path, "w", encoding="utf-8") as f:
        f.write(INSTRUCTIONS + "\n---\n\n" + body)
    print(f"{path}: {os.path.getsize(path) // 1024} KB")


write("LazyJurist_Review_All.md", "\n---\n\n".join(track_md(t) for t in tracks))
for t in tracks:
    write(f"LazyJurist_Review_{t['key']}.md", track_md(t))
