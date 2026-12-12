local Docs = require("lazy.docs")

local M = {}

function M.update()
  -- The marked config and colors sections in README.md come from the Lua
  -- sources. Keep prose outside those markers when editing the README.
  local config = Docs.extract("lua/which-key/defaults.lua", "\n(--@class wk%.Opts.-\n})")
  config = config:gsub("%s*debug = false.\n", "\n")
  Docs.save({
    config = config,
    colors = Docs.colors({
      modname = "which-key.colors",
      path = "lua/which-key/colors.lua",
      name = "WhichKey",
    }),
  })
end

M.update()
print("Updated docs")

return M
