---@class wk.Config: wk.Opts
---@field triggers {mappings: wk.Mapping[], modes: table<string,boolean>}
local M = {}

M.version = "3.17.0" -- x-release-please-version

local defaults = require("which-key.defaults")

M.loaded = false

---@type wk.Mapping[]
M.mappings = {}
---@type table<number, wk.Mapping[]>
M.local_mappings = {}
local sequence = 0

---@type wk.Opts
M.options = nil

---@type {opt:string, msg:string}[]
M.issues = {}

local min_version = "0.12.0"

--- Health checks write to their report. Interactive entry points notify once.
---@param report? fun(message: string)
---@return boolean
function M.check_version(report)
  if vim.fn.has("nvim-" .. min_version) == 1 then
    return true
  end
  local message = "which-key.nvim requires Neovim >= " .. min_version
  if report then
    report(message)
  else
    vim.notify_once(message, vim.log.levels.ERROR)
  end
  return false
end

-- Both public entry points can run before VimEnter or the scheduled callback.
function M.ensure_loaded()
  if M.loaded then
    return
  end
  if not rawget(M, "options") then
    require("which-key").setup()
  end
  local Util = require("which-key.util")

  M.issues = require("which-key.validate")(M.options)
  if #M.issues > 0 then
    Util.warn({
      "There are issues with your config.",
      "Use `:checkhealth which-key` to find out more.",
    }, { once = true })
  end

  for k, v in pairs(M.options.keys) do
    M.options.keys[k] = Util.norm(v)
  end

  if M.options.debug then
    Util.debug("\n\nDebug Started for v" .. M.version)
    if package.loaded.lazy then
      local Git = require("lazy.manage.git")
      local plugin = require("lazy.core.config").plugins["which-key.nvim"]
      if plugin then
        Util.debug(vim.inspect(Git.info(plugin.dir)))
      end
    end
  end

  local wk = require("which-key")

  -- From here on, add() can parse specs immediately, including registrations made by plugins.
  wk.add = M.add

  if type(M.options.triggers) ~= "table" then
    ---@diagnostic disable-next-line: inject-field
    M.options.triggers = defaults.triggers
  end

  -- <auto> selects whole modes. Keep literal prefixes for Mode:attach() to look up in each tree.
  M.triggers = {
    mappings = require("which-key.mappings").parse(M.options.triggers),
    modes = {},
  }
  ---@param m wk.Mapping
  M.triggers.mappings = vim.tbl_filter(function(m)
    if m.lhs == "<auto>" then
      M.triggers.modes[m.mode] = true
      return false
    end
    return true
  end, M.triggers.mappings)

  -- load presets first so that they can be overridden by the user
  require("which-key.plugins").setup()

  -- process mappings queue
  for _, todo in ipairs(wk._queue) do
    M.add(todo.spec, todo.opts)
  end
  wk._queue = {}

  -- Apply opts.spec last so user entries can override presets and earlier registrations.
  M.add(M.options.spec)

  -- setup colors and start which-key
  require("which-key.colors").setup()
  require("which-key.events").setup(require("which-key.state"))

  M.loaded = true
end

---@param opts? wk.Opts
function M.setup(opts)
  if not M.check_version() then
    return
  end
  if M.loaded then
    return
  end
  opts = opts or {}
  local preset = opts.preset
  if preset == nil then
    preset = defaults.preset
  end
  local layout = preset and require("which-key.presets")[preset] or {}
  M.options = vim.tbl_deep_extend("force", {}, defaults, layout, opts)

  local _load = vim.schedule_wrap(M.ensure_loaded)

  -- Let startup mappings settle before building trees. The :WhichKey command below
  -- can call the same loader synchronously if it runs before this callback.
  if vim.v.vim_did_enter == 1 then
    _load()
  else
    vim.api.nvim_create_autocmd("VimEnter", { once = true, callback = _load })
  end

  vim.api.nvim_create_user_command("WhichKey", function(cmd)
    local mode, keys = cmd.args:match("^([nixsotc]?)%s*(.*)$")
    if not mode then
      return require("which-key.util").error("Usage: WhichKey [mode] [keys]")
    end
    if mode == "" then
      mode = "n"
    end
    require("which-key").show({ mode = mode, keys = keys })
  end, {
    nargs = "*",
  })
end

---@param opts? wk.Parse
---@param mappings wk.Spec
function M.add(mappings, opts)
  opts = vim.tbl_extend("force", { create = true }, opts or {})
  local Mappings = require("which-key.mappings")
  local affected = {}
  for _, km in ipairs(Mappings.parse(mappings, opts)) do
    local buf = km.buffer or 0
    local list = M.mappings
    if buf ~= 0 then
      M.local_mappings[buf] = M.local_mappings[buf] or {}
      list = M.local_mappings[buf]
    end
    sequence = sequence + 1
    km.idx = sequence
    list[#list + 1] = km
    if M.loaded then
      affected[buf] = affected[buf] or {}
      affected[buf][km.mode] = true
    end
  end
  if next(affected) then
    require("which-key.buf").invalidate(affected)
  end
end

return setmetatable(M, {
  __index = function(_, k)
    if rawget(M, "options") == nil then
      M.setup()
    end
    local opts = rawget(M, "options")
    return k == "options" and opts or opts[k]
  end,
})
