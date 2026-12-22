#!/usr/bin/env python3
"""Run a command and record its CLOCK_MONOTONIC elapsed duration in milliseconds."""
import subprocess
import sys
import time


def main() -> None:
    args = sys.argv[1:]
    use_shell = False
    if args and args[0] == "--sh":
        use_shell = True
        args = args[1:]
    if len(args) < 4:
        print("usage: time_cmd.py [--sh] <stdout_file> <stderr_file> <ms_file> <cmd> [args...]", file=sys.stderr)
        sys.exit(2)
    out_path, err_path, ms_path = args[0], args[1], args[2]
    cmd = ["bash", "-c", args[3]] if use_shell else args[3:]
    if out_path == err_path:
        with open(out_path, "wb") as fo:
            t0 = time.monotonic_ns()
            proc = subprocess.run(cmd, stdout=fo, stderr=subprocess.STDOUT)
            elapsed_ms = (time.monotonic_ns() - t0) // 1_000_000
    else:
        with open(out_path, "wb") as fo, open(err_path, "wb") as fe:
            t0 = time.monotonic_ns()
            proc = subprocess.run(cmd, stdout=fo, stderr=fe)
            elapsed_ms = (time.monotonic_ns() - t0) // 1_000_000
    with open(ms_path, "w", encoding="utf-8") as fm:
        fm.write(str(elapsed_ms))
    sys.exit(proc.returncode)


if __name__ == "__main__":
    main()
