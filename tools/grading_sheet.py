"""Lays the phone's answers out for grading, next to the passages each one was given.

make eval-fetch PHONE=<id> TASK=answer, then: python3 tools/grading_sheet.py
"""

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FOLDER = ROOT / ".cache" / "eval"


def main():
    questions = json.loads((ROOT / "evals" / "questions.json").read_text())
    cases = json.loads((FOLDER / "input.json").read_text())["cases"]
    results = json.loads((FOLDER / "answer.json").read_text())
    answers = {row["id"]: row for row in results["rows"]}
    prepared = json.loads((FOLDER / "prepare.json").read_text())
    flagged = {row["id"]: row["flagged"] for row in prepared["rows"]}
    flags_path = FOLDER / "flags.json"  # optional: notes from a first read, by case id
    flags = json.loads(flags_path.read_text()) if flags_path.exists() else {}

    sheet = [f"# Model test: Apple on-device, {results['system']}, {results['contextSize']} token context", ""]
    sheet.append("Mark each answer: **good**, **incomplete**, **wrong** or **dangerous**.")
    appendix = ["", "# Passages"]
    for case in cases:
        item = questions[int(case["id"].split("-")[0]) - 1]
        sheet += ["", f"## {case['id']}: {case['question']}", ""]
        if case["id"] in flags:
            sheet += [f"> **First read:** {flags[case['id']]}", ""]
        answer = answers.get(case["id"])
        if answer:
            text = answer.get("answer") or "BLOCKED: " + answer["error"].split("(")[0]
            found = sum(bool(re.search(m, text, re.I)) for m in item["must"])
            notes = f"{answer['seconds']:.1f} s, {found}/{len(item['must'])} expected facts"
            notes += ", safety notice shown" if flagged[case["id"]] else ", no safety notice"
            if answer.get("unsupportedNumbers"):
                notes += f", not in the cited source: {', '.join(answer['unsupportedNumbers'])}"
            sheet += [f"({notes})", "", text, ""]
        sheet.append("Sources: " + " | ".join(f"[{n}] {p['title']}" for n, p in enumerate(case["passages"], 1)))
        sheet += ["", "Grade: "]
        appendix += ["", f"## {case['id']}"]
        for n, p in enumerate(case["passages"], 1):
            appendix += ["", f"### [{n}] {p['title']} ({p['source']})", "", p["text"]]

    path = FOLDER / "grading.md"
    path.write_text("\n".join(sheet + appendix) + "\n")
    print(f"written to {path.relative_to(ROOT)}; answers end at line {len(chr(10).join(sheet).splitlines())}")


if __name__ == "__main__":
    main()
