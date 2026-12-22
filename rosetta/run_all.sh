#!/usr/bin/env bash
set -euo pipefail

ROSETTA_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$ROSETTA_DIR/.." && pwd)"

LINKS_ONLY=0
SKIP_EXAMPLES=0
SKIP_LINKS=0
LANG_ARGS=()

while [ $# -gt 0 ]; do
    case "$1" in
        --links-only) LINKS_ONLY=1; shift ;;
        --skip-examples) SKIP_EXAMPLES=1; shift ;;
        --skip-links) SKIP_LINKS=1; shift ;;
        -h|--help)
            echo "Usage: $0 [--links-only] [--skip-examples] [--skip-links] [lang ...]"
            exit 0
            ;;
        *) LANG_ARGS+=("$1"); shift ;;
    esac
done

FAIL=0

if [ "$SKIP_LINKS" -eq 0 ]; then
    echo "=== Checking relative Markdown links ==="
    if python3 - "$REPO_DIR" <<'PY'
import os, re, sys
root = sys.argv[1]
link_re = re.compile(r"\[[^\]]*\]\(([^)]+)\)")
broken = []
for dirpath, dirnames, filenames in os.walk(root):
    dirnames[:] = [d for d in dirnames if d not in (".git", "node_modules", "target", "bin", "obj")]
    for fn in sorted(filenames):
        if not fn.endswith(".md"):
            continue
        fp = os.path.join(dirpath, fn)
        with open(fp, "r", encoding="utf-8") as f:
            for lineno, line in enumerate(f, 1):
                for m in link_re.finditer(line):
                    target = m.group(1).strip()
                    if target.startswith(("http://", "https://", "mailto:", "#")):
                        continue
                    path_part = target.split("#", 1)[0]
                    if not path_part:
                        continue
                    resolved = os.path.normpath(os.path.join(dirpath, path_part))
                    if not os.path.exists(resolved):
                        broken.append((os.path.relpath(fp, root), lineno, target))
if broken:
    for f, l, t in broken:
        print(f"BROKEN LINK: {f}:{l} -> {t}", file=sys.stderr)
    sys.exit(1)
print("PASS  all relative Markdown links resolved.")
PY
    then
        :
    else
        FAIL=$((FAIL + 1))
    fi
fi

if [ "$LINKS_ONLY" -eq 1 ]; then
    [ "$FAIL" -eq 0 ]
    exit $?
fi

if [ "$SKIP_EXAMPLES" -eq 0 ]; then
    echo ""
    echo "=== Compiling standalone examples/*.llm ==="
    if ! command -v llm-clang >/dev/null 2>&1; then
        echo "FAIL  examples (llm-clang not found on PATH)"
        FAIL=$((FAIL + 1))
    else
        EX_TMP="$(mktemp -d "${TMPDIR:-/tmp}/llmlang-examples.XXXXXX")"
        trap 'rm -rf "$EX_TMP"' EXIT
        ex_pass=0
        ex_fail=0
        for llm in "$REPO_DIR"/examples/*.llm; do
            name="$(basename "$llm")"
            if grep -qE '^(:|M .*:)[[:space:]]*main:' "$llm"; then
                if llm-clang "$llm" -o "$EX_TMP/${name%.llm}" >/dev/null 2>"$EX_TMP/${name}.err"; then
                    ex_pass=$((ex_pass + 1))
                else
                    echo "FAIL  examples/$name"
                    cat "$EX_TMP/${name}.err" >&2
                    ex_fail=$((ex_fail + 1))
                fi
            else
                if llm-clang -c "$llm" -o "$EX_TMP/${name%.llm}.o" >/dev/null 2>"$EX_TMP/${name}.err"; then
                    ex_pass=$((ex_pass + 1))
                else
                    echo "FAIL  examples/$name (compile -c)"
                    cat "$EX_TMP/${name}.err" >&2
                    ex_fail=$((ex_fail + 1))
                fi
            fi
        done
        echo "Examples compiled: $ex_pass passed, $ex_fail failed"
        if [ "$ex_fail" -ne 0 ]; then
            FAIL=$((FAIL + 1))
        fi
    fi
fi

for suite in "$ROSETTA_DIR"/[0-9][0-9]-*; do
    [ -x "$suite/spec/test.sh" ] || continue
    echo ""
    echo "=== Rosetta: $(basename "$suite") ==="
    if [ "${#LANG_ARGS[@]}" -gt 0 ]; then
        if ! "$suite/spec/test.sh" "${LANG_ARGS[@]}"; then
            FAIL=$((FAIL + 1))
        fi
    else
        if ! "$suite/spec/test.sh"; then
            FAIL=$((FAIL + 1))
        fi
    fi
done

echo ""
echo "========================================"
if [ "$FAIL" -eq 0 ]; then
    echo "ALL CHECKS PASSED"
    exit 0
else
    echo "FAILED SUITES: $FAIL"
    exit 1
fi
