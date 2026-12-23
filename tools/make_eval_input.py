"""Picks the passages for the on-phone model test: each question, in both wordings, with its top 5.

The output holds library text, some of it under non-commercial licenses, so it stays in .cache/.
"""

import json

from search_prototype import CACHE, ROOT, Library, fetch_pack, load_reranker, reranked


def main():
    fetch_pack()
    library = Library()
    model = load_reranker()
    questions = json.loads((ROOT / "evals" / "questions.json").read_text())
    rewrites = json.loads((ROOT / "evals" / "rewrites.json").read_text())

    cases = []
    for number, item in enumerate(questions, 1):
        for wording in ("question", "casual"):
            question = item[wording]
            passages = reranked(library, model, question, rewrites.get(question, []))
            cases.append(
                {
                    "id": f"{number:02}-{wording}",
                    "question": question,
                    "passages": [{k: p[k] for k in ("title", "source", "text")} for p in passages],
                }
            )

    path = CACHE / "eval" / "input.json"
    path.parent.mkdir(exist_ok=True)
    path.write_text(json.dumps({"cases": cases}))
    print(f"{len(cases)} cases written to {path.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
