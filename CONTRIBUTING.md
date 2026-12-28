# Contributing to llmlang-docs

This repository houses the public documentation, standalone examples, and multi-language Rosetta dataset for `llmlang`.

## CC0 1.0 Universal Public Domain Dedication

By submitting a pull request or contribution to this repository, you confirm that you have the legal right to contribute the work and that you permanently dedicate your contribution to the public domain under [CC0 1.0 Universal](./LICENSE), waiving all copyright and related or neighboring rights worldwide.

## Guidelines

- **Keep links relative inside this repository**: Never commit absolute local paths or `file://` URLs. Links to compiler/runtime source files outside this repository must use full `https://github.com/paulprogrammer/llmlang/blob/main/...` URLs.
- **Regenerate the plain-text specs**: `LLM_SPEC.txt` and `docs/spec/*.txt` are generated from the matching `.md` files by [gen-plain-spec.py](https://github.com/paulprogrammer/llmlang/blob/main/scripts/gen-plain-spec.py) in the compiler repository. Edit the `.md` file, then regenerate.
- **Keep Rosetta services equivalent and self-contained**: Every service under `rosetta/` must implement all six target languages (`llmlang`, `go`, `python`, `nodejs`, `csharp`, `java`), share a behavioral contract under `spec/`, and pass `./spec/test.sh` without leaving build artifacts in the working tree.
- **Verify before opening a PR**: Run `./rosetta/run_all.sh` and confirm all Rosetta suites, standalone examples, and markdown link checks pass.
