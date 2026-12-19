# Maintainer review of `rattle/tools/follows` (the code)

Reviewer's stance: a Rattle maintainer reading this before a merge. Paths are relative to `rattle/` at `9ffcbe269`.
Line numbers are those of that commit.

What I read: `tools/follows/README.md`, `BUILD.bazel`, `src/*.rt`, `follows.sh`, `tests/cases.sh`, `tests/attacks.sh`,
`tests/base`, every `tests/attacks/*/expected`, `research/ASSURANCE_MODEL.md`, `research/LIMITATIONS.md`, the two
adversarial notes, and the earlier `review-MaintainerReview.md`. For conventions I read `tools/format`,
`tools/stack-depth`, `tests/programs/variants.sh`, `compiler/syntax/src/view/items.rt` and `bazel/rules.bzl`.

What I ran: no build, no test, no `follows.sh`. I checked the bash claims below with stub commands in `bash -c`. I
measured disk with `du`. I read reports that earlier runs left in `build/follows/cases/*/report`. `[INFERENCE]` marks
what I traced in source and did not run.

## 0. Summary

The idea and the fail-safe shape are right: "shown" comes only from a Bazel build that passes, and the generator copies
the header by its span. The code is not ready to merge. It is a research driver that grew by rounds, and it shows.

- **One more hole in the gate** [INFERENCE]: two private `use` items that bring one name from two places pass it (M1).
- **The driver fails open or dies silently** where a Bazel query fails (M2, M3).
- **It leaks disk**: 4.3 GB of Bazel outputs from 278 runs on this machine (M4).
- **The gate rewrite left dead code**: `Declared` and all that feeds it, `macro_changed`, `attributes`, `has_receiver`,
  `dir` (M5). About 110 lines of Rattle go with no change in behaviour.
- **The report speaks two vocabularies**, and the roles flip between directions (M6).
- **`--json` prints invalid JSON and has no test** (M7).
- **The tests can't see what they are for**: no case checks what the gate allows, and the attack goldens keep one
  word a function (M8). Nothing runs under `bazel test`.
- **Size**: 1255 lines of Rattle, 480 of bash with 41 lines over 120 columns, 266 fixture files. §6 lists a first PR
  of about half that.

Verdict: **change requested**. M1 to M11 are must-fix before a PR. §2 and §3 can follow.

## 1. Must fix before a PR

### M1. A changed private `use` can change a compared item's meaning (`src/restate.rt:110-150`)

`words` (110-115) holds the words of the public functions' headers only. A private `use` that differs is let through
if it brings no name in `words` (138, 147). But a compared item can write that name, and a header can read that item.

```rust
// old                                   // new: one line differs
mod a { pub const Limit: u8 = 200; }     mod a { pub const Limit: u8 = 200; }
mod b { pub const Limit: u8 = 250; }     mod b { pub const Limit: u8 = 250; }
use a::Limit;                            use b::Limit;
pub const LIMIT: u8 = Limit;             pub const LIMIT: u8 = Limit;
pub fn capped(value: u8) -> u8           pub fn capped(value: u8) -> u8
    ensures { result ≤ types.LIMIT }         ensures { result ≤ types.LIMIT }
```

Traced: every `surface` item has the same text, so 123-134 pass. At 136-142 `serves_bodies` is true for
`use a::Limit;`, since no header writes `Limit`. At 143-150 `use b::Limit;` is private and brings only `Limit`. No
value has a `(`, so `inventory.rt:273` doesn't refuse. `capped` is `Restated`. In the new crate `types.LIMIT` is 250 on
both sides of the call, so both directions prove. This is case 22 (`transitive_constant`, `tests/cases.sh:286-294`)
through an import. The same works with a type: `use a::Width;` against `use b::Width;` under one `struct`.

Change: a private `use` may differ only if no compared text writes a name that it brings. Build `words` from each
module's `surface` items as well as from the headers. Add the pair above as a case that expects `REFUSED`. If the run
shows that it was already refused, keep the case and drop this item.

### M2. Bazel queries that fail are read as "nothing found" (`follows.sh:109-118`, `121`, `151`, `156-157`)

- `121`, `151`, `156-157`: each is `x=$(bazel query .. 2> /dev/null | grep -v .. || true)`. The `|| true` is there for
  `grep`, but it also hides a query that failed. Then `others`, `flagged` and `below` are empty, and the check
  passes. A default-deny gate has to stop when it can't read. Line 151 is the one that finds unproved code and axioms
  below the crate.
- `117-118`: `rule "$side" > file` runs a pipeline under `pipefail`. If the label names no target, `bazel query` fails,
  the function fails, and `set -e` ends the script there. Its stderr went to `/dev/null` (109). So a mistyped
  label gives no message and Bazel's own status, and the friendly error on 118 can't be reached. Checked with a
  stub in place of `bazel`: the script ends with the stub's status before the next line.
- `156`: it asks about `//$new_package:$name` in the working tree. If NEW is `REV://..`, that is another crate than
  the one compared, and it may not exist. Ask about `//$run/new:$name`, as 150 does. `$run/query.log` (157) is
  written and never read.

Change: one helper, `query FILE ARGS..`, that writes stdout to a file, keeps stderr, and exits 2 with that stderr if
Bazel fails. Then filter the file. Query each side's rule once: `files` (112-114) asks Bazel again for what
`$run/$side.rule` (117) already has.

### M3. A crash exits like "doesn't follow" (`follows.sh:21`)

Under `set -e` the script exits with the failing command's status. For `grep` and `diff` that is 1, which is also
"some contract doesn't follow". Checked with a stub. It is the safe direction, but no test can tell a refusal from a
crash: `tests/attacks/evidence_fake/expected` and `evidence_root/expected` are only `exit 1`, and
`tests/cases.sh:197-198` checks one message and `exit 1`.

Other places where the status or the error is lost:
- `95-96`: `side` calls `exit 2` inside `<<< "$(side "$1")"`. That ends the subshell only. Checked: `read` succeeds
  with empty fields and the script goes on, to a second and worse error.
- `200-208`: `build` reads `$?` on the line after `bazel build`. That works only because every caller is an `if`.
  Called plainly, `set -e` ends the script before the filter runs. Write `bazel build .. || status=$?`.
- `298-299`: `lay_out` runs in a process substitution, whose failure nothing sees.

Change: `set -E` and `trap 'echo "follows: failed at line $LINENO" >&2; exit 2' ERR`. Parse the two sides before any
`$(..)`, or have `side` set variables. Every attack's `expected` then needs a function line, or a line of the report.

### M4. Each run leaves its Bazel outputs for good (`follows.sh:44-47`)

The run's packages are `//build/follows/run-$$/..`. The `EXIT` trap removes the sources, but Bazel's outputs for those
labels stay in the output base, and no later run can reuse them, since the next PID gives new labels. Measured here:
`bazel-bin/build/follows/run-*` has 278 folders and 4.3 GB, on a disk that is 95% full. The test scripts make one such
folder for each of their 51 cases. With `--keep` the sources stay too, and nothing says where.

Change: name the folder by its two crates, not by the PID (say `build/follows/NAME-HASH`, with a lock against a second
run). Then a second run of the same question is a cache hit, and the outputs are bounded. If the PID stays, say so in
the README and print the kept folder.

### M5. Dead code from the gate rewrite

After the rewrite the gate compares `Module::surface`, `uses` and `modules`. What the older gates used is still here.

| Where | What | Why it is dead |
|---|---|---|
| `src/inventory.rt:76-86`, `121`, `139`, `248-264`, `287-288`, `343-351` | `Declared`, `Crate::declared`, `declare` | `text` and `is_type` are never read. `names` is read once, as "is a macro" (`restate.rt:186`). `key` is read by substring (`restate.rt:175-176`, `249`). |
| `src/restate.rt:182-189`, `248-250` | `macro_changed`, `both_have` | Every `ItemKind::Macro` already pushes to `unsupported` (`inventory.rt:282-286`), which refuses everything (`restate.rt:59-63`). The macro's text is in `surface` too. |
| `src/inventory.rt:610-613` | `first_word` | Only fills `Declared::names`. |
| `src/restate.rt:175-181` | The note on traits, found by `key.contains(": impl") && key.contains(" for ")` | Keep the note, from a `bool` that `read_items` sets. It now fires for `impl Model for Counter`, which has no method, so every report of `tests/base` prints it. |
| `src/inventory.rt:117-118`, `319`; `src/restate.rt:88-97` | `Crate::attributes` and its comparison | The root's attributes are in `surface` (`inventory.rt:214-215`), so each difference is refused twice. |
| `src/inventory.rt:46`, `422`, `435`, `494` | `Function_::has_receiver` | Never read. |
| `src/inventory.rt:110`, `131` | `Crate::dir` | Never read. |
| `src/inventory.rt:113-114`, `149-151` | `Crate::proofs` | A copy of one of `proof_files`. Look it up. |
| `src/inventory.rt:159` | `specs.sort_by` | The specs are looked up by path. |
| `src/restate.rt:137` | `*public == theirs.public_uses[index]` | `written` is the item's whole text, visibility included. |
| `follows.sh:182` | `else if (index($0, "compiler bug")) kind = "other"` | The next branch does the same. |
| `follows.sh:215-216` | `rm -rf` and `mkdir` | `lay_out` does both again (219-220). |
| `follows.sh:245` | Writing `refused-all`, `note` and `added` lines to `.results` | The report reads those from `.plan` (375-377). Then `$2 != "note"` on 369 goes too. |
| `follows.sh:369` | `$2 != "goal"` | Goals go to `.goals` (265). Nothing writes `goal` to `.results`. |
| `follows.sh:302` | The second `lay_out` of each probe round | Line 299 laid out the same package with the same functions. |
| `follows.sh:425-426` | `rd` | Never read. |
| `follows.sh:86-88` | `files_of` | It is `cat`. Its comment (85) says "its proofs' root", which is stale. |
| `follows.sh:157` | `2> "$run/query.log"` | Never read. |
| `tests/cases.sh:109` | An `edit` that replaces a text by itself | No effect. |
| `tests/cases.sh:43` | `run [OPTION..]` | No case passes an option. |
| `tests/attacks/evidence_unconf/caller_old`, `caller_new` | Two crates | No script names them. |
| `demo/mixed` | A crate | Neither the README nor a test names it. |

With `Declared` gone, the second `match` of `read_items` (`inventory.rt:217-327`) has six arms that only push a name.
Fold the two matches (190-216 and 217-327) into one. Today an impl is read in both, and `without_bodies` runs twice
for it (200, 261).

### M6. The report uses two sets of role words, and merges both directions (`src/restate.rt:90-172`, `follows.sh:375`)

The README and the report say *old* and *new*. The generator's messages say *the authority* and *the implementation*
(`restate.rt:90`, `95`, `100`, `120`, `129`, `133`, `140`, `148`, `153`, `161`, `172`, `199-204`). Those roles swap in
the reverse run, and `follows.sh:375` joins both plans with `sort -u`. So one difference is printed up to four times,
half of them with the sides exchanged. A report that an earlier run left (`build/follows/cases/changed_type/report`)
says, in one line, "the implementation lacks or changes `#[derive(Drop)]`" and "only the implementation has
`#[derive(Drop)]`". The adversarial notes list this as issue 13. It is still here.

Two more faults in the same messages:
- `first_line` (`restate.rt:129`, `133`, `234-236`) prints an item's first line. An item's span starts at its
  attributes, so a changed `struct Counter` is named as `#[derive(Drop)]`. Name the item by its kind and name.
- `inventory.rt:197`, `210`, `274`, `283`, `285`, `300`, `313`, `322` write `{module}: ..`. At the root the module is
  empty, so the line starts with `: `. `restate.rt:118` already has the words for this ("the crate's root"). Use it.
- `differing.truncate(8)` (`restate.rt:166`) drops the rest and doesn't say so.

Change: the generator takes the two sides' names (`--authority old DIR ..`) and prints them, or prints facts with no
role and lets the driver word them. Take the refusals from the forward plan only, or print each plan's under its
own heading.

### M7. Remove `--json` (`follows.sh:33`, `446-459`)

- Lines 454, 456 and 458 escape `"` only. A refusal quotes source text (`restate.rt:129`), so a constant with a `\`
  in a string gives an invalid escape. Line 451 prints `$1` and `$2` with no escaping at all.
- `esc` (446) is defined inside the loop, once for each function.
- No test passes `--json`. The earlier maintainer review asked for no JSON in the first PR (its O8).

Change: delete the option and its 16 lines. If it comes back, it comes with a test and one escaping function.

### M8. The tests don't check what they are for

1. **Nothing tests what the gate allows.** The README promises that the new crate may add a private `use` for its
   bodies and a private module of functions (`README.md:50-51`). No case does either and expects "follows", and
   25 of the 26 attacks expect `exit 1`. The cases that expect "follows" differ only
   inside functions. So no test would notice if the gate refused the two differences that the README allows.
   Add cases: a new private `use` and a helper module (follows), the same `use` made `pub` (refused), a helper module
   with a constant (refused), and M1's pair.
2. **`attacks.sh` keeps one word for each function** (`tests/attacks.sh:19`). So:
   - `evidence_pins` was about a wrong "fixes the result" line. Its `expected` is `each follows` twice and `exit 0`.
     The pins line isn't in it, so the regression isn't tested.
   - `evidence_fake` and `evidence_root` expect only `exit 1` (see M3).
   - `evidence_uncf`: old and new differ only in the `ensures` of `uses`, which new weakens. The golden file expects
     `same: UNKNOWN` and `uses: UNKNOWN`. `same` didn't change, and `uses` doesn't follow. This is the symptom of
     the notes' issue 11 (a function named `uses` makes its round unknown), now held as the right answer.
   - `meaning_G/expected` has the line `  m: #![dialect(Rust)], whose functions ..`. That is a refusal, which the
     pattern on line 19 took for a function named `m`. Refusals and functions have the same indent and the same
     `NAME: ` shape. Read only what follows "Public functions of the old crate:", or give refusals another indent.
3. **`--update` can bless a regression** (`tests/attacks.sh:21-23`). The header says "None may say follows" (line 7).
   Nothing enforces it, and `evidence_pins` says "each follows". Have the script fail on any `follows` or `exit 0`
   that a case doesn't list as meant.
4. **No test runs under Bazel.** Both scripts call Bazel, so they can't be tests, and no `BUILD.bazel` names them.
   But most of what they check needs no build: a `REFUSED` is decided by the generator alone, and it prints a
   tab-separated plan. Add a `sh_test` (as `tools/float-constants/tests/listed_test.sh` is) that runs `follows restate`
   on fixture pairs and compares the plan. That covers about 17 attacks and 8 cases in milliseconds. Put `parse`
   (`follows.sh:174-197`) in its own `parse.awk` and test it the same way on saved logs. It is the part that the README
   says will rot (`README.md:71`).
5. **The attack crates are packages of the main workspace.** `bazel test //...` (`README.md:69` of `rattle/`) builds
   about 60 crates named `x`, among them one with a `genrule` that prints forged errors (`evidence_fake/new`), some
   with `axioms = ["Prim.Axiom.lem"]` and some with `proved = False`. Tag them `manual`, or keep them as text that a
   script lays out, as `cases.sh` does.
6. **No test for** `REV://` (`follows.sh:53-58`, `74-77`, `154-166`), `--one-way`, `--keep`, "leaves the result open"
   (`follows.sh:438`), `NOT SHOWN` with no values, a crate of more than one file, a `use self::` or `use super::`
   that `deeper` rewrites (`restate.rt:298-313`), or a type whose name has a space (see S4).
7. `tests/cases.sh:315-320`: the comment says `larger` and `halve`. The edit is `capped`'s, and is case 3's edit
   again. The one expectation, `'*' "the new contract fixes the result"`, holds if any function prints it.

### M9. Format the sources, and add the headers

- `tools/format/src/document.rt:11` sets `LINE_WIDTH` to 100, and no line of `tools/format/src` or
  `tools/stack-depth/src` is over 101. Here 34 lines of `src/*.rt` are over 120, up to 181 (`restate.rt:341`, `415`,
  `137`; `inventory.rt:179`, `362`). Run `rattle_format` on `src/`.
- 214 files under `tools/follows` have no copyright header: 212 under `tests/attacks`, and
  `demo/binary/proofs/Invariants.antt`. Every other `.rt`, `.antt`, `.sh` and `BUILD.bazel` that I sampled in `tools/`
  has one.
- `follows.sh` has 41 lines over 120 columns and 13 over 160. Line 447 is 300. Lines 233, 265, 312-313 and 369-372
  each hold a whole pipeline or function. Break them.

### M10. README: three wrong sentences, and the options are missing

- `README.md:15`: "Run it from this folder". The script needs Rattle's folder (`follows.sh:41`), and the examples above
  are written from there.
- `README.md:75-76`: "Each expectation was written before its first run." `tests/cases.sh:150` and `166-167` say that
  expectations changed after runs, and `research/LIMITATIONS.md:45-47` counts five. Delete the sentence. It is about
  how the work went, and a reader can't check it.
- `README.md:22`: "the new function has to end, and panic, only where the old one could". For ending it reads the
  wrong way round. Say: "the new function has to end wherever the old one had to, and may panic only where the old
  one could."
- `README.md:53-54`: "no other rule in the package". `follows.sh:121` lets through any rule whose kind starts with
  `_`. A second `rattle_library` or a `rattle_binary` makes only such rules (`bazel/rules.bzl:343-368`), so it passes
  [INFERENCE]. Fix the check (compare the package's targets with those that `NAME` makes), or the sentence.
- The options `--one-way`, `--json` and `--keep`, and exit status 2, are only in `follows.sh:5-19`.
- The words table (`README.md:30-37`) lacks two that the tool prints: "old follows from new" (`follows.sh:406-407`)
  and "REMOVED in new" (413).
- Add the two sentences that the earlier review asked for: that it proves a library and gives no verdict, and that
  the generator is unproved and trusted to ask the right question. `BUILD.bazel:6` says the second. The README
  doesn't.
- `tests/attacks.sh` and `demo/` aren't mentioned.

### M11. A constant is refused for a `(` anywhere in its item (`src/inventory.rt:196`, `209`, `273`)

`whole.contains('(')` looks at the item's whole span. The span has the attributes and the visibility
(`compiler/syntax/src/view/items.rt:139-158`). So `pub(crate) const LIMIT: u8 = 200;`, a constant under
`#[allow(dead_code)]`, and a constant of type `(u8, u8)` are each refused as "whose value a call or an expression
computes", and every function with them [INFERENCE: read from the span, not run]. The parser gives the value:
`ItemKind::Const { value, .. }` and `Static { value, .. }` (`items.rt:43-53`). Test `value`'s span. The check is also
written three times: make it one function.

## 2. Should fix

- **S1. Check that what was asked was written (`follows.sh:254`).** The probe path reads the generator's `written`
  lines, since "a probe with nothing in it would pass" (296-300). The main path throws them away, and then calls
  every pending function shown when the build passes (256). Nothing I found drops a pending function today. But
  "shown" should need the function's name in `written`, not only a build that passes.
- **S2. `relabel` rewrites every quoted `":x"` (`follows.sh:90-93`, `221`).** A crate that writes
  `root = ":src/lib.rt"` passes the check on 119. The copy's rule then names the first package's file, which has no
  `restated` module. The build passes with nothing asked. Only the vacuity probes, which pass too, turn that into
  `VACUOUS` [INFERENCE]. Rewrite `deps` only, or refuse a rule that names its own files by label.
- **S3. Don't build when no result can count (`follows.sh:350-364`).** If `outside` has anything, every function is
  `UNKNOWN` (400). Yet only one message skips the builds, and line 350 finds it by `grep 'leaves proofs out'` in the
  script's own English text. Reword line 131 and the branch is gone. Use `if ((${#outside[@]}))`: the special case
  goes, the wasted builds go, and `README.md:54-55` ("isn't asked") becomes true for dependencies too.
- **S4. A key can have a space (`follows.sh:423`, `458`, `320`, `325`).** An owner is the impl's type as written
  (`inventory.rt:227`), so `impl Pair<u8, u16>` gives the key `Pair<u8, u16>::get`. `for key in $keys` splits it into
  two functions that don't exist, each `UNKNOWN ()`. Checked with a stub. Read keys with `while IFS= read -r key`.
  The membership tests on 320 and 325 match substrings of `" ${failing[*]} "` and break the same way.
- **S5. `IFS=$'\t' read` drops empty fields (`follows.sh:240`, `263`, `332`, `340`).** A tab is IFS white space, so
  two tabs are one. Checked: `witness<TAB>name<TAB><TAB>values` puts the values in the goal's place. Print a `-` for
  an empty field, or split in awk.
- **S6. Control by message text.** `restate.rt:193` skips a function whose refusal is the string `"it is a test"`,
  set at `inventory.rt:478`. `refuse` keeps the first reason only (366-370), so a test that is also `async` is
  listed as a public function. `added` (224-229) lists tests too. Make it a field, `is_test`. `restate.rt:243` knows
  a ghost import by `starts_with("ghost {")`, where `read_items` had its kind.
- **S7. Text slicing where the parser has spans (`src/inventory.rt:425-428`, `459-468`, `446-448`).** The generics
  are "what comes before the first `(`", which cuts `<F: Fn(u8) -> u8>` at `Fn`. The end of the parameters is the last
  `)`, which a `where F: Fn(u8)` moves. `repeatable` tests a type's text against twelve names and `&mut`, so
  `&'a mut u8` counts as shared. None of this can give a false "follows", since the compiler checks the call. But
  then say so in a comment, and use `function.generics()`, the parameters' spans and `TypeKind`.
- **S8. `mark_of(name, written)` (`src/inventory.rt:518-526`)** is called with `""` twice (214, 474) to mean "is it a
  mark". `Function_::mark` is only tested with `is_some` (`restate.rt:284`). Make that a `bool`, and split
  `mark_of` from the test for `derives`.
- **S9. The default tactic is found by text (`src/restate.rt:489`, `499`).** `"as default_tactic\n"` misses a line with
  a trailing space or no last newline, and matches a comment. `"\nmod "` misses a file whose first line is `mod`.
  All of these fail toward `NOT SHOWN`. A comment should say so. And `std::fs::write` on 508-509 fails for a crate
  with no `proofs/` folder, with exit 2 and no plan printed, since `main.rt:106-107` prints the plan after the write
  [INFERENCE].
- **S10. A file that the generator can't place is dropped (`src/inventory.rt:146-157`).** A path outside `src/`,
  `specs/`, `lemmas/` and `proofs/` matches no branch. That was attack 2 (a root outside `src/`). Only the driver's
  line 119 guards it now. Return an error from the generator too.
- **S11. `git diff --quiet` doesn't see untracked files (`follows.sh:160`, `163`).** A new file in a crate below, which
  its glob picks up, isn't a difference. Add `git status --porcelain -- "$package"` for the working tree's side.
- **S12. `follows.sh:274`**: `printf '%s ' .. | sort -u` sorts one line, so it removes nothing. Checked. Use
  `'%s\n'`.
- **S13. `follows.sh:310`**: a `limit` line has no tab after the name, so a probe that met AnTT's limit isn't
  "failing". It is built once more and then reported as unchecked with an empty reason.
- **S14. `tests/cases.sh:20-27`, `44`**: with a case named on the command line, every other case is still wiped and
  copied, and loses its last report. A name that matches no case gives "0 passed, 0 failed" and status 0.

## 3. Names, comments and style

- **`Function_`** (`src/inventory.rt:27`) and **`case_`** (`tests/cases.sh:20`): no trailing underscores. Call the
  struct `Header` or `Restatable`, and write `syntax::Function` where the parser's is meant.
- **"canary"** (`restate.rt:347`, `438-439`, `458-459`) is the old word. The flag, the `Mode` and the driver say
  "probe".
- **"pins"** (`Mode::Pins`, `--probe pins`, `.pins`) against the README's "fixes the result" and "leaves it open".
  One word.
- **"witness"** (`follows.sh:191`, `194`, `266`, `371`) against the README's "values".
- **"verdict"** (`follows.sh:395`, `332`, `340`): in Rattle a verdict is a program's. The earlier review asked that
  this tool not use the word. The JSON and `cases.sh` already say "summary".
- **`fate`, `status`, `outcome`, `verdict`** name one thing in four places. `f r fw rw fv fu fd fg rg` (397, 424-443)
  need real names.
- **`public`** (`inventory.rt:189`: not private) and **`is_public`** (486: `pub` only) differ by `pub(crate)`. Name the
  first `is_visible`, or say why.
- **Parallel vectors**: `Module::uses` and `public_uses` (`inventory.rt:95`, `104`), and tuples for `modules` (106)
  and `inserts` (`restate.rt:393`). A `struct Use { written, brought, is_public }` reads better.
- **Duplication**: the `match mode` block (`restate.rt:436-441`, `456-461`) and the `written_for` test (432, 453); the
  first six lines of `pins_text` and `canary_text` (334-339, 348-353); the words of a function's headers (114, 415).
  `canary_text(function, returns: bool)` should take the `Mode`.
- **`lay_out` and `probe`** are defined inside `ask` (`follows.sh:218`, `291`). Bash has no nested scope: they are
  global after the first call, and read `package`, `names` and `direction` from whoever called. Move them out and pass
  what they need.
- **`.results`** holds five kinds of line that 369-372 and 429 tell apart by filters and by order. One file a kind,
  as `.goals`, `.witnesses` and `.pins` already are.
- **Stale or misplaced comments**: `inventory.rt:55` ("for finding the names of changed items": they now pick `use`
  items); `inventory.rt:129` (about `lemmas/`, above a struct literal); `follows.sh:85` (see M5); `follows.sh:199`
  (`build` also takes `old` and `new`); `main.rt:8` ("beside each module": it is inside it); `tests/cases.sh:5-6`
  ("Run it from Rattle's folder": line 14 does the `cd`).
- **History in comments**: "found by review" (`cases.sh:286`, `296`, `303`), "after adversarial review" (150), "made
  by adversarial review" (`attacks.sh:6`). Say what the case checks. The notes they point to aren't in the PR.
- **Attack names** (`meaning_A` to `meaning_S` with L to P missing, `evidence_uncf` beside `evidence_unconf`) say
  nothing. Name each by what it does, as `cases.sh` does, with one line of comment.
- **`follows.sh:398`**: "shown only because requires returns can't hold" isn't a sentence. Say which: "no caller can
  meet its `requires`", or "the new function can't return under it".
- **`follows.sh:358-363`** isn't indented under its `else`.
- **`main.rt:63-69`**: `--only` with no key means every function. Make that an error.
- **`README.md`** is wrapped at 120 columns. The other READMEs keep a paragraph on one line.
- **`src/inventory.rt:60-73`, `357-359`**: `key()` builds a `String` on each call, and `function(key)` calls it for
  every function, inside loops over all functions (`restate.rt:197`, `226`, `401`). Store the key when the function
  is read.

## 4. Is the split right?

Half right. The generator reads source with the compiler's parser, writes text and decides nothing about proofs.
That part should stay as it is.

The driver does too much for bash: it reads rule attributes from `bazel query --output=build` with `awk`, `sed` and
`grep` (107-153), parses the compiler's errors (174-197), runs rounds of builds (249-281) and probes (286-347), maps
results to words (395-416) and prints two formats (418-480). None of it can be tested without a build, which is why
M2, M3, S4, S5, S12 and S13 are there. The earlier maintainer review asked for Starlark to read attributes and bash
only to lay out and call.

For the first PR I would move two things and leave the rest:
1. `parse` into `parse.awk`, with fixture logs (M8.4).
2. The words of the report into the generator: `follows report --plan .. --results ..` in Rattle, with the table of
   `verdict` (`follows.sh:395-416`) as a `match`. Then the wording has one home, M6 is solved there, and bash keeps
   the build loop.

Reading the rule through an aspect, as `tools/stack-depth/defs.bzl` does, is the right end state. It can be the
second PR.

## 5. The smallest first PR

Keep:
- `src/` without the dead code of M5 and without `Mode::Pins`.
- `follows.sh` for two packages of the working tree, the old-from-new direction, and the two vacuity probes.
- `tests/base`, `tests/cases.sh`, and the generator's plan tests of M8.4.
- The README, with M10.

Leave for later PRs, each with its tests:

| Cut | Where | Why |
|---|---|---|
| `--json` | `follows.sh:33`, `446-459` | M7. |
| `REV://` | `follows.sh:53-58`, `74-77`, `154-166`; `README.md:10`, `55-56` | No test. It needs S11 and M2's third point first. |
| The pins probe | `restate.rt:325-345`, `432`, `453`; `inventory.rt:47-49`, `423`, `434`, `446-451`; `follows.sh:312-314`, `339-346`, `432-439`; `README.md:39-40` | It answers another question (does the contract fix the result). It was the subject of attack 10, and has one loose test. |
| The new-from-old direction | `follows.sh:360-363`, `403-408`, `442-445` | It doubles the builds and is where M6's swapped roles come from. `--one-way` becomes the only way. |
| `demo/` | 15 files | The README can show `tests/base`, or zlib's variants, which are the real use. |
| `tests/attacks/` as 266 files | | Most are a five-line crate twice. Write them as `case_` entries with `edit`, or as generator fixtures. Keep folders only for those that need a second package (`evidence_dep`, `evidence_unpdep`). |

That is about 1000 lines of Rattle, 250 of bash and 20 fixture files in place of 1255, 480 and 281.

## 6. What is good, and should stay

- "Shown" comes only from a build that passes. Every parse failure falls to `UNKNOWN` or `NOT SHOWN`.
- The header is the parser's span, copied, with only a method's name changed (`restate.rt:369-387`).
- The implementation is built alone first (`follows.sh:227-236`), so a failure is the restated functions' own.
- `cases.sh` is in the style of `tests/programs/variants.sh`: one edit, one stated expectation, by name.
- The comments and the README are mostly in the house style: short, plain, and no claim beyond the proof, apart from
  M10.
- It changes nothing in `compiler/`, `logic/` or `bazel/`.
