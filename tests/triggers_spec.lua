local Buf = require("which-key.buf")
local Config = require("which-key.config")
local Triggers = require("which-key.triggers")

describe("trigger ownership", function()
  local buf, disable
  local function lookup(keys)
    return vim.fn.maparg(keys or ";", "n", false, true)
  end
  local function refresh()
    local mode = Buf.get({ mode = "n", update = true })
    assert(vim.wait(500, function()
      return not Triggers.suspended[mode]
    end))
    return mode
  end
  before_each(function()
    disable = Config.disable
    buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_set_current_buf(buf)
    vim.keymap.set("n", ";q", function() end, { buf = buf })
    refresh()
    assert.is_true(Triggers.owns(lookup()))
  end)
  after_each(function()
    Config.options.disable = disable
    vim.api.nvim_buf_delete(buf, { force = true })
  end)

  it("identifies installed callbacks across the public keymap APIs", function()
    local wk = require("which-key")
    local actual = lookup()
    local function found(maps)
      for _, map in ipairs(maps) do
        if map.callback == actual.callback then
          return wk.is_trigger(map)
        end
      end
    end
    assert.is_true(wk.is_trigger(actual))
    assert.is_true(found(vim.fn.maplist()))
    assert.is_true(found(vim.api.nvim_buf_get_keymap(buf, "n")))
    assert.is_false(wk.is_trigger({ desc = actual.desc }))
  end)

  it("restores a deleted trigger on refresh", function()
    vim.keymap.del("n", ";", { buf = buf })
    refresh()
    assert.is_true(Triggers.owns(lookup()))
  end)

  it("preserves a replacement even if its description matches the old trigger", function()
    local cb = function() end
    vim.keymap.set("n", ";", cb, { buf = buf, desc = "which-key-trigger" })
    refresh()
    Buf.clear({ buf = buf })
    assert.equal(cb, lookup().callback)
  end)

  it("preserves a replacement Nop mapping on detach", function()
    vim.keymap.set("n", ";", "<Nop>", { buf = buf, desc = "disabled" })
    Buf.clear({ buf = buf })
    assert.equal("disabled", lookup().desc)
  end)

  it("removes triggers when filetype is disabled and restores them on re-enable", function()
    Config.options.disable = { ft = { "skip" }, bt = {} }
    vim.bo.filetype = "skip"
    assert.same(vim.empty_dict(), lookup())
    vim.bo.filetype = "lua"
    assert(vim.wait(500, function()
      return Triggers.owns(lookup())
    end))
  end)

  it("detaches on a buftype change", function()
    Config.options.disable = { ft = {}, bt = { "nowrite" } }
    vim.bo.buftype = "nowrite"
    -- OptionSet may be suppressed by Neovim during startup in -l mode.
    vim.api.nvim_exec_autocmds("OptionSet", { pattern = "buftype" })
    assert.same(vim.empty_dict(), lookup())
  end)

  it("distinguishes zero from one in Neovim's nowait flags", function()
    for _, enabled in ipairs({ false, true }) do
      vim.keymap.set("n", "ax", function() end, { buf = buf, nowait = enabled })
      vim.keymap.set("n", "axbc", function() end, { buf = buf })
      local mode = refresh()
      assert.equal(enabled, mode.tree:find("axb"):has_nowait_ancestor())
      assert.equal(not enabled, Triggers.owns(lookup("axb")))
    end
  end)
end)
