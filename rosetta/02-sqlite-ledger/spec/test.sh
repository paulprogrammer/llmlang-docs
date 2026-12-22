#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVICE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO_DIR="$(cd "$SERVICE_DIR/../.." && pwd)"
EXPECTED_FILE="$SCRIPT_DIR/expected_stdout.txt"

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/rosetta-sqlite-ledger.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT

ALL_LANGS=(llmlang go python nodejs csharp java)
if [ "$#" -gt 0 ]; then
    LANGS=("$@")
else
    LANGS=("${ALL_LANGS[@]}")
fi

resolve_llm_clang() {
    if [ -n "${LLM_CLANG:-}" ]; then
        printf "%s" "$LLM_CLANG"
        return
    fi
    if command -v llmlang >/dev/null 2>&1 && llmlang --version 2>/dev/null | head -n 1 | grep -qE ' 1\.'; then
        command -v llm-clang
        return
    fi
    if [ -x "$REPO_DIR/../llmlang/llm-clang" ]; then
        printf "%s" "$REPO_DIR/../llmlang/llm-clang"
        return
    fi
    command -v llm-clang 2>/dev/null || true
}

now_ms() {
    local ts
    ts="$(date +%s%3N 2>/dev/null || true)"
    case "$ts" in
        *[!0-9]*|"") python3 -c 'import time; print(time.time_ns() // 1_000_000)' ;;
        *) printf "%s" "$ts" ;;
    esac
}

fmt_ms() {
    local ms="$1"
    if [ "$ms" = "-" ]; then
        printf "%s" "-"
    else
        printf "%d ms" "$ms"
    fi
}

file_bytes() {
    local real
    real="$(readlink -f "$1" 2>/dev/null || printf "%s" "$1")"
    stat -c%s "$real" 2>/dev/null || stat -f%z "$real"
}

dir_bytes() {
    local real
    real="$(readlink -f "$1" 2>/dev/null || printf "%s" "$1")"
    if du -sb "$real" >/dev/null 2>&1; then
        du -sb "$real" | awk '{print $1}'
    else
        python3 -c 'import os,sys; print(sum(os.path.getsize(os.path.join(r,f)) for r,_,fs in os.walk(sys.argv[1]) for f in fs if not os.path.islink(os.path.join(r,f))))' "$real"
    fi
}

files_bytes() {
    local total=0
    local f
    for f in "$@"; do
        total=$((total + $(file_bytes "$f")))
    done
    printf "%d" "$total"
}

# Sum size of an executable plus any non-OS shared libraries it dynamically links.
exe_with_non_os_libs_bytes() {
    local exe="$1"
    local total
    total="$(file_bytes "$exe")"
    if command -v ldd >/dev/null 2>&1; then
        local lib base
        while IFS= read -r lib; do
            [ -n "$lib" ] && [ -f "$lib" ] || continue
            base="$(basename "$lib")"
            case "$base" in
                libc.so*|libm.so*|libdl.so*|librt.so*|libpthread.so*|libgcc_s.so*|libstdc++.so*|ld-linux*.so*|ld-musl*.so*)
                    continue
                    ;;
            esac
            total=$((total + $(file_bytes "$lib")))
        done < <(ldd "$exe" 2>/dev/null | awk '/=> \//{print $3}' | sort -u)
    fi
    printf "%d" "$total"
}

python_runtime_bytes() {
    local py_exe py_stdlib total=0
    py_exe="$(python3 -c 'import sys, os; print(os.path.realpath(sys.executable))')"
    py_stdlib="$(python3 -c 'import sysconfig, os; print(os.path.realpath(sysconfig.get_path("stdlib")))')"
    total="$(exe_with_non_os_libs_bytes "$py_exe")"
    if [ -d "$py_stdlib" ]; then
        total=$((total + $(dir_bytes "$py_stdlib")))
    fi
    printf "%d" "$total"
}

node_runtime_bytes() {
    local node_exe
    node_exe="$(readlink -f "$(command -v node)")"
    exe_with_non_os_libs_bytes "$node_exe"
}

dotnet_runtime_bytes() {
    local dotnet_exe dotnet_root rt_line rt_ver rt_dir total=0
    dotnet_exe="$(readlink -f "$(command -v dotnet)")"
    dotnet_root="$(dirname "$dotnet_exe")"
    total="$(file_bytes "$dotnet_exe")"
    if [ -d "$dotnet_root/host" ]; then
        total=$((total + $(dir_bytes "$dotnet_root/host")))
    fi
    rt_line="$(dotnet --list-runtimes 2>/dev/null | awk '$1 == "Microsoft.NETCore.App" {print $2, $3}' | tail -n 1)"
    if [ -n "$rt_line" ]; then
        rt_ver="${rt_line%% *}"
        rt_dir="${rt_line#* }"
        rt_dir="${rt_dir#[}"
        rt_dir="${rt_dir%]}"
        if [ -d "$rt_dir/$rt_ver" ]; then
            total=$((total + $(dir_bytes "$rt_dir/$rt_ver")))
        fi
    fi
    printf "%d" "$total"
}

java_runtime_bytes() {
    local java_home total=0
    java_home="$(java -XshowSettings:properties -version 2>&1 | awk -F' = ' '/java\.home = /{print $2; exit}')"
    if [ -n "$java_home" ]; then
        if [ -f "$java_home/bin/java" ]; then
            total=$((total + $(file_bytes "$java_home/bin/java")))
        fi
        if [ -d "$java_home/lib" ]; then
            total=$((total + $(dir_bytes "$java_home/lib")))
        fi
    fi
    printf "%d" "$total"
}

fmt_size() {
    local bytes="$1"
    if [ "$bytes" = "-" ]; then
        printf "%s" "-"
    elif [ "$bytes" -ge 1048576 ]; then
        awk -v b="$bytes" 'BEGIN { printf "%.2f MiB", b / 1048576 }'
    elif [ "$bytes" -ge 1024 ]; then
        awk -v b="$bytes" 'BEGIN { printf "%.1f KiB", b / 1024 }'
    else
        printf "%d B" "$bytes"
    fi
}

PASS=0
FAIL=0

printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "STATUS" "LANGUAGE" "COMPILE" "RUN" "TOTAL" "SIZE" "NOTES"
printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "------" "---------" "----------" "----------" "----------" "------------" "-----"

verify_lang() {
    local lang="$1"
    local out_file="$WORK_DIR/${lang}.stdout"
    local err_file="$WORK_DIR/${lang}.stderr"
    local build_log="$WORK_DIR/${lang}.build"
    local db_file="$WORK_DIR/${lang}.db"
    local rc=0
    local compile_ms="-"
    local run_ms="-"
    local total_ms=0
    local size_bytes="-"
    local note=""
    local t0 t1

    case "$lang" in
        llmlang)
            local llm_clang_bin
            llm_clang_bin="$(resolve_llm_clang)"
            if [ -z "$llm_clang_bin" ]; then
                printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "FAIL" "$lang" "-" "-" "-" "-" "llm-clang not found"
                FAIL=$((FAIL + 1))
                return
            fi
            t0="$(now_ms)"
            if ! "$llm_clang_bin" "$SERVICE_DIR/llmlang/main.llm" -o "$WORK_DIR/ledger_llm" >"$build_log" 2>&1; then
                t1="$(now_ms)"
                compile_ms=$((t1 - t0))
                printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "FAIL" "$lang" "$(fmt_ms "$compile_ms")" "-" "$(fmt_ms "$compile_ms")" "-" "build failed"
                cat "$build_log" >&2
                FAIL=$((FAIL + 1))
                return
            fi
            t1="$(now_ms)"
            compile_ms=$((t1 - t0))
            size_bytes="$(exe_with_non_os_libs_bytes "$WORK_DIR/ledger_llm")"
            note="standalone binary"

            t0="$(now_ms)"
            DB_PATH="$db_file" "$WORK_DIR/ledger_llm" >"$out_file" 2>"$err_file" || rc=$?
            t1="$(now_ms)"
            run_ms=$((t1 - t0))
            total_ms=$((compile_ms + run_ms))
            ;;
        go)
            if ! command -v go >/dev/null 2>&1; then
                printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "FAIL" "$lang" "-" "-" "-" "-" "go not found on PATH"
                FAIL=$((FAIL + 1))
                return
            fi
            t0="$(now_ms)"
            if ! (cd "$SERVICE_DIR/go" && go build -o "$WORK_DIR/ledger_go" .) >"$build_log" 2>&1; then
                t1="$(now_ms)"
                compile_ms=$((t1 - t0))
                printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "FAIL" "$lang" "$(fmt_ms "$compile_ms")" "-" "$(fmt_ms "$compile_ms")" "-" "build failed"
                cat "$build_log" >&2
                FAIL=$((FAIL + 1))
                return
            fi
            t1="$(now_ms)"
            compile_ms=$((t1 - t0))
            size_bytes="$(exe_with_non_os_libs_bytes "$WORK_DIR/ledger_go")"
            note="standalone binary"

            t0="$(now_ms)"
            DB_PATH="$db_file" "$WORK_DIR/ledger_go" >"$out_file" 2>"$err_file" || rc=$?
            t1="$(now_ms)"
            run_ms=$((t1 - t0))
            total_ms=$((compile_ms + run_ms))
            ;;
        python)
            if ! command -v python3 >/dev/null 2>&1; then
                printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "FAIL" "$lang" "-" "-" "-" "-" "python3 not found on PATH"
                FAIL=$((FAIL + 1))
                return
            fi
            local app_bytes rt_bytes
            app_bytes="$(files_bytes "$SERVICE_DIR/python/main.py")"
            rt_bytes="$(python_runtime_bytes)"
            size_bytes=$((app_bytes + rt_bytes))
            note="app $(fmt_size "$app_bytes") + python runtime"

            t0="$(now_ms)"
            DB_PATH="$db_file" python3 "$SERVICE_DIR/python/main.py" >"$out_file" 2>"$err_file" || rc=$?
            t1="$(now_ms)"
            run_ms=$((t1 - t0))
            total_ms=$run_ms
            ;;
        nodejs)
            if ! command -v node >/dev/null 2>&1; then
                printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "FAIL" "$lang" "-" "-" "-" "-" "node not found on PATH"
                FAIL=$((FAIL + 1))
                return
            fi
            local app_bytes rt_bytes
            app_bytes="$(files_bytes "$SERVICE_DIR/nodejs/index.js" "$SERVICE_DIR/nodejs/package.json")"
            rt_bytes="$(node_runtime_bytes)"
            size_bytes=$((app_bytes + rt_bytes))
            note="app $(fmt_size "$app_bytes") + node runtime"

            t0="$(now_ms)"
            DB_PATH="$db_file" node --no-warnings "$SERVICE_DIR/nodejs/index.js" >"$out_file" 2>"$err_file" || rc=$?
            t1="$(now_ms)"
            run_ms=$((t1 - t0))
            total_ms=$run_ms
            ;;
        csharp)
            if ! command -v dotnet >/dev/null 2>&1; then
                printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "FAIL" "$lang" "-" "-" "-" "-" "dotnet not found on PATH"
                FAIL=$((FAIL + 1))
                return
            fi
            t0="$(now_ms)"
            if ! dotnet build "$SERVICE_DIR/csharp/SqliteLedger.csproj" \
                -c Release \
                -o "$WORK_DIR/csharp_out" \
                -p:BaseIntermediateOutputPath="$WORK_DIR/csharp_obj/" \
                --nologo -v quiet >"$build_log" 2>&1; then
                t1="$(now_ms)"
                compile_ms=$((t1 - t0))
                printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "FAIL" "$lang" "$(fmt_ms "$compile_ms")" "-" "$(fmt_ms "$compile_ms")" "-" "build failed"
                cat "$build_log" >&2
                FAIL=$((FAIL + 1))
                return
            fi
            t1="$(now_ms)"
            compile_ms=$((t1 - t0))
            local app_bytes rt_bytes
            app_bytes="$(dir_bytes "$WORK_DIR/csharp_out")"
            rt_bytes="$(dotnet_runtime_bytes)"
            size_bytes=$((app_bytes + rt_bytes))
            note="app+deps $(fmt_size "$app_bytes") + .NET runtime"

            t0="$(now_ms)"
            DB_PATH="$db_file" dotnet "$WORK_DIR/csharp_out/SqliteLedger.dll" >"$out_file" 2>"$err_file" || rc=$?
            t1="$(now_ms)"
            run_ms=$((t1 - t0))
            total_ms=$((compile_ms + run_ms))
            ;;
        java)
            if ! command -v mvn >/dev/null 2>&1 || ! command -v java >/dev/null 2>&1; then
                printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "FAIL" "$lang" "-" "-" "-" "-" "mvn/java not found on PATH"
                FAIL=$((FAIL + 1))
                return
            fi
            t0="$(now_ms)"
            if ! mvn -q -f "$SERVICE_DIR/java/pom.xml" \
                -Dbuild.dir="$WORK_DIR/java_target" \
                package >"$build_log" 2>&1; then
                t1="$(now_ms)"
                compile_ms=$((t1 - t0))
                printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "FAIL" "$lang" "$(fmt_ms "$compile_ms")" "-" "$(fmt_ms "$compile_ms")" "-" "build failed"
                cat "$build_log" >&2
                FAIL=$((FAIL + 1))
                return
            fi
            t1="$(now_ms)"
            compile_ms=$((t1 - t0))
            local app_bytes rt_bytes
            app_bytes="$(file_bytes "$WORK_DIR/java_target/sqlite-ledger.jar")"
            rt_bytes="$(java_runtime_bytes)"
            size_bytes=$((app_bytes + rt_bytes))
            note="fat jar $(fmt_size "$app_bytes") + JVM runtime"

            t0="$(now_ms)"
            DB_PATH="$db_file" java --enable-native-access=ALL-UNNAMED -jar "$WORK_DIR/java_target/sqlite-ledger.jar" >"$out_file" 2>"$err_file" || rc=$?
            t1="$(now_ms)"
            run_ms=$((t1 - t0))
            total_ms=$((compile_ms + run_ms))
            ;;
        *)
            printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "FAIL" "$lang" "-" "-" "-" "-" "unknown language"
            FAIL=$((FAIL + 1))
            return
            ;;
    esac

    if [ "$rc" -ne 0 ]; then
        printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "FAIL" "$lang" "$(fmt_ms "$compile_ms")" "$(fmt_ms "$run_ms")" "$(fmt_ms "$total_ms")" "$(fmt_size "$size_bytes")" "exit code $rc, expected 0"
        cat "$err_file" >&2
        FAIL=$((FAIL + 1))
        return
    fi

    if [ -s "$err_file" ]; then
        printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "FAIL" "$lang" "$(fmt_ms "$compile_ms")" "$(fmt_ms "$run_ms")" "$(fmt_ms "$total_ms")" "$(fmt_size "$size_bytes")" "non-empty stderr"
        cat "$err_file" >&2
        FAIL=$((FAIL + 1))
        return
    fi

    if ! cmp -s "$EXPECTED_FILE" "$out_file"; then
        printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "FAIL" "$lang" "$(fmt_ms "$compile_ms")" "$(fmt_ms "$run_ms")" "$(fmt_ms "$total_ms")" "$(fmt_size "$size_bytes")" "stdout mismatch"
        diff -u "$EXPECTED_FILE" "$out_file" >&2 || true
        FAIL=$((FAIL + 1))
        return
    fi

    printf "%-6s %-9s %10s %10s %10s %12s  %s\n" "PASS" "$lang" "$(fmt_ms "$compile_ms")" "$(fmt_ms "$run_ms")" "$(fmt_ms "$total_ms")" "$(fmt_size "$size_bytes")" "$note"
    PASS=$((PASS + 1))
}

for lang in "${LANGS[@]}"; do
    verify_lang "$lang"
done

echo "---"
echo "Passed: $PASS  Failed: $FAIL"
[ "$FAIL" -eq 0 ]
