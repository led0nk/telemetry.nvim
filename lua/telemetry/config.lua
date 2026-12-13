local M = {}

local opts = {}

function M.setup(user_opts)
  opts = user_opts or {}
end

-- Returns valid, deduplicated source tables (global first, dev sources later).
function M.sources()
  local out = {}
  local seen = {}
  for _, src in ipairs(opts.sources or {}) do
    if type(src) == "table" and src.type and src.name and src.url then
      local key = src.type .. ":" .. src.name
      if not seen[key] then
        seen[key] = true
        out[#out + 1] = src
      end
    end
  end
  -- project-local dev sources are added in task 2 (config.resolve)
  return out
end

return M
