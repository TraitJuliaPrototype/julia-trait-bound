# Blood, beside Rust and our design (2027-01-01)

Asked by the user: "look at the relatively new language called blood, what does it bring to the table beyond Rust? How does it get fast compile times?" Read: the project's site and change log, and articles by people who tried it (sources below). **Not read:** its source and the documents in its repository. What is said here of its compiler's inside comes from the change log and the articles. Nothing was run.

**Which Blood.** The one by Kit Langton at Anomaly (makers of OpenCode): public since 2026-12-22, releases 0.0.19 to 0.0.30 by today, "early pre-alpha". An unrelated research language of the same name (jkindrix/blood) has effects, multiple dispatch and code named by its content; its dispatch at run time is not built.

## Beyond Rust

- **No lifetimes to write.** The checker reads each body and keeps a summary: where the result can point, and what the function changes. Callers are checked against the summary. It accepts programs that Rust refuses, since Rust reads the signature only.
  - *The price:* an edit of a body can make a caller fail that nobody touched. An optional clause `from` fixes part of the summary in the signature.
- **What a function uses and how it fails is in its signature** (`needs`, `fails`). A test gives it another file system or clock with `provide`.
- **Values with a condition** (`type Month = u8 where …`), property tests, a model checker for small state machines; overflow is checked in release builds.
- **No `dyn`:** an enum, a generic bound or a service in its place.
- **Not there yet:** by its own security page the ownership checker "still accepts some unsafe programs".

## Compile times: the check is fast, the build is not

The project's own numbers, a made program of a million lines, version 0.0.17, two or three runs, called provisional; the functions handle plain numbers only:

| | Blood | Cargo |
|---|---|---|
| check after an edit in a leaf | 78 ms | 541 ms |
| check after an edit in the middle | 81 ms | 7,568 ms |
| development build after an edit in a leaf | 9.5 s | 0.74 s |
| development build from nothing | 37.7 s | 48.2 s |
| release build from nothing | 62.5 s | 41.8 s |

An independent test of some 600 lines: check 38 ms against 72, development build 213 ms against 155, release build 531 against 372.

**Why the check is fast:**
1. `blood check` makes no code. The build goes through LLVM, as Rust's does.
2. The unit is one definition, not a crate. Results are kept on disk by a hash of what they depend on.
3. After an edit, callers are checked again only if the signature or the summary changed. Likely this, with point 2, is why the edit in the middle costs as little as the one in a leaf (my reading). That program's functions do not exercise the case where a summary changes.
4. Tests are kept the same way: a test runs again only when something it depends on changed. The idea is from Unison.

## What it says for us

- **A caller may rely on a summary of the body:** that is Julia's inferred result. Their caller that fails for an edit elsewhere is our finding 1163, and their `from` is our declared result. It supports the rule we have: inferred within a package, declared across packages.
- **Stop where nothing changed.** In Julia, and in our facts rule ([facts](../reference/facts.md): "a CodeInstance it holds an edge to is invalidated"), a method defined again ends its callers also when its result, effects and the rest are what they were. Blood stops there, as rustc does ([the earlier research](incremental-precedents-research-2026-10-27.md) §2). For us: a caller that did not inline the callee, and read only its result type and effects, could stay and be linked to the new code. Not measured how much a session would gain: step 6 of the demonstration compiles 4 instances in 0.16 s, so little there; the package check after an edit is where to look.
- **Say which time is meant.** "Fast compile times" stands for the check alone here, and readers were misled. Our claims name check, first call and build apart.

## Sources

[blood-lang.org](https://blood-lang.org/) and its [change log](https://blood-lang.org/changelog.html); [the comparison with Rust by rotecodefraktion](https://www.rotecodefraktion.de/en/blog/blood-programmiersprache-rust-vergleich/); [on lifetimes, RuntimeStack](https://dev.to/runtimestack/blood-language-rust-without-lifetimes-but-how-1edi); [the benchmark's numbers, arshtechpro](https://dev.to/arshtechpro/blood-a-programming-language-for-ai-agents-or-for-the-rest-of-us-2apm); [the interview and the test of its cache, Sulat](https://news.sulat.com/2026/12/24/kit-langton-blood-interview/); [agentlanguages.dev](https://agentlanguages.dev/languages/blood/); [Bitdoze](https://www.bitdoze.com/blood-programming-language/).
