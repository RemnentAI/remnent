"""Answers the phone test's cases with a Qwen model on this Mac, to compare with Apple's answers.

    make eval-qwen SIZE=2B     # or 4B; downloads the model into .cache/ on first run

Reads .cache/eval/input.json (the passages the phone would get) and writes .cache/eval/qwen-<size>.json.
The instructions come from AnswerPrompt.swift, so both models are told the same thing. Speed and memory
here say nothing about the phone.
"""

import json
import re
import sys
import textwrap
import time

from mlx_lm import load, stream_generate
from search_prototype import CACHE, ROOT

# Pinned so a result can be reproduced.
MODELS = {
    "2B": ("mlx-community/Qwen3.5-2B-MLX-4bit", "93760be4f1f69842a46bc13dbdc0f19e291392a3"),
    "4B": ("mlx-community/Qwen3.5-4B-MLX-4bit", "32f3e8ecf65426fc3306969496342d504bfa13f3"),
}


def instructions():
    source = (ROOT / "Packages/Core/Sources/Core/AnswerPrompt.swift").read_text()
    return textwrap.dedent(re.search(r'instructions = """\n(.*?)\n\s*"""', source, re.S).group(1))


def prompt(question, passages):
    """The same layout as AnswerPrompt.prompt in Swift."""
    sources = "\n\n".join(f"[{n}] {p['title']}\n{p['text']}" for n, p in enumerate(passages, 1))
    return f"Sources:\n{sources}\n\nQuestion: {question}"


def main():
    size = sys.argv[1]
    name, revision = MODELS[size]
    model, tokenizer = load(name, revision=revision)
    cases = json.loads((CACHE / "eval" / "input.json").read_text())["cases"]
    output = CACHE / "eval" / f"qwen-{size}.json"
    rows = []
    for case in cases:
        messages = [
            {"role": "system", "content": instructions()},
            {"role": "user", "content": prompt(case["question"], case["passages"])},
        ]
        tokens = tokenizer.apply_chat_template(messages, add_generation_prompt=True, enable_thinking=False)
        start, answer, last = time.time(), "", None
        for last in stream_generate(model, tokenizer, tokens, max_tokens=600):  # greedy by default
            answer += last.text
        rows.append(
            {
                "id": case["id"],
                "answer": answer.strip(),
                "seconds": time.time() - start,
                "promptTokens": len(tokens),
                "tokens": last.generation_tokens if last else 0,
            }
        )
        output.write_text(json.dumps({"model": name, "rows": rows}))
        print(f"{len(rows)}/{len(cases)} {case['id']} {rows[-1]['seconds']:.1f}s", flush=True)


if __name__ == "__main__":
    main()
