"""Pygments lexer for llmlang v2.1 (.llm, .llmi).

License: CC0 1.0 Universal
"""

from pygments.lexer import RegexLexer, bygroups, words
from pygments.token import (
    Comment,
    Keyword,
    Name,
    Number,
    Operator,
    Punctuation,
    String,
    Text,
)

__all__ = ["LlmLangLexer"]


class LlmLangLexer(RegexLexer):
    name = "llmlang"
    aliases = ["llmlang", "llm", "llmi"]
    filenames = ["*.llm", "*.llmi"]
    mimetypes = ["text/x-llmlang"]

    tokens = {
        "root": [
            (r"\s+", Text.Whitespace),
            (r"///[^\n]*", String.Doc),
            (r"//[^\n]*", Comment.Single),
            (r'"""[\s\S]*?"""', String.Double),
            (r'"(?:\\[ntr\\"]|[^"\\])*"', String.Double),
            (r"@ffi\b", Keyword.Declaration),
            (r"->", Operator),
            (
                r"(:)(\s+)([A-Za-z_][A-Za-z0-9_]*)(:)((?:chan:)?[A-Za-z_][A-Za-z0-9_]*)",
                bygroups(Operator, Text.Whitespace, Name.Function, Punctuation, Keyword.Type),
            ),
            (
                r"(#)(\s+)([A-Z][A-Za-z0-9_]*)",
                bygroups(Operator, Text.Whitespace, Name.Class),
            ),
            (
                r"([A-Za-z_][A-Za-z0-9_]*)(:)((?:chan:)?(?:int|money|f64|bool|str|bytes|json|handle|fn|[A-Z][A-Za-z0-9_]*))\b",
                bygroups(Name.Variable, Punctuation, Keyword.Type),
            ),
            (
                r"([A-Za-z_][A-Za-z0-9_]*)(\.)([A-Za-z_][A-Za-z0-9_]*)",
                bygroups(Name.Variable, Punctuation, Name.Attribute),
            ),
            (r"💰\s*-?[0-9]+(?:\.[0-9]+)?", Number.Float),
            (r"💰\s*(?:str\b|[+\-*/])", Operator),
            (r"-?[0-9]+\.[0-9]+\b", Number.Float),
            (r"-?[0-9]+\b", Number.Integer),
            (
                r"(@[0-9]*)(\s+)([A-Za-z_][A-Za-z0-9_]*)",
                bygroups(Operator, Text.Whitespace, Name.Function),
            ),
            (r"\^[0-9]+\b", Name.Variable.Magic),
            (
                words(("N", "G", "S", "A", "M", "X", "L", "I", "R"), suffix=r"\b"),
                Keyword,
            ),
            (
                words(
                    (
                        "par",
                        "fan",
                        "pmap",
                        "chan",
                        "csend",
                        "csend_to",
                        "crecv",
                        "crecv_to",
                        "cclose",
                        "match",
                        "map",
                        "flt",
                        "jn",
                        "rt",
                    ),
                    suffix=r"\b",
                ),
                Keyword,
            ),
            (
                r"\btn[+-]",
                Name.Builtin,
            ),
            (
                words(
                    (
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
                        "xor",
                    ),
                    suffix=r"\b",
                ),
                Name.Builtin,
            ),
            (
                words(
                    ("int", "money", "f64", "bool", "str", "bytes", "json", "handle", "fn"),
                    suffix=r"\b",
                ),
                Keyword.Type,
            ),
            (r"[>$~](?=\s)", Operator),
            (r"\?!", Operator),
            (r"[+\-*/%=<&|?!^`.():#]", Operator),
            (r"[\[\]]", Punctuation),
            (r"[A-Z][A-Za-z0-9_]+", Name.Class),
            (r"[a-z_][A-Za-z0-9_]*", Name.Variable),
        ]
    }
