#!/data/data/com.termux/files/usr/bin/bash
set -Eeuo pipefail

# ==========================================
# GENX_FX - TERMUX INDEXING AUTO SETUP
# Device: HUAWEI TXZ-W09
# Branch: indexing/txz-w09-auto-build-env-audit
# ==========================================

REPO="GenXdbX/GenX_FX"
BRANCH="indexing/txz-w09-auto-build-env-audit"
ENVIRONMENT="demo"
WORKDIR="$HOME/GenX_FX"

echo "=========================================="
echo " GENX_FX INDEXING AND AUTO BUILD SETUP"
echo "=========================================="

# 1. Check dependencies
for cmd in git gh python; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Missing dependency: $cmd"
        echo "Install with: pkg install git gh python"
        exit 1
    fi
done

# 2. Check GitHub authentication
gh auth status >/dev/null 2>&1 || {
    echo "GitHub authentication required."
    gh auth login
}
gh auth status

# 3. Clone repository if needed
if [ ! -d "$WORKDIR/.git" ]; then
    if [ -e "$WORKDIR" ]; then
        echo "ERROR: $WORKDIR exists but is not a Git repository."
        echo "Preserving existing files. Inspect before proceeding."
        exit 1
    fi

    mkdir -p "$HOME"
    gh repo clone "$REPO" "$WORKDIR"
fi

cd "$WORKDIR"

# 4. Verify repository identity
REMOTE="$(git remote get-url origin)"
case "$REMOTE" in
    *"GenXdbX/GenX_FX"*) ;;
    *)
        echo "ERROR: Unexpected origin: $REMOTE"
        exit 1
        ;;
esac

# 5. Protect existing work
if [ -n "$(git status --porcelain)" ]; then
    echo "ERROR: Working tree is not clean."
    echo "Commit or back up your existing changes first."
    git status --short
    exit 1
fi

# 6. Configure Git identity
git config user.name "GenXdbX"
git config user.email "genxdbxfx3@gmail.com"

# 7. Fetch and create indexing branch
git fetch origin --prune

if git show-ref --verify --quiet "refs/heads/$BRANCH"; then
    git switch "$BRANCH"
elif git show-ref --verify --quiet "refs/remotes/origin/$BRANCH"; then
    git switch --track -c "$BRANCH" "origin/$BRANCH"
else
    git switch main
    git pull --ff-only origin main
    git switch -c "$BRANCH"
fi

# 8. Create GitHub Actions workflow
mkdir -p .github/workflows scripts

cat > .github/workflows/genx-auto-build.yml <<'YAML'
name: GenX Auto Build and Index

on:
  push:
    branches:
      - "**"
  pull_request:
    branches:
      - "**"
  workflow_dispatch:

permissions:
  contents: read

concurrency:
  group: genx-build-${{ github.ref }}
  cancel-in-progress: true

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Set up Python
        uses: actions/setup-python@v5
        with:
          python-version: "3.12"

      - name: Install Python dependencies
        run: |
          python -m pip install --upgrade pip
          if [ -f requirements.txt ]; then
            pip install -r requirements.txt
          fi

      - name: Python syntax check
        run: python -m compileall -q .

      - name: Run tests
        run: |
          if [ -d tests ]; then
            pip install pytest
            pytest -q
          else
            echo "No tests directory; skipping."
          fi

      - name: Generate repository index
        run: |
          mkdir -p reports
          find . -type f \
            -not -path './.git/*' \
            -not -path './.venv/*' \
            -not -path './venv/*' \
            | sort > reports/repository-index.txt
          echo "Indexed $(wc -l < reports/repository-index.txt) files."

      - name: Upload repository index
        uses: actions/upload-artifact@v4
        with:
          name: genx-index-${{ github.run_number }}
          path: reports/repository-index.txt

      - name: Build summary
        if: always()
        run: |
          echo "Repository: $GITHUB_REPOSITORY"
          echo "Ref: $GITHUB_REF"
          echo "Commit: $GITHUB_SHA"
YAML

# 9. Configure GitHub demo environment
echo "Creating GitHub demo environment..."

gh api --method PUT \
  "repos/$REPO/environments/$ENVIRONMENT" >/dev/null

# Safe non-secret variables
gh variable set GENX_MODE \
  --body "demo" --env "$ENVIRONMENT" --repo "$REPO"

gh variable set GENX_LIVE_TRADING \
  --body "false" --env "$ENVIRONMENT" --repo "$REPO"

gh variable set GENX_FAIL_CLOSED \
  --body "true" --env "$ENVIRONMENT" --repo "$REPO"

# 10. Secret inventory - names only
echo "Checking configured demo secret names..."
gh secret list --env "$ENVIRONMENT" --repo "$REPO"

# 11. Validate YAML workflow
python - <<'PY'
from pathlib import Path
p = Path(".github/workflows/genx-auto-build.yml")
assert p.is_file() and p.stat().st_size > 0
print("Workflow file created:", p)
PY

# 12. Commit and push only generated workflow
git add .github/workflows/genx-auto-build.yml

if ! git diff --cached --quiet; then
    git commit -m "ci: add all-branch GenX indexing and auto-build"
fi

git push -u origin "$BRANCH"

# 13. Final verification
echo
echo "========== GENX SETUP REPORT =========="
echo "Repository: $REPO"
echo "Branch: $BRANCH"
echo "Environment: $ENVIRONMENT"
echo
echo "GitHub workflows:"
gh workflow list --repo "$REPO"

echo
echo "Demo variables:"
gh variable list --env "$ENVIRONMENT" --repo "$REPO"

echo
echo "Demo secret names:"
gh secret list --env "$ENVIRONMENT" --repo "$REPO"

echo
echo "Recent workflow runs:"
gh run list --repo "$REPO" --limit 5

echo
echo "Git status:"
git status -sb

echo
echo "SETUP COMMANDS COMPLETED."
echo "Review workflow results before merging."
echo "Live trading remains disabled."
