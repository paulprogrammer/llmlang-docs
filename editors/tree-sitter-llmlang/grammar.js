// Tree-sitter grammar for llmlang v2.1 (.llm, .llmi)
// License: CC0 1.0 Universal
module.exports = grammar({
  name: "llmlang",

  word: ($) => $.identifier,

  extras: ($) => [/[ \t\r\n]+/, $.doc_comment, $.comment],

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
        $.row_access,
        $.upper_keyword,
        $.concurrency_keyword,
        $.control_keyword,
        $.builtin_keyword,
        $.primitive_type,
        $.ownership_operator,
        $.guard_operator,
        $.prefix_operator,
        $.group_bracket,
        $.shape_identifier,
        $.identifier
      ),

    // Same length as a plain comment, so precedence decides.
    doc_comment: (_) => token(prec(1, seq("///", /[^\n]*/))),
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

    // Row-0 shape access. Glued only: "x.count" is a field, while a spaced "."
    // is the sequence operator.
    row_access: ($) =>
      seq(
        field("object", $.identifier),
        token.immediate(prec(1, ".")),
        field("field", alias(token.immediate(/[A-Za-z_][A-Za-z0-9_]*/), $.field_name))
      ),

    type_name: (_) =>
      token(
        /(?:chan:)?(?:int|money|f64|bool|str|bytes|json|handle|fn|[A-Z][A-Za-z0-9_]*)/
      ),

    upper_keyword: (_) => choice("N", "G", "S", "A", "M", "X", "L", "I", "R"),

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
        "ge",
        "le",
        "ne",
        "xor"
      ),

    primitive_type: (_) =>
      choice("int", "money", "f64", "bool", "bytes", "json", "handle", "fn"),

    ownership_operator: (_) => token(choice(">", "$", "~")),

    guard_operator: (_) => token("?!"),
    group_bracket: (_) => choice("[", "]"),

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
