local validate = require("which-key.validate")

describe("startup", function()
  it("can show a mapping before scheduled setup runs", function()
    -- Use a clean child process so no suite hooks have already loaded the plugin.
    local code = [[
      local wk = require("which-key")
      local calls = 0
      wk.add({ { "<F11>", function() calls = calls + 1 end, desc = "queued" } })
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
end)
