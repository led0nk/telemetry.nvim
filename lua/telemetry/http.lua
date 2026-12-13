-- GET-only HTTP on top of plenary.curl. ok=true → (true, body, nil),
-- ok=false → (false, nil, one-line reason) — every caller relies on this shape.
local M = {}

local curl = require("plenary.curl")

local TIMEOUT_MS = 10000

local function build_url(source, path, params)
  local url = source.url .. path
  local parts = {}
  for k, v in pairs(params or {}) do
    parts[#parts + 1] = k .. "=" .. vim.uri_encode(tostring(v))
  end
  if #parts > 0 then
    url = url .. (url:find("?", 1, true) and "&" or "?") .. table.concat(parts, "&")
  end
  return url
end

local function decode(body)
  if type(body) ~= "string" or body == "" or not body:match("^%s*[%[{]") then
    return body
  end
  local ok, json = pcall(vim.json.decode, body)
  return ok and json or body
end

function M.get(source, path, params)
  local url = build_url(source, path, params)
  local ok, resp = pcall(curl.get, {
    url = url,
    headers = vim.tbl_extend("force", source.headers or {}, {
      ["User-Agent"] = "telemetry.nvim/0.1.0",
    }),
    insecure = source.insecure == true,
    timeout = TIMEOUT_MS,
  })
  if not ok then
    return false, nil, string.format("unreachable: %s (%s)", url, tostring(resp):match("[^\n]+"))
  end
  local status = resp.status
  if not status then
    return false, nil, "unreachable: " .. url
  end
  if status < 200 or status >= 300 then
    return false, nil, string.format("%s -> HTTP %d", url, status)
  end
  return true, decode(resp.body), nil
end

return M
