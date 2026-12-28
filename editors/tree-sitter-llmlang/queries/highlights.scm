; Tree-sitter highlight queries for llmlang (Zed, Neovim, Helix, Emacs)

(comment) @comment
(doc_comment) @comment.documentation

(raw_string) @string
(string) @string

(ffi_directive) @attribute
(arrow) @operator

(upper_keyword) @keyword
(concurrency_keyword) @keyword.control
(control_keyword) @keyword.control
(builtin_keyword) @function.builtin

(primitive_type) @type.builtin
(type_name) @type
(shape_identifier) @type

(typed_binding
  name: (identifier) @variable.parameter
  type: (type_name) @type)

(money_operator) @operator
(money_literal) @number
(float_literal) @number.float
(int_literal) @number

(apply_operator) @function.call
(debruijn_index) @variable.special
(ownership_operator) @operator
(guard_operator) @operator
(prefix_operator) @operator
(group_bracket) @punctuation.bracket

(row_access
  object: (identifier) @variable
  field: (field_name) @property)

(identifier) @variable
