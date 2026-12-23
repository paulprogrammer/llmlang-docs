// Tree-sitter grammar for llmlang v2.0 (.llm, .llmi)
// License: CC0 1.0 Universal
module.exports = grammar({
  name: "llmlang",

  word: ($) => $.identifier,

  extras: ($) => [/[ \t\r\n]+/, $.comment],

  rules: {
    source_file: ($) => repeat($._token),

    _token: ($) =>
      choice(
        $.raw_string,
        $.string,
        $.ffi_directive,
        $.arrow,
        $.money_operator,
        $.money_literal,
        $.float_literal,
        $.int_literal,
        $.apply_operator,
        $.debruijn_index,
        $.typed_binding,
        $.upper_keyword,
        $.concurrency_keyword,
        $.control_keyword,
        $.builtin_keyword,
        $.primitive_type,
        $.ownership_operator,
        $.prefix_operator,
        $.shape_identifier,
        $.identifier
      ),

    comment: (_) => token(seq("//", /[^\n]*/)),

    // A longer closing run is content quotes plus the terminator: """say "hi"""".
    raw_string: (_) => token(seq('"""', repeat(choice(/[^"]/, /"[^"]/, /""[^"]/)), /"""+/)),

    string: (_) =>
      token(
        seq(
          '"',
          repeat(choice(/[^"\\\n]+/, /\\[ntr\\"]/, /\\./)),
          '"'
        )
      ),

    ffi_directive: (_) => token("@ffi"),
    arrow: (_) => token("->"),

    money_operator: (_) => token(seq("💰", /\s*/, choice("str", "+", "-", "*", "/"))),
    money_literal: (_) => token(seq("💰", /\s*/, /-?[0-9]+(\.[0-9]+)?/)),

    float_literal: (_) => token(/-?[0-9]+\.[0-9]+/),
    int_literal: (_) => token(/-?[0-9]+/),

    apply_operator: (_) => token(/@[0-9]*/),
    debruijn_index: (_) => token(/\^[0-9]+/),

    typed_binding: ($) =>
      seq(
        field("name", $.identifier),
        // Glued only: "x:int" is a binding, while a spaced ":" starts a definition.
        token.immediate(prec(1, ":")),
        field("type", $.type_name)
      ),

    type_name: (_) =>
      token(
        /(?:chan:)?(?:int|money|f64|bool|str|bytes|json|handle|fn|[A-Z][A-Za-z0-9_]*)/
      ),

    upper_keyword: (_) => choice("N", "G", "S", "M", "X", "L", "I", "R"),

    concurrency_keyword: (_) =>
      choice(
        "par",
        "fan",
        "pmap",
        "chan",
        "csend",
        "csend_to",
        "crecv",
        "crecv_to",
        "cclose"
      ),

    control_keyword: (_) => choice("match", "map", "flt", "jn", "rt"),

    builtin_keyword: (_) =>
      choice(
        token("tn+"),
        token("tn-"),
        "http",
        "srv",
        "hdr",
        "env",
        "fo",
        "jp",
        "jpo",
        "jpa",
        "ju",
        "oe",
        "sl",
        "sc",
        "ss",
        "sf",
        "sr",
        "sp",
        "tn",
        "tns",
        "tz",
        "tg",
        "ts",
        "str",
        "gt",
        "lt",
        "xor"
      ),

    primitive_type: (_) =>
      choice("int", "money", "f64", "bool", "bytes", "json", "handle", "fn"),

    ownership_operator: (_) => token(choice(">", "$", "~")),

    prefix_operator: (_) =>
      token(
        choice(
          "+",
          "-",
          "*",
          "/",
          "%",
          "=",
          "<",
          "&",
          "|",
          "?",
          "!",
          "^",
          "`",
          ".",
          "(",
          ")",
          ":",
          "#"
        )
      ),

    shape_identifier: (_) => token(prec(1, /[A-Z][A-Za-z0-9_]+/)),
    identifier: (_) => /[A-Za-z_][A-Za-z0-9_]*/,
  },
});
