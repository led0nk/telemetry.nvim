-- Exposition provider: browse any raw /metrics endpoint.
-- Path is the full URL here (no API prefix); http.get(source, "", nil) with
-- url carrying the path is the settled shape, so the "path" stays "".
local M = {}

local ui = require("telemetry.ui")
local http = require("telemetry.http")
local parser = require("telemetry.providers.exposition.parser")

function M.metadata()
  return { type = "exposition", description = "Browse raw /metrics (Prometheus exposition format)" }
end

local METRICS_PREFIX = "# "

local function label_text(s)
  local parts = {}
  for k, v in pairs(s.labels or {}) do
    parts[#parts + 1] = k .. "=" .. v
  end
  return table.concat(parts, ",")
end

function M.sample_lines(metric)
  local lines = {}
  for i, s in ipairs(metric.samples or {}) do
    local lbl = label_text(s)
    lines[i] = string.format("  %s%s  %s", metric.name, lbl ~= "" and "{" .. lbl .. "}" or "", s.value)
  end
  return lines
end

function M.list_lines(metrics)
  local lines = {}
  for i, m in ipairs(metrics or {}) do
    lines[i] = string.format("%-12s %s", m.type or "", m.name)
  end
  return lines
end

local function open_family(ctx, metrics, metric)
  ui.show_result({
    source_name = string.format("%s/%s", ctx.source.name, metric.name),
    header = string.format("%s | %s | HELP: %s", ctx.source.name, metric.name, metric.help or "-"),
    lines = M.sample_lines(metric),
    refetch = function()
      M.open(ctx)
    end,
  })
end

function M.open(ctx)
  local source = ctx.source
  local ok, body, err = http.get({ url = source.url, headers = source.headers, insecure = source.insecure }, "", nil)
  if not ok then
    ui.error(err)
    return
  end
  local metrics = parser.parse(body)
  local buf = ui.show_result({
    source_name = source.name,
    header = string.format("%s | exposition | %s", source.name, source.url),
    lines = M.list_lines(metrics),
    ft = nil,
    refetch = function()
      M.open(ctx)
    end,
  })
  vim.api.nvim_buf_set_keymap(buf, "n", "<CR>", "", {
    noremap = true,
    silent = true,
    callback = function()
      local row = vim.api.nvim_win_get_cursor(0)[1]
      local metric = metrics[row - 1]
      if metric then
        open_family(ctx, metrics, metric)
      end
    end,
  })
end

return M
