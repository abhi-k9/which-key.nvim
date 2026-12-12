local Tree = require("which-key.tree")

describe("mapping trees", function()
  it("visits parents before descendants and allows pruning", function()
    local tree = Tree.new()
    for _, lhs in ipairs({ "abc", "bc", "cc" }) do
      tree:add({ lhs = lhs, mode = "n" })
    end
    local seen, depth = {}, 0
    tree:walk(function(node)
      assert(#node.path >= depth)
      depth = #node.path
      seen[node.keys] = true
      return node.keys ~= "a"
    end)
    assert.same({ a = true, b = true, c = true, bc = true, cc = true }, seen)
  end)

  it("discards duplicate records on each rebuild", function()
    local tree = Tree.new()
    for _ = 1, 100 do
      tree:clear()
      assert.same({}, tree.dups)
      tree:add({ lhs = "ab", mode = "n", rhs = "<Nop>" }, true)
      tree:add({ lhs = "ab", mode = "n", desc = "test" }, true)
      assert.equal(2, vim.tbl_count(tree.dups["n:ab"]))
    end
    assert.same({}, Tree.new().dups)
  end)
end)
