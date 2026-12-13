-- Loki provider: browse label → value → stream → log lines.
-- Loki takes start/end in nanoseconds; that conversion happens only here.
local M = {}

local ui = require("telemetry.ui")
local http = require("telemetry.http")

function M.metadata()
  return { type = "loki", description = "Browse log streams by label (Loki HTTP API)" }
end

local NS = 1000000000

function M.ns_range(range)
  -- %.0f avoids scientific notation (Loki rejects it); float precision is
  -- enough for log timestamps
  return { start = string.format("%.0f", range.from * NS), ["end"] = string.format("%.0f", range.to * NS) }
end

-- logql selector from a key + value: service_name="checkout"
function M.selector(key, value)
  return string.format("{%s=\"%s\"}", key, value)
end

-- data.result (resultType=streams) → "ts  line", newest first
function M.render_loki_result(json)
  local data = type(json) == "table" and json.data or nil
  if not data or not data.result then
    return {}
  end
  local rows = {}
  for _, stream in ipairs(data.result) do
    for _, sample in ipairs(stream.values or {}) do
      rows[#rows + 1] = { ns = tonumber(sample[1]), line = sample[2] }
    end
  end
  table.sort(rows, function(a, b)
    return a.ns > b.ns
  end)
  local out = {}
  for i, r in ipairs(rows) do
    out[i] = string.format("%s  %s", os.date("!%Y-%m-%d %H:%M:%S", math.floor((r.ns or 0) / NS)), r.line or "")
  end
  return out
end

function M.open(ctx)
  local source = ctx.source
  ui.choose_window(function(range)
    ctx.range = range
    local ok, labels_body, err = http.get(source, "/loki/api/v1/labels", M.ns_range(range))
    if not ok then
      ui.error(err)
      return
    end
    local label_items = {}
    for _, lbl in ipairs(labels_body.data or {}) do
      label_items[#label_items + 1] = { text = lbl, value = lbl }
    end
    ui.picker("label", label_items, function(key)
      local ok2, values_body, err2 = http.get(source, "/loki/api/v1/label/" .. key .. "/values", M.ns_range(range))
      if not ok2 then
        ui.error(err2)
        return
      end
      local value_items = {}
      for _, v in ipairs(values_body.data or {}) do
        value_items[#value_items + 1] = { text = v, value = v }
      end
      ui.picker(key .. " values", value_items, function(value)
        M.show_stream(ctx, M.selector(key, value))
      end)
    end)
  end)
end

function M.show_stream(ctx, query)
  local params = vim.tbl_extend("force", M.ns_range(ctx.range), {
    query = query,
    direction = "backward",
    limit = 1000,
  })
  local ok, body, err = http.get(ctx.source, "/loki/api/v1/query_range", params)
  if not ok then
    ui.error(err)
    return
  end
  ui.show_result({
    source_name = ctx.source.name .. "/loki",
    header = string.format("query=%s | window=%s | source=%s", query, ctx.range.label, ctx.source.name),
    lines = M.render_loki_result(body),
    refetch = function()
      M.show_stream(ctx, query)
    end,
  })
end

return M
