; Zed highlight queries for llmlang (.llm, .llmi)

(comment) @comment
(doc_comment) @comment.doc

(raw_string) @string
(string) @string

(ffi_directive) @attribute
(arrow) @operator

(upper_keyword) @keyword
(concurrency_keyword) @keyword
(control_keyword) @keyword
(builtin_keyword) @function.builtin

(primitive_type) @type
(type_name) @type
(shape_identifier) @type

(typed_binding
  name: (identifier) @variable.parameter
  type: (type_name) @type)

(money_operator) @operator
(money_literal) @number
(float_literal) @number
(int_literal) @number

(apply_operator) @function
(debruijn_index) @variable.special
(ownership_operator) @operator
(guard_operator) @operator
(prefix_operator) @operator
(group_bracket) @punctuation.bracket

(row_access
  object: (identifier) @variable
  field: (field_name) @property)

(identifier) @variable
