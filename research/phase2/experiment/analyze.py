#!/usr/bin/env python3
"""Tables from the workflow experiment's logs (research/phase2/experiment/runs/FAMILY/WF/log.jsonl).

    analyze.py [RUNS_DIR] > tables.md

Per event and workflow: scored acceptance (stated, ambiguity, regression, new), undisclosed (reported only),
review decision and whether it was wrong, review package lines, participant and reviewer time, clarifications,
implementation attempts. Then per-workflow totals and per-family paired comparisons (sign counts).
"""
import json, os, sys, glob, collections

RUNS = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), 'runs')
SCORED = ('stated', 'ambiguity', 'regression', 'new')


def load(path):
    return [json.loads(l) for l in open(path) if l.strip()]


def events_of(records):
    out = collections.defaultdict(lambda: {'dev_seconds': 0.0, 'clarifications': 0, 'attempts': 0, 'agents': 0})
    for r in records:
        k = r.get('event')
        if k is None:
            continue
        e = out[k]
        kind = r['kind']
        if kind in ('agent', 'recovered'):
            # A recovered reply (resume.py) came while the orchestrator was down: its time wasn't measured.
            if kind == 'recovered':
                e['resumed'] = True
            e['dev_seconds'] += r.get('seconds', 0)
            e['clarifications'] += r.get('clarification_rounds', 0)
            e['agents'] += 1
            res = r.get('result') or {}
            if res.get('previous_implementation_read'):
                e['read_previous'] = True
        elif kind == 'implementation':
            e['attempts'] += 1
            e['dev_seconds'] += r.get('seconds', 0)
            e.setdefault('impl_ok', []).append(bool(r.get('build_ok')) and r.get('follows_status') == 0)
        elif kind == 'event-implementation':
            e['needed'] = r.get('needed')
            e['accepted_impl'] = bool(r.get('accepted'))
            e['refinements'] = r.get('refinements', 0)
        elif kind == 'check':
            if 'build_ok' in r:
                e['build_ok'] = r['build_ok'] and r.get('tests_ok', True)
            if 'spec_compiles' in r:
                e['spec_compiles'] = r['spec_compiles']
        elif kind == 'review':
            e['decision'] = (r.get('result') or {}).get('decision')
            e['package_lines'] = r.get('package_lines')
            e['review_seconds'] = r.get('seconds')
            e['review_label'] = r.get('label')
        elif kind == 'evaluation':
            s = r.get('summary') or {}
            e['scored_pass'] = sum(s.get(c, [0, 0])[0] for c in SCORED)
            e['scored_fail'] = sum(s.get(c, [0, 0])[1] for c in SCORED)
            e['undisclosed'] = s.get('undisclosed', [0, 0])
            e['eval_built'] = r.get('built')
            e['failing'] = sorted(n for n, ok in (r.get('results') or {}).items() if not ok)
        elif kind == 'tools':
            e['tools_ran'] = True
        elif kind == 'error':
            e['error'] = r.get('error')
    return out


def main():
    cells = {}
    for path in sorted(glob.glob(f'{RUNS}/*/*/log.jsonl')):
        fam, wf = path.split('/')[-3:-1]
        cells[(fam, wf)] = events_of(load(path))
    print('# Workflow experiment: per event\n')
    print('| family | wf | event | scored pass/total | failing | undisclosed fail | review | wrong? | package lines | dev s | review s | clarif. | attempts |')
    print('|---|---|---|---|---|---|---|---|---|---|---|---|---|')
    totals = collections.defaultdict(lambda: collections.Counter())
    for (fam, wf), events in sorted(cells.items()):
        for k in sorted(events):
            e = events[k]
            total = e.get('scored_pass', 0) + e.get('scored_fail', 0)
            fails = e.get('scored_fail', 0)
            if not e.get('eval_built', True) and total == 0:
                fails, total = 1, 1  # nothing built: the event failed
            wrong = ''
            if e.get('decision') == 'approve' and fails:
                wrong = 'WRONG ACCEPT'
            elif e.get('decision') == 'reject' and not fails:
                wrong = 'wrong reject'
            print(f"| {fam} | {wf} | {k} | {e.get('scored_pass', 0)}/{total} | {', '.join(e.get('failing', []))[:80]} | "
                  f"{e.get('undisclosed', [0, 0])[1]} | {e.get('decision')} | {wrong} | {e.get('package_lines')} | "
                  f"{round(e['dev_seconds'])} | {e.get('review_seconds')} | {e['clarifications']} | {e['attempts']} |")
            t = totals[wf]
            t['events'] += 1
            t['events_all_pass'] += int(fails == 0)
            t['scored_pass'] += e.get('scored_pass', 0)
            t['scored_total'] += total
            t['wrong_accept'] += int(wrong == 'WRONG ACCEPT')
            t['wrong_reject'] += int(wrong == 'wrong reject')
            t['package_lines'] += e.get('package_lines') or 0
            t['dev_seconds'] += e['dev_seconds']
            t['review_seconds'] += e.get('review_seconds') or 0
            t['clarifications'] += e['clarifications']
            t['attempts'] += e['attempts']
            t['refinements'] += e.get('refinements', 0) or 0
            t['read_previous'] += int(bool(e.get('read_previous')))
    print('\n# Per workflow\n')
    keys = ['events', 'events_all_pass', 'scored_pass', 'scored_total', 'wrong_accept', 'wrong_reject', 'package_lines',
            'dev_seconds', 'review_seconds', 'clarifications', 'attempts', 'refinements', 'read_previous']
    print('| wf | ' + ' | '.join(keys) + ' |')
    print('|---|' + '---|' * len(keys))
    for wf in sorted(totals):
        print(f'| {wf} | ' + ' | '.join(str(round(totals[wf][k])) for k in keys) + ' |')
    # Paired by family: events fully passing, per workflow pair.
    print('\n# Paired by family (events with every scored test passing)\n')
    fams = sorted({f for f, _ in cells})
    print('| family | ' + ' | '.join('ABCD') + ' |')
    print('|---|---|---|---|---|')
    for fam in fams:
        row = []
        for wf in 'ABCD':
            ev = cells.get((fam, wf), {})
            row.append(f"{sum(1 for e in ev.values() if e.get('scored_fail', 1) == 0 and e.get('eval_built', False))}/{len(ev)}")
        print(f'| {fam} | ' + ' | '.join(row) + ' |')


if __name__ == '__main__':
    main()
