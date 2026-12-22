#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVICE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
EXPECTED_FILE="$SCRIPT_DIR/expected_stdout.txt"

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/rosetta-httpbin.XXXXXX")"
ACTIVE_SRV_PID=""
cleanup() {
    if [ -n "$ACTIVE_SRV_PID" ]; then
        kill "$ACTIVE_SRV_PID" 2>/dev/null || true
        wait "$ACTIVE_SRV_PID" 2>/dev/null || true
    fi
    rm -rf "$WORK_DIR"
}
trap cleanup EXIT

ALL_LANGS=(llmlang go python nodejs csharp java)
PAIRS=()
while [ $# -gt 0 ]; do
    case "$1" in
        --pair)
            PAIRS+=("$2")
            shift 2
            ;;
        *)
            PAIRS+=("$1:$1")
            shift
            ;;
    esac
done
if [ "${#PAIRS[@]}" -eq 0 ]; then
    for l in "${ALL_LANGS[@]}"; do
        PAIRS+=("$l:$l")
    done
fi

TIME_CMD="$SCRIPT_DIR/../../lib/time_cmd.py"

time_exec() {
    local out_f="$1" err_f="$2" ms_f="$3"
    shift 3
    python3 "$TIME_CMD" "$out_f" "$err_f" "$ms_f" "$@"
}

time_exec_sh() {
    local out_f="$1" err_f="$2" ms_f="$3" cmd="$4"
    python3 "$TIME_CMD" --sh "$out_f" "$err_f" "$ms_f" "$cmd"
}

fmt_ms() {
    local ms="$1"
    if [ "$ms" = "-" ]; then
        printf "%s" "-"
    else
        printf "%d ms" "$ms"
    fi
}

pick_ephemeral_port() {
    python3 -c 'import socket; s=socket.socket(socket.AF_INET, socket.SOCK_STREAM); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1]); s.close()'
}

wait_ready() {
    local port="$1"
    local srv_pid="$2"
    local i
    for i in $(seq 1 100); do
        if ! kill -0 "$srv_pid" 2>/dev/null; then
            return 1
        fi
        if python3 -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:${port}/readyz', timeout=0.2)" >/dev/null 2>&1; then
            return 0
        fi
        sleep 0.05
    done
    return 1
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

declare -A BUILT_LANG=()
declare -A BUILD_MS=()
declare -A LANG_SIZE=()
declare -A LANG_NOTE=()

build_lang() {
    local lang="$1"
    if [ -n "${BUILT_LANG[$lang]:-}" ]; then
        return 0
    fi
    local build_log="$WORK_DIR/${lang}.build"
    local t0 t1

    case "$lang" in
        llmlang)
            command -v llm-clang >/dev/null 2>&1 || { echo "llm-clang not found on PATH" >"$build_log"; return 1; }
            if ! time_exec_sh "$build_log" "$build_log" "$WORK_DIR/build.ms" "llm-clang \"$SERVICE_DIR/llmlang/server.llm\" -o \"$WORK_DIR/llmlang_server\" && llm-clang \"$SERVICE_DIR/llmlang/client.llm\" -o \"$WORK_DIR/llmlang_client\""; then
                return 1
            fi
            BUILD_MS[$lang]="$(cat "$WORK_DIR/build.ms")"
            local s_bytes c_bytes
            s_bytes="$(exe_with_non_os_libs_bytes "$WORK_DIR/llmlang_server")"
            c_bytes="$(exe_with_non_os_libs_bytes "$WORK_DIR/llmlang_client")"
            LANG_SIZE[$lang]=$((s_bytes + c_bytes))
            LANG_NOTE[$lang]="server $(fmt_size "$s_bytes") + client $(fmt_size "$c_bytes")"
            ;;
        go)
            command -v go >/dev/null 2>&1 || { echo "go not found on PATH" >"$build_log"; return 1; }
            if ! time_exec_sh "$build_log" "$build_log" "$WORK_DIR/build.ms" "(cd \"$SERVICE_DIR/go\" && go build -o \"$WORK_DIR/go_server\" ./cmd/server && go build -o \"$WORK_DIR/go_client\" ./cmd/client)"; then
                return 1
            fi
            BUILD_MS[$lang]="$(cat "$WORK_DIR/build.ms")"
            local s_bytes c_bytes
            s_bytes="$(exe_with_non_os_libs_bytes "$WORK_DIR/go_server")"
            c_bytes="$(exe_with_non_os_libs_bytes "$WORK_DIR/go_client")"
            LANG_SIZE[$lang]=$((s_bytes + c_bytes))
            LANG_NOTE[$lang]="server $(fmt_size "$s_bytes") + client $(fmt_size "$c_bytes")"
            ;;
        python)
            command -v python3 >/dev/null 2>&1 || { echo "python3 not found on PATH" >"$build_log"; return 1; }
            BUILD_MS[$lang]="-"
            local app_bytes rt_bytes
            app_bytes="$(files_bytes "$SERVICE_DIR/python/server.py" "$SERVICE_DIR/python/client.py")"
            rt_bytes="$(python_runtime_bytes)"
            LANG_SIZE[$lang]=$((app_bytes + rt_bytes))
            LANG_NOTE[$lang]="app $(fmt_size "$app_bytes") + python runtime"
            ;;
        nodejs)
            command -v node >/dev/null 2>&1 || { echo "node not found on PATH" >"$build_log"; return 1; }
            BUILD_MS[$lang]="-"
            local app_bytes rt_bytes
            app_bytes="$(files_bytes "$SERVICE_DIR/nodejs/server.js" "$SERVICE_DIR/nodejs/client.js" "$SERVICE_DIR/nodejs/package.json")"
            rt_bytes="$(node_runtime_bytes)"
            LANG_SIZE[$lang]=$((app_bytes + rt_bytes))
            LANG_NOTE[$lang]="app $(fmt_size "$app_bytes") + node runtime"
            ;;
        csharp)
            command -v dotnet >/dev/null 2>&1 || { echo "dotnet not found on PATH" >"$build_log"; return 1; }
            cp -r "$SERVICE_DIR/csharp" "$WORK_DIR/cs_src"
            if ! time_exec_sh "$build_log" "$build_log" "$WORK_DIR/build.ms" "dotnet build \"$WORK_DIR/cs_src/Server/Server.csproj\" -c Release -o \"$WORK_DIR/cs_server\" --nologo -v quiet && dotnet build \"$WORK_DIR/cs_src/Client/Client.csproj\" -c Release -o \"$WORK_DIR/cs_client\" --nologo -v quiet"; then
                return 1
            fi
            BUILD_MS[$lang]="$(cat "$WORK_DIR/build.ms")"
            local app_bytes rt_bytes
            app_bytes="$(files_bytes "$WORK_DIR/cs_server/Server.dll" "$WORK_DIR/cs_server/Server.runtimeconfig.json" "$WORK_DIR/cs_client/Client.dll" "$WORK_DIR/cs_client/Client.runtimeconfig.json")"
            rt_bytes="$(dotnet_runtime_bytes)"
            LANG_SIZE[$lang]=$((app_bytes + rt_bytes))
            LANG_NOTE[$lang]="app $(fmt_size "$app_bytes") + .NET runtime"
            ;;
        java)
            command -v javac >/dev/null 2>&1 && command -v java >/dev/null 2>&1 || { echo "javac/java not found on PATH" >"$build_log"; return 1; }
            mkdir -p "$WORK_DIR/java_out"
            if ! time_exec "$build_log" "$build_log" "$WORK_DIR/build.ms" javac -d "$WORK_DIR/java_out" "$SERVICE_DIR/java/Server.java" "$SERVICE_DIR/java/Client.java"; then
                return 1
            fi
            BUILD_MS[$lang]="$(cat "$WORK_DIR/build.ms")"
            local app_bytes rt_bytes
            app_bytes="$(dir_bytes "$WORK_DIR/java_out")"
            rt_bytes="$(java_runtime_bytes)"
            LANG_SIZE[$lang]=$((app_bytes + rt_bytes))
            LANG_NOTE[$lang]="classes $(fmt_size "$app_bytes") + JVM runtime"
            ;;
        *)
            echo "unknown language: $lang" >"$build_log"
            return 1
            ;;
    esac

    BUILT_LANG[$lang]=1
    return 0
}

start_server() {
    local lang="$1"
    local port="$2"
    local srv_log="$3"
    case "$lang" in
        llmlang) PORT="$port" "$WORK_DIR/llmlang_server" >"$srv_log" 2>&1 & ;;
        go)      PORT="$port" "$WORK_DIR/go_server" >"$srv_log" 2>&1 & ;;
        python)  PORT="$port" python3 "$SERVICE_DIR/python/server.py" >"$srv_log" 2>&1 & ;;
        nodejs)  PORT="$port" node "$SERVICE_DIR/nodejs/server.js" >"$srv_log" 2>&1 & ;;
        csharp)  PORT="$port" dotnet "$WORK_DIR/cs_server/Server.dll" >"$srv_log" 2>&1 & ;;
        java)    PORT="$port" java -cp "$WORK_DIR/java_out" Server >"$srv_log" 2>&1 & ;;
    esac
    ACTIVE_SRV_PID=$!
}

run_client() {
    local lang="$1" base_url="$2" out_file="$3" err_file="$4" ms_file="$5"
    case "$lang" in
        llmlang) time_exec "$out_file" "$err_file" "$ms_file" env LLM_FETCH_ALLOW_PRIVATE_NET=1 BASE_URL="$base_url" "$WORK_DIR/llmlang_client" ;;
        go)      time_exec "$out_file" "$err_file" "$ms_file" env BASE_URL="$base_url" "$WORK_DIR/go_client" ;;
        python)  time_exec "$out_file" "$err_file" "$ms_file" env BASE_URL="$base_url" python3 "$SERVICE_DIR/python/client.py" ;;
        nodejs)  time_exec "$out_file" "$err_file" "$ms_file" env BASE_URL="$base_url" node "$SERVICE_DIR/nodejs/client.js" ;;
        csharp)  time_exec "$out_file" "$err_file" "$ms_file" env BASE_URL="$base_url" dotnet "$WORK_DIR/cs_client/Client.dll" ;;
        java)    time_exec "$out_file" "$err_file" "$ms_file" env BASE_URL="$base_url" java -cp "$WORK_DIR/java_out" Client ;;
    esac
}

PASS=0
FAIL=0

printf "%-6s %-15s %10s %10s %10s %12s  %s\n" "STATUS" "PAIR" "COMPILE" "RUN" "TOTAL" "SIZE" "NOTES"
printf "%-6s %-15s %10s %10s %10s %12s  %s\n" "------" "---------------" "----------" "----------" "----------" "------------" "-----"

for pair in "${PAIRS[@]}"; do
    srv_lang="${pair%%:*}"
    cli_lang="${pair##*:}"
    label="$srv_lang"
    if [ "$srv_lang" != "$cli_lang" ]; then
        label="$srv_lang:$cli_lang"
    fi

    if ! build_lang "$srv_lang"; then
        printf "%-6s %-15s %10s %10s %10s %12s  %s\n" "FAIL" "$label" "-" "-" "-" "-" "server build failed"
        cat "$WORK_DIR/${srv_lang}.build" >&2
        FAIL=$((FAIL + 1))
        continue
    fi
    if ! build_lang "$cli_lang"; then
        printf "%-6s %-15s %10s %10s %10s %12s  %s\n" "FAIL" "$label" "-" "-" "-" "-" "client build failed"
        cat "$WORK_DIR/${cli_lang}.build" >&2
        FAIL=$((FAIL + 1))
        continue
    fi

    compile_ms="${BUILD_MS[$srv_lang]}"
    if [ "$srv_lang" != "$cli_lang" ]; then
        if [ "$compile_ms" = "-" ]; then
            compile_ms="${BUILD_MS[$cli_lang]}"
        elif [ "${BUILD_MS[$cli_lang]}" != "-" ]; then
            compile_ms=$((compile_ms + BUILD_MS[$cli_lang]))
        fi
    fi

    port="$(pick_ephemeral_port)"
    srv_log="$WORK_DIR/${srv_lang}_${cli_lang}.srv.log"
    out_file="$WORK_DIR/${srv_lang}_${cli_lang}.stdout"
    err_file="$WORK_DIR/${srv_lang}_${cli_lang}.stderr"

    start_server "$srv_lang" "$port" "$srv_log"
    if ! wait_ready "$port" "$ACTIVE_SRV_PID"; then
        kill "$ACTIVE_SRV_PID" 2>/dev/null || true
        wait "$ACTIVE_SRV_PID" 2>/dev/null || true
        ACTIVE_SRV_PID=""
        printf "%-6s %-15s %10s %10s %10s %12s  %s\n" "FAIL" "$label" "$(fmt_ms "$compile_ms")" "-" "-" "$(fmt_size "${LANG_SIZE[$srv_lang]}")" "server failed to become ready on :$port"
        cat "$srv_log" >&2
        FAIL=$((FAIL + 1))
        continue
    fi

    rc=0
    run_client "$cli_lang" "http://127.0.0.1:${port}" "$out_file" "$err_file" "$WORK_DIR/run.ms" || rc=$?
    run_ms="$(cat "$WORK_DIR/run.ms")"

    kill "$ACTIVE_SRV_PID" 2>/dev/null || true
    wait "$ACTIVE_SRV_PID" 2>/dev/null || true
    ACTIVE_SRV_PID=""

    if [ "$compile_ms" = "-" ]; then
        total_ms=$run_ms
    else
        total_ms=$((compile_ms + run_ms))
    fi

    size_bytes="${LANG_SIZE[$srv_lang]}"
    note="${LANG_NOTE[$srv_lang]} (port $port)"
    if [ "$srv_lang" != "$cli_lang" ]; then
        size_bytes=$((LANG_SIZE[$srv_lang] + LANG_SIZE[$cli_lang]))
        note="cross-pair (port $port)"
    fi

    if [ "$rc" -ne 0 ]; then
        printf "%-6s %-15s %10s %10s %10s %12s  %s\n" "FAIL" "$label" "$(fmt_ms "$compile_ms")" "$(fmt_ms "$run_ms")" "$(fmt_ms "$total_ms")" "$(fmt_size "$size_bytes")" "client exited $rc"
        cat "$err_file" >&2
        FAIL=$((FAIL + 1))
        continue
    fi

    if [ -s "$err_file" ]; then
        printf "%-6s %-15s %10s %10s %10s %12s  %s\n" "FAIL" "$label" "$(fmt_ms "$compile_ms")" "$(fmt_ms "$run_ms")" "$(fmt_ms "$total_ms")" "$(fmt_size "$size_bytes")" "non-empty stderr"
        cat "$err_file" >&2
        FAIL=$((FAIL + 1))
        continue
    fi

    if ! cmp -s "$EXPECTED_FILE" "$out_file"; then
        printf "%-6s %-15s %10s %10s %10s %12s  %s\n" "FAIL" "$label" "$(fmt_ms "$compile_ms")" "$(fmt_ms "$run_ms")" "$(fmt_ms "$total_ms")" "$(fmt_size "$size_bytes")" "stdout mismatch"
        diff -u "$EXPECTED_FILE" "$out_file" >&2 || true
        FAIL=$((FAIL + 1))
        continue
    fi

    printf "%-6s %-15s %10s %10s %10s %12s  %s\n" "PASS" "$label" "$(fmt_ms "$compile_ms")" "$(fmt_ms "$run_ms")" "$(fmt_ms "$total_ms")" "$(fmt_size "$size_bytes")" "$note"
    PASS=$((PASS + 1))
done

echo "---"
echo "Passed: $PASS  Failed: $FAIL"
[ "$FAIL" -eq 0 ]
