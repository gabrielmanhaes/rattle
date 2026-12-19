#!/usr/bin/env python3
"""Cost terms per workflow from the campaign logs, and the break-even implementation-cost multiplier.

    economics.py [RUNS_DIR] > ECONOMICS_TABLES.md

Terms (ECONOMICS.md): S = spec-owner agent seconds (C, D); I = implementer seconds (C, D) or maintainer seconds
(A, B: their spec work is not separable, so S is folded into I there); R = reviewer seconds; Q = stakeholder
clarification rounds; F = scored hidden tests failing after each event (summed over events) and wrong approvals.
Seconds are wall-clock agent time on a shared machine whose Bazel server serializes builds: comparable within
this campaign, not an absolute cost.
"""
import json, os, sys, glob, collections

RUNS = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), 'runs')
SCORED = ('stated', 'ambiguity', 'regression', 'new')


def main():
    t = collections.defaultdict(collections.Counter)
    fam_t = collections.defaultdict(collections.Counter)
    for path in sorted(glob.glob(f'{RUNS}/*/*/log.jsonl')):
        fam, wf = path.split('/')[-3:-1]
        decisions, fails = {}, {}
        for line in open(path):
            r = json.loads(line)
            k = r['kind']
            if k in ('agent', 'recovered'):
                role = r.get('role') or ''
                sec = r.get('seconds', 0) or 0
                if role == 'spec-owner':
                    t[wf]['S'] += sec
                else:
                    t[wf]['I'] += sec  # maintainer (A, B)
                t[wf]['Q'] += r.get('clarification_rounds', 0) or 0
                t[wf]['unmeasured'] += int(k == 'recovered')
            elif k == 'implementation':
                t[wf]['I'] += r.get('seconds', 0) or 0
                t[wf]['attempts'] += 1
                t[wf]['failed_attempts'] += int(not (r.get('build_ok') and r.get('follows_status') == 0))
            elif k == 'event-implementation':
                t[wf]['events_needing_impl'] += int(bool(r.get('needed')))
            elif k == 'review':
                t[wf]['R'] += r.get('seconds', 0) or 0
                t[wf]['package_lines'] += r.get('package_lines') or 0
                decisions[r['event']] = (r.get('result') or {}).get('decision')
            elif k == 'evaluation':
                s = r.get('summary') or {}
                f = sum(s.get(c, [0, 0])[1] for c in SCORED)
                if not r.get('built', True) and not sum(sum(s.get(c, [0, 0])) for c in SCORED):
                    f = 1
                fails[r['event']] = f
                t[wf]['F_tests'] += f
                t[wf]['events_failing'] += int(f > 0)
                fam_t[(fam, wf)]['F_tests'] += f
        for e, f in fails.items():
            if decisions.get(e) == 'approve' and f:
                t[wf]['wrong_accept'] += 1
            if decisions.get(e) == 'reject' and not f:
                t[wf]['wrong_reject'] += 1
    wfs = sorted(t)
    print('# Cost terms per workflow (9 families x 5 events each)\n')
    print('| wf | S spec-owner min | I implementer/maintainer min | R review min | Q clarification rounds | '
          'impl attempts (failed) | events needing a new impl | F failing scored tests (sum over events) | '
          'events with a failing test | wrong accept | wrong reject | review package lines | replies not timed |')
    print('|---|' + '---|' * 12)
    for wf in wfs:
        x = t[wf]
        print(f"| {wf} | {x['S'] / 60:.0f} | {x['I'] / 60:.0f} | {x['R'] / 60:.1f} | {x['Q']} | "
              f"{x['attempts']} ({x['failed_attempts']}) | {x['events_needing_impl']} | {x['F_tests']} | "
              f"{x['events_failing']} | {x['wrong_accept']} | {x['wrong_reject']} | {x['package_lines']} | {x['unmeasured']} |")
    print('\n# Modelled cost C(m) = S + m*I + R + q*Q + f*F, in agent minutes, for q = 5 and f = 30 min\n')
    print('(q, f: assumed prices of one clarification round and of one failing hidden test, in agent minutes; the '
          'conditions below are stated for any q, f.)\n')
    ms = (1, 0.5, 0.1, 0.01, 0)
    print('| wf | ' + ' | '.join(f'm={m}' for m in ms) + ' |')
    print('|---|' + '---|' * len(ms))
    for wf in wfs:
        x = t[wf]
        row = [(x['S'] + m * x['I'] + x['R']) / 60 + 5 * x['Q'] + 30 * x['F_tests'] for m in ms]
        print(f'| {wf} | ' + ' | '.join(f'{v:.0f}' for v in row) + ' |')
    print('\n# Break-even multiplier m* for X cheaper than Y (minutes; q, f symbolic)\n')
    print('X is cheaper than Y iff dS + m*dI + dR + q*dQ + f*dF < 0, with d = X - Y.\n')
    print('f* is the price of one event that ships a failing hidden test (F counted as failing events) above which X is '
          'cheaper than Y, with q = 5 min; "never" when X has at least as many failing events.\n')
    print('| X vs Y | dS | dI | dR | dQ | dF (tests) | dF (failing events) | m* at q=f=0 | f* at m=1 | f* at m=0.1 | f* at m=0 |')
    print('|---|---|---|---|---|---|---|---|---|---|---|')
    for x_, y_ in (('D', 'A'), ('D', 'B'), ('C', 'A'), ('C', 'B'), ('D', 'C'), ('B', 'A')):
        X, Y = t[x_], t[y_]
        dS, dI, dR = (X['S'] - Y['S']) / 60, (X['I'] - Y['I']) / 60, (X['R'] - Y['R']) / 60
        dQ, dF = X['Q'] - Y['Q'], X['F_tests'] - Y['F_tests']
        dE = X['events_failing'] - Y['events_failing']
        mstar = -(dS + dR) / dI if dI else float('nan')
        fstar = []
        for m in (1, 0.1, 0):
            rest = dS + m * dI + dR + 5 * dQ
            fstar.append(f'{rest / -dE:.0f} min' if dE < 0 else ('always' if rest < 0 else 'never'))
        print(f'| {x_} vs {y_} | {dS:.0f} | {dI:.0f} | {dR:.1f} | {dQ} | {dF} | {dE} | {mstar:.2f} | ' + ' | '.join(fstar) + ' |')
    print('\n# Failing scored tests per family (sum over the 5 events)\n')
    fams = sorted({f for f, _ in fam_t})
    print('| family | ' + ' | '.join(wfs) + ' |')
    print('|---|' + '---|' * len(wfs))
    for fam in fams:
        print(f'| {fam} | ' + ' | '.join(str(fam_t[(fam, wf)]['F_tests']) for wf in wfs) + ' |')


if __name__ == '__main__':
    main()
