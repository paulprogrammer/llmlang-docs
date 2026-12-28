" Vim syntax file
" Language: llmlang (v2.1)
" Extensions: *.llm, *.llmi
" License: CC0 1.0 Universal

if exists("b:current_syntax")
  finish
endif

syn case match

" Comments
syn match llmComment "//.*$" contains=@Spell
syn match llmDocComment "///.*$" contains=@Spell

" Strings (raw multiline and double-quoted)
syn region llmRawString start=+"""+ end=+"""+
syn match llmEscape contained /\\[ntr\\"]/
syn region llmString start=+"+ skip=+\\"+ end=+"+ contains=llmEscape

" .llmi directives
syn match llmDirective "@ffi\>"
syn match llmArrow "->"

" Exact-word uppercase keywords
syn keyword llmUpperKeyword N G S A M X L I R

" Reserved lowercase keywords
syn keyword llmConcurrency par fan pmap chan csend csend_to crecv crecv_to cclose
syn keyword llmControl match map flt jn rt
syn keyword llmBuiltin http srv hdr env fo jp jpo jpa ju oe sl sc ss sf sr sp tn tns tz tg ts str gt lt ge le ne xor
syn match llmBuiltin "\<tn[+-]"

" Built-in static types
syn keyword llmType int money f64 bool str bytes json handle fn

" Typed annotations (name:type, : fn:type, # Shape)
syn match llmFuncDef /\(^\|\s\):\s\+[A-Za-z_][A-Za-z0-9_]*:[A-Za-z0-9_:]\+/ contains=llmType
syn match llmShapeDef /\(^\|\s\)#\s\+[A-Z][A-Za-z0-9_]*/
syn match llmApply /@[0-9]*\s\+[A-Za-z_][A-Za-z0-9_]*/

" De Bruijn indices
syn match llmDeBruijn /\^[0-9]\+\>/

" Money operators & literals
syn match llmMoneyOp /💰\s*\(str\>\|[+\-*/]\)/
syn match llmMoney /💰\s*-\?[0-9]\+\(\.[0-9]\+\)\?/

" Numbers
syn match llmFloat /\<-\?[0-9]\+\.[0-9]\+\>/
syn match llmInt /\<-\?[0-9]\+\>/

" Ownership sigils & prefix operators
syn match llmOwnership /\(^\|\s\)[>$~]\ze\s/
syn match llmOperator /\(^\|\s\)\(?!\|[+\-*/%=<&|?!^`.():#]\)\ze\(\s\|$\)/

" Row-0 shape access (x.field) and optional grouping
syn match llmField /\w\@<=\.\h\w*/
syn match llmGroup /[\[\]]/

hi def link llmComment Comment
hi def link llmDocComment SpecialComment
hi def link llmField Identifier
hi def link llmGroup Delimiter
hi def link llmRawString String
hi def link llmString String
hi def link llmEscape SpecialChar
hi def link llmDirective PreProc
hi def link llmArrow Operator
hi def link llmUpperKeyword Keyword
hi def link llmConcurrency Keyword
hi def link llmControl Conditional
hi def link llmBuiltin Function
hi def link llmType Type
hi def link llmFuncDef Function
hi def link llmShapeDef Type
hi def link llmApply Function
hi def link llmDeBruijn Special
hi def link llmMoneyOp Operator
hi def link llmMoney Number
hi def link llmFloat Float
hi def link llmInt Number
hi def link llmOwnership Operator
hi def link llmOperator Operator

let b:current_syntax = "llmlang"
