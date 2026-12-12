-- The v1 register() syntax gets each lhs from the enclosing dictionary.
local M = {}

function M.child(parser, spec, key, children)
  if not parser:expect(spec, key, { "string", "table" }) then
    return
  end
  local value = spec[key]
  local child = type(value) == "string" and { desc = value } or vim.tbl_extend("force", {}, value)
  child.prefix = (spec.prefix or "") .. key
  children[#children + 1] = child
end

-- Positional fields in legacy mappings are { rhs, description }.
function M.binding(parser, spec, mapping)
  local count = #spec
  if mapping.expr and mapping.replace_keycodes == nil then
    mapping.replace_keycodes = false
  end
  if count == 1 then
    if parser:expect(spec, 1, "string") then
      if mapping.desc then
        parser:warn("overwriting desc", spec)
      end
      mapping.desc = spec[1] --[[@as string]]
    end
  elseif count == 2 then
    if parser:expect(spec, 1, { "string", "function" }) and parser:expect(spec, 2, "string") then
      if mapping.desc then
        parser:warn("overwriting desc", spec)
      end
      mapping.rhs = spec[1] --[[@as string]]
      mapping.desc = spec[2] --[[@as string]]
    end
  elseif count > 2 then
    parser:error("expected 1 or 2 elements, got " .. count, spec)
  end
end

return M
