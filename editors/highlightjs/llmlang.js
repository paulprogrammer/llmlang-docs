/*
Language: llmlang
Description: Statically typed, prefix-arity compiled language optimized for LLMs (.llm, .llmi)
License: CC0 1.0 Universal
*/

export default function llmlang(hljs) {
  const UPPER_KEYWORDS = "N G S A M X L I R";
  const CONCURRENCY_KEYWORDS =
    "par fan pmap chan csend csend_to crecv crecv_to cclose";
  const CONTROL_KEYWORDS = "match map flt jn rt";
  const BUILTINS =
    "http srv hdr env fo jp jpo jpa ju oe sl sc ss sf sr sp tn tns tz tg ts str gt lt ge le ne xor";
  const TYPES = "int money f64 bool str bytes json handle fn";

  return {
    name: "llmlang",
    aliases: ["llm", "llmi"],
    case_insensitive: false,
    keywords: {
      keyword: `${UPPER_KEYWORDS} ${CONCURRENCY_KEYWORDS} ${CONTROL_KEYWORDS}`,
      built_in: BUILTINS,
      type: TYPES,
    },
    contains: [
      {
        scope: "comment",
        begin: /\/\/\//,
        end: /$/,
        contains: [{ scope: "doctag", match: /^\/\/\// }],
      },
      hljs.C_LINE_COMMENT_MODE,
      {
        scope: "string",
        begin: '"""',
        end: '"""',
        relevance: 10,
      },
      {
        scope: "string",
        begin: '"',
        end: '"',
        contains: [
          {
            scope: "char.escape",
            match: /\\[ntr\\"]/,
          },
        ],
      },
      {
        scope: "meta",
        match: /@ffi\b/,
      },
      {
        scope: "title.function",
        begin: /(?:^|\s):\s+/,
        end: /(?=:[A-Za-z0-9_:]+)/,
        excludeBegin: true,
      },
      {
        scope: "title.class",
        begin: /(?:^|\s)#\s+/,
        end: /(?=\s|$)/,
        excludeBegin: true,
      },
      {
        scope: "type",
        match: /:(?:chan:)?(?:int|money|f64|bool|str|bytes|json|handle|fn|[A-Z][A-Za-z0-9_]*)\b/,
      },
      {
        scope: "number",
        match: /💰\s*-?[0-9]+(?:\.[0-9]+)?/,
        relevance: 5,
      },
      {
        scope: "operator",
        match: /💰\s*(?:str\b|[+\-*/])|->|\btn[+-]/,
      },
      {
        scope: "number",
        match: /(?<![A-Za-z0-9_])-?[0-9]+(?:\.[0-9]+)?\b/,
      },
      {
        scope: "operator",
        match: /@[0-9]*\b/,
      },
      {
        scope: "variable.language",
        match: /\^[0-9]+\b/,
      },
      {
        scope: "operator",
        match: /(?<![A-Za-z0-9_])[>$~](?=\s)/,
      },
      {
        scope: "operator",
        match: /(?:^|\s)(?:\?!|[+\-*/%=<&|?!^`.():#])(?=\s|$)/,
      },
      {
        scope: "property",
        match: /(?<=[A-Za-z0-9_]\.)[A-Za-z_][A-Za-z0-9_]*/,
      },
      {
        scope: "punctuation",
        match: /[\[\]]/,
      },
    ],
  };
}
