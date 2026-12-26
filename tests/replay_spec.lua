local child = require("mini.test").new_child_neovim()

describe("mapping replay", function()
  before_each(function()
    child.start()
    child.api.nvim_ui_attach(100, 30, { rgb = true })
    child.lua([[
      vim.opt.rtp:prepend(vim.uv.cwd())
      vim.g.mapleader = " "
      vim.o.timeoutlen = 100
      vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.fn["repeat"]({ "one two three four five six seven" }, 10))
      hits = {}
      local function record()
        hits[#hits + 1] = { vim.fn.mode(1), vim.v.count, vim.v.register, vim.fn.line("v"), vim.fn.line(".") }
      end
      vim.keymap.set({ "n", "x" }, "<leader>M", record, { desc = "record" })
      vim.keymap.set("x", "<leader>mm", "<leader>M", { remap = true, buffer = 0 })
      -- Keep the leading register in the same command as the tested prefix.
      -- A separate register popup would suspend all triggers for this batch.
      require("which-key").setup({ delay = 0, plugins = { registers = false } })
      require("which-key.config").ensure_loaded()
      function ready(mode)
        return require("which-key").is_trigger(vim.fn.maparg("<leader>", mode, false, true))
      end
    ]])
  end)

  after_each(function()
    child.stop()
  end)

  local function wait_for(expr)
    assert(
      vim.wait(2000, function()
        return not child.is_blocked() and child.lua_get(expr)
      end, 10),
      expr
    )
  end

  -- Let Neovim finish the motion and reattach the prefix. A single batch
  -- can bypass WhichKey altogether via the pending-input guard.
  local function select_rows(keys)
    child.api.nvim_input(keys)
    wait_for([[vim.fn.line(".") > 1 and ready("x")]])
  end

  for _, mode in ipairs({ "v", "V", "<C-v>" }) do
    it("replays a count and register once after a " .. mode .. " motion", function()
      select_rows(mode .. "j")
      child.api.nvim_input('"a5 ')
      wait_for([[require("which-key.state").state ~= nil]])
      child.api.nvim_input("M")
      wait_for("#hits > 0")
      assert.same({ { vim.keycode(mode), 5, "a", 1, 2 } }, child.lua_get("hits"))
      assert.equal(vim.keycode(mode), child.fn.mode(1))
    end)
  end

  it("keeps selection and mapping counts separate through a delayed local remap", function()
    select_rows("2V2j")
    child.api.nvim_input("5 m")
    vim.wait(150) -- exceed timeoutlen while waiting in the nested group
    child.api.nvim_input("m")
    wait_for("#hits > 0")
    assert.same({ { "V", 5, '"', 1, 4 } }, child.lua_get("hits"))
  end)

  it("leaves a batched Visual command to Neovim", function()
    child.api.nvim_input("Vj5 M")
    wait_for("#hits > 0")
    assert.same({ { "V", 5, '"', 1, 2 } }, child.lua_get("hits"))
  end)

  it("keeps both counts on the original operator when the motion arrives later", function()
    child.lua([[
      vim.keymap.set("o", ";m", "w")
      vim.keymap.set("n", ";m", function() wrong_mode = true end)
    ]])
    child.api.nvim_input('"b2d')
    wait_for([[require("which-key.state").state ~= nil]])
    child.api.nvim_input("3")
    vim.wait(150) -- allow pending triggers to reattach before the motion
    child.api.nvim_input(";")
    vim.wait(30)
    child.api.nvim_input("m")
    wait_for([[vim.fn.mode() == "n"]])
    assert.is_false(child.lua_get("wrong_mode == true"))
    assert.equal("one two three four five six ", child.fn.getreg("b"))
    assert.equal("seven", child.api.nvim_get_current_line())
  end)

  it("discards an abandoned prefix before the next Normal mapping", function()
    select_rows("Vj")
    child.api.nvim_input('"a5 <Esc>')
    wait_for([[vim.fn.mode() == "n" and ready("n")]])
    child.api.nvim_input('"b3 M')
    wait_for("#hits > 0")
    assert.same({ { "n", 3, "b", 2, 2 } }, child.lua_get("hits"))
  end)
end)
