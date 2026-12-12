# What's new in this fork

## Unreleased

This fork of [folke/which-key.nvim](https://github.com/folke/which-key.nvim)
requires Neovim 0.12.0 or newer. CI covers 0.12.0, 0.13.0 and stable.

- Dynamic pickers keep their choices stable from display through selection.
  Multi-key actions run their own callbacks. Reopen a group to see new targets.
- Literal `<`, `|` and `\` keys retain their labels and replay correctly.
  Existing mappings survive trigger cleanup. Switching to a disabled filetype
  or buffer type releases the triggers.
- Mapping specs can be reused across buffers. Both `buf` and the older
  `buffer` field are accepted. Buffer-local filters use actual keymap scope.
- Register previews are limited to 512 bytes of source text. Register
  contents remain intact. Wide characters fit the available column width.
- Health reports flag circular proxies and discard superseded duplicates.
  Wiping a buffer releases its local specs.
- Sorting supports `natural` and `case`. See the [README](README.md) for
  the complete list and the [contributor guide](CONTRIBUTING.md) for tests.

See [CHANGELOG.md](CHANGELOG.md) for the earlier release history.
