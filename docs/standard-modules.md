# Standard Modules Guide

The [core specification](../LLM_SPEC.md) lists every built-in module signature, but a signature does not say what a call returns when it fails, whether it sets the last error, or which argument mistakes it silently accepts. This guide covers those details for the modules that 2.0.4 through 2.1.0 added or extended: `args`, `io`, `dict`, `json`, `str`, and `bytes`. Behavior described here was checked against the `v2.1.0` release.

These modules are part of the core runtime. They need no `component.toml` and no `-I` path. Import several symbols on one line (`I io stdout mkdir_all exists`) and call them by bare name.

## 1. Failure Conventions

Most functions report failure through a sentinel return value plus the per-task last error (`I err code`, `I err msg`). The next successful runtime call clears the error, so bind `code` or `msg` to a local before calling anything else.

| Functions | Failure value | Sets `I err` |
| :--- | :--- | :--- |
| `io dir_open` | `0` (null handle) | yes |
| `io dir_next` | `0`, the same value as end of directory | yes; the code is `0` at a normal end |
| `io mkdir`, `mkdir_all`, `rmdir`, `remove`, `rename`, `chdir` | `0` | yes |
| `io file_size` | `-1` | yes |
| `io file_mtime` | `0` | yes |
| `io exists`, `is_dir`, `is_file`, `is_symlink` | `0` | no; a permission failure looks the same as a missing path |
| `args get`, `pos` | `""` | yes (`400`, index out of range) |
| `args has`, `opt_count`, `get_opt`, `get_opt_or` with an undeclared name | `0`, `""`, or the fallback | no |
| `dict get_*` | `0`, `0.0`, `""`, or null `bytes` | yes: `404` missing key, `400` wrong value type |
| `dict get_*_or` | the fallback | only for a wrong value type (`400`) |
| `json get_*`, `as_*` | `0`, `0.0`, `""`, or a null handle | yes: `404` missing key, `400` wrong type or index |
| `str repeat`, `pad_left`, `pad_right` | `""` | yes: `413` above 16 MiB of output |
| `str rfind` | `-1` | only for an invalid argument; not found is a normal result |
| `bytes from_b64`, `from_b64url`, `from_hex`, `read_file` | null `bytes` | **no**; test with `= b 0` |

Filesystem errors map `errno` to HTTP-style codes: `404` not found, `403` permission denied, `409` already exists or directory not empty, `400` invalid path or wrong file type, and `500` for anything else.

## 2. Command-Line Arguments (`I args`)

A zero-parameter `main` captures `argc` and `argv` at startup. `count`, `get idx`, and `program` read them directly, and `get 0` is the program name.

For options, build a parser, declare each option with `add_opt p short long has_arg` (`0` flag, `1` required argument, `2` optional argument), and call `parse`:

```llm
I io stderr
I args parser add_opt parse has get_opt_or pos_count
I err msg

: main:int
    L p parser ""
    . add_opt p "v" "verbose" 0
    . add_opt p "p" "port" 1
    . ?! = parse p 0
        . ) stderr sc msg "\n" R 2
    L port get_opt_or p "port" "8080"
    L verbose has p "v"
    pos_count p
```

[examples/cli_args.llm](../examples/cli_args.llm) is a complete program with a usage message and exit codes.

**Accepted forms:** `-v`, clustered `-vx`, `-p 80`, `-p80`, `--port 80`, and `--port=80`. Options and positional arguments may be mixed in any order. `--` ends option parsing, and a lone `-` is positional. An optional argument (`2`) must be attached (`-o3`, `--opt=3`); it never consumes the next word.

**Details that cause bugs:**
- **Check the result of `parse`.** It stops at the first unknown option or missing argument and returns `0`, so arguments after that point are not recorded.
- **Look options up without dashes.** `get_opt p "port"` and `get_opt p "p"` return the same value. `get_opt p "--port"` names an undeclared option, which returns the default without an error. A misspelled name behaves the same way.
- **The `parser` spec string holds short options only** (`"vo:"`). Declare long options with `add_opt`, and do not repeat a letter that is already in the spec string: the duplicate `add_opt` fails with `400`.
- **Repeated options keep the last value.** Use `opt_count` for flags such as `-vvv`.

For full control, call `next` in a loop. It returns the option's declared name without dashes, preferring the short name when both exist, plus three special values: `""` when finished, `"?"` for an unknown option, and `":"` for a missing argument. `value` returns the current option's argument. `opt` returns the option as the user typed it, with dashes, so `-v` and `--verbose` differ there. Match on `next` and keep `opt` for error messages.

`parser_from spec args_nl` parses a newline-separated string in place of `argv`, which makes option handling testable from an `M "test"` function.

## 3. Directories and Filesystem Entries (`I io`)

`dir_open path` returns a streaming cursor. Each `dir_next` advances it and returns `1`, or returns `0` at the end. The `entry_*` functions describe the current entry. `.` and `..` are skipped, order is whatever the filesystem returns, and the cursor closes when its handle is dropped (or earlier with `dir_close`).

```llm
I io stderr dir_open dir_next entry_is_file entry_size
I err code msg

: total_bytes:int d:handle acc:int
    . ?! = dir_next d 0
        R ? = code 0 acc -1
    total_bytes d + acc ? entry_is_file d entry_size d 0

: main:int
    L d dir_open "."
    L why msg
    . ?! = d 0
        . ) stderr sc why "\n" R 1
    ? lt total_bytes d 0 0 1 0
```

- **`dir_open` does not panic on a missing directory.** Without the null check, `dir_next` returns `0` at once and the directory appears empty.
- **`dir_next` returning `0` can mean a read error.** Check `code` when a partial listing would be a problem.
- **Symlinks differ between the two families.** `entry_type`, `entry_is_*`, `entry_size`, and `entry_mtime` describe the link itself. `is_dir`, `is_file`, `file_size`, and `file_mtime` follow the link. `exists` reports a dangling symlink as present.
- **`mkdir_all` succeeds if the directory already exists; `mkdir` fails with `409`.** Both create with mode `0755`, reduced by the process umask.
- **`remove` deletes files and symlinks, and `rmdir` deletes empty directories.** There is no recursive delete.
- **`rename` replaces an existing destination file** and cannot cross filesystems.
- **`chdir` changes the whole process**, including other tasks. Avoid it in servers.
- **Modification times are TAI64 labels**, the same scale as `tn`, so `tn- tn file_mtime path` is an age in seconds.

[examples/dir_listing.llm](../examples/dir_listing.llm) prints a full listing.

## 4. Keyed Maps (`I dict`)

`dict` maps `str` keys to `int`, `money`, `f64`, `str`, or `bytes` values, with average O(1) lookup and insertion. Reach for it to count, group, or index by key. A shape remains the better fit when every row has the same columns or the data goes to `jp`, `map`, or `db insert`.

```llm
I dict new set_int get_int_or

: bump:int d:handle key:str
    @3 set_int d key + 1 get_int_or d key 0

: main:int
    L d new
    . bump d "a"
    . bump d "a"
    get_int_or d "a" 0
```

- **Order is insertion order.** `key_at d i` for `i` in `0..len d` visits every key. Overwriting a value keeps its position; removing a key and adding it again moves it to the end.
- **Do not remove keys while iterating forward.** Later keys shift down by one index, so one is skipped. Iterate from the end, or collect the keys first.
- **Values have a type.** Reading a `str` entry with `get_int` returns `0` with error `400`. The `_or` variants also return their fallback in that case, so check `code` when the types are uncertain.
- **`int` and `money` share storage and are not distinguished.** `set_int d "k" 1` followed by `get_money d "k"` returns `💰0.0001`. Use one accessor pair per key.
- **There is no `get_bytes_or`.** Use `has`, or compare the result with `0`.
- **Handles are shared references and each call is locked**, so tasks in `par` and `fan` can write to one captured dict. A read followed by a write is two calls: `bump` above loses updates when tasks race on the same key.

[examples/dict_word_count.llm](../examples/dict_word_count.llm) is a complete counting program.

## 5. JSON Inspection (`I json`)

Prefer `ju json "Shape"` when the payload has a known structure, since it validates every field in one step. It accepts columnar JSON, a single object, or an array of objects. Use `I json` handles for optional, nested, or dynamic data.

| Task | Functions |
| :--- | :--- |
| Read a field of an object | `get_int`, `get_float`, `get_bool`, `get_money`, `get_str`, `get_obj`, `get_arr` |
| Get any field as a node | `get`, then `type_of`, `is_null`, or `as_*` |
| Read an array element | `arr_get h i`, then `as_int`, `as_str`, and so on |
| Test for a key | `has` |
| List the keys | `keys` (a JSON array handle), or `obj_len` with `obj_key` |

```llm
I io stdout
I json parse keys arr_len arr_get as_str

: print_keys:int ks:handle i:int
    . ?! ge i arr_len ks R 0
    . ) stdout sc as_str arr_get ks i "\n"
    print_keys ks + i 1

: main:int
    @2 print_keys keys parse "{\"b\":1,\"a\":2}" 0
```

- **Object keys come back in sorted order**, which may differ from the document. The program above prints `a`, then `b`.
- **A missing key is `404`; a key holding JSON `null` is present.** `has` returns `1` for it, `get` returns a node for which `is_null` is `1`, and `get_int` or `get_str` fails with `400`.
- **`get_int` and `as_int` truncate fractions** (`1.5` reads as `1`) without an error.
- **`get_money` and `as_money` accept a number or a decimal string with at most four decimal places.** `12.34567` fails with `400`; it is not rounded.

## 6. String and Bytes Helpers (`I str`, `I bytes`)

| Function | Behavior |
| :--- | :--- |
| `cmp a b` | `-1`, `0`, or `1` by unsigned byte order. For UTF-8 text this is code point order, not locale collation. `lt` and `gt` reject strings, so use `lt cmp a b 0`. |
| `trim`, `trim_left`, `trim_right` | Remove Unicode whitespace, including newlines. |
| `pad_left s w`, `pad_right s w` | Pad with spaces to `w` Unicode scalar values. Longer strings are returned whole. `pad_left` right-aligns. |
| `repeat s n` | `n <= 0` returns `""` without an error. |
| `str rfind`, `bytes rfind` | Byte offset of the last match, or `-1`. |
| `bytes at b i` | Bounds-checked load, compiled inline when `b` is statically typed `bytes`. |
| `bytes from_b64`, `from_b64url` | Padding is optional. If present it must be correct: `YQ` and `YQ==` decode, while `YQ=` and `YQ===` return null. |
| `bytes read_file path max` | Returns null when the file is missing, unreadable, not a regular file, or larger than `max` bytes (`0` means 64 MiB). Files in `/proc` that report size zero are read in full. |

## 7. Alternatives

For structured data these modules overlap, and the choice is usually clear from the shape of the problem:

| Need | Use | Trade-off |
| :--- | :--- | :--- |
| Rows with fixed columns | `# Shape` with `N` and `A` | Fastest to scan and typed at compile time; lookup by key is a linear search |
| Lookup by string key | `I dict` | Constant-time lookup; value types are checked at runtime |
| Joining two sets of rows | `jn` | One call, inner equi-join only |
| Data larger than memory, or durable | `I db` with `sqlite` | Adds a component and SQL; see [databases.md](./databases.md) |
