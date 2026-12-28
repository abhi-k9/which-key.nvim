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
   The Lua `show` function and `:WhichKey` can also finish setup immediately.
   `defaults.lua` holds the options and `validate.lua` checks for old settings.
   `mappings.lua` turns the example into a Normal-mode entry and installs
   its command with `vim.keymap.set`. The deprecated `register` syntax is
   handled by `legacy.lua`.
2. **Find a prefix.** `buf.lua` combines global keymaps, buffer-local keymaps,
   and WhichKey specs in a tree for each buffer and mode. In `tree.lua` and
   `node.lua`, each edge is one keystroke. A node can have a binding, children,
   or both. `buf.lua` selects eligible prefixes and `triggers.lua` installs
   the buffer-local maps that start a session. `events.lua` handles mode,
   focus and buffer changes, including invalidating triggers. For Visual
   and Operator-pending modes it schedules the input loop after `ModeChanged`.
   A temporary `vim.on_key` listener catches keys already consumed before
   that callback runs. The callback checks the original window, buffer and
   raw mode, then uses `getcharstr(1)` to check for input still queued.
   Starting or stopping a session cancels the pending request. Ctrl-C may
   reach the listener, interrupt the peek, or interrupt a blocking read.
   Check that the original command still owns the input before sending
   cancellation keys. A later motion must be safe to type in Normal mode.
3. **Read the next key.** Both a trigger and `:WhichKey` reach `state.lua`.
   `start` finds the prefix, `step` reads input, and `check` decides whether
   to descend, navigate, or execute. For the example, `execute` suspends
   the triggers and feeds the sequence back to Neovim to run `:pwd`.
   The session saves the register and count before callbacks can change
   Neovim's command state. Visual prefix maps consume both just like Normal
   maps. Insert and Command-line replay would insert those characters.
   An operator already owns its count and register. Its automatic trigger
   runs from `ModeChanged` alone because a Lua prefix mapping after a motion
   count can end the operator before the replay reaches Neovim.
   A mapping that replays itself can re-enter after `start` returns. The
   recursion guard allows 50 starts per 500 ms window, measured from the
   first start. Resetting the window on each key would count sustained
   typing as one long burst.
4. **Draw the choices.** While the session waits for input, `view.lua` turns
   child nodes into rows. `format.lua` builds labels and breadcrumbs,
   and `sort.lua` computes ranks once per row. `layout.lua` fits them to the available screen
   cells, `text.lua` writes text and highlights, and `win.lua` owns the popup's
   scratch buffer and floating window.

For a new picker, see the buffer and window examples in `extras.lua`.
Built-in sources such as marks and registers live in `plugins/`. A plugin
registers its prefix during setup and supplies current items through `expand()`.
The session passes its snapshot to `expand.lua` for counting, drawing and
selection. Keep target validity checks inside actions because a displayed
buffer or window can disappear before the user selects it.
The keybinding descriptions in `plugins/presets.lua` and the window layouts in
`presets.lua` have separate configuration options.

## Run the tests

Run the harness from the repository root using a supported version of Neovim.
The first run fetches pinned revisions of MiniTest, luassert and say with
Git into `.tests/deps/`. Run `./scripts/docs` once to cache the README
generator separately. With populated caches, set `LAZY_OFFLINE=1` to fail
on missing dependencies. If a cached revision is dirty, move that directory
aside before retrying.

```sh
./scripts/test tests/mappings_spec.lua
./scripts/test
```

The first command runs one spec, the second runs the suite. The specs use a
real Neovim instance. For changes to queued callbacks or window cleanup, see
`tests/buf_spec.lua`, `tests/state_spec.lua`, and `tests/win_spec.lua`. CI uses StyLua 2.7.0.
Run `stylua --check lua plugin tests scripts/*.lua` to check formatting.

CI runs the suite on stable Neovim, 0.12.0, and 0.13.0. To reproduce a
pinned job locally, put that version first on your PATH and run `./scripts/test`.

For changes to mode triggers, run `./scripts/test tests/mode_changed_spec.lua`.
Each case starts a clean child editor. Register a statusline update after
WhichKey, send input with `nvim_input`, and record the order of the handler
and the first real `getcharstr` read. Check the edit, selection or register
as well as the order. Use timeouts only to bound a stuck test.

To compare latency, run the same fixture in separate checkouts. Register
a handler before setup that records `vim.uv.hrtime()` and uses `vim.defer_fn`
to send Escape after 240 ms for Visual mode, or `w` for `2d`. Record elapsed
time at entry to the later statusline handler. Alternate checkouts between
runs and compare medians on the same Neovim version.

For changes to key replay, run `./scripts/test tests/integration_spec.lua tests/replay_spec.lua`.
The tests drive the input loop, inspect the rendered buffer and verify which
action ran. `tests/triggers_spec.lua` checks ownership and option changes.
The float regression adapts
[the trigger report](https://github.com/folke/which-key.nvim/issues/1074)
and [Mohamed-El-Mouhib’s fix](https://github.com/folke/which-key.nvim/pull/1076).
It swaps a preview buffer and processes the queued LSP refresh inside the
float. The leader trigger must return to the editing buffer.
The focus-loss tests inject a timer so they can exercise stale callbacks
without sleeping.

## Regenerate documentation

Edit the option comments in `lua/which-key/defaults.lua` and the highlight
comments in `lua/which-key/colors.lua`. The config and colors blocks in
`README.md` come from those files. Edit other README sections directly.
Use Pandoc 3.11 and the [panvimdoc](https://github.com/kdheepak/panvimdoc) revision
in [CI](.github/workflows/ci.yml). From the repository root with panvimdoc in
`../panvimdoc`, run the following commands.

```sh
./scripts/docs
../panvimdoc/panvimdoc.sh --project-name which-key.nvim --input-file README.md \
  --vim-version Neovim --description 'which-key.nvim docs' \
  --no-date true --no-vim-version true --demojify true --treesitter true
git diff -- README.md doc/which-key.nvim.txt
```

Include both generated files in the same change. CI checks the generated
content with read-only permissions. Publishing a release is a separate
maintainer decision.

## Stabilization checklist

- [ ] Review `git ls-files` for accidental logs, credentials, local settings and
  cache files. Preserve the upstream license and credit.
- [ ] Run the full matrix above. In a real UI, try a counted motion and a
  named register, cancel a pending delete with Ctrl-C and Escape, then type
  a new motion. Repeat across buffers, tabs, macro playback and focus changes.
- [ ] Check popup layout with and without icons, long labels and a narrow
  split. Verify that a replaced window survives closing the popup.
- [ ] Check the README examples and regenerate both documentation outputs.
  Run `:checkhealth which-key` with debugging on. Check that no input or
  project files were logged.
- [ ] Review the pins in `tests/minit.lua` and `.github/workflows/`. Test
  a fresh download and an offline rerun. Check formatting and run actionlint
  on every workflow. Review issue templates before requesting diagnostics.

## Open a pull request

Use a title like `fix(triggers): preserve the pending register`. Include a
scope in parentheses and start the description with a lowercase word.
[PR Title](.github/workflows/pr.yml) lists the accepted types and checks
the title again when you edit it.

After the title check finishes, [PR Labeler](.github/workflows/labeler.yml)
counts additions plus deletions. It applies `size/xs` for 0–2 lines,
`size/s` for 3–9, `size/m` for 10–49, `size/l` for 50–99 and `size/xl` for
100 or more. Pushing a change can replace the size label. Other labels stay
in place.

The labeler runs from the default branch so it can label contributions from
forks. Keep it limited to GitHub API metadata. Test changes to the labeler
on a fresh PR after merging the workflow.

## Inspect a missing binding

In the buffer where the example is defined, run `:verbose nmap <leader>hi`
to see which binding Neovim will execute and where it was set. Run
`:checkhealth which-key` to inspect spec errors and conflicting prefixes.
To trace trigger attachment and key replay, set `debug = true` at startup
and reproduce the problem before running the health check. Events include
mode changes and trigger counts. Keep traces free of raw input, mapping
bodies and paths. Review the rest of the health report before sharing it.
