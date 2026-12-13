-- Tempo provider: search recent traces, render span trees.
-- Ruling (vs plan's service picker step): the trace search endpoint already
-- returns every trace's root service, so one picker over recent traces with
-- telescope's type-to-filter replaces the separate service step; its text
-- starts with the service name.
local M = {}

local ui = require("telemetry.ui")
local http = require("telemetry.http")

function M.metadata()
  return { type = "tempo", description = "Search traces and inspect span trees (Tempo HTTP API)" }
end

local MS = 1000000
local NS = 1000000000

-- OTLP JSON (GET /api/traces/<id>, Accept: application/json):
-- batches[].resourceSpans[].scopeSpans[].spans[]
function M.spans_from_trace(trace_json)
  local spans = {}
  for _, batch in ipairs(trace_json.batches or {}) do
    for _, rs in ipairs(batch.resourceSpans or {}) do
      local svc_name = nil
      for _, attr in ipairs((rs.resource or {}).attributes or {}) do
        if attr.key == "service.name" then
          svc_name = (attr.value or {}).stringValue
        end
      end
      for _, scope in ipairs(rs.scopeSpans or {}) do
        for _, span in ipairs(scope.spans or {}) do
          spans[#spans + 1] = {
            spanID = span.spanId,
            parentSpanID = span.parentSpanId,
            name = span.name,
            startNS = tonumber(span.startTimeUnixNano) or 0,
            durationNS = tonumber(span.durationNanos) or 0,
            status = (span.status or {}).code or 0,
            service = svc_name,
            attributes = span.attributes or {},
          }
        end
      end
    end
  end
  return spans
end

local function fmt_duration(ns)
  if ns >= NS then
    return string.format("%.2fs", ns / NS)
  end
  if ns >= MS then
    return string.format("%.2fms", ns / MS)
  end
  return string.format("%dµs", math.floor(ns / 1000))
end

-- returns lines of the span tree and, per line, the span shown on it
function M.render_span_tree(trace_json)
  local spans = M.spans_from_trace(trace_json)
  if #spans == 0 then
    return {}, {}
  end
  local by_span_id, roots = {}, {}
  for _, s in ipairs(spans) do
    by_span_id[s.spanID] = s
  end
  for _, s in ipairs(spans) do
    if s.parentSpanID and s.parentSpanID ~= "" and by_span_id[s.parentSpanID] then
      local parent = by_span_id[s.parentSpanID]
      parent.children = parent.children or {}
      table.insert(parent.children, s)
    else
      table.insert(roots, s)
    end
  end
  local order = function(a, b)
    return a.startNS < b.startNS
  end
  local lines, line_spans = {}, {}
  local function walk(span, prefix)
    lines[#lines + 1] = string.format(
      "%s└ %s%s (%s) %s",
      prefix,
      span.status == 2 and "[E] " or "",
      span.name,
      span.service or "?",
      fmt_duration(span.durationNS)
    )
    line_spans[#line_spans + 1] = span
    table.sort(span.children or {}, order)
    for _, child in ipairs(span.children or {}) do
      walk(child, prefix .. "  ")
    end
  end
  table.sort(roots, order)
  for _, root in ipairs(roots) do
    walk(root, "")
  end
  return lines, line_spans
end

local function attr_lines(span)
  local out = { "", "  attributes:" }
  for _, attr in ipairs(span.attributes or {}) do
    local v = attr.value or {}
    out[#out + 1] = string.format("    %s = %s", attr.key, v.stringValue or v.intValue or v.doubleValue or v.boolValue or "(complex)")
  end
  return out
end

function M.open(ctx)
  local source = ctx.source
  ui.choose_window(function(range)
    ctx.range = range
    local ok, body, err = http.get(source, "/api/search", {
      limit = 50,
      start = tostring(range.from),
      ["end"] = tostring(range.to),
    })
    if not ok then
      ui.error(err)
      return
    end
    local items = {}
    for _, tr in ipairs(body.traces or {}) do
      items[#items + 1] = {
        text = string.format("%s  %.1fms  %s", tr.rootServiceName or "?", tr.durationMs or 0, tr.traceID),
        value = tr.traceID,
      }
    end
    ui.picker("tempo traces (type to filter by service)", items, function(trace_id)
      M.show_trace(ctx, trace_id)
    end)
  end)
end

function M.show_trace(ctx, trace_id)
  local src = vim.tbl_extend("force", ctx.source, {
    headers = vim.tbl_extend("force", ctx.source.headers or {}, { ["Accept"] = "application/json" }),
  })
  local ok, body, err = http.get(src, "/api/traces/" .. trace_id, nil)
  if not ok then
    ui.error(err)
    return
  end
  local lines, line_spans = M.render_span_tree(body)
  local buf = ui.show_result({
    source_name = string.format("%s/tempo/%s", ctx.source.name, trace_id:sub(1, 8)),
    header = string.format("trace=%s | source=%s | %s", trace_id, ctx.source.name, ctx.source.url .. "/api/traces/" .. trace_id),
    lines = lines,
    refetch = function()
      M.show_trace(ctx, trace_id)
    end,
  })
  if next(line_spans) then
    vim.api.nvim_buf_set_var(buf, "telemetry_line_spans", line_spans)
    vim.api.nvim_buf_set_keymap(buf, "n", "<CR>", "", {
      noremap = true,
      silent = true,
      callback = function()
        local spans = vim.api.nvim_buf_get_var(0, "telemetry_line_spans")
        local row = vim.api.nvim_win_get_cursor(0)[1]
        local span = spans[row - 1]
        if span then
          ui.show_result({
            source_name = "span/" .. span.name,
            header = string.format("%s | span %s", span.service or "?", span.spanID),
            lines = attr_lines(span),
          })
        end
      end,
    })
  end
end

return M
