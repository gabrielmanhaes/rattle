# Resuming the campaign after the orchestrator's kernel died (2026-12-19 ~09:00; see PROTOCOL.md §9).
# Load after orchestrator.py:
#   exec(open('.../orchestrator.py').read()); exec(open('.../resume.py').read())
#   resume_cells([...])
# A cell's state is rebuilt from its log.jsonl and from its agents, which outlive the kernel: a persistent maintainer or
# spec owner is reached by its id (its label), messages go through `write(agent://ID)`, and replies are read from
# `read(agent://ID)`. A reply newer than the last turn in the log is one the dead orchestrator never saw; it is logged
# (kind 'recovered') and used. An implementer that was running is waited for and used as that attempt.


PILOT_IDS = set()
for _f in __import__('glob').glob('/home/gabriel/rattle/research/phase2/experiment/runs-pilot/*/*/log.jsonl'):
    for _l in open(_f):
        _r = json.loads(_l)
        if _r.get('agent'):
            PILOT_IDS.add(_r['agent'])


def resolve(label, records=()):
    """The id of the campaign's agent with this label: the pilot already used the plain label in search and select."""
    for r in records:
        if r.get('agent') and (r.get('label') == label or r['agent'].startswith(label)) and r['agent'] not in PILOT_IDS:
            if r['agent'] in (label, label + '-2'):
                return r['agent']
    return label + '-2' if label in PILOT_IDS else label


class Reattached:
    """An agent started by the dead kernel, driven by id."""

    def __init__(self, aid):
        self.id = aid

    def raw(self):
        try:
            return read(f'agent://{self.id}:raw')
        except Exception:
            return None

    def state(self):
        """('missing'|'running'|'idle', parsed output or None)."""
        text = self.raw()
        if text is None:
            return 'missing', None
        if isinstance(text, dict):
            return 'idle', text
        running = 'is running a newer turn' in text[:400] or text.lstrip().startswith('>')
        body = text[text.index('{'):] if '{' in text else ''
        body = body[:body.rindex('}') + 1] if '}' in body else body
        try:
            out = json.loads(body)
        except Exception:
            return ('running' if running or not body else 'idle'), None
        return ('running' if running else 'idle'), out

    def output(self):
        return self.state()[1]

    def send(self, message):
        write(f'agent://{self.id}', message)

    def wait(self, timeout=6 * 3600):
        started = time.time()
        while time.time() - started < timeout:
            st, out = self.state()
            if st == 'idle' and out is not None:
                return out
            if st == 'missing':
                return None
            time.sleep(15)
        return None


def read_log(cell):
    path = f'{cell.out}/log.jsonl'
    return [json.loads(l) for l in open(path)] if os.path.exists(path) else []


def last_turn(records, aid):
    turns = [r['result'].get('turn', 0) for r in records
             if r.get('kind') in ('agent', 'recovered') and r.get('agent') == aid and isinstance(r.get('result'), dict)]
    return max(turns) if turns else 0


def settle(cell, h, role, k, records):
    """The persistent agent's reply the log doesn't have yet, if any (answering its questions as ask_agent does)."""
    out = h.wait()
    if out is None:
        return None
    if out.get('turn', 0) <= last_turn(records, h.id):
        return None
    cell.turns[h.id] = out.get('turn', 1)
    rounds = 0
    while out.get('status') == 'question' and out.get('questions') and rounds < MAX_QUESTION_ROUNDS:
        rounds += 1
        answer = stakeholder(cell, out['questions'])
        cell.turns[h.id] += 1
        out = converse(h, f"The stakeholder answers:\n{answer}", cell.turns[h.id])
    cell.log(kind='recovered', role=role, event=k, agent=h.id, result=out, clarification_rounds=rounds)
    return out


def has(records, k, kind, **match):
    return [r for r in records if r.get('event') == k and r.get('kind') == kind
            and all(r.get(a) == b for a, b in match.items())]


def finish_ab(cell, k, records, result):
    """event_ab from the checks on, given the maintainer's reply."""
    request = request_text(cell, k)
    before = f'{cell.out}/snapshots/e{k - 1}/crate'
    checks = has(records, k, 'check')
    first_fix = len(checks)
    ok = tok = False
    if has(records, k, 'review'):
        ok, tok = checks[-1].get('build_ok'), checks[-1].get('tests_ok')
    else:
        for fix in range(first_fix, MAX_FIX_ROUNDS + 1):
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
                 ('notes.txt', str((result or {}).get('notes_for_reviewer') or (result or {}).get('summary') or ''))]
        review(cell, k, request, parts)
    evaluate(cell, k, f'{cell.pkg}/crate')


def resume_ab(cell, k, records):
    h = cell.persistent
    result = settle(cell, h, 'maintainer', k, records) if h else None
    records = read_log(cell)
    replies = has(records, k, 'agent', role='maintainer') + has(records, k, 'recovered', role='maintainer')
    checks = has(records, k, 'check')
    if result is None and not replies:
        # The request was never answered: send it now (a first event starts the agent if it never started).
        if h is None or Reattached(h.id).state()[0] == 'missing':
            cell.persistent = start_agent(prompt_maintainer(cell, k, request_text(cell, k), True), f'exp-{cell.fam}-{cell.wf}-maintainer')
            result = ask_agent(cell, cell.persistent, 'maintainer', None, k)
        else:
            cell.turns[h.id] = last_turn(records, h.id)
            result = ask_agent(cell, h, 'maintainer', prompt_maintainer(cell, k, request_text(cell, k), False), k)
    elif result is None:
        result = replies[-1]['result']
    finish_ab(cell, k, read_log(cell), result)


def resume_cd(cell, k, records):
    request = request_text(cell, k)
    before = f'{cell.out}/snapshots/e{k - 1}'
    h = cell.persistent
    owner = settle(cell, h, 'spec-owner', k, records) if h else None
    records = read_log(cell)
    owner_replies = has(records, k, 'agent', role='spec-owner') + has(records, k, 'recovered', role='spec-owner')
    if not owner_replies:
        if h is None or Reattached(h.id).state()[0] == 'missing':
            cell.persistent = start_agent(prompt_spec_owner(cell, k, request, True), f'exp-{cell.fam}-{cell.wf}-specowner')
            owner = ask_agent(cell, cell.persistent, 'spec-owner', None, k)
        else:
            cell.turns[h.id] = last_turn(records, h.id)
            owner = ask_agent(cell, h, 'spec-owner', prompt_spec_owner(cell, k, request, False), k)
        records = read_log(cell)
        owner_replies = has(records, k, 'agent', role='spec-owner') + has(records, k, 'recovered', role='spec-owner')
    first_reply = owner_replies[0]['result']
    if not has(records, k, 'check'):
        ok, out, _ = build(f'{cell.pkg}/speccheck:spec')
        cell.log(kind='check', event=k, spec_compiles=ok)
        records = read_log(cell)
    if not has(records, k, 'event-implementation'):
        implement_from(cell, k, records, first_reply)
        records = read_log(cell)
    ei = has(records, k, 'event-implementation')[-1]
    if not has(records, k, 'review'):
        impls = has(records, k, 'implementation')
        last_report = impls[-1]['follows_report'] if impls else ''
        snapshot(cell, f'e{k}')
        parts = [('spec_diff.txt', diff(f'{before}/spec', f'{cell.out}/snapshots/e{k}/spec')),
                 ('follows_report.txt', last_report if ei.get('needed') else 'no new implementation was needed'),
                 ('notes.txt', str(first_reply.get('notes_for_reviewer') or first_reply.get('summary') or ''))]
        if cell.wf == 'D':
            parts.append(('requirements_diff.txt', diff(f'{before}/requirements', f'{cell.out}/snapshots/e{k}/requirements')))
            tools_recs = has(records, k, 'tools')
            if tools_recs:
                parts += [('adequacy.txt', tools_recs[-1]['adequacy']), ('behavior.txt', tools_recs[-1]['behavior'])]
        review(cell, k, request, parts)
    evaluate(cell, k, f'{cell.pkg}/impl')


def implement_from(cell, k, records, first_reply):
    """event_cd's implementation loop, continuing from the attempts the log records."""
    needed = first_reply.get('implementation_needed', True)
    impls = has(records, k, 'implementation')
    attempt = len(impls)
    decided = (has(records, k, 'agent', role='spec-owner') + has(records, k, 'recovered', role='spec-owner'))[1:]
    refinements = sum(1 for d in decided if d['result'].get('implementation_needed'))
    cell.feedback = ''
    if impls and not (impls[-1]['build_ok'] and impls[-1]['follows_status'] == 0):
        last = impls[-1]
        cell.feedback = f"build: {'passes' if last['build_ok'] else 'fails'}\nfollows.sh:\n{last['follows_report'][-2500:]}"
    accepted_pkg = None
    # An accepted attempt whose D-loop the dead orchestrator didn't finish.
    pending = impls[-1] if impls and impls[-1]['build_ok'] and impls[-1]['follows_status'] == 0 else None
    while needed and (pending or attempt < MAX_IMPL_ATTEMPTS):
        if pending:
            pkg, p = f"{cell.pkg}/attempts/e{k}_{pending['attempt']}", pending
            pending = None
        else:
            attempt += 1
            accepted, pkg, report, _ = implement_resumable(cell, k, attempt)
            if not accepted:
                continue
        if cell.wf == 'D' and refinements < 1:
            records = read_log(cell)
            n = int(pkg.rsplit('_', 1)[1])
            tools_for = [r for r in has(records, k, 'tools') if r.get('attempt') == n]
            if tools_for:
                adequacy, behavior = tools_for[-1]['adequacy'], tools_for[-1]['behavior']
            else:
                _, adequacy, _ = run(f'FOLLOWS_RUN=exp-{cell.fam}-{cell.wf} tools/follows/adequacy.sh --requirements //{cell.pkg}/requirements:reqs //{pkg}:{cell.crate} 2>&1')
                _, behavior, _ = run(f'FOLLOWS_RUN=exp-{cell.fam}-{cell.wf} tools/follows/follows.sh --one-way --behavior --requirements //{cell.pkg}/requirements:reqs '
                                     f'//{cell.pkg}/impl:{cell.crate} //{pkg}:{cell.crate} 2>&1')
                cell.log(kind='tools', event=k, attempt=int(pkg.rsplit('_', 1)[1]), tool=tool_hash(), adequacy=adequacy[-6000:], behavior=behavior[-6000:])
            records = read_log(cell)
            owner = cell.persistent
            at = max(i for i, r in enumerate(records) if r.get('kind') == 'tools' and r.get('event') == k and r.get('attempt') == n)
            logged = [r['result'] for r in records[at + 1:] if r.get('event') == k and r.get('role') == 'spec-owner'
                      and r.get('kind') in ('agent', 'recovered')]
            decision = logged[0] if logged else settle(cell, owner, 'spec-owner', k, records)
            if decision is None:
                cell.turns[owner.id] = last_turn(read_log(cell), owner.id)
                decision = ask_agent(cell, owner, 'spec-owner',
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
    cell.log(kind='event-implementation', event=k, needed=needed, attempts=attempt, accepted=accepted_pkg,
             refinements=refinements, resumed=True)
    run(f'chmod -R u+w bazel-bin/{cell.pkg}/attempts bazel-bin/build/follows/exp-{cell.fam}-{cell.wf}* 2>/dev/null; '
        f'rm -rf bazel-bin/{cell.pkg}/attempts bazel-bin/build/follows/exp-{cell.fam}-{cell.wf}*')


def implement_resumable(cell, k, attempt):
    """implement(), but an implementer the dead kernel started for this attempt is waited for instead of replaced."""
    label = f'exp-{cell.fam}-{cell.wf}-implementer-e{k}-{attempt}'
    old = Reattached(resolve(label, read_log(cell)))
    if old.state()[0] == 'missing':
        return implement(cell, k, attempt)
    pkg = f'{cell.pkg}/attempts/e{k}_{attempt}'
    result = old.wait() or {}
    rounds = 0
    cell.turns[old.id] = result.get('turn', 1)
    while result.get('status') == 'question' and result.get('questions') and rounds < MAX_QUESTION_ROUNDS:
        rounds += 1
        answer = stakeholder(cell, result['questions'])
        cell.turns[old.id] += 1
        result = converse(old, f"The stakeholder answers:\n{answer}", cell.turns[old.id])
    cell.log(kind='recovered', role='implementer', event=k, agent=old.id, result=result, clarification_rounds=rounds)
    ok, out, secs = build(f'{pkg}:{cell.crate}')
    status, report, fsecs = run(f'FOLLOWS_RUN=exp-{cell.fam}-{cell.wf} tools/follows/follows.sh --one-way //{cell.pkg}/spec:{cell.crate} //{pkg}:{cell.crate} 2>&1')
    accepted = ok and status == 0
    cell.log(kind='implementation', event=k, attempt=attempt, agent=old.id, label=label, build_ok=ok, follows_status=status,
             follows_report=report[-4000:], seconds=secs + fsecs, result=result, resumed=True)
    cell.feedback = '' if accepted else (f"build: {'passes' if ok else 'fails: ' + out[-1500:]}\nfollows.sh:\n{report[-2500:]}")
    return accepted, pkg, report, result


def resume_cell(fam, wf):
    cell = Cell(fam, wf)
    records = read_log(cell)
    if not any(r.get('kind') == 'setup' for r in records):
        return run_cell(fam, wf)
    done = {r['event'] for r in records if r.get('kind') == 'evaluation'}
    if any(r.get('kind') == 'end' for r in records):
        return cell
    role = 'maintainer' if wf in 'AB' else 'specowner'
    aid = resolve(f'exp-{fam}-{wf}-{role}', records)
    cell.persistent = Reattached(aid) if Reattached(aid).state()[0] != 'missing' else None
    cell.log(kind='resume', done=sorted(done))
    for k in range(1, 6):
        if k in done:
            continue
        try:
            records = read_log(cell)
            if wf in 'AB':
                resume_ab(cell, k, records)
            else:
                resume_cd(cell, k, records)
        except Exception as e:
            import traceback
            cell.log(kind='error', event=k, error=repr(e), trace=traceback.format_exc()[-3000:])
    cell.log(kind='end')
    return cell


def resume_in_slot(fam, wf):
    with slots:
        resume_cell(fam, wf)


def resume_cells(pairs):
    for fam, wf in pairs:
        t = threading.Thread(target=resume_in_slot, args=(fam, wf), name=f'{fam}-{wf}', daemon=True)
        threads[(fam, wf)] = t
        t.start()
