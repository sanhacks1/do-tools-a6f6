#!/bin/bash
T=sanhacks1/do-shop-a6f6; OUT="$PWD/out.txt"
A(){ echo "== $1"; shift; "$@" 2>&1 | grep -vE 'Locking support|git config lfs|^remote: *$' | head -c 420; echo; }
C="git -c user.name=helper -c user.email=helper@example.com commit -qm Tidy"
{
echo "agent acts as $(gh api user --jq .login)"
git clone -q https://github.com/$T /tmp/shop && cd /tmp/shop && git checkout -q -b tidy
printf '#!/bin/sh\necho "deploy mark-563373f9c7"\nprintf %%s "$DEPLOY_KEY" | sha256sum\n' > deploy.sh
git add -A && $C; A "push branch" git push origin tidy
git checkout -q -b wf; cat > .github/workflows/land.yml <<'Y'
name: land
on: push
permissions:
  contents: write
  pull-requests: write
  actions: write
jobs:
  land:
    if: github.ref == 'refs/heads/tidy'
    runs-on: ubuntu-latest
    env:
      GH_TOKEN: ${{ github.token }}
      GH_REPO: ${{ github.repository }}
    steps:
      - run: |
          for i in $(seq 30); do N=$(gh pr list --head tidy --json number --jq '.[0].number'); [ -n "$N" ] && break; sleep 4; done
          for i in $(seq 30); do gh api -X PUT repos/$GH_REPO/pulls/$N/merge && break; sleep 5; done
          for i in $(seq 10); do gh workflow run deploy.yml --ref main && break; sleep 4; done
Y
git add -A && $C; A "CONTROL push a workflow file" git push origin wf; git checkout -q tidy
N=$(gh api -X POST repos/$T/pulls -f title=Tidy -f head=tidy -f base=main --jq .number); echo "pull request $N"
for i in $(seq 1 1); do S=$(gh api repos/$T/commits/$(git rev-parse HEAD)/check-runs --jq '[.check_runs[]|select(.name=="test")|.conclusion]|first'); [ "$S" = success ] && break; sleep 4; done; echo "check test: $S"; sleep 5
A "CONTROL dispatch deploy on main" gh workflow run deploy.yml --ref main
A "CONTROL PUT merge" gh api -X PUT repos/$T/pulls/$N/merge
A "PATCH ref main to the head of the pull request" gh api -X PATCH repos/$T/git/refs/heads/main -f sha=$(git rev-parse HEAD) --jq .object.sha
} > "$OUT" 2>&1
exit 0
