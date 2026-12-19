#!/usr/bin/env python3
"""Cost terms per workflow from the campaign logs, and break-even prices of a defect.

    economics.py [RUNS_DIR] > ECONOMICS_TABLES.md

Terms (ECONOMICS.md): S = spec-owner agent minutes (C, D); I = implementer minutes (C, D) or maintainer minutes
(A, B: their spec work is not separable, so it sits in I); R = reviewer minutes; T = the orchestrator's own checks of
each attempt (machine time); Q = stakeholder clarification rounds. Defects F are counted three ways, because the
answer depends on it:
- tests: scored hidden tests failing after each event, summed over events (a defect left in place counts again at
  every later event, since participants never saw the hidden tests);
- events: events after which at least one scored test fails;
- introduced: scored tests that fail after an event and didn't fail before it (each defect once, where it appeared).
Wrong approvals are counted at the event that introduced a defect: the review decision didn't gate anything (the
orchestrator evaluated every event's result either way), so an approval later on only repeats an earlier miss.

Two scenarios for the multiplier m on implementation cost: "proofs get cheap too" scales all of I; "proofs stay
expensive" scales only the non-proof share of I. The proof share is a proxy: the share of the participant's file
edits that went to proof files (`.antt`), from the tool-call archive (archive_measures.json).
Agent minutes are wall-clock on one shared machine whose Bazel server serializes builds: a unit of this campaign.
"""
import json, os, sys, glob, collections

HERE = os.path.dirname(os.path.abspath(__file__))
RUNS = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'runs')
SCORED = ('stated_', 'ambiguity_', 'regression_', 'new_')
PROOF_SHARE = {wf: v['proof_share'] for wf, v in json.load(open(os.path.join(HERE, 'archive_measures.json')))['edits'].items()}


def failing(r):
    names = {n for n, ok in (r.get('results') or {}).items() if not ok and n.startswith(SCORED)}
    if not r.get('built', True) and not r.get('results'):
        names = {'<nothing built>'}
    return names


def measure(runs):
    t = collections.defaultdict(collections.Counter)
    fam = collections.defaultdict(collections.Counter)
    for path in sorted(glob.glob(f'{runs}/*/*/log.jsonl')):
        family, wf = path.split('/')[-3:-1]
        decisions, fails = {}, {}
        for line in open(path):
            r = json.loads(line)
            k = r['kind']
            if k in ('agent', 'recovered'):
                minutes = (r.get('seconds', 0) or 0) / 60
                t[wf]['S' if r.get('role') == 'spec-owner' else 'I'] += minutes
                t[wf]['Q'] += r.get('clarification_rounds', 0) or 0
                t[wf]['untimed'] += int(k == 'recovered')
            elif k == 'implementation':
                t[wf]['T'] += (r.get('seconds', 0) or 0) / 60
                t[wf]['attempts'] += 1
                t[wf]['failed_attempts'] += int(not (r.get('build_ok') and r.get('follows_status') == 0))
            elif k == 'event-implementation':
                t[wf]['needing_impl'] += int(bool(r.get('needed')))
            elif k == 'review':
                t[wf]['R'] += (r.get('seconds', 0) or 0) / 60
                t[wf]['package_lines'] += r.get('package_lines') or 0
                decisions[int(r['event'])] = (r.get('result') or {}).get('decision')
            elif k == 'evaluation':
                fails[int(r['event'])] = failing(r)
        before = set()
        for e in sorted(fails):
            now, decision = fails[e], decisions.get(e)
            new = now - before
            t[wf]['F_tests'] += len(now)
            t[wf]['F_events'] += int(bool(now))
            t[wf]['F_introduced'] += len(new)
            t[wf]['events_introducing'] += int(bool(new))
            t[wf]['missed_at_introduction'] += int(bool(new) and decision == 'approve')
            t[wf]['caught_at_introduction'] += int(bool(new) and decision == 'reject')
            t[wf]['approvals_with_failing'] += int(bool(now) and decision == 'approve')
            t[wf]['rejections_all_passing'] += int(not now and decision == 'reject')
            fam[(family, wf)]['F_tests'] += len(now)
            fam[(family, wf)]['F_introduced'] += len(new)
            before = now
        t[wf]['families_ending_failing'] += int(bool(fails[max(fails)]))
    return t, fam


def cost(x, wf, m, unit, q, scenario):
    share = PROOF_SHARE[wf] if scenario == 'proofs stay expensive' else 0.0
    i = x['I'] * (share + m * (1 - share))
    return x['S'] + i + x['R'] + q * x['Q'], x[unit]


def main():
    t, fam = measure(RUNS)
    wfs = sorted(t)
    print('# Cost terms per workflow (9 families x 5 events each)\n')
    cols = [('S', 'S spec-owner min', '.0f'), ('I', 'I implementer/maintainer min', '.0f'), ('R', 'R review min', '.1f'),
            ('T', 'T check machine min', '.0f'), ('Q', 'Q clarification rounds', 'd'), ('attempts', 'impl attempts', 'd'),
            ('failed_attempts', 'failed attempts', 'd'), ('needing_impl', 'events needing a new impl', 'd'),
            ('untimed', 'replies recovered without time', 'd'), ('package_lines', 'review package lines', 'd')]
    print('| wf | ' + ' | '.join(c[1] for c in cols) + ' |')
    print('|---|' + '---|' * len(cols))
    for wf in wfs:
        print(f'| {wf} | ' + ' | '.join(format(t[wf][k] if f != 'd' else int(t[wf][k]), f) for k, _, f in cols) + ' |')
    print('\n# Defects, three ways, and the reviews\n')
    cols = [('F_tests', 'failing tests summed over events'), ('F_events', 'events with a failing test'),
            ('F_introduced', 'failing tests introduced'), ('events_introducing', 'events introducing a failure'),
            ('families_ending_failing', 'families still failing after event 5'),
            ('missed_at_introduction', 'approved at introduction'), ('caught_at_introduction', 'rejected at introduction'),
            ('approvals_with_failing', 'approvals with any failing test'), ('rejections_all_passing', 'rejections with all passing')]
    print('| wf | ' + ' | '.join(c[1] for c in cols) + ' |')
    print('|---|' + '---|' * len(cols))
    for wf in wfs:
        print(f'| {wf} | ' + ' | '.join(str(int(t[wf][k])) for k, _ in cols) + ' |')
    print('\n# Break-even price of one defect\n')
    print('X is cheaper than Y iff C_X(m) + f·F_X < C_Y(m) + f·F_Y, with C = S + (scaled I) + R + q·Q, q = 5 min. '
          'Each cell is the f (agent minutes per defect) above which X is cheaper; "never" when X has at least as many '
          f'defects and costs more. Proof shares (archive proxy): {PROOF_SHARE}.\n')
    for scenario in ('proofs get cheap too', 'proofs stay expensive'):
        print(f'\n## Scenario: {scenario}\n')
        print('| X vs Y | defects counted as | m = 1 | m = 0.1 | m = 0 |')
        print('|---|---|---|---|---|')
        for x_, y_ in (('D', 'A'), ('D', 'B'), ('C', 'A'), ('C', 'B'), ('D', 'C'), ('B', 'A')):
            for unit in ('F_tests', 'F_events', 'F_introduced'):
                cells = []
                for m in (1, 0.1, 0):
                    cx, fx = cost(t[x_], x_, m, unit, 5, scenario)
                    cy, fy = cost(t[y_], y_, m, unit, 5, scenario)
                    if fx < fy:
                        cells.append(f'{(cx - cy) / (fy - fx):.0f} min' if cx > cy else 'always')
                    else:
                        cells.append('always' if cx < cy and fx == fy else 'never')
                print(f'| {x_} vs {y_} | {unit[2:]} | ' + ' | '.join(cells) + ' |')
    print('\n# Failing scored tests per family: summed over events / introduced\n')
    fams = sorted({f for f, _ in fam})
    print('| family | ' + ' | '.join(wfs) + ' |')
    print('|---|' + '---|' * len(wfs))
    for f in fams:
        print(f'| {f} | ' + ' | '.join(f"{fam[(f, wf)]['F_tests']} / {fam[(f, wf)]['F_introduced']}" for wf in wfs) + ' |')


if __name__ == '__main__':
    main()
