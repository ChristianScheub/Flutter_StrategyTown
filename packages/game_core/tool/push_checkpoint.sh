#!/bin/zsh
# Pushes the saved networks (tool/saves/hard_net*.json) to the branch
# `nn-checkpoints`, so a good network is never lost when later generations get
# worse. It works in a separate git worktree and never touches the files the
# trainer reads. Run it from anywhere:  zsh tool/push_checkpoint.sh
set -e
SRC=$(cd "$(dirname "$0")/saves" && pwd)
REPO=$(git -C "$SRC" rev-parse --show-toplevel)
WT=${CHECKPOINT_WORKTREE:-/private/tmp/claude-501/nn-checkpoints-wt}

git -C "$REPO" fetch -q origin
if [ ! -d "$WT" ]; then
  if git -C "$REPO" ls-remote --exit-code --heads origin nn-checkpoints >/dev/null 2>&1; then
    git -C "$REPO" worktree add -q -B nn-checkpoints "$WT" origin/nn-checkpoints
  else
    git -C "$REPO" worktree add -q -b nn-checkpoints "$WT" origin/main
  fi
fi

DEST="$WT/packages/game_core/tool/saves"
mkdir -p "$DEST"
cp "$SRC"/hard_net*.json "$DEST/"
cd "$WT"
git add packages/game_core/tool/saves/hard_net*.json
if git diff --cached --quiet; then
  echo "no change"
  exit 0
fi
INFO=$(python3 -c "
import json
d = json.load(open('packages/game_core/tool/saves/hard_net_best.json'))
print('best evaluation %.3f at generation %s' % (d.get('eval', 0), d.get('generation', '?')))
" 2>/dev/null || echo "no best network yet")
git commit -q -m "Network checkpoint: $INFO"
git push -q origin nn-checkpoints
echo "pushed: $INFO"
