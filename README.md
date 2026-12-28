# 💥 Which Key

**WhichKey** shows available Neovim keybindings in a popup as you type.

This fork of [folke/which-key.nvim](https://github.com/folke/which-key.nvim)
supports Neovim 0.12 and 0.13. Press a prefix, pause to see the choices,
then type the next key or press `<Esc>` to cancel.

![WhichKey popup](https://github.com/user-attachments/assets/89277334-dcdc-4b0f-9fd4-02f27012f589)
![WhichKey popup](https://github.com/user-attachments/assets/f8d71a75-312e-4a42-add8-d153493b2633)
![WhichKey popup](https://github.com/user-attachments/assets/e4400a1d-7e71-4439-b6ff-6cbc40647a6f)

## ✨ Features

- 🔍 **Key Binding Help**: show available keybindings in a popup as you type.
- ⌨️ **Modes**: works in normal, insert, visual, operator pending, terminal and command mode.
  Every mode can be enabled/disabled.
- 🛠️ **Customizable Layouts**: choose from `classic`, `modern`, and `helix` presets or customize the window.
- 🔄 **Flexible Sorting**: sort by `local`, `order`, `group`, `alphanum`, `mod`, `natural`, `case`, `desc`, or `manual`.
- 🎨 **Formatting**: customizable key labels and descriptions
- 🖼️ **Icons**: integrates with [mini.icons](https://github.com/nvim-mini/mini.icons) and [nvim-web-devicons](https://github.com/nvim-tree/nvim-web-devicons)
- ⏱️ **Delay**: delay is independent of `timeoutlen`
- 🌐 **Plugins**: built-in plugins for marks, registers, presets, and spelling suggestions
- 🚀 **Operators, Motions, Text Objects**: help for operators, motions and text objects
- 🐙 **Hydra Mode**: keep the popup open until you hit `<esc>`

## ⚡️ Requirements

- **Neovim** 0.12.0 or newer, including 0.13.
- for proper icons support:
  - [mini.icons](https://github.com/nvim-mini/mini.icons) _(optional)_
  - [nvim-web-devicons](https://github.com/nvim-tree/nvim-web-devicons) _(optional)_
  - a [Nerd Font](https://www.nerdfonts.com/) **_(optional)_**

## 📦 Installation

Install the plugin with your package manager:

### [lazy.nvim](https://github.com/folke/lazy.nvim)

```lua
{
  "abhi-k9/which-key.nvim",
  event = "VeryLazy",
  opts = {
    spec = {
      { "<leader>f", group = "File" },
      { "<leader>fi", "<cmd>file<cr>", desc = "File info" },
      { "<leader>fs", "<cmd>write<cr>", desc = "Save file" },
    },
  },
  keys = {
    {
      "<leader>?",
      function()
        require("which-key").show({ global = false })
      end,
      desc = "Buffer Local Keymaps (which-key)",
    },
  },
}
```

In Normal mode, press your leader key followed by `f` and pause. The popup
lists `i` for file info and `s` to save. Press `i` to display the current file
name and status, or press `<Esc>` to cancel. Neovim's default leader is a
backslash. To use Space, set `vim.g.mapleader = " "` before loading plugins
or defining mappings.

With another package manager, install `abhi-k9/which-key.nvim` and pass the
same options table to `require("which-key").setup(opts)`. For the full guide
inside Neovim, run `:help which-key.nvim.txt`.

To run this fork from a checkout, trace a keypress through the source, or
run the tests, see the [contributor guide](CONTRIBUTING.md).

## ⚙️ Configuration

> [!important]
> Make sure to run `:checkhealth which-key` if something isn't working properly

**WhichKey** is highly configurable. Expand to see the list of all the default options below.

<details><summary>Default Options</summary>

<!-- config:start -->

```lua
---@class wk.Opts
local defaults = {
  ---@type false | "classic" | "modern" | "helix"
  preset = "classic",
  -- Delay before showing the popup. Can be a number or a function that returns a number.
  ---@type number | fun(ctx: { keys: string, mode: string, plugin?: string }):number
  delay = function(ctx)
    return ctx.plugin and 0 or 200
  end,
  ---@param mapping wk.Mapping
  filter = function(mapping)
    -- example to exclude mappings without a description
    -- return mapping.desc and mapping.desc ~= ""
    return true
  end,
  --- You can add any mappings here, or use `require('which-key').add()` later
  ---@type wk.Spec
  spec = {},
  -- show a warning when issues were detected with your mappings
  notify = true,
  -- Which-key automatically sets up triggers for your mappings.
  -- To select specific prefixes, replace the automatic trigger list.
  -- Check the docs for more info.
  ---@type wk.Spec
  triggers = {
    { "<auto>", mode = "nxso" },
  },
  -- For Visual and Operator-pending triggers, wait for a prefix before showing hints.
  -- ModeChanged handlers can finish before WhichKey reads a key either way.
  ---@param ctx { mode: string, operator?: string }
  defer = function(ctx)
    return ctx.mode == "V" or ctx.mode == "<C-V>"
  end,
  plugins = {
    marks = true, -- shows a list of your marks on ' and `
    registers = true, -- " in Normal/Visual mode and <C-r> in Insert/Command-line mode
    spelling = {
      enabled = true, -- enabling this will show WhichKey when pressing z= to select spelling suggestions
      suggestions = 20, -- how many suggestions should be shown in the list?
    },
    -- Add descriptions for built-in commands without binding them.
    presets = {
      operators = true, -- adds help for operators like d, y, ...
      motions = true, -- adds help for motions
      text_objects = true, -- help for text objects triggered after entering an operator
      windows = true, -- default bindings on <c-w>
      nav = true, -- misc bindings to work with windows
      z = true, -- bindings for folds, spelling and others prefixed with z
      g = true, -- bindings for prefixed with g
    },
  },
  ---@type wk.Win.opts
  win = {
    -- don't allow the popup to overlap with the cursor
    no_overlap = true,
    -- width = 0.9, -- fraction of the editor width
    -- height = { min = 4, max = 25 },
    -- col = 0,
    -- row = math.huge,
    -- border = "none",
    padding = { 1, 2 }, -- extra window padding [top/bottom, right/left]
    title = true,
    title_pos = "center",
    zindex = 1000,
    -- Additional vim.wo and vim.bo options
    bo = {},
    wo = {
      -- winblend = 10, -- value between 0-100 0 for fully opaque and 100 for fully transparent
    },
  },
  layout = {
    width = { min = 20 }, -- min and max width of the columns
    spacing = 3, -- spacing between columns
  },
  keys = {
    scroll_down = "<c-d>", -- binding to scroll down inside the popup
    scroll_up = "<c-u>", -- binding to scroll up inside the popup
  },
  ---@type (string|wk.Sorter)[]
  --- Mappings are sorted using configured sorters and natural sort of the keys
  --- Available sorters:
  --- * local: buffer-local mappings first
  --- * order: order of the items (Used by plugins like marks / registers)
  --- * group: groups last
  --- * alphanum: alpha-numerical first
  --- * mod: special modifier keys last
  --- * manual: the order the mappings were added
  --- * desc: sort by the displayed description
  --- * natural: compare numbers in labels numerically
  --- * case: lower-case first
  sort = { "local", "order", "group", "alphanum", "mod" },
  ---@type number|fun(node: wk.Node):boolean?
  expand = 0, -- expand groups when <= n mappings
  -- expand = function(node)
  --   return not node.desc -- expand all nodes without a description
  -- end,
  -- Functions/Lua Patterns for formatting the labels
  ---@type table<string, ({[1]:string, [2]:string}|fun(str:string):string)[]>
  replace = {
    key = {
      function(key)
        return require("which-key.format").format(key)
      end,
      -- { "<Space>", "SPC" },
    },
    desc = {
      { "<Plug>%(?(.*)%)?", "%1" },
      { "^%+", "" },
      { "<[cC]md>", "" },
      { "<[cC][rR]>", "" },
      { "<[sS]ilent>", "" },
      { "^lua%s+", "" },
      { "^call%s+", "" },
      { "^:%s*", "" },
    },
  },
  icons = {
    breadcrumb = "»", -- symbol used in the command line area that shows your active key combo
    separator = "➜", -- symbol used between a key and its label
    group = "+", -- symbol prepended to a group
    ellipsis = "…",
    -- set to false to disable all mapping icons,
    -- both those explicitly added in a mapping
    -- and those from rules
    mappings = true,
    --- See `lua/which-key/icons.lua` for more details
    --- Set to `false` to disable keymap icons from rules
    ---@type wk.IconRule[]|false
    rules = {},
    -- use the highlights from mini.icons
    -- When `false`, it will use `WhichKeyIcon` instead
    colors = true,
    -- used by key format
    keys = {
      Up = " ",
      Down = " ",
      Left = " ",
      Right = " ",
      C = "󰘴 ",
      M = "󰘵 ",
      D = "󰘳 ",
      S = "󰘶 ",
      CR = "󰌑 ",
      Esc = "󱊷 ",
      ScrollWheelDown = "󱕐 ",
      ScrollWheelUp = "󱕑 ",
      NL = "󰌑 ",
      BS = "󰁮",
      Space = "󱁐 ",
      Tab = "󰌒 ",
      F1 = "󱊫",
      F2 = "󱊬",
      F3 = "󱊭",
      F4 = "󱊮",
      F5 = "󱊯",
      F6 = "󱊰",
      F7 = "󱊱",
      F8 = "󱊲",
      F9 = "󱊳",
      F10 = "󱊴",
      F11 = "󱊵",
      F12 = "󱊶",
    },
  },
  show_help = true, -- show a help message in the command line for using WhichKey
  show_keys = true, -- show the currently pressed key and its label as a message in the command line
  -- disable WhichKey for certain buf types and file types.
  disable = {
    ft = {},
    bt = {},
  },
  debug = false, -- keep up to 200 events in memory for :checkhealth which-key
}
```

<!-- config:end -->

</details>

## ⌨️ Mappings

WhichKey reads the `desc` you give to `vim.keymap.set`. For example, this
binding will appear under the File group from the installation example.

```lua
vim.keymap.set("n", "<leader>fp", "<cmd>pwd<cr>", { desc = "Print working directory" })
```

Use a mapping spec to name a prefix (`group`), label an existing binding
(`desc`), or define a new binding by supplying a command or function as the
second element. A description alone adds a label for keys that Neovim or another
plugin already handles.

Mappings can be added as part of the config `opts.spec`, or can be added later
using `require("which-key").add()`. Parsing preserves the original spec, so
a helper can reuse it in multiple buffers. For an older `register()` spec,
run `:checkhealth which-key` to see a suggested conversion to `add()`.

A mapping has the following attributes:

- **[1]**: (`string`) lhs **_(required)_**
- **[2]**: (`string|fun()`) rhs **_(optional)_**: when present, it will create the mapping
- **desc**: (`string|fun():string`) description **_(required for non-groups)_**
- **group**: (`string|fun():string`) group name **_(optional)_**
- **mode**: (`string|string[]`) mode **_(optional, defaults to `"n"`)_**
- **cond**: (`boolean|fun():boolean`) condition to enable the mapping **_(optional)_**
- **hidden**: (`boolean`) hide the mapping **_(optional)_**
- **icon**: (`string|wk.Icon|fun():(wk.Icon|string)`) icon spec **_(optional)_**
- **proxy**: (`string`) proxy to another mapping **_(optional)_**
- **expand**: (`fun():wk.Spec`) nested mappings **_(optional)_**
- `buf` limits the mapping to a buffer. Use `0` for the current buffer or pass
  a buffer number. Existing specs can also use `buffer`.
- any other option valid for `vim.keymap.set`. These are only used for creating mappings.

When `desc`, `group`, or `icon` are functions, they are evaluated when the popup
is drawn. Keep these callbacks inexpensive. Use `<lt>` in a key sequence for
a literal less-than sign, for example `<leader><lt>x`.

A buffer-local spec takes precedence over a global description for the same
keys. Wiping the buffer releases its local specs. Renaming the buffer keeps
them. The `show({ global = false })` filter uses binding scope even when
`mapleader` and `maplocalleader` are identical.

When listing keymaps from `vim.fn.maplist()` or `nvim_buf_get_keymap()`,
use `require("which-key").is_trigger(map)` to identify internal prefix
callbacks. A user mapping can have the same description as a trigger.

Use `expand` for groups whose entries depend on the current editor state. It
returns a list of mappings with functions as their actions. The buffer picker
offers other listed buffers. The window picker offers other non-floating
windows, including those in other tabs. Both sort by displayed buffer name and
assign shortcuts in the order supplied. The default keys `0` through `9` show
up to ten targets. A longer list of distinct keys gives access to more.

Each dynamic group is evaluated once per popup session. Closing a displayed
target leaves its shortcut inactive. Reopen the group to refresh the list.
Multi-key entries such as `{ "ab", callback, desc = "Select" }` run the
callback after both keys. Use functions for these actions. Normal static
mappings can also use command strings. Avoid circular `proxy` chains.
`:checkhealth which-key` reports cycles in registered prefixes.

```lua
local wk = require("which-key")
local expand = require("which-key.extras").expand

wk.add({
  {
    "<leader>b",
    group = "Buffers",
    expand = function()
      return expand.buf({ "a", "s", "d", "f" }) -- up to four other buffers
    end,
  },
  { "<leader>w", group = "Windows", expand = expand.win },
  { "<leader>v", group = "Window commands", proxy = "<c-w>" },
  {
    mode = { "n", "x" }, -- both children inherit Normal and Visual mode
    { "<leader>hi", "<cmd>help index<cr>", desc = "Command index" },
    { "<leader>hk", "<cmd>help key-notation<cr>", desc = "Key notation" },
  },
})
```

## 🎯 Triggers

By default, `opts.triggers` contains `{ "<auto>", mode = "nxso" }`. WhichKey
installs prefix keymaps in Normal (`n`), Visual (`x`) and Select (`s`) modes.
It also opens on `ModeChanged` in Visual and Operator-pending (`o`) modes.
Use `opts.triggers` to choose the modes and prefixes.

Counts and named registers carry through a Normal or Visual prefix. With a
Visual mapping on `<leader>M`, type `Vj"a5<leader>M` to call it on two lines
with `v:register` set to `a` and `v:count` set to 5. The selection stays active
until the mapping changes it. After an operator, Neovim combines the counts
itself. For example, `2d3w` deletes six words.

WhichKey schedules its input loop so later `ModeChanged` handlers can update
the statusline while you pause after `v` or `d`. If you already typed a motion,
Neovim handles it. Changing mode, buffer or window, stopping WhichKey, or
opening another session cancels the pending start.

> [!NOTE]
> WhichKey preserves existing keymaps. To open the popup on a built-in prefix
> that automatic triggers skip, add that prefix explicitly.
>
> ```lua
>  triggers = {
>    { "<auto>", mode = "nxso" },
>    { "a", mode = { "n", "v" } },
>  }
> ```

> [!TIP]
> To manually setup triggers, you can set `opts.triggers` to:
>
> ```lua
>  triggers = {
>    { "<leader>", mode = { "n", "v" } },
>  }
> ```

`opts.defer` controls when the popup becomes visible. Returning `true` keeps
it hidden until you type a prefix with more choices. This is the default
for linewise and blockwise Visual mode. With the example below, pausing
after `y` keeps the popup hidden and pausing after `ya` shows text objects.

> [!TIP]
> Defer some operators:
>
> ```lua
> ---@param ctx { mode: string, operator?: string }
> defer = function(ctx)
>   if ctx.operator == "d" or ctx.operator == "y" then
>     return true
>   end
>   return vim.tbl_contains({ "<C-V>", "V" }, ctx.mode)
> end,
> ```

## 🎨 Icons

> [!note]
> For full support, you need to install either [mini.icons](https://github.com/nvim-mini/mini.icons) or [nvim-web-devicons](https://github.com/nvim-tree/nvim-web-devicons)

There's multiple ways to set icons for your keymaps:

- if you use lazy.nvim, then some icons will be autodetected for keymaps belonging to certain plugins.
- custom rules to decide what icon to use
- in your mapping spec, you can specify what icon to use at any level, so at the node for `<leader>g` for example, to apply to all git keymaps.

The `icon` attribute of a mapping can be a `string`, which will be used as the actual icon,
or an `wk.Icon` object, which can have the following attributes:

- `icon` (`string`): the icon to use **_(optional)_**
- `hl` (`string`): the highlight group to use for the icon **_(optional)_**
- `color` (`string`): the color to use for the icon **_(optional)_**
  valid colors are: `azure`, `blue`, `cyan`, `green`, `grey`, `orange`, `purple`, `red`, `yellow`
- `cat` (`string`): the category of the icon **_(optional)_**
  valid categories are: `file`, `filetype`, `extension`
- `name` (`string`): the name of the icon in the specified category **_(optional)_**

> [!TIP]
> If you'd rather not use icons, you can disable them
> by setting `opts.icons.mappings` to `false`.

## 🚀 Usage

Use `:WhichKey` to browse Normal-mode mappings in the current buffer. To
open at a prefix, pass the mode and the keys, for example
`:WhichKey n <leader>f`. From Lua, the equivalent call is
`require("which-key").show({ mode = "n", keys = "<leader>f" })`.

If a binding is missing, run `:verbose nmap <leader>fi` (substitute your
binding) in the buffer where you expect it. Neovim shows the active Normal-mode
mapping and where it was set. Use `:checkhealth which-key` to inspect mapping
spec errors, duplicates, and overlapping prefixes.

When the **WhichKey** popup is open, you can use the following key bindings (they are also displayed at the bottom of the screen):

- hit one of the keys to open a group or execute a key binding
- `<esc>` to cancel and close the popup
- `<bs>` go up one level
- `<c-d>` scroll down
- `<c-u>` scroll up

## Troubleshooting

- **A prefix runs immediately.** Inspect it with `:verbose nmap <leader>f`.
  For a prefix that is also a mapping, check `:set timeout? timeoutlen?`
  and the mapping's `nowait` flag. The popup `delay` controls when choices
  appear. Neovim's mapping timeout controls when an ambiguous binding runs.
- **A trigger is missing.** Check both the prefix and its longer mappings
  in the affected buffer. WhichKey preserves existing user bindings. Use
  `:WhichKey n <leader>f` to browse the prefix directly.
- **Only some buffers are affected.** Inspect `:setlocal filetype? buftype?`
  and compare them with `disable.ft` and `disable.bt`. Changing either option
  to a disabled value removes existing triggers from that buffer.
  After a language server attaches, pause at the leader in the editing
  window. Its hints should return even if a floating preview changed buffers.
- **Dynamic choices look stale.** Reopen the popup and check the table
  returned by `expand`. Give each choice a distinct shortcut and a function.
- **Collecting a bug report.** Set `debug = true` in `setup`, restart,
  reproduce the issue and run `:checkhealth which-key`. The most recent
  200 events stay in memory until exit. WhichKey no longer writes `wk.log`
  or records keystrokes. Health reports can still contain your mappings
  and paths. Redact private details before sharing. Check old project
  directories for logs created by previous versions.

## 🐙 Hydra Mode

Hydra mode is a special mode that keeps the popup open until you hit `<esc>`.

```lua
-- Show hydra mode for changing windows
require("which-key").show({
  keys = "<c-w>",
  loop = true, -- this will keep the popup open until you hit <esc>
})
```

## 🔥 Plugins

Four built-in plugins are included with **WhichKey**.

### Presets

Enable descriptions for built-in commands with `plugins.presets`. The groups
are `motions`, `text_objects`, `operators`, `windows`, `nav`, `z` and `g`.

### Marks

Press the backtick or `'` to list buffer-local and global marks.

![Marks](https://github.com/user-attachments/assets/43fb0874-7f79-4521-aee9-03e2b0841758)

### Registers

Press `"` in Normal or Visual mode, or `<C-r>` in Insert or Command-line mode.
The preview formats up to 512 bytes of each register, keeping UTF-8
characters intact. Selecting a register uses its full contents. With OSC 52,
the popup skips terminal clipboard previews to avoid a clipboard request.

![Register previews](https://github.com/user-attachments/assets/d8077dcb-56fb-47b0-ad9e-1aba5db16950)

### Spelling

Press `z=` on a word to choose a spelling suggestion in the popup.

![Spelling suggestions](https://github.com/user-attachments/assets/102c7963-329a-40b9-b0a8-72c8656318b7)

## 🎨 Colors

The table below shows all the highlight groups defined for **WhichKey** with their default link.

<!-- colors:start -->

| Highlight Group | Default Group | Description |
| --- | --- | --- |
| **WhichKey** | ***Function*** |  |
| **WhichKeyBorder** | ***FloatBorder*** | Border of the which-key window |
| **WhichKeyDesc** | ***Identifier*** | description |
| **WhichKeyGroup** | ***Keyword*** | group name |
| **WhichKeyIcon** | ***@markup.link*** | icons |
| **WhichKeyIconAzure** | ***Function*** |  |
| **WhichKeyIconBlue** | ***DiagnosticInfo*** |  |
| **WhichKeyIconCyan** | ***DiagnosticHint*** |  |
| **WhichKeyIconGreen** | ***DiagnosticOk*** |  |
| **WhichKeyIconGrey** | ***Normal*** |  |
| **WhichKeyIconOrange** | ***DiagnosticWarn*** |  |
| **WhichKeyIconPurple** | ***Constant*** |  |
| **WhichKeyIconRed** | ***DiagnosticError*** |  |
| **WhichKeyIconYellow** | ***DiagnosticWarn*** |  |
| **WhichKeyNormal** | ***NormalFloat*** | Normal text in the WhichKey window |
| **WhichKeySeparator** | ***Comment*** | the separator between the key and its description |
| **WhichKeyTitle** | ***FloatTitle*** | Title of the which-key window |
| **WhichKeyValue** | ***Comment*** | values by plugins (like marks, registers, etc) |

<!-- colors:end -->
