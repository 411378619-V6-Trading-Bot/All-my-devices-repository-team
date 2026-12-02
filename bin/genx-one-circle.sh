#!/data/data/com.termux/files/usr/bin/bash

set -u

ROOT="${GENX_ROOT:-$HOME/GenX_FX}"
INTERVAL="${GENX_INTERVAL:-1800}"
TRASH="$HOME/.genx-trash/GenX_FX"
AUTO_MERGE="${GENX_AUTO_MERGE:-0}"
LOG="$HOME/.genx-one-circle.log"

log() {
    printf '[%s] %s\n' "$(date '+%F %T')" "$*" | tee -a "$LOG"
}

if [ ! -d "$ROOT/.git" ]; then
    log "ERROR: Git repository not found: $ROOT"
    exit 1
fi

command -v git >/dev/null || exit 1
command -v python >/dev/null || exit 1

mkdir -p "$TRASH"

cleanup() {
    local stamp="$1"
    local destination="$TRASH/$stamp"
    local manifest="$destination/index.jsonl"

    mkdir -p "$destination"
    touch "$manifest"

    log "Scanning reversible cleanup candidates"

    # Generated cache directories only.
    while IFS= read -r -d '' item; do
        [ -e "$item" ] || continue

        local relative="${item#"$ROOT"/}"
        local target="$destination/$relative"

        mkdir -p "$(dirname "$target")"

        if mv -- "$item" "$target"; then
            python - "$manifest" "$item" "$target" "directory" <<'PY'
import json, sys, datetime
with open(sys.argv[1], "a") as f:
    f.write(json.dumps({
        "time": datetime.datetime.now().astimezone().isoformat(),
        "original": sys.argv[2],
        "trash": sys.argv[3],
        "type": sys.argv[4]
    }) + "\n")
PY
            log "Quarantined directory: $relative"
        fi
    done < <(
        find "$ROOT" \
          \( -path "$ROOT/.git" -o -path "$ROOT/.git/*" \
             -o -path "$ROOT/.trash" -o -path "$ROOT/.trash/*" \
             -o -path "$ROOT/node_modules" -o -path "$ROOT/node_modules/*" \
             -o -path "$ROOT/.venv" -o -path "$ROOT/.venv/*" \
             -o -path "$ROOT/venv" -o -path "$ROOT/venv/*" \) -prune \
          -o -type d \( \
             -name __pycache__ -o \
             -name .pytest_cache -o \
             -name .mypy_cache -o \
             -name .ruff_cache -o \
             -name htmlcov \
          \) -prune -print0
    )

    # Temporary and generated files.
    while IFS= read -r -d '' item; do
        [ -f "$item" ] || continue

        local relative="${item#"$ROOT"/}"
        local target="$destination/$relative"

        mkdir -p "$(dirname "$target")"

        if mv -- "$item" "$target"; then
            python - "$manifest" "$item" "$target" "file" <<'PY'
import json, sys, datetime
with open(sys.argv[1], "a") as f:
    f.write(json.dumps({
        "time": datetime.datetime.now().astimezone().isoformat(),
        "original": sys.argv[2],
        "trash": sys.argv[3],
        "type": sys.argv[4]
    }) + "\n")
PY
            log "Quarantined file: $relative"
        fi
    done < <(
        find "$ROOT" \
          \( -path "$ROOT/.git" -o -path "$ROOT/.git/*" \
             -o -path "$ROOT/node_modules" -o -path "$ROOT/node_modules/*" \
             -o -path "$ROOT/.venv" -o -path "$ROOT/.venv/*" \
             -o -path "$ROOT/venv" -o -path "$ROOT/venv/*" \) -prune \
          -o -type f \( \
             -name '*.pyc' -o \
             -name '*.pyo' -o \
             -name '*.tmp' -o \
             -name '*.temp' -o \
             -name '*.bak' -o \
             -name '*~' -o \
             -name '.DS_Store' -o \
             -name '.coverage' -o \
             -name 'npm-debug.log*' \
          \) -print0
    )

    log "Trash indexed: $manifest"
}

validate() {
    log "Starting validation"

    if ! git -C "$ROOT" diff --check; then
        log "FAIL: Git whitespace validation"
        return 1
    fi

    if [ -f "$ROOT/pyproject.toml" ] && \
       [ -d "$ROOT/tests" ] && command -v pytest >/dev/null; then
        if ! (cd "$ROOT" && python -m pytest -q); then
            log "FAIL: Python tests"
            return 1
        fi
    fi

    if [ -f "$ROOT/package.json" ]; then
        if node -e \
          "const p=require('./package.json');process.exit(p.scripts?.test?0:1)" \
          --prefix "$ROOT" 2>/dev/null; then
            if ! (cd "$ROOT" && npm test -- --run); then
                log "FAIL: Node tests"
                return 1
            fi
        fi
    fi

    log "Validation completed"
    return 0
}

sync_main() {
    [ "$AUTO_MERGE" = "1" ] || {
        log "Automatic merge disabled; manual PR approval required"
        return 0
    }

    local branch
    branch="$(git -C "$ROOT" branch --show-current)"

    [ "$branch" != "main" ] || {
        log "Already on main; no merge needed"
        return 0
    }

    [ -z "$(git -C "$ROOT" status --porcelain)" ] || {
        log "Merge blocked: working tree is not clean"
        return 1
    }

    git -C "$ROOT" fetch origin main || return 1

    git -C "$ROOT" merge-base --is-ancestor origin/main HEAD || {
        log "Merge blocked: feature branch is not based on current origin/main"
        return 1
    }

    validate || return 1

    git -C "$ROOT" checkout main || return 1
    git -C "$ROOT" pull --ff-only origin main || return 1
    git -C "$ROOT" merge --ff-only "$branch" || return 1
    git -C "$ROOT" push origin main || return 1

    log "Fast-forward merge and push completed"
}

cycle() {
    local stamp
    stamp="$(date '+%Y%m%d-%H%M%S')"

    log "========== GENX ONE-CIRCLE START =========="

    cleanup "$stamp"

    if validate; then
        log "Quality gate PASSED"
        sync_main || log "Synchronization skipped or blocked"
    else
        log "Quality gate FAILED; no merge permitted"
    fi

    git -C "$ROOT" status --short
    log "========== GENX ONE-CIRCLE END ============"
}

trap 'log "Pipeline stopped"; exit 0' INT TERM

log "GENX_FX continuous pipeline starting"
log "Repository: $ROOT"
log "Interval: $INTERVAL seconds"
log "Auto merge: $AUTO_MERGE"

while true; do
    cycle
    sleep "$INTERVAL"
done
