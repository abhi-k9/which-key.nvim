local validate = require("which-key.validate")

describe("startup", function()
  it("can show a mapping before scheduled setup runs", function()
    -- Use a clean child process so no suite hooks have already loaded the plugin.
    local code = [[
      local wk = require("which-key")
      local calls = 0
      wk.add({ { "<F11>", function() calls = calls + 1 end, desc = "queued" } })
      local function callbacks()
        return #vim.api.nvim_get_autocmds({ event = "VimEnter" })
      end
      local before = callbacks()
      for _ = 1, 20 do wk.setup() end
      assert(callbacks() <= before + 1)
      wk.setup({ spec = { { "<F12>", function() calls = calls + 1 end, desc = "configured" } } })
      wk.show("<F11>")
      vim.api.nvim_feedkeys("", "x", false)
      vim.cmd("WhichKey n <F12>")
      vim.api.nvim_feedkeys("", "x", false)
      assert(calls == 2)
    ]]
    local result = vim
      .system(
        { vim.v.progpath, "--clean", "--headless", "--cmd", "set rtp^=.", "-l", "-" },
        { stdin = code, text = true, timeout = 5000 }
      )
      :wait()
    assert.equal(0, result.code, result.stderr)
  end)

  it("reports invalid trigger types and obsolete keys independently", function()
    assert.equal(2, #validate({ triggers = false, ignore_missing = true }))
    assert.same({}, validate(require("which-key.defaults")))
  end)

  it("limits debugging to in-memory events without recording typed text", function()
    local code = [[
      local cwd = vim.uv.cwd()
      local dir = vim.fn.tempname()
      vim.fn.mkdir(dir, "p")
      vim.opt.rtp:prepend(cwd)
      vim.api.nvim_set_current_dir(dir)
      local listeners = vim.on_key()
      local wk = require("which-key")
      wk.setup({ debug = true, spec = { { ";secret", "<cmd>pwd<cr>" } } })
      require("which-key.config").ensure_loaded()
      vim.api.nvim_feedkeys("iprivate-input" .. vim.keycode("<Esc>"), "nx", false)
      assert(vim.fn.filereadable("wk.log") == 0)
      assert(vim.on_key() == listeners)
      local util = require("which-key.util")
      local trace = table.concat(util.debug_log(), "\n")
      assert(trace ~= "" and not trace:find("secret") and not trace:find("private"))
      for i = 1, 300 do util.debug(tostring(i)) end
      local events = util.debug_log()
      assert(#events == 200 and events[200] == "300")
      vim.api.nvim_set_current_dir(cwd)
      vim.fn.delete(dir, "rf")
    ]]
    local result = vim
      .system({ vim.v.progpath, "--clean", "--headless", "-l", "-" }, { stdin = code, text = true, timeout = 5000 })
      :wait()
    assert.equal(0, result.code, result.stderr)
  end)
end)
