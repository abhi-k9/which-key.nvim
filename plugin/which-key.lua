-- Give the user's config or plugin manager time to call setup(opts) before
-- falling back to defaults. setup() marks the request even if VimEnter is pending.
vim.defer_fn(function()
  local wk = require("which-key")
  if not wk.did_setup then
    wk.setup()
  end
end, 500)
