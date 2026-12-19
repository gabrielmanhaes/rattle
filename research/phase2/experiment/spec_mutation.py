#!/usr/bin/env python3
"""Spec mutation testing: does adequacy analysis tell a spec from its mutants?

For a crate, each mutant drops one `ensures` clause or one `requires` clause of a public function, or turns one `<`
into `≤` in an `ensures`. Each mutant crate is built (it must prove: dropping an `ensures` always does; dropping a
`requires` or weakening may not), then `adequacy.sh --json` runs on it, and its per-function results are compared with
the original's: whether the result is fixed, how many other verified implementations were found, and at which inputs.

A mutant is *distinguished* if some function's adequacy result differs. An undistinguished mutant is either
equivalent (the clause was redundant) or a clause no adequacy evidence exercises. Usage:

    spec_mutation.py //build/exp/search/baseline:search OUT.json
"""
import json, os, re, shutil, subprocess, sys

ROOT = '/home/gabriel/rattle/rattle'


def run(cmd, timeout=3600):
    p = subprocess.run(['bash', '-lc', cmd], cwd=ROOT, capture_output=True, text=True, timeout=timeout)
    return p.returncode, p.stdout + p.stderr


def clauses(text):
    """(start, end, keyword, body) of each requires/ensures clause in public function headers."""
    found = []
    for m in re.finditer(r'\n(pub fn [^\n]*\n)((?:\s+(?:requires|ensures|total_if|panics_only_if)[^{]*\{)[^\n]*)', text):
        pass
    i = 0
    while True:
        m = re.search(r'^\s*(requires|ensures)\b[^{\n]*\{', text[i:], re.M)
        if not m:
            break
        start = i + m.start()
        brace = i + m.end() - 1
        depth, j = 0, brace
        while j < len(text):
            if text[j] == '{':
                depth += 1
            elif text[j] == '}':
                depth -= 1
                if depth == 0:
                    break
            j += 1
        end = j + 1
        # Only clauses in a public function's header: the nearest preceding `fn` line is `pub fn`.
        head = text.rfind('fn ', 0, start)
        line_start = text.rfind('\n', 0, head) + 1
        if text[line_start:head].strip().startswith('pub'):
            found.append((start, end, m.group(1), text[brace + 1:end - 1].strip()))
        i = end
    return found


def mutants(text):
    for n, (start, end, kind, body) in enumerate(clauses(text)):
        yield f'drop-{kind}-{n}', text[:start] + text[end:], f'{kind} {{ {body} }}'
        if kind == 'ensures' and '<' in body.replace('<-', ''):
            k = text.index('<', start)
            if k < end:
                yield f'weaken-{n}', text[:k] + '≤' + text[k + 1:], f'first < in ensures {{ {body} }}'


def adequacy(label):
    status, out = run(f'tools/follows/adequacy.sh --json {label} 2>/dev/null')
    try:
        data = json.loads(out.strip().split('\n')[-1])
    except Exception:
        return None
    return {f['function']: {'result': f['result'], 'vacuous': f['vacuous'], 'failure': f['failure'],
                            'others': sorted((o['input'], o['other']) for o in f['others'])} for f in data['functions']}


def main(label, out_path):
    package, name = label[2:].split(':')
    src = f'{ROOT}/{package}'
    base = adequacy(label)
    results = {'crate': label, 'original': base, 'mutants': []}
    work = f'{ROOT}/build/mutation/{name}'
    for mname, mtext, what in mutants(open(f'{src}/src/lib.rt').read()):
        shutil.rmtree(work, ignore_errors=True)
        shutil.copytree(src, work, ignore=shutil.ignore_patterns('bazel-*'))
        open(f'{work}/src/lib.rt', 'w').write(mtext)
        status, build_out = run(f'bazel build //build/mutation/{name}:{name} 2>&1 | tail -3')
        proves = 'Build completed successfully' in build_out
        record = {'mutant': mname, 'change': what, 'proves': proves}
        if proves:
            mut = adequacy(f'//build/mutation/{name}:{name}')
            record['adequacy'] = mut
            if mut is not None and base is not None:
                record['distinguished_by'] = sorted(k for k in base if base.get(k) != mut.get(k))
        results['mutants'].append(record)
        print(mname, 'proves' if proves else 'fails', record.get('distinguished_by'), flush=True)
    json.dump(results, open(out_path, 'w'), indent=1)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
