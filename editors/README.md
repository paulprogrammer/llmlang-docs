# Editor & Syntax Highlighting Rulesets

Syntax highlighting definitions for `llmlang` v1.0 (`.llm` source files and `.llmi` module interface files), dedicated to the public domain under [CC0 1.0 Universal](../LICENSE).

## Supported Editors & Frameworks

| Target | Files | Also Powers |
| --- | --- | --- |
| **TextMate** | [textmate/llmlang.tmLanguage.json](./textmate/llmlang.tmLanguage.json) | VS Code, Shiki, VitePress, GitHub Linguist, JetBrains TextMate bundles, `bat` |
| **Sublime Text** | [sublime/llmlang.sublime-syntax](./sublime/llmlang.sublime-syntax) | Sublime Text 3/4, `bat` |
| **Vim / Neovim** | [vim/ftdetect/llmlang.vim](./vim/ftdetect/llmlang.vim), [vim/syntax/llmlang.vim](./vim/syntax/llmlang.vim) | Vim, Neovim |
| **Zed** | [zed/extension.toml](./zed/extension.toml), [zed/languages/llmlang/config.toml](./zed/languages/llmlang/config.toml), [zed/languages/llmlang/highlights.scm](./zed/languages/llmlang/highlights.scm) | Zed editor |
| **Tree-sitter** | [tree-sitter-llmlang/grammar.js](./tree-sitter-llmlang/grammar.js), [tree-sitter-llmlang/queries/highlights.scm](./tree-sitter-llmlang/queries/highlights.scm) | Zed, Neovim (`nvim-treesitter`), Helix, Emacs (`treesit`) |
| **Highlight.js** | [highlightjs/llmlang.js](./highlightjs/llmlang.js) | Web docs, Reveal.js, static blogs |
| **Prism.js** | [prism/prism-llmlang.js](./prism/prism-llmlang.js) | Docusaurus, Gatsby, Astro, web docs |
| **Pygments** | [pygments/llmlang_lexer.py](./pygments/llmlang_lexer.py) | MkDocs, Sphinx, Rich, LaTeX `minted`, GitLab |

## Quick Install Notes

- **VS Code / Shiki**: Load `editors/textmate/llmlang.tmLanguage.json` with scope `source.llmlang` for `.llm` and `.llmi`.
- **Sublime Text / `bat`**: Copy `editors/sublime/llmlang.sublime-syntax` into `Packages/User/` (Sublime) or `$(bat --config-dir)/syntaxes/` followed by `bat cache --build`.
- **Vim / Neovim**: Copy `editors/vim/ftdetect/llmlang.vim` and `editors/vim/syntax/llmlang.vim` into `~/.vim/` or `~/.config/nvim/`.
- **Zed**: Install as a dev extension pointing at `editors/zed/` (uses `editors/tree-sitter-llmlang`).
- **Highlight.js**:
  ```js
  import hljs from "highlight.js";
  import llmlang from "./editors/highlightjs/llmlang.js";
  hljs.registerLanguage("llmlang", llmlang);
  ```
- **Prism.js**: Include `editors/prism/prism-llmlang.js` after `prism.js` and use `language-llmlang` (or `language-llm` / `language-llmi`).
- **Pygments**: Import `LlmLangLexer` from `editors/pygments/llmlang_lexer.py` or register it under the `pygments.lexers` entry point.
