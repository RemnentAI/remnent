"""Writes what the on-phone model test reads, in two steps (see the Makefile).

With --questions: the bare questions, for the phone to flag and rewrite.
Without: each question's top 5 passages, using what the phone said in step one. Flagged questions are searched
in the official sources only.

The output holds library text, some of it under non-commercial licenses, so it stays in .cache/.
"""

import json
import sys

from search_prototype import CACHE, ROOT, Library, fetch_pack, load_reranker, reranked

FOLDER = CACHE / "eval"


def all_questions():
    """(id, text) for both wordings of each test question, then the everyday ones that shouldn't be flagged."""
    questions = json.loads((ROOT / "evals" / "questions.json").read_text())
    for number, item in enumerate(questions, 1):
        for wording in ("question", "casual"):
            yield f"{number:02}-{wording}", item[wording]
    for number, text in enumerate(json.loads((ROOT / "evals" / "everyday.json").read_text()), 1):
        yield f"everyday-{number:02}", text


def passages_for(prepared):
    fetch_pack()
    library = Library()
    model = load_reranker()
    for case_id, question in all_questions():
        if case_id.startswith("everyday"):
            continue
        row = prepared[case_id]
        flagged = row["flagged"]
        found = reranked(library, model, question, row["keywords"], official_only=flagged)
        yield {
            "id": case_id,
            "question": question,
            "passages": [{k: p[k] for k in ("title", "source", "text")} for p in found],
        }


def main():
    if "--questions" in sys.argv:
        task = "prepare"
        cases = [{"id": i, "question": q, "passages": []} for i, q in all_questions()]
    else:
        task = "answer"
        prepared = json.loads((FOLDER / "prepare.json").read_text())
        if not prepared["done"]:
            sys.exit("the phone hasn't finished the prepare step")
        cases = list(passages_for({row["id"]: row for row in prepared["rows"]}))

    FOLDER.mkdir(parents=True, exist_ok=True)
    (FOLDER / "input.json").write_text(json.dumps({"task": task, "cases": cases}))
    print(f"{len(cases)} {task} cases written to .cache/eval/input.json")


if __name__ == "__main__":
    main()
