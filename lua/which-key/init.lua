---@class wk
---@field private _queue {spec: wk.Spec, opts?: wk.Parse}[]
local M = {}

M._queue = {}
M.did_setup = false

--- Open the popup at a key prefix in the current mode, or pass a filter to select a mode and prefix.
---@param opts? wk.Filter|string
function M.show(opts)
  if not require("which-key.config").check_version() then
    return
  end
  require("which-key.config").ensure_loaded()
  opts = type(opts) == "string" and { keys = opts } or vim.tbl_extend("force", {}, opts or {})
  if opts.delay == nil then
    opts.delay = 0
  end
  -- A manual show already has its prefix. Count the mapping timeout as elapsed
  -- so a prefix shared by a binding and a group can open for browsing.
  opts.waited = vim.o.timeoutlen
  ---@diagnostic disable-next-line: param-type-mismatch
  if not require("which-key.state").start(opts) then
    require("which-key.util").warn(
      "No mappings found for mode `" .. (opts.mode or "n") .. "` and keys `" .. (opts.keys or "") .. "`"
    )
  end
end

---@param opts? wk.Opts
function M.setup(opts)
  M.did_setup = true
  require("which-key.config").setup(opts)
end

--- Identify internal prefix maps without loading the plugin or matching a user-editable description.
---@param mapping table Entry returned by maplist(), maparg() or nvim_buf_get_keymap().
---@return boolean
function M.is_trigger(mapping)
  local triggers = package.loaded["which-key.triggers"]
  return triggers ~= nil and triggers.owns(mapping)
end

--- Use add() with the current mapping spec for new bindings.
---@deprecated
---@param mappings wk.Spec
---@param opts? wk.Mapping
function M.register(mappings, opts)
  mappings = vim.tbl_extend("force", {}, mappings, opts or {})
  M.add(mappings, { version = 1 })
end

--- Keep early registrations in order until setup installs the live add function and drains this queue.
---@param mappings wk.Spec
---@param opts? wk.Parse
function M.add(mappings, opts)
  table.insert(M._queue, { spec = mappings, opts = opts })
end

return M
