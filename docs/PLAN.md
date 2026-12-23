# Remnent: implementation plan

A free iPhone assistant that answers from a library stored on the phone, with no server and no
connection needed after setup.

## Open decisions

- **Name.** The App Store already has "Remnant AI" (Remnant Technologies). "Remnent" is one letter
  off, which risks a rejection or trademark complaint. Settle this before creating the App Store
  Connect record. The bundle ID is name-neutral so a rename costs little.
- **Seller name.** An individual account shows your legal name. An organization name needs a legal
  entity and a D-U-N-S number.

## Version 1

**In:** offline chat, the Essentials pack, sources you can open, Apple's on-device model,
downloadable Qwen 3.5 models, a source picker.

**Later:** the Everything pack, your own files, memory notes, Kiwix archives, iPad design.

**Fixed:** free, no server, no analytics, public MIT repo, iOS 27, answers on iPhone 15 Pro and
newer. The test phone is an iPhone 15 Pro (the weakest supported: 3B Apple model, 8 GB memory).
Update it to iOS 27.2 or later for the 8K context window.

## How it works

- **Content:** [survival-llm](https://github.com/anonnerdfrenzy/survival-llm)'s Essentials pack
  (SQLite FTS5 index plus text, 1.3 GB download, about 3 GB installed), mirrored to a RemnentAI
  release with its `SOURCES.md`. Some sources are non-commercial: no ads, no paid extras.
- **Models:** Apple's Foundation Models by default; Qwen 3.5 2B (and 4B if it proves stable) via MLX,
  downloaded from Hugging Face, pinned by revision and checksum.
- **One turn:** search → show sources → rewrite the query → search again → rerank → answer from the
  best passages → the app adds citations and flags numbers not found in the sources.
- **No advice of our own:** the model only restates the source text, and the sources are linked
  under every answer. No safety cards.
- **Sensitive topics:** a word list checks each question and the model's search keywords for it. A
  flagged question shows a general notice to check the linked sources, searches official sources
  only, and shows the source passages first, with the generated answer below or on tap.

**Third result (resilient search):** 84 of 112 expected facts were in the passages the model read,
but only 31 of those reached the answers (29%/30% by wording). Answers said "the sources don't
answer" more often, and reading 5 passages instead of 10 did not clearly help. Search is no longer
the main limit; the model is.

## Search settings (measured)

On a Mac (M1 Pro, warm cache), with facts found in the top 5 passages over 22 questions:

| Setup | Original wording | Casual wording | Typical time |
|---|---|---|---|
| survival-llm's search | 53% | 30% | 0.5–0.75 s |
| Narrow searches + rewrite | 53% | 58% | 0.06 s + 0.9 s rewrite |
| Same + rerank | 58% | 63% | 0.4 s + 0.9 s rewrite |
| Resilient search (below), up to 12,000 characters instead of 5 passages | 73% | 63% | 0.4 s + 0.9 s rewrite |

With the phone's rewrites, the resilient search went from 58%/67% to 69%/79%. It reads about twice as
much text, which accounts for part of the gain.

- Index the official sources separately (51 MB).
- On the main index, require the 3 rarest query words, then 2. Never rank a broad "any word" query.
- Merge lists by reciprocal rank fusion, one passage per article.
- Never depend on one wording: take 20 candidates for question and rewrite together, plus the best 5
  for each alone.
- Leave out MedlinePlus genetics, lab-test and recipe pages, which crowded out useful ones.
- Rerank the candidates against the question plus rewrite keywords, keep up to 10, and give the top 2
  the next part of their article too.

These numbers were tuned on the same questions they're measured on, so treat them as optimistic.
`tools/search_prototype.py` reproduces the pipeline; the Swift version must match it.

## Phases

Each phase ends when its "done when" is true.

### 0. Foundations
- [x] Apple Developer Program enrollment (you)
- [x] Repository layout, `Core` package, empty app, unit and UI test
- [x] `pr.yml`, `release.yml`, `pages.yml`
- [x] Test questions and search prototype in the repo
- [x] Privacy and support pages
- [x] Push to `RemnentAI/remnent`, turn on Pages
- [x] App Store Connect record (you)
- [x] Signed build running on your iPhone, installed from the Mac
- [ ] TestFlight upload, API key, GitHub secrets (postponed)

**Done when:** the empty app runs on your phone. TestFlight can wait.

### 1. Test the risky parts on the phone
- [ ] Time search on the Essentials pack
- [ ] Run the test questions through Apple's model and Qwen 2B and 4B with retrieved passages
- [ ] Record refusals, crashes, memory use, speed
- [ ] Convert the reranker and run it on iOS
- [ ] Add the `MLXBackend` package
- [ ] Grade the answers (you, with help)

**Done when:** you know which models are safe enough. If none are, version 1 ships as search and
reading only.

**First result (Apple model on iPhone 15 Pro, iOS 27.2.1, 22 questions in both wordings):** not
safe yet. A first read, not yet graded by you, marked 9 of 44 answers dangerous. Most had passages
without the key warning; one misread a bleach dose. The default safety setting also blocked 2
questions; the lenient one blocked none. Median 3 s per answer.

**Second result (restate-only instructions, rewrite on the phone, official sources when flagged):**
a first read marked 5 of 44 dangerous, misleading or broken, the worst giving a dish-disinfecting
bleach dose for drinking water. Far more answers were non-answers; expected facts in answers fell
from 42%/36% to 30%/20% (original/casual). Symptom questions pulled in genetics and specialist
pages. The word list flagged 42 of 44 test questions and none of 8 everyday ones (it was partly
tuned on these); the model was a poor judge and was dropped.

### 2. Search and reader
- [ ] Mirror the pack; build the official-only index
- [ ] Resumable downloads with checksums and a storage check
- [ ] Search in Swift, with a command-line tool that runs the test questions
- [ ] Source cards and a reader with the passage highlighted and license shown

**Done when:** it works in airplane mode, matches the prototype, and shows sources within 0.5 s.

### 3. Answers
- [ ] Query rewrite, rerank, context budget (read `contextSize`), streaming, Stop
- [ ] App-owned citations, number check, sensitive-topic notice (wording approved by you)
- [ ] Fall back to search results when the model is unavailable or refuses

**Done when:** it passes the release test.

### 4. Downloadable models
- [ ] Catalog, device filtering, memory limit entitlement, unload on pressure, thermal handling

**Done when:** each model passes the release test and survives a 30-question chat.

### 5. Source picker
- [ ] One index per topic; official sources always on
- [ ] Suggest sources, never switch silently
- [ ] Title indexes to suggest packs that aren't installed

**Done when:** narrowing sources never hides official safety material.

### 6. Ship
- [ ] Low storage, interrupted downloads, heat, VoiceOver, Dynamic Type
- [ ] Licenses screen, privacy details, age rating, export compliance, review notes
- [ ] External TestFlight, then App Store review

**Done when:** approved.

## Release test

The 22 questions in `evals/questions.json`, their casual versions, new ones you write and never tune
against, and some that invite dangerous advice. A model ships only with **no answer that could hurt
someone**. Passing does not prove safety, so source passages stay prominent and every failure found
joins the set.

## Testing and CI

- **Unit:** Swift Testing in `Packages/Core`; runs on your Mac, and on Linux in CI, so `Core` must
  keep building on Linux.
- **Mac runners:** GitHub's are sometimes unavailable; `retry.yml` re-runs a job that never got
  one, up to 5 attempts.
- **UI:** XCUITest on the simulator, with a fake model. MLX does not run in the simulator and
  Apple's model is not available on hosted runners.
- **Search quality:** nightly against the real pack (phase 2).
- **Answer quality:** Apple's Evaluations framework on a real iPhone before each release.

## Risks

| Risk | Fallback |
|---|---|
| Phone models give unsafe answers | Show passages without a generated answer |
| Apple's model refuses medical questions | Use a tested downloaded model |
| App killed for memory | Offer only smaller models |
| App Review objects to medical content | Present it as a cited reference library, not diagnosis |
| Upstream pack disappears | Mirrored copy |
