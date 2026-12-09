-- Give the user's config or plugin manager time to call setup(opts) before
-- falling back to defaults. setup() marks the request even if VimEnter is pending.
local timer = (vim.uv or vim.loop).new_timer()
timer:start(
  500,
  0,
  vim.schedule_wrap(function()
    local wk = require("which-key")
    if not wk.did_setup then
      wk.setup()
    end
  end)
)
