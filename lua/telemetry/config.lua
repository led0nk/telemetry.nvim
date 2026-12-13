local M = {}

local DEV_FILE = ".telemetry.lua"

local opts = {}

function M.setup(user_opts)
  opts = user_opts or {}
end

local function is_source(src)
  return type(src) == "table" and type(src.type) == "string" and type(src.name) == "string"
    and type(src.url) == "string" and src.url ~= ""
end

local function read_dev_file()
  local found = vim.fs.find(DEV_FILE, {
    upward = true,
    path = vim.fn.getcwd(),
    stop = os.getenv("HOME") or "/",
  })
  if not found or #found == 0 then
    return nil, nil
  end
  local path = found[1]
  local chunk, load_err = loadfile(path)
  if not chunk then
    return nil, string.format("%s: %s", path, load_err)
  end
  local ok, list = pcall(chunk)
  if not ok then
    return nil, string.format("%s: %s", path, list)
  end
  if type(list) ~= "table" then
    return nil, string.format("%s: must return a list of sources", path)
  end
  return list, nil
end

-- Global sources first, then project-local dev sources. A broken dev file
-- comes back as a notice entry instead of an error (see Review Focus 5).
function M.resolve()
  local out = {}
  local seen = {}

  local function push(src, dev)
    if type(src) ~= "table" or not is_source(src) then
      return
    end
    src = vim.deepcopy(src)
    src.dev = dev or nil
    local key = src.type .. ":" .. src.name
    if not seen[key] then
      seen[key] = true
      out[#out + 1] = src
    end
  end

  for _, src in ipairs(opts.sources or {}) do
    push(src, false)
  end

  local list, err = read_dev_file()
  if err then
    out[#out + 1] = { type = "notice", name = "dev source error", message = err }
  elseif list then
    for _, src in ipairs(list) do
      push(src, true)
    end
  end

  return out
end

M.sources = M.resolve

return M
