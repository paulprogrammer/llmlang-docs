#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVICE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
EXPECTED_FILE="$SCRIPT_DIR/expected_stdout.txt"

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/rosetta-parallel-shards.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT

ALL_LANGS=(llmlang go python nodejs csharp java)
if [ "$#" -gt 0 ]; then
    LANGS=("$@")
else
    LANGS=("${ALL_LANGS[@]}")
fi

now_ms() {
    local ts
    ts="$(date +%s%3N 2>/dev/null || true)"
    case "$ts" in
        *[!0-9]*|"") python3 -c 'import time; print(time.time_ns() // 1_000_000)' ;;
        *) printf "%s" "$ts" ;;
    esac
}

fmt_ms() {
    if [ "$1" = "-" ]; then printf "%s" "-"; else printf "%d ms" "$1"; fi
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
    local total=0 f
    for f in "$@"; do total=$((total + $(file_bytes "$f"))); done
    printf "%d" "$total"
}

exe_with_non_os_libs_bytes() {
    local exe="$1" total
    total="$(file_bytes "$exe")"
    if command -v ldd >/dev/null 2>&1; then
        local lib base
        while IFS= read -r lib; do
            [ -n "$lib" ] && [ -f "$lib" ] || continue
            base="$(basename "$lib")"
            case "$base" in
                libc.so*|libm.so*|libdl.so*|librt.so*|libpthread.so*|libgcc_s.so*|libstdc++.so*|ld-linux*.so*|ld-musl*.so*)
                    continue ;;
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
    [ -d "$py_stdlib" ] && total=$((total + $(dir_bytes "$py_stdlib")))
    printf "%d" "$total"
}

node_runtime_bytes() {
    exe_with_non_os_libs_bytes "$(readlink -f "$(command -v node)")"
}

dotnet_runtime_bytes() {
    local dotnet_exe dotnet_root rt_line rt_ver rt_dir total=0
    dotnet_exe="$(readlink -f "$(command -v dotnet)")"
    dotnet_root="$(dirname "$dotnet_exe")"
    total="$(file_bytes "$dotnet_exe")"
    [ -d "$dotnet_root/host" ] && total=$((total + $(dir_bytes "$dotnet_root/host")))
    rt_line="$(dotnet --list-runtimes 2>/dev/null | awk '$1 == "Microsoft.NETCore.App" {print $2, $3}' | tail -n 1)"
    if [ -n "$rt_line" ]; then
        rt_ver="${rt_line%% *}"
        rt_dir="${rt_line#* }"; rt_dir="${rt_dir#[}"; rt_dir="${rt_dir%]}"
        [ -d "$rt_dir/$rt_ver" ] && total=$((total + $(dir_bytes "$rt_dir/$rt_ver")))
    fi
    printf "%d" "$total"
}

java_runtime_bytes() {
    local java_home total=0
    java_home="$(java -XshowSettings:properties -version 2>&1 | awk -F' = ' '/java\.home = /{print $2; exit}')"
    if [ -n "$java_home" ]; then
        [ -f "$java_home/bin/java" ] && total=$((total + $(file_bytes "$java_home/bin/java")))
        [ -d "$java_home/lib" ] && total=$((total + $(dir_bytes "$java_home/lib")))
    fi
    printf "%d" "$total"
}

fmt_size() {
    local bytes="$1"
    if [ "$bytes" = "-" ]; then printf "%s" "-"
    elif [ "$bytes" -ge 1048576 ]; then awk -v b="$bytes" 'BEGIN { printf "%.2f MiB", b / 1048576 }'
    elif [ "$bytes" -ge 1024 ]; then awk -v b="$bytes" 'BEGIN { printf "%.1f KiB", b / 1024 }'
    else printf "%d B" "$bytes"; fi
}

PASS=0
FAIL=0

printf "%-6s %-9s %5s %10s %10s %10s %12s  %s\n" "STATUS" "LANGUAGE" "LOC" "COMPILE" "RUN" "TOTAL" "SIZE" "NOTES"
printf "%-6s %-9s %5s %10s %10s %10s %12s  %s\n" "------" "---------" "-----" "----------" "----------" "----------" "------------" "-----"

verify_lang() {
    local lang="$1"
    local out_file="$WORK_DIR/${lang}.stdout"
    local err_file="$WORK_DIR/${lang}.stderr"
    local build_log="$WORK_DIR/${lang}.build"
    local rc=0 loc=0 compile_ms="-" run_ms="-" total_ms=0 size_bytes="-" note="" t0 t1

    case "$lang" in
        llmlang)
            loc="$(wc -l < "$SERVICE_DIR/llmlang/main.llm")"
            t0="$(now_ms)"
            if ! llm-clang "$SERVICE_DIR/llmlang/main.llm" -o "$WORK_DIR/par_llm" >"$build_log" 2>&1; then
                cat "$build_log" >&2; FAIL=$((FAIL + 1)); return
            fi
            t1="$(now_ms)"; compile_ms=$((t1 - t0))
            size_bytes="$(exe_with_non_os_libs_bytes "$WORK_DIR/par_llm")"
            note="lock-free structured concurrency (fan 8 8)"
            t0="$(now_ms)"; "$WORK_DIR/par_llm" >"$out_file" 2>"$err_file" || rc=$?; t1="$(now_ms)"
            run_ms=$((t1 - t0)); total_ms=$((compile_ms + run_ms))
            ;;
        go)
            loc="$(wc -l < "$SERVICE_DIR/go/main.go")"
            t0="$(now_ms)"
            if ! (cd "$SERVICE_DIR/go" && go build -o "$WORK_DIR/par_go" .) >"$build_log" 2>&1; then
                cat "$build_log" >&2; FAIL=$((FAIL + 1)); return
            fi
            t1="$(now_ms)"; compile_ms=$((t1 - t0))
            size_bytes="$(exe_with_non_os_libs_bytes "$WORK_DIR/par_go")"
            note="8 goroutines + sync.Mutex"
            t0="$(now_ms)"; "$WORK_DIR/par_go" >"$out_file" 2>"$err_file" || rc=$?; t1="$(now_ms)"
            run_ms=$((t1 - t0)); total_ms=$((compile_ms + run_ms))
            ;;
        python)
            loc="$(wc -l < "$SERVICE_DIR/python/main.py")"
            local app_bytes rt_bytes
            app_bytes="$(files_bytes "$SERVICE_DIR/python/main.py")"
            rt_bytes="$(python_runtime_bytes)"
            size_bytes=$((app_bytes + rt_bytes))
            note="ThreadPoolExecutor + threading.Lock (GIL)"
            t0="$(now_ms)"; python3 "$SERVICE_DIR/python/main.py" >"$out_file" 2>"$err_file" || rc=$?; t1="$(now_ms)"
            run_ms=$((t1 - t0)); total_ms=$run_ms
            ;;
        nodejs)
            loc="$(wc -l < "$SERVICE_DIR/nodejs/index.js")"
            local app_bytes rt_bytes
            app_bytes="$(files_bytes "$SERVICE_DIR/nodejs/index.js" "$SERVICE_DIR/nodejs/package.json")"
            rt_bytes="$(node_runtime_bytes)"
            size_bytes=$((app_bytes + rt_bytes))
            note="8 worker_threads + SharedArrayBuffer/Atomics"
            t0="$(now_ms)"; node "$SERVICE_DIR/nodejs/index.js" >"$out_file" 2>"$err_file" || rc=$?; t1="$(now_ms)"
            run_ms=$((t1 - t0)); total_ms=$run_ms
            ;;
        csharp)
            loc="$(wc -l < "$SERVICE_DIR/csharp/Program.cs")"
            t0="$(now_ms)"
            cp -r "$SERVICE_DIR/csharp" "$WORK_DIR/cs_src"
            if ! dotnet build "$WORK_DIR/cs_src/ParallelShards.csproj" -c Release -o "$WORK_DIR/cs_out"  --nologo -v quiet >"$build_log" 2>&1; then
                cat "$build_log" >&2; FAIL=$((FAIL + 1)); return
            fi
            t1="$(now_ms)"; compile_ms=$((t1 - t0))
            local app_bytes rt_bytes
            app_bytes="$(files_bytes "$WORK_DIR/cs_out/ParallelShards.dll" "$WORK_DIR/cs_out/ParallelShards.runtimeconfig.json")"
            rt_bytes="$(dotnet_runtime_bytes)"
            size_bytes=$((app_bytes + rt_bytes))
            note="8 Task.Run workers + lock mutex"
            t0="$(now_ms)"; dotnet "$WORK_DIR/cs_out/ParallelShards.dll" >"$out_file" 2>"$err_file" || rc=$?; t1="$(now_ms)"
            run_ms=$((t1 - t0)); total_ms=$((compile_ms + run_ms))
            ;;
        java)
            loc="$(wc -l < "$SERVICE_DIR/java/Main.java")"
            mkdir -p "$WORK_DIR/java_out"
            t0="$(now_ms)"
            if ! javac -d "$WORK_DIR/java_out" "$SERVICE_DIR/java/Main.java" >"$build_log" 2>&1; then
                cat "$build_log" >&2; FAIL=$((FAIL + 1)); return
            fi
            t1="$(now_ms)"; compile_ms=$((t1 - t0))
            local app_bytes rt_bytes
            app_bytes="$(file_bytes "$WORK_DIR/java_out/Main.class")"
            rt_bytes="$(java_runtime_bytes)"
            size_bytes=$((app_bytes + rt_bytes))
            note="8-thread ExecutorService + ReentrantLock"
            t0="$(now_ms)"; java -cp "$WORK_DIR/java_out" Main >"$out_file" 2>"$err_file" || rc=$?; t1="$(now_ms)"
            run_ms=$((t1 - t0)); total_ms=$((compile_ms + run_ms))
            ;;
        *)
            printf "%-6s %-9s %5s %10s %10s %10s %12s  %s\n" "FAIL" "$lang" "-" "-" "-" "-" "-" "unknown language"
            FAIL=$((FAIL + 1)); return
            ;;
    esac

    if [ "$rc" -ne 0 ] || [ -s "$err_file" ] || ! cmp -s "$EXPECTED_FILE" "$out_file"; then
        printf "%-6s %-9s %5s %10s %10s %10s %12s  %s\n" "FAIL" "$lang" "$loc" "$(fmt_ms "$compile_ms")" "$(fmt_ms "$run_ms")" "$(fmt_ms "$total_ms")" "$(fmt_size "$size_bytes")" "output/exit mismatch"
        diff -u "$EXPECTED_FILE" "$out_file" >&2 || true
        cat "$err_file" >&2
        FAIL=$((FAIL + 1))
        return
    fi

    printf "%-6s %-9s %5s %10s %10s %10s %12s  %s\n" "PASS" "$lang" "$loc" "$(fmt_ms "$compile_ms")" "$(fmt_ms "$run_ms")" "$(fmt_ms "$total_ms")" "$(fmt_size "$size_bytes")" "$note"
    PASS=$((PASS + 1))
}

for lang in "${LANGS[@]}"; do
    verify_lang "$lang"
done

echo "---"
echo "Passed: $PASS  Failed: $FAIL"
[ "$FAIL" -eq 0 ]
