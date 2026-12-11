# Working on WhichKey

## Try a change in Neovim

Run these commands with Git and Neovim 0.12.0 or newer installed. The last
command puts the checkout first on Neovim's runtime path and starts it with a
clean config.

```sh
git clone https://github.com/abhi-k9/which-key.nvim
cd which-key.nvim
nvim --clean --cmd 'set runtimepath^=.' -c 'lua require("which-key").setup()'
```

In that editor, add a binding and open the popup at its prefix.

```vim
:lua require("which-key").add({ { "<leader>hi", "<cmd>pwd<cr>", desc = "Working directory" } })
:WhichKey n <leader>h
```

The popup should show `i` beside **Working directory**. Press `i` to print
the current directory. To exercise the automatic trigger too, type a backslash
(the default leader), then `h`, and pause. Restart the same command after
editing a Lua module so Neovim loads it from disk again.

## Follow that keypress

The runtime modules below live in `lua/which-key/`.

1. **Register the binding.** `init.lua` exposes `setup`, `add`, and `show`.
   Early calls to `add` queue their specs. When startup finishes, `config.lua`
   loads the built-ins, drains that queue, then applies `opts.spec`.
   `mappings.lua` turns the example into a Normal-mode entry and installs
   its command with `vim.keymap.set`.
2. **Find a prefix.** `buf.lua` combines global keymaps, buffer-local keymaps,
   and WhichKey specs in a tree for each buffer and mode. In `tree.lua` and
   `node.lua`, each edge is one keystroke. A node can have a binding, children,
   or both. `buf.lua` selects eligible prefixes and `triggers.lua` installs
   the buffer-local maps that start a session.
3. **Read the next key.** Both a trigger and `:WhichKey` reach `state.lua`.
   `start` finds the prefix, `step` reads input, and `check` decides whether
   to descend, navigate, or execute. For the example, `execute` suspends
   the triggers and feeds the sequence back to Neovim to run `:pwd`.
4. **Draw the choices.** While the session waits for input, `view.lua` turns
   child nodes into sorted rows. `layout.lua` fits them to the available screen
   cells, `text.lua` writes text and highlights, and `win.lua` owns the popup's
   scratch buffer and floating window.

For a new picker, see the buffer and window examples in `extras.lua`.
Built-in sources such as marks and registers live in `plugins/`. A plugin
registers its prefix during setup and supplies current items through `expand()`.
The keybinding descriptions in `plugins/presets.lua` and the window layouts in
`presets.lua` have separate configuration options.

## Run the tests

Run the harness from the repository root using a supported version of Neovim.
The first run downloads the test dependencies with Git and curl and builds a
local Lua toolchain. On Linux, have Python 3, a C compiler, Make, and the
readline development headers installed (`libreadline-dev` on Debian or Ubuntu).
The harness keeps its plugins, rocks, and editor state under `.tests/`.

```sh
./scripts/test tests/mappings_spec.lua
./scripts/test
```

The first command runs one spec, the second runs the suite. The specs use a
real Neovim instance. For changes to queued callbacks or window cleanup, see
`tests/buf_spec.lua`, `tests/state_spec.lua`, and `tests/win_spec.lua`. Run
`stylua --check lua` for the Lua formatting check used in CI.

CI runs the suite on stable Neovim, 0.12.0, and 0.13.0. To reproduce a
pinned job locally, put that version first on your PATH and run `./scripts/test`.

## Inspect a missing binding

In the buffer where the example is defined, run `:verbose nmap <leader>hi`
to see which binding Neovim will execute and where it was set. Run
`:checkhealth which-key` to inspect spec errors and conflicting prefixes.
To trace trigger attachment and key replay, pass `{ debug = true }` to
`setup` at startup and inspect `wk.log` in the working directory.
