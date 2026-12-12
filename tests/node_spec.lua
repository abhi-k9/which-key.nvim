local Expand = require("which-key.expand")
local Tree = require("which-key.tree")

describe("expanded nodes", function()
  it("resolves a dynamic subtree once per session and preserves parent links", function()
    local tree, calls = Tree.new(), 0
    tree:add({
      mode = "n",
      lhs = ";d",
      expand = function()
        calls = calls + 1
        return { { "ab", function() end, desc = "choice" } }
      end,
    }, true)
    local snapshot = {}
    local parent = tree:find(";d")
    assert.equal(1, parent:count(snapshot))
    assert.equal(1, #parent:children(snapshot))
    local leaf = tree:find(";dab", { expand = true, snapshot = snapshot })
    assert.equal(parent, leaf.parent.parent)
    assert.equal(";dab", leaf.keys)
    assert.equal("function", type(leaf.action))
    assert.equal(1, calls)
    assert.equal(1, parent:count({}))
    assert.equal(2, calls)
    assert.is_nil(tree:find(";dab"))
  end)

  it("detects direct, indirect and ancestor proxy cycles", function()
    local tree = Tree.new()
    for lhs, target in pairs({ a = "a", b = "c", c = "b", de = "d", fx = "g", gy = "f" }) do
      tree:add({ mode = "n", lhs = lhs, proxy = target }, true)
    end
    for _, lhs in ipairs({ "a", "b", "c", "de", "fx", "gy" }) do
      assert.matches("Circular proxy", Expand.proxy_error(tree:find(lhs)))
    end
  end)

  it("prefers real children to borrowed keys and preserves target paths", function()
    local tree = Tree.new()
    tree:add({ mode = "n", lhs = "a", proxy = "b" }, true)
    for _, lhs in ipairs({ "ax", "bx", "by" }) do
      tree:add({ mode = "n", lhs = lhs })
    end
    assert.equal("ax", tree:find("ax", { expand = true }).keys)
    assert.equal("by", tree:find("ay", { expand = true }).keys)
  end)
end)
