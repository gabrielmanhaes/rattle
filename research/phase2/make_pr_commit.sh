#!/bin/bash
# make_pr_commit.sh MESSAGE_FILE: adds one commit to branch `follows` whose rattle/tools/follows is HEAD's, and nothing
# else changes. The PR branch holds only the tool; research stays on research/semantic-review. No checkout needed.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
index=$(mktemp)
trap 'rm -f "$index"' EXIT
export GIT_INDEX_FILE=$index
git read-tree follows
git rm -q -r -f --cached rattle/tools/follows
git read-tree --prefix=rattle/tools/follows/ HEAD:rattle/tools/follows
tree=$(git write-tree)
commit=$(git commit-tree "$tree" -p follows -F "$1")
git update-ref refs/heads/follows "$commit" "$(git rev-parse follows)"
git log --oneline -1 follows
git diff --stat follows~1 follows | tail -1
