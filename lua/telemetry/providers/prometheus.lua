-- Prometheus provider: instant queries over the PromQL HTTP API.
local M = {}

local ui = require("telemetry.ui")
local http = require("telemetry.http")

function M.metadata()
  return { type = "prometheus", description = "Instant metric queries (PromQL HTTP API)" }
end

-- data.result → lines; handles both "vector" (with labelsets) and "scalar".
function M.render_query_result(json)
  local data = type(json) == "table" and json.data or nil
  if not data or data.result == nil then
    return {}
  end
  if data.resultType == "scalar" then
    local val = data.result[2]
    return val ~= nil and { string.format("scalar  %s", tostring(val)) } or {}
  end
  local lines = {}
  for i, r in ipairs(data.result or {}) do
    local parts = {}
    for k, v in pairs(r.metric or {}) do
      if k ~= "__name__" then
        parts[#parts + 1] = k .. "=" .. v
      end
    end
    table.sort(parts)
    local labels = #parts > 0 and "{" .. table.concat(parts, ",") .. "}" or ""
    if r.value then
      lines[i] = string.format("%s%s  %s", (r.metric or {}).__name__ or "", labels, r.value[2])
    end
  end
  return lines
end

function M.open(ctx)
  local source = ctx.source
  ui.choose_window(function(range)
    ctx.range = range
    local ok, body, err = http.get(source, "/api/v1/label/__name__/values", {
      start = range.from,
      ["end"] = range.to,
    })
    if not ok then
      ui.error(err)
      return
    end
    local items = {}
    for _, name in ipairs(body.data or {}) do
      items[#items + 1] = { text = name, value = name }
    end
    ui.picker("metric name", items, function(name)
      M.instant_query(ctx, name)
    end)
  end)
end

function M.instant_query(ctx, query)
  -- carries ctx + query so <R> in the result buffer re-runs exactly this
  local ok, body, err = http.get(ctx.source, "/api/v1/query", { query = query, time = ctx.range.to })
  if not ok then
    ui.error(err)
    return
  end
  ui.show_result({
    source_name = ctx.source.name .. "/prom",
    header = string.format("query=%s | window=%s | source=%s", query, ctx.range.label, ctx.source.name),
    lines = M.render_query_result(body),
    refetch = function()
      M.instant_query(ctx, query)
    end,
  })
end

return M
