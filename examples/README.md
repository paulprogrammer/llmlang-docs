# llmlang Standalone Examples

These `.llm` programs demonstrate individual `llmlang` language features without external service dependencies. For complete multi-language service implementations, see [rosetta/](../rosetta/README.md).

## Running an Example

With `llm-clang` on your `PATH` (see [docs/setup.md](../docs/setup.md)):

```bash
llm-clang examples/hello.llm -o hello_bin
./hello_bin
```

## Example Index

### Language Features

| File | Focus |
| --- | --- |
| [hello.llm](./hello.llm) | Minimal `main` returning an exit code (`42`). |
| [greet.llm](./greet.llm) | Basic `stdin` and `stdout` interaction via `I io`. |
| [env_access.llm](./env_access.llm) | Reading environment variables with `env`. |
| [factorial.llm](./factorial.llm) | Recursive function using branching (`?`), borrow (`$`), and move (`>`). |
| [soa_vector.llm](./soa_vector.llm) | Struct-of-Arrays (`#`) allocation (`N`), field write (`S`), and read (`G`). |
| [polymorphism.llm](./polymorphism.llm) | Structural duck typing and call-site monomorphization with expansion (`` ` ``). |
| [functional_test.llm](./functional_test.llm) | Functional pipelines (`map`, `flt`) over SoA shapes. |
| [string_utils.llm](./string_utils.llm) | String manipulation and regex matching (`sr`). |
| [json_test.llm](./json_test.llm) | Serializing and deserializing SoA data with JSON primitives. |
| [test_trap.llm](./test_trap.llm) | Catching panics (`!`) with a trap (`^`). |
| [panic_test.llm](./panic_test.llm) | Uncaught panic unwinding behavior. |
| [fault_tolerance.llm](./fault_tolerance.llm) | Recovering from runtime errors in a helper call. |
| [fault_tolerance_loop.llm](./fault_tolerance_loop.llm) | Isolating per-iteration failures inside a loop. |
| [parallel_bench.llm](./parallel_bench.llm) | Explicit structured concurrency using `par` (bounded fan-out/fan-in). |
| [money_precision.llm](./money_precision.llm) | Exact 4-decimal fixed-point `money` arithmetic across 10,000 credits and 10,000 debits without IEEE 754 float drift. |
| [quantum_sim.llm](./quantum_sim.llm) | 3-qubit statevector quantum simulator (`StateVec` SoA `f64` amplitudes) with `X`, `Z`, `H`, `S`, `CNOT`, and `Toffoli` gates. |

### Standard Modules

| File | Focus |
| --- | --- |
| [cli_args.llm](./cli_args.llm) | Short and long options, positional arguments, usage errors, and exit codes with `I args`. |
| [dict_word_count.llm](./dict_word_count.llm) | Keyed counting and insertion-order iteration with `I dict`. |
| [dir_listing.llm](./dir_listing.llm) | Streaming directory cursor and error handling with `I io`. |
| [growable_records.llm](./growable_records.llm) | Appending rows (`A`), one-row records (`x.f`), and `///` doc comments. |

### Algorithms and Simulation

| File | Focus |
| --- | --- |
| [fizzbuzz.llm](./fizzbuzz.llm) | FizzBuzz variants, range generation, and category counts. |
| [collatz_stats.llm](./collatz_stats.llm) | Collatz stopping times, peaks, and longest chain in a range. |
| [prime_sieve.llm](./prime_sieve.llm) | Sieve of Eratosthenes, prime counting, and factorization. |
| [game_of_life.llm](./game_of_life.llm) | Conway's Game of Life on a bounded grid shape. |
| [rpn_calculator.llm](./rpn_calculator.llm) | Reverse Polish Notation calculator over a stack shape. |

### Text Parsing and Encoding

| File | Focus |
| --- | --- |
| [caesar_vigenere.llm](./caesar_vigenere.llm) | Case-preserving Caesar and Vigenere ciphers. |
| [rle_codec.llm](./rle_codec.llm) | Lossless run-length encoding with escapes. |
| [roman_numerals.llm](./roman_numerals.llm) | Conversion to and from canonical Roman numerals. |
| [csv_rfc4180.llm](./csv_rfc4180.llm) | RFC 4180 CSV rows with quoting and embedded newlines. |
| [log_line_parser.llm](./log_line_parser.llm) | Key-value extraction from mixed-format log lines with nested JSON. |
| [markdown_to_html.llm](./markdown_to_html.llm) | Markdown subset to escaped HTML. |
| [semver_parser.llm](./semver_parser.llm) | SemVer 2.0.0 parsing, precedence, and version bumps. |
| [template_renderer.llm](./template_renderer.llm) | Mustache-style templates with filters and HTML escaping. |
| [url_query_parser.llm](./url_query_parser.llm) | URL and query-string parsing, percent-decoding, and normalization. |
| [sf_etc_passwd.llm](./sf_etc_passwd.llm) | Colon-delimited `/etc/passwd` records using `sf` and `ss`. |
| [sf_http_headers.llm](./sf_http_headers.llm) | HTTP header blocks and header parameters. |
| [sf_ini_sections.llm](./sf_ini_sections.llm) | INI sections, comments, and key lookup. |
| [sf_java_properties.llm](./sf_java_properties.llm) | Java `.properties` files with dotted keys. |

### Dates and Times

| File | Focus |
| --- | --- |
| [rfc822_to_tai64.llm](./rfc822_to_tai64.llm) | Parsing RFC 822 and RFC 2822 dates into TAI64 labels. |
| [tai64_to_rfc822.llm](./tai64_to_rfc822.llm) | Formatting TAI64 labels as RFC 822 dates in UTC or a fixed offset. |

### Money

| File | Focus |
| --- | --- |
| [money_mul_div_basics.llm](./money_mul_div_basics.llm) | `💰*` and `💰/` truncation, cent rounding, and trapping overflow. |
| [money_allocation.llm](./money_allocation.llm) | Equal and weighted splits whose shares sum exactly to the total. |
| [money_bill_split_tip.llm](./money_bill_split_tip.llm) | Restaurant tax, tip, and bill splitting. |
| [money_retail_pricing.llm](./money_retail_pricing.llm) | Discounts, cart subtotals, margin, and markup. |
| [money_tax_rounding.llm](./money_tax_rounding.llm) | Tax-inclusive back-calculation and line versus invoice rounding. |
| [money_fee_grossup.llm](./money_fee_grossup.llm) | Gross charge needed to net a target after fees. |
| [money_proration.llm](./money_proration.llm) | Calendar-aware subscription proration. |
| [money_amortization.llm](./money_amortization.llm) | Loan amortization with final-payment adjustment. |
| [money_cost_basis.llm](./money_cost_basis.llm) | Weighted average cost basis across buys and sales. |
| [money_portfolio_rebalance.llm](./money_portfolio_rebalance.llm) | Portfolio weights and share rebalancing. |
| [money_fx_conversion.llm](./money_fx_conversion.llm) | Currency conversion with 0, 2, and 3 decimal minor units. |
| [money_fx_unit_rates.llm](./money_fx_unit_rates.llm) | Bid-ask quotes, cross rates, and spread. |
| [money_microbilling.llm](./money_microbilling.llm) | Sub-cent usage billing in nanodollars with carry-forward. |
