local State = require("which-key.state")

describe("focus loss", function()
  it("does not send Escape after the waiting session stops", function()
    local original = vim.api.nvim_input
    local input = {}
    vim.api.nvim_input = function(keys)
      input[#input + 1] = keys
      return #keys
    end
    State.state = {}
    vim.api.nvim_exec_autocmds("FocusLost", {})
    State.stop()
    -- Let the five-second focus timer fire after its original session has ended.
    vim.wait(5100, function()
      return #input > 0
    end)
    vim.api.nvim_input = original
    assert.same({}, input)
  end)
end)

describe("direct mappings", function()
  it("finishes the session when its initial node is a leaf", function()
    vim.keymap.set("n", "<F11>", function() end, { buffer = true })
    local executed = State.start({ mode = "n", keys = "<F11>" })
    local active = State.state ~= nil
    State.stop()
    vim.api.nvim_feedkeys("", "x", false)
    vim.keymap.del("n", "<F11>", { buffer = true })
    assert.is_true(executed)
    assert.is_false(active)
  end)
end)
