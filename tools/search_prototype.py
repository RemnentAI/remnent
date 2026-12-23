"""Reference implementation of the search pipeline, measured on survival-llm's Essentials pack.

    make search-eval                                              # narrow searches, with and without rewrite
    uv run --project tools --extra rerank tools/search_prototype.py --rerank

The Swift version must match these numbers. "Facts" is the share of each question's required facts that
appear in the top 5 passages; it is not answer accuracy. Query words and passage layout follow
survival-llm (MIT, see evals/LICENSE.survival-llm). evals/rewrites.json holds keywords produced once by
Apple's on-device model (tools/rewrite_queries.swift).
"""

import hashlib
import json
import re
import sqlite3
import statistics
import sys
import time
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CACHE = ROOT / ".cache"
PACK = CACHE / "essentials"
PACK_URL = "https://github.com/anonnerdfrenzy/survival-llm/releases/download/library-2026-10-28/library-lite.zip.000"
PACK_SHA256 = "0e9fc46df8288c1aa9a81b87386acd224963b8a1b2fd44d51078089d3dee8686"
OFFICIAL = (
    "ready-gov cdc-travel medlineplus nhs-medicines military-medicine wikem survival-manuals "
    "first-aid-guides usda-canning risk"
).split()
STOPWORDS = set(
    """a about above after again against all am an and any are as at be because been before being below
between both but by can could did do does doing down during each few for from further had has have having he her here
hers herself him himself his how i if in into is it its itself just me more most my myself no nor not now of off on
once only or other our ours ourselves out over own same she should so some such than that the their theirs them
themselves then there these they this those through to too under until up very was we were what when where which
while who whom why will with would you your yours yourself yourselves""".split()
)
RANKED = "AND rank MATCH 'bm25(4.0, 1.0)' ORDER BY rank LIMIT 30"


def fetch_pack():
    if (PACK / "index.sqlite").exists():
        return
    CACHE.mkdir(exist_ok=True)
    archive = CACHE / "essentials.zip"
    print("downloading the Essentials pack (1.3 GB)...", flush=True)
    urllib.request.urlretrieve(PACK_URL, archive)
    with open(archive, "rb") as f:
        digest = hashlib.file_digest(f, "sha256").hexdigest()
    if digest != PACK_SHA256:
        sys.exit(f"checksum mismatch: {digest}")
    with zipfile.ZipFile(archive) as z:
        z.extractall(PACK)
    archive.unlink()


class Library:
    def __init__(self):
        self.db = sqlite3.connect(f"file:{PACK / 'index.sqlite'}?mode=ro", uri=True)
        self.db.execute("CREATE VIRTUAL TABLE temp.vocab USING fts5vocab(main, fts, row)")
        self.files = dict(self.db.execute("SELECT id, path FROM files"))
        self.frequency = {}
        self.official = self._official_index()

    def passage(self, passage_id):
        doc_id, title, source, file_id, offset, length = self.db.execute(
            "SELECT d.id, d.title, s.key, d.file_id, p.offset, p.length FROM passages p "
            "JOIN docs d ON d.id = p.doc_id JOIN sources s ON s.id = d.source_id WHERE p.id = ?",
            (passage_id,),
        ).fetchone()
        with open(PACK / "text" / self.files[file_id], "rb") as f:
            f.seek(offset)
            text = f.read(length).decode("utf-8", "replace")
        return {"id": passage_id, "doc": doc_id, "title": title, "source": source, "text": text}

    def _official_index(self):
        """A small index of only the official sources, with the same passage ids as the main one."""
        path = CACHE / "official.sqlite"
        if path.exists():
            return sqlite3.connect(path)
        print("building the official-sources index...", flush=True)
        index = sqlite3.connect(path)
        index.execute(
            "CREATE VIRTUAL TABLE fts USING fts5(title, body, content='', "
            "tokenize='porter unicode61 remove_diacritics 2')"
        )
        marks = ",".join("?" * len(OFFICIAL))
        ids = self.db.execute(
            "SELECT p.id FROM passages p JOIN docs d ON d.id = p.doc_id "
            f"JOIN sources s ON s.id = d.source_id WHERE s.key IN ({marks})",
            OFFICIAL,
        ).fetchall()
        for (passage_id,) in ids:
            p = self.passage(passage_id)
            index.execute("INSERT INTO fts(rowid, title, body) VALUES(?, ?, ?)", (passage_id, p["title"], p["text"]))
        index.commit()
        return index

    def rarest(self, words, count):
        for word in words:
            if word not in self.frequency:
                # The vocabulary holds stems; this is a rough match for them.
                stem = re.sub(r"(ing|ed|es|s)$", "", word) if len(word) > 4 else word
                row = self.db.execute("SELECT doc FROM temp.vocab WHERE term = ?", (stem,)).fetchone()
                self.frequency[word] = row[0] if row else 0
        found = sorted((w for w in words if self.frequency[w]), key=self.frequency.get)
        return found[:count] or words[:count]

    def candidates(self, words, official_only=False):
        """Official sources with any of the words, plus the whole library (or them again) with the rarest words."""
        if not words:
            return []
        lists = [self._match(self.official, " OR ".join(quoted(words)))]
        for count in (3, 2):
            rare = " ".join(quoted(self.rarest(words, count)))
            narrow = self._match(self.official if official_only else self.db, rare)
            if len(narrow) >= 10:
                break
        lists.append(narrow)
        scores = {}
        for ids in lists:  # reciprocal rank fusion
            for position, passage_id in enumerate(ids):
                scores[passage_id] = scores.get(passage_id, 0) + 1 / (60 + position)
        return sorted(scores, key=scores.get, reverse=True)

    def top(self, ids, count):
        """The first passages from ids, at most one per article."""
        results, seen = [], set()
        for passage_id in ids:
            p = self.passage(passage_id)
            if p["doc"] not in seen:
                seen.add(p["doc"])
                results.append(p)
                if len(results) == count:
                    break
        return results

    @staticmethod
    def _match(db, query):
        return [row[0] for row in db.execute(f"SELECT rowid, rank FROM fts WHERE fts MATCH ? {RANKED}", (query,))]


def query_words(text):
    return [w for w in re.findall(r"[\w']+", text.lower()) if w not in STOPWORDS and len(w) > 1][:12]


def quoted(words):
    return ['"' + w.replace('"', "") + '"' for w in words]


def words_for(question, rewrite):
    """The question's words, plus those of its rewrite phrases."""
    words = query_words(question)
    for phrase in rewrite:
        words += query_words(phrase)
    return list(dict.fromkeys(words))


def load_reranker():
    from fastembed.rerank.cross_encoder import TextCrossEncoder

    return TextCrossEncoder("Xenova/ms-marco-MiniLM-L-6-v2")


def reranked(library, model, question, rewrite, official_only=False):
    """The full pipeline: 20 candidates, re-sorted against the question and rewrite, best 5."""
    pool = library.top(library.candidates(words_for(question, rewrite), official_only), 20)
    query = " ".join([question, *rewrite])
    scores = model.rerank(query, [(p["title"] + ". " + p["text"])[:700] for p in pool])
    return [p for _, p in sorted(zip(scores, pool), key=lambda pair: -pair[0])][:5]


def evaluate(search, questions, key):
    facts, times, on_topic = [], [], 0
    for item in questions:
        start = time.perf_counter()
        found = search(item[key])
        times.append((time.perf_counter() - start) * 1000)
        text = "\n".join(p["title"] + "\n" + p["text"] for p in found)
        on_topic += any(re.search(item["about"], p["title"], re.I) for p in found)
        facts.append(sum(bool(re.search(m, text, re.I)) for m in item["must"]) / len(item["must"]))
    return 100 * statistics.mean(facts), on_topic, statistics.median(times)


def main():
    fetch_pack()
    library = Library()
    questions = json.loads((ROOT / "evals" / "questions.json").read_text())
    rewrites = json.loads((ROOT / "evals" / "rewrites.json").read_text())

    setups = {
        "narrow searches": lambda q: library.top(library.candidates(words_for(q, [])), 5),
        "+ rewrite": lambda q: library.top(library.candidates(words_for(q, rewrites.get(q, []))), 5),
    }
    if "--rerank" in sys.argv:
        model = load_reranker()
        setups["+ rewrite + rerank"] = lambda q: reranked(library, model, q, rewrites.get(q, []))

    for name, search in setups.items():
        for key in ("question", "casual"):
            evaluate(search, questions, key)  # warm the file cache
            facts, on_topic, ms = evaluate(search, questions, key)
            print(f"{name:20} {key:9} facts {facts:3.0f}%  on topic {on_topic:2}/{len(questions)}  {ms:5.0f} ms")


if __name__ == "__main__":
    main()
