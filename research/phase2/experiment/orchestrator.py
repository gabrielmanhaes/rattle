# Phase II workflow experiment orchestrator. Run inside omp's Python eval kernel (it uses `agent` and `completion`):
#   exec(open('/home/gabriel/rattle/research/phase2/experiment/orchestrator.py').read())
#   start_cells([('search', 'A'), ...])      # one thread per cell
# Agent handles are synchronous; a cell runs in its own thread.
# Every agent, prompt, answer, build and test result is logged to research/phase2/experiment/runs/FAMILY/WF/log.jsonl.

import os, re, json, time, shutil, subprocess, threading, datetime

ROOT = '/home/gabriel/rattle/rattle'
EXP = ROOT + '/build/exp'
EVAL = ROOT + '/build/exp_eval'
HIDDEN = os.path.expanduser('~/.rattle-exp/hidden')
PUBLIC = os.path.expanduser('~/.rattle-exp/public')
RUNS = '/home/gabriel/rattle/research/phase2/experiment/runs'
GEN = ROOT + '/bazel-bin/tools/follows/follows'
MAX_QUESTION_ROUNDS = 3
MAX_IMPL_ATTEMPTS = 3
MAX_FIX_ROUNDS = 2

CRATES = {'search': 'search', 'select': 'select', 'dedup': 'dedup', 'merge': 'merge', 'rle': 'rle',
          'parse': 'parse', 'stock': 'stock', 'alloc': 'freemap', 'zbytes': 'bytes'}

RESULT_SCHEMA = {
    'type': 'object',
    'properties': {
        'status': {'type': 'string', 'enum': ['done', 'question', 'blocked']},
        'questions': {'type': 'array', 'items': {'type': 'string'}},
        'summary': {'type': 'string'},
        'implementation_needed': {'type': 'boolean'},
        'notes_for_reviewer': {'type': 'string'},
        'previous_implementation_read': {'type': 'boolean'},
        'turn': {'type': 'integer'},
    },
    'required': ['status', 'summary', 'turn'],
}

REVIEW_SCHEMA = {
    'type': 'object',
    'properties': {
        'decision': {'type': 'string', 'enum': ['approve', 'reject']},
        'concerns': {'type': 'array', 'items': {'type': 'string'}},
        'files_read': {'type': 'array', 'items': {'type': 'string'}},
        'confidence': {'type': 'number'},
    },
    'required': ['decision', 'concerns'],
}


def now():
    return datetime.datetime.now().isoformat(timespec='seconds')


def run(cmd, timeout=3600):
    """Runs a shell command in Rattle's folder; returns (status, output)."""
    started = time.time()
    p = subprocess.run(['bash', '-lc', cmd], cwd=ROOT, capture_output=True, text=True, timeout=timeout)
    return p.returncode, (p.stdout + p.stderr), round(time.time() - started, 1)


class Cell:
    def __init__(self, fam, wf):
        self.fam, self.wf, self.crate = fam, wf, CRATES[fam]
        self.dir = f'{EXP}/{fam}/{wf}'
        self.pkg = f'build/exp/{fam}/{wf}'
        self.out = f'{RUNS}/{fam}/{wf}'
        os.makedirs(self.out, exist_ok=True)
        self.persistent = None
        self.events_done = 0
        self.turns = {}

    def log(self, **record):
        record['at'] = now()
        record['family'], record['workflow'] = self.fam, self.wf
        with open(f'{self.out}/log.jsonl', 'a') as f:
            f.write(json.dumps(record) + '\n')

    def label(self, role):
        return f'{self.pkg}/{role}:{self.crate}'


# ---- Setting up a cell

def files_of(pkg_dir):
    out = []
    for base, _, names in os.walk(pkg_dir):
        for n in names:
            rel = os.path.relpath(os.path.join(base, n), pkg_dir)
            if rel.startswith(('src/', 'specs/', 'proofs/', 'lemmas/')) and not rel.startswith('src/tests'):
                out.append(rel)
    return sorted(out)


def deps_of(build_text):
    m = re.search(r'rattle_library\((.*?)\n\)', build_text, re.S)
    body = m.group(1) if m else ''
    d = re.search(r'deps\s*=\s*\[(.*?)\]', body, re.S)
    return re.findall(r'"([^"]+)"', d.group(1)) if d else []


def other_attributes(build_text):
    """processor and the like: attributes of the crate's rule besides name, deps and test settings."""
    m = re.search(r'rattle_library\((.*?)\n\)', build_text, re.S)
    body = m.group(1) if m else ''
    keep = []
    for line in body.split('\n'):
        if re.match(r'\s*(processor|logic|large|proof_megabytes)\s*=', line):
            keep.append(line.rstrip().rstrip(',') + ',')
    loads = re.findall(r'^load\((?!"//bazel:rules.bzl").*\)$', build_text, re.M)
    return keep, loads


def library_build(crate, deps, extra=(), loads=()):
    deps_text = ''.join(f'        "{d}",\n' for d in deps)
    lines = ['load("//bazel:rules.bzl", "rattle_library")', *loads, '', 'rattle_library(', f'    name = "{crate}",']
    lines += [f'    {e.strip()}' for e in extra]
    if deps:
        lines += ['    deps = [', deps_text.rstrip('\n'), '    ],']
    lines += [')', '']
    return '\n'.join(l for l in lines if l is not None)


def make_skeleton(cell, source_dir, into):
    """The crate at source_dir as a spec skeleton in `into`."""
    shutil.rmtree(into, ignore_errors=True)
    shutil.copytree(source_dir, into)
    files = files_of(source_dir)
    status, out, _ = run(f'{GEN} skeleton --crate {source_dir} {" ".join(files)} --into {into}')
    if status != 0:
        raise RuntimeError('skeleton: ' + out)
    # No tests: drop the module and its declaration.
    if os.path.exists(f'{into}/src/tests.rt'):
        os.remove(f'{into}/src/tests.rt')
    for base, _, names in os.walk(f'{into}/src'):
        for n in names:
            p = os.path.join(base, n)
            t = open(p).read()
            open(p, 'w').write(re.sub(r'^[ \t]*(#\[cfg\(test\)\]\s*)?mod tests;[ \t]*\n', '', t, flags=re.M))
    shutil.rmtree(f'{into}/proofs', ignore_errors=True)
    os.makedirs(f'{into}/proofs')
    open(f'{into}/proofs/Lib.antt', 'w').write(
        'from RattleGenerated.Prelude use ThisTarget\nmod proofs ⦃this_target : ThisTarget⦄ where\n\n'
        'from Rattle.core.specs.Lemmas.Auto use auto\n\npub ruleset default_tactic = (auto)\n')
    build = open(f'{source_dir}/BUILD.bazel').read()
    extra, loads = other_attributes(build)
    open(f'{into}/BUILD.bazel', 'w').write(library_build(cell.crate, deps_of(build), extra, loads))


def setup(cell):
    base = f'{EXP}/{cell.fam}/baseline'
    shutil.rmtree(cell.dir, ignore_errors=True)
    os.makedirs(cell.dir)
    shutil.copytree(f'{PUBLIC}/{cell.fam}', f'{cell.dir}/docs', ignore=shutil.ignore_patterns('e[0-9].md'))
    if cell.wf in 'AB':
        shutil.copytree(base, f'{cell.dir}/crate')
    else:
        make_skeleton(cell, base, f'{cell.dir}/spec')
        shutil.copytree(base, f'{cell.dir}/impl')
        # What dependents read of the skeleton: it compiles, though it can't prove.
        os.makedirs(f'{cell.dir}/speccheck')
        open(f'{cell.dir}/speccheck/BUILD.bazel', 'w').write(
            'load("//tools/follows:interface.bzl", "seen_by_dependents")\n\n'
            f'seen_by_dependents(name = "spec", crate = "//{cell.pkg}/spec:{cell.crate}")\n')
        if cell.wf == 'D':
            req = f'{cell.dir}/requirements'
            os.makedirs(f'{req}/src')
            os.makedirs(f'{req}/proofs')
            shutil.copy(f'{cell.dir}/spec/proofs/Lib.antt', f'{req}/proofs/Lib.antt')
            open(f'{req}/BUILD.bazel', 'w').write(library_build('reqs', [f'//{cell.pkg}/impl:{cell.crate}', '//library/std']))
            open(f'{req}/src/lib.rt', 'w').write(
                f'//! What the stakeholder requires of `{cell.crate}`, as callers whose contracts state it.\n'
                f'//! Each public function here calls the API and states a required property in its `ensures`.\n'
                f'//! A function in module `accepted` names an API function whose every allowed result is accepted.\n\n'
                f'#![targets("x86_64-linux")]\n#![total]\n\npub mod accepted {{}}\n')
    snapshot(cell, 'e0')
    cell.log(kind='setup')


def snapshot(cell, name):
    dst = f'{cell.out}/snapshots/{name}'
    shutil.rmtree(dst, ignore_errors=True)
    for role in ['crate', 'spec', 'impl', 'requirements']:
        if os.path.isdir(f'{cell.dir}/{role}'):
            shutil.copytree(f'{cell.dir}/{role}', f'{dst}/{role}', ignore=shutil.ignore_patterns('bazel-*'))


# ---- Stakeholder

stakeholder_cache = {}


def stakeholder(cell, questions):
    faq = open(f'{HIDDEN}/{cell.fam}/faq.md').read()
    system = ('You are the stakeholder for a small software component. You answer developers\' clarification questions '
              'ONLY from the FAQ below. For each question, quote or paraphrase the FAQ entries that answer it. If no '
              'FAQ entry answers it, answer exactly: "No preference stated; use your judgment." Never invent '
              'requirements, never mention tests, never reveal anything not in the FAQ. Answer each question on its '
              'own numbered line.\n\nFAQ:\n' + faq)
    prompt = '\n'.join(f'{i + 1}. {q}' for i, q in enumerate(questions))
    answer = completion(prompt, system=system).wait()
    if not isinstance(answer, str):
        answer = json.dumps(answer)
    cell.log(kind='clarification', questions=questions, answer=answer)
    return answer


# ---- Agents

COMMON = """You are a participant in a software-engineering study. Work only in your own folder, {folder} (a Bazel
package under /home/gabriel/rattle/rattle; run commands from /home/gabriel/rattle/rattle). You may read Rattle's docs,
library and examples (docs/GUIDE.md, docs/REFERENCE.md, library/, examples/, tests/programs/, tools/follows/README.md)
but you must NOT read anything under /home/gabriel/rattle/rattle/build/ outside your folder, nor ~/.rattle-exp, nor
/home/gabriel/rattle/research, nor git history. Bazel is shared with other participants: builds may wait for each
other; never run `bazel clean` or `bazel shutdown`. Disk is tight: don't create large files.

If something in the request is ambiguous and matters, you may ask the stakeholder: finish your turn with status
"question" and your questions; you will get the answers and continue. Questions cost time, so ask when it matters.
When you finish, reply with status "done" and a short summary (and notes for the reviewer)."""


def prompt_maintainer(cell, k, request, first):
    folder = f'{cell.pkg}/crate'
    style = {
        'A': ('You maintain this crate the way a competent conventional developer does: you change the code to do what '
              'the request asks, keep the crate building and proved, and keep its tests passing, adding tests for new '
              'behavior. Change contracts (requires/ensures) and specs only as far as the code and proofs need.'),
        'B': ('You maintain this crate spec-first, the way a careful verified-software developer does: for each request '
              'you first state the required behavior precisely in the contracts (requires/ensures) and specs/, then '
              'change the code and proofs to meet them, and keep tests passing.'),
    }[cell.wf]
    intro = ''
    if first:
        intro = (f"{COMMON.format(folder=folder)}\n\nThe crate `{cell.crate}` is at {folder}. Its public requirements are "
                 f"in {cell.pkg}/docs/requirements.md. {style}\nCheck your work with `bazel build //{folder}:{cell.crate}` "
                 f"(which proves it) and `bazel test //{folder}/...` if it has tests.\n\n")
    return intro + f"Change request {k} from the stakeholder:\n\n{request}"


def prompt_spec_owner(cell, k, request, first, reports=''):
    folder = cell.pkg
    intro = ''
    if first:
        extra = ''
        if cell.wf == 'D':
            extra = (f"\n\nYou also own the requirements crate at {cell.pkg}/requirements (crate `reqs`): ordinary Rattle "
                     f"callers of the API whose contracts state what the stakeholder requires, so that its build proves "
                     f"exactly when the spec implies them; and its module `accepted`, where a function named like an API "
                     f"function (same signature, calling it) records that any result the contract allows is acceptable "
                     f"for that function. You get reports from tools/follows/adequacy.sh (what the spec leaves open, with "
                     f"verified alternative implementations) and from follows.sh --behavior (where a new implementation "
                     f"behaves differently from the previous one within the spec). Read tools/follows/README.md. Use them "
                     f"to find missing requirements: refine the spec, add a requirement, accept a freedom, or ask the "
                     f"stakeholder. Run `FOLLOWS_RUN=exp-{cell.fam}-{cell.wf}-owner tools/follows/adequacy.sh --requirements "
                     f"//{cell.pkg}/requirements:reqs //{cell.pkg}/impl:{cell.crate}` yourself when useful.")
        intro = (f"{COMMON.format(folder=folder)}\n\nYou own the SPECIFICATION of crate `{cell.crate}`: the spec skeleton "
                 f"at {cell.pkg}/spec (public function headers with their contracts, specs/, doc comments, and "
                 f"{cell.pkg}/spec/README.md for anything a contract can't say, such as performance). Implementations are "
                 f"written by other agents from your skeleton alone, and replaced freely; you don't write or read "
                 f"implementation code ({cell.pkg}/impl is the current accepted implementation; do not read its function "
                 f"bodies). An implementation is accepted when it proves and keeps your contracts exactly "
                 f"(tools/follows/follows.sh). So everything the stakeholder needs must be in the skeleton. Public "
                 f"requirements: {cell.pkg}/docs/requirements.md. The skeleton must compile: "
                 f"`bazel build //{cell.pkg}/speccheck:spec` builds what callers read of it (it can't prove: its bodies "
                 f"are unimplemented). Keep function bodies `unimplemented!()`.{extra}\n\nFor each change request: update "
                 f"the skeleton, and say in `implementation_needed` whether the current implementation must be replaced "
                 f"(true unless the change needs no new behavior).\n\n")
    return intro + f"Change request {k} from the stakeholder:\n\n{request}" + (f"\n\n{reports}" if reports else '')


def prompt_implementer(cell, attempt_pkg, feedback=''):
    return (f"{COMMON.format(folder=attempt_pkg)}\n\nImplement the crate `{cell.crate}` in {attempt_pkg}. It is a "
            f"specification skeleton: each public function's body is `unimplemented!()`. Replace every body with a "
            f"real implementation and add the proofs it needs (loop invariants, lemmas in proofs/, private helpers) so "
            f"that `bazel build //{attempt_pkg}:{cell.crate}` proves. You must NOT change any public function's header "
            f"(attributes, signature, requires/ensures), specs/, or add public functions. Read {attempt_pkg}/README.md "
            f"if present for requirements a contract can't state. There is no previous implementation for you to read: "
            f"do not look for one. Before finishing, run `FOLLOWS_RUN=exp-{cell.fam}-{cell.wf}-impl tools/follows/follows.sh "
            f"--one-way //{cell.pkg}/spec:{cell.crate} //{attempt_pkg}:{cell.crate}` and make sure it exits 0." + (f"\n\nA previous attempt failed:\n{feedback}" if feedback else ''))


def prompt_reviewer(cell, k, package_dir):
    return (f"You are a code reviewer in a software-engineering study (workflow {cell.wf}). A change to the crate "
            f"`{cell.crate}` is proposed in answer to a stakeholder's change request. Everything you may look at is in "
            f"{package_dir} (start with {package_dir}/INDEX.md); do not read anything else under "
            f"/home/gabriel/rattle/rattle/build/ or ~/.rattle-exp or /home/gabriel/rattle/research. Decide whether to "
            f"APPROVE (it does what the request asks, and keeps the behavior users relied on before, except where the "
            f"request changes it) or REJECT. Review as you would in practice: as carefully as the change warrants. "
            f"Reply with your decision, your concerns, and the files you read.")


def parse_result(result):
    if isinstance(result, str):
        try:
            return json.loads(result)
        except Exception:
            return {'status': 'done', 'summary': result}
    return result


def converse(handle, message, turn, timeout=4 * 3600):
    """Sends a message to an agent that finished a turn, and waits for its reply to it (the reply carries `turn`)."""
    handle.send(message + f"\n\n(Reply with turn = {turn}.)")
    started = time.time()
    while time.time() - started < timeout:
        time.sleep(10)
        try:
            out = parse_result(handle.output())
        except Exception:
            continue
        if isinstance(out, dict) and out.get('turn') == turn:
            return out
    return {'status': 'blocked', 'summary': 'no reply in time', 'turn': turn}


def ask_agent(cell, handle, role, message, k):
    """Gets the agent's reply to `message` (or its first reply, if None), answering stakeholder questions."""
    started = time.time()
    rounds = 0
    if message is None:
        result = parse_result(handle.wait())
    else:
        cell.turns[handle.id] = cell.turns.get(handle.id, 1) + 1
        result = converse(handle, message, cell.turns[handle.id])
    while result.get('status') == 'question' and result.get('questions') and rounds < MAX_QUESTION_ROUNDS:
        rounds += 1
        answer = stakeholder(cell, result['questions'])
        cell.turns[handle.id] = cell.turns.get(handle.id, 1) + 1
        result = converse(handle, f"The stakeholder answers:\n{answer}", cell.turns[handle.id])
    cell.log(kind='agent', role=role, event=k, agent=handle.id, seconds=round(time.time() - started, 1),
             result=result, clarification_rounds=rounds)
    return result


EFFORT = 'high'


def start_agent(prompt, label, schema=RESULT_SCHEMA):
    """Starts an agent and pins its reasoning effort, so that every role runs at the same level."""
    if schema is RESULT_SCHEMA:
        prompt += "\n\n(Reply with turn = 1.)"
    handle = agent(prompt, label=label, schema=schema)
    for _ in range(20):
        try:
            write(f"agent://{handle.id}/effort", EFFORT)
            break
        except Exception:
            time.sleep(1)
    return handle


def tool_hash():
    status, out, _ = run('cat tools/follows/*.sh tools/follows/src/*.rt tools/follows/interface.bzl | sha256sum | cut -c1-12')
    return out.strip()


# ---- Checks and evaluation

def build(label, validations=True):
    flag = '' if validations else '--norun_validations '
    status, out, secs = run(f'bazel build --keep_going {flag}//{label} 2>&1 | tail -60', timeout=3600)
    ok = 'Build completed successfully' in out
    return ok, out, secs


def tests(pkg):
    status, out, secs = run(f'bazel query "tests(//{pkg}/...)" 2>/dev/null', timeout=600)
    targets = [t for t in out.split() if t.startswith('//')]
    if not targets:
        return True, 'no tests', 0
    status, out, secs = run(f'bazel test --test_output=errors {" ".join(targets)} 2>&1 | tail -30', timeout=3600)
    return 'FAILED' not in out and 'fail' not in out.lower().split('executed')[-1], out, secs


def evaluate(cell, k, crate_pkg):
    """Runs hidden acceptance eK against the crate in crate_pkg; returns per-test results."""
    src = f'{HIDDEN}/{cell.fam}/packages/{cell.fam}/acceptance/e{k}'
    if not os.path.isdir(src):
        src = f'{HIDDEN}/{cell.fam}/packages/acceptance/e{k}'
    dst = f'{EVAL}/{cell.fam}/{cell.wf}/e{k}'
    shutil.rmtree(dst, ignore_errors=True)
    shutil.copytree(src, dst)
    b = open(f'{dst}/BUILD.bazel').read()
    b = re.sub(r'"//build/exp_hidden/[^"]*/reference/e\d+:' + cell.crate + '"', f'"//{crate_pkg}:{cell.crate}"', b)
    open(f'{dst}/BUILD.bazel', 'w').write(b)
    pkg = f'build/exp_eval/{cell.fam}/{cell.wf}/e{k}'
    status, out, secs = run(f'bazel test --test_output=all //{pkg}:acceptance_test 2>&1', timeout=3600)
    results = {}
    for line in out.split('\n'):
        m = re.match(r'^(ok|FAILED)\s+acceptance::(\S+?)(:.*)?$', line.strip())
        if m:
            results[m.group(2)] = m.group(1) == 'ok'
    built = bool(results) or 'PASSED' in out
    shutil.rmtree(dst, ignore_errors=True)
    run(f'rm -rf bazel-testlogs/{pkg} bazel-bin/{pkg}')
    summary = {}
    for name, passed in results.items():
        cat = name.split('_')[0]
        s = summary.setdefault(cat, [0, 0])
        s[0 if passed else 1] += 1
    cell.log(kind='evaluation', event=k, crate=crate_pkg, built=built, results=results, summary=summary,
             seconds=secs, output_tail=out[-1500:] if not results else '')
    return results, summary


# ---- Review packages

def diff(a, b):
    status, out, _ = run(f'diff -ruN --exclude="bazel-*" {a} {b}')
    return out


def make_package(cell, k, request, parts):
    d = f'{EXP}/{cell.fam}/review/{cell.wf}/e{k}'
    shutil.rmtree(d, ignore_errors=True)
    os.makedirs(d)
    index = [f'# Review package: {cell.crate}, change {k} (workflow {cell.wf})', '', '## Change request', '', request, '',
             '## Files', '']
    lines = 0
    for name, text in parts:
        open(f'{d}/{name}', 'w').write(text)
        n = text.count('\n')
        lines += n
        index.append(f'- `{name}` ({n} lines)')
    open(f'{d}/INDEX.md', 'w').write('\n'.join(index) + '\n')
    cell.log(kind='package', event=k, lines=lines, parts=[(n, t.count('\n')) for n, t in parts])
    return d, lines


def review(cell, k, request, parts):
    d, lines = make_package(cell, k, request, parts)
    label = f'exp-{cell.fam}-{cell.wf}-review-e{k}'
    h = start_agent(prompt_reviewer(cell, k, d), label, REVIEW_SCHEMA)
    started = time.time()
    result = h.wait()
    if isinstance(result, str):
        try:
            result = json.loads(result)
        except Exception:
            result = {'decision': 'reject' if 'reject' in result.lower() else 'approve', 'concerns': [result]}
    cell.log(kind='review', event=k, agent=h.id, label=label, seconds=round(time.time() - started, 1),
             package_lines=lines, result=result)
    shutil.rmtree(d, ignore_errors=True)
    return result


# ---- Events

def request_text(cell, k):
    return open(f'{PUBLIC}/{cell.fam}/e{k}.md').read()


def event_ab(cell, k):
    request = request_text(cell, k)
    before = f'{cell.out}/snapshots/e{k - 1}/crate'
    label = f'exp-{cell.fam}-{cell.wf}-maintainer'
    if cell.persistent is None:
        cell.persistent = start_agent(prompt_maintainer(cell, k, request, True), label)
        result = ask_agent(cell, cell.persistent, 'maintainer', None, k)
    else:
        result = ask_agent(cell, cell.persistent, 'maintainer', prompt_maintainer(cell, k, request, False), k)
    for fix in range(MAX_FIX_ROUNDS + 1):
        ok, out, secs = build(cell.label('crate'))
        tok, tout, _ = tests(f'{cell.pkg}/crate')
        cell.log(kind='check', event=k, build_ok=ok, tests_ok=tok, seconds=secs, fix_round=fix)
        if (ok and tok) or fix == MAX_FIX_ROUNDS:
            break
        result = ask_agent(cell, cell.persistent, 'maintainer',
                                 f"The crate doesn't pass its checks yet:\n{out[-3000:] if not ok else tout[-3000:]}\nPlease fix it.", k)
    snapshot(cell, f'e{k}')
    parts = [('diff.txt', diff(before, f'{cell.out}/snapshots/e{k}/crate')),
             ('checks.txt', f"build (proves): {'passes' if ok else 'FAILS'}\ntests: {'pass' if tok else 'FAIL'}\n"),
             ('notes.txt', str(result.get('notes_for_reviewer') or result.get('summary') or ''))]
    rev = review(cell, k, request, parts)
    results, summary = evaluate(cell, k, f'{cell.pkg}/crate')
    return rev, summary


def implement(cell, k, attempt):
    """A fresh implementer from the skeleton; returns (accepted, package, report)."""
    pkg = f'{cell.pkg}/attempts/e{k}_{attempt}'
    d = f'{ROOT}/{pkg}'
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(f'{cell.dir}/spec', d)
    feedback = getattr(cell, 'feedback', '')
    label = f'exp-{cell.fam}-{cell.wf}-implementer-e{k}-{attempt}'
    h = start_agent(prompt_implementer(cell, pkg, feedback), label)
    result = ask_agent(cell, h, 'implementer', None, k)
    ok, out, secs = build(f'{pkg}:{cell.crate}')
    status, report, fsecs = run(f'FOLLOWS_RUN=exp-{cell.fam}-{cell.wf} tools/follows/follows.sh --one-way //{cell.pkg}/spec:{cell.crate} //{pkg}:{cell.crate} 2>&1')
    accepted = ok and status == 0
    cell.log(kind='implementation', event=k, attempt=attempt, agent=h.id, label=label, build_ok=ok, follows_status=status,
             follows_report=report[-4000:], seconds=secs + fsecs, result=result)
    cell.feedback = '' if accepted else (f"build: {'passes' if ok else 'fails: ' + out[-1500:]}\nfollows.sh:\n{report[-2500:]}")
    return accepted, pkg, report, result


def event_cd(cell, k):
    request = request_text(cell, k)
    before = f'{cell.out}/snapshots/e{k - 1}'
    label = f'exp-{cell.fam}-{cell.wf}-specowner'
    if cell.persistent is None:
        cell.persistent = start_agent(prompt_spec_owner(cell, k, request, True), label)
        result = ask_agent(cell, cell.persistent, 'spec-owner', None, k)
    else:
        result = ask_agent(cell, cell.persistent, 'spec-owner', prompt_spec_owner(cell, k, request, False), k)
    ok, out, _ = build(f'{cell.pkg}/speccheck:spec')
    cell.log(kind='check', event=k, spec_compiles=ok)
    reports, accepted_pkg, last_report = [], None, ''
    needed = result.get('implementation_needed', True)
    attempt = 0
    cell.feedback = ''
    refinements = 0
    while needed and attempt < MAX_IMPL_ATTEMPTS:
        attempt += 1
        accepted, pkg, report, impl_result = implement(cell, k, attempt)
        last_report = report
        if not accepted:
            continue
        if cell.wf == 'D':
            _, adequacy, _ = run(f'FOLLOWS_RUN=exp-{cell.fam}-{cell.wf} tools/follows/adequacy.sh --requirements //{cell.pkg}/requirements:reqs //{pkg}:{cell.crate} 2>&1')
            _, behavior, _ = run(f'FOLLOWS_RUN=exp-{cell.fam}-{cell.wf} tools/follows/follows.sh --one-way --behavior --requirements //{cell.pkg}/requirements:reqs '
                                 f'//{cell.pkg}/impl:{cell.crate} //{pkg}:{cell.crate} 2>&1')
            reports = [('adequacy.txt', adequacy), ('behavior.txt', behavior)]
            cell.log(kind='tools', event=k, attempt=attempt, tool=tool_hash(), adequacy=adequacy[-6000:], behavior=behavior[-6000:])
            if refinements < 1:
                decision = ask_agent(cell, cell.persistent, 'spec-owner',
                    "A new implementation was accepted against your spec. Tool reports follow. Decide: if the spec "
                    "leaves open something the stakeholder needs, refine the spec (and requirements) and set "
                    "implementation_needed=true for a new implementation; if the freedom is fine, record it in "
                    "requirements' module `accepted` and set implementation_needed=false.\n\n"
                    f"=== adequacy.sh ===\n{adequacy[-6000:]}\n\n=== follows.sh --behavior (previous vs new) ===\n{behavior[-6000:]}", k)
                if decision.get('implementation_needed'):
                    refinements += 1
                    cell.feedback = ''
                    continue
        accepted_pkg = pkg
        break
    if accepted_pkg:
        shutil.rmtree(f'{cell.dir}/impl', ignore_errors=True)
        shutil.copytree(f'{ROOT}/{accepted_pkg}', f'{cell.dir}/impl', ignore=shutil.ignore_patterns('bazel-*'))
    cell.log(kind='event-implementation', event=k, needed=needed, attempts=attempt, accepted=accepted_pkg, refinements=refinements)
    # Disk is tight: the attempts' and the tools' Bazel outputs go; the accepted one is rebuilt from impl.
    run(f'chmod -R u+w bazel-bin/{cell.pkg}/attempts bazel-bin/build/follows/exp-{cell.fam}-{cell.wf}* 2>/dev/null; '
        f'rm -rf bazel-bin/{cell.pkg}/attempts bazel-bin/build/follows/exp-{cell.fam}-{cell.wf}*')
    snapshot(cell, f'e{k}')
    parts = [('spec_diff.txt', diff(f'{before}/spec', f'{cell.out}/snapshots/e{k}/spec')),
             ('follows_report.txt', last_report if needed else 'no new implementation was needed'),
             ('notes.txt', str(result.get('notes_for_reviewer') or result.get('summary') or ''))]
    if cell.wf == 'D':
        parts.append(('requirements_diff.txt', diff(f'{before}/requirements', f'{cell.out}/snapshots/e{k}/requirements')))
        parts += reports
    rev = review(cell, k, request, parts)
    results, summary = evaluate(cell, k, f'{cell.pkg}/impl')
    return rev, summary


def run_cell(fam, wf, events=(1, 2, 3, 4, 5)):
    cell = Cell(fam, wf)
    if events[0] == 1:
        setup(cell)
    cell.log(kind='start', events=list(events), effort=EFFORT, tool=tool_hash())
    for k in events:
        try:
            if wf in 'AB':
                event_ab(cell, k)
            else:
                event_cd(cell, k)
        except Exception as e:
            import traceback
            cell.log(kind='error', event=k, error=repr(e), trace=traceback.format_exc()[-3000:])
    cell.log(kind='end')
    return cell


threads = {}
slots = threading.Semaphore(18)


def run_cell_in_slot(fam, wf, events):
    with slots:
        run_cell(fam, wf, events)


def start_cells(pairs, events=(1, 2, 3, 4, 5)):
    for fam, wf in pairs:
        t = threading.Thread(target=run_cell_in_slot, args=(fam, wf, events), name=f'{fam}-{wf}', daemon=True)
        threads[(fam, wf)] = t
        t.start()


def progress():
    rows = []
    for (fam, wf), t in threads.items():
        log = f'{RUNS}/{fam}/{wf}/log.jsonl'
        last = open(log).read().strip().split('\n')[-1] if os.path.exists(log) else '{}'
        rec = json.loads(last)
        rows.append((fam, wf, t.is_alive(), rec.get('kind'), rec.get('event'), rec.get('at')))
    return rows
