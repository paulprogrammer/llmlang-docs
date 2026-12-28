/**
 * Prism.js language definition for llmlang v2.1 (.llm, .llmi)
 * License: CC0 1.0 Universal
 */
(function (Prism) {
  Prism.languages.llmlang = {
    "doc-comment": {
      pattern: /\/\/\/.*/,
      greedy: true,
      alias: "comment",
    },
    comment: {
      pattern: /\/\/.*/,
      greedy: true,
    },
    "raw-string": {
      pattern: /"""[\s\S]*?"""/,
      greedy: true,
      alias: "string",
    },
    string: {
      pattern: /"(?:\\[ntr\\"]|[^"\\])*"/,
      greedy: true,
    },
    directive: {
      pattern: /@ffi\b/,
      alias: "important",
    },
    "function-definition": {
      pattern: /(^|\s):\s+[A-Za-z_][A-Za-z0-9_]*(?=:[A-Za-z0-9_:]+)/,
      lookbehind: true,
      inside: {
        operator: /^:/,
        function: /[A-Za-z_][A-Za-z0-9_]*$/,
      },
    },
    "shape-definition": {
      pattern: /(^|\s)#\s+[A-Z][A-Za-z0-9_]*/,
      lookbehind: true,
      inside: {
        operator: /^#/,
        "class-name": /[A-Z][A-Za-z0-9_]*$/,
      },
    },
    "type-annotation": {
      pattern: /:(?:chan:)?(?:int|money|f64|bool|str|bytes|json|handle|fn|[A-Z][A-Za-z0-9_]*)\b/,
      inside: {
        punctuation: /:/,
        "class-name": /[A-Za-z_][A-Za-z0-9_]*/,
      },
    },
    money: {
      pattern: /💰\s*-?\d+(?:\.\d+)?/,
      alias: "number",
    },
    "money-operator": {
      pattern: /💰\s*(?:str\b|[+\-*/])/,
      alias: "operator",
    },
    "row-access": {
      pattern: /([A-Za-z0-9_]\.)[A-Za-z_][A-Za-z0-9_]*/,
      lookbehind: true,
      alias: "property",
    },
    number: /(?<![A-Za-z0-9_])-?\d+(?:\.\d+)?\b/,
    apply: {
      pattern: /@\d*(?=\s)/,
      alias: "function",
    },
    debruijn: {
      pattern: /\^\d+\b/,
      alias: "variable",
    },
    keyword:
      /\b(?:[NGSAMXLIR]|par|fan|pmap|chan|csend_to|csend|crecv_to|crecv|cclose|match|map|flt|jn|rt)\b/,
    builtin:
      /\b(?:tn[+-]|http|srv|hdr|env|fo|jpo|jpa|jp|ju|oe|sl|sc|ss|sf|sr|sp|tns|tn|tz|tg|ts|str|gt|lt|ge|le|ne|xor)\b/,
    "class-name": /\b(?:int|money|f64|bool|str|bytes|json|handle|fn)\b/,
    operator: /->|(?<![A-Za-z0-9_])[>$~](?=\s)|(?:^|\s)(?:\?!|[+\-*/%=<&|?!^`.():#])(?=\s|$)/,
    punctuation: /[\[\]]/,
  };

  Prism.languages.llm = Prism.languages.llmlang;
  Prism.languages.llmi = Prism.languages.llmlang;
})(typeof Prism !== "undefined" ? Prism : {});
