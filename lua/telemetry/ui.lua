-- Shared picker/result-buffer helpers. Every provider drilldown runs through
-- these: pickers choose, buffers show, and the header always carries the query.
local M = {}

local FINDERS, PICKERS, CONF, ACTIONS, ACTION_STATE, FINDERS_READY

local function ts()
  if not FINDERS_READY then
    PICKERS = require("telescope.pickers")
    FINDERS = require("telescope.finders")
    CONF = require("telescope.config").values
    ACTIONS = require("telescope.actions")
    ACTION_STATE = require("telescope.actions.state")
    FINDERS_READY = true
  end
end

function M.error(msg)
  vim.notify("[telemetry.nvim] " .. tostring(msg), vim.log.levels.WARN)
end

-- items: { { text = string, value = any } }
function M.picker(prompt, items, on_choose)
  ts()
  if #items == 0 then
    M.error(prompt .. ": no data")
    return
  end
  PICKERS.new({}, {
    prompt_title = prompt,
    finder = FINDERS.new_table({
      results = items,
      entry_maker = function(entry)
        return { display = entry.text, ordinal = entry.text, value = entry.value }
      end,
    }),
    sorter = CONF.generic_sorter({}),
    attach_mappings = function(prompt_bufnr, map)
      map("i", "<CR>", function()
        local entry = ACTION_STATE.get_selected_entry(prompt_bufnr)
        ACTIONS.close(prompt_bufnr)
        if entry then
          on_choose(entry.value)
        end
      end)
      return true
    end,
  }):find()
end

-- time presets in seconds; 1h is the default (spec: time-window picker)
local WINDOWS = {
  { label = "15m", seconds = 900 },
  { label = "1h", seconds = 3600 },
  { label = "6h", seconds = 6 * 3600 },
  { label = "24h", seconds = 24 * 3600 },
  { label = "7d", seconds = 7 * 24 * 3600 },
}

function M.choose_window(on_range)
  local items = {}
  for i, w in ipairs(WINDOWS) do
    items[i] = {
      text = w.label .. (w.label == "1h" and "  <default>" or ""),
      value = w,
    }
  end
  M.picker("time range", items, function(w)
    on_range({ label = w.label, from = os.time() - w.seconds, to = os.time() })
  end)
end

local MAX_LINES = 2000

-- opts: { source_name, header, lines, ft?, refetch? }
-- One buffer per call; line 1 is always "# <header>" (spec-mandated).
function M.show_result(opts)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "hide"
  vim.bo[buf].swapfile = false
  if opts.ft then
    vim.bo[buf].filetype = opts.ft
  end

  local display = opts.lines or {}
  local truncated = #display > MAX_LINES
  if truncated then
    display = { unpack(display, 1, MAX_LINES) }
  end
  local header = "# " .. (opts.header or "")
  if #display == 0 then
    header = header .. " | no data"
  end
  local body = { header, unpack(display) }
  if truncated then
    body[#body + 1] = "… truncated"
  end
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, body)
  vim.api.nvim_buf_set_name(buf, string.format("telemetry://%s", opts.source_name or "result"))

  vim.api.nvim_buf_set_keymap(buf, "n", "q", "<cmd>bdelete<CR>", { noremap = true, silent = true })
  if opts.refetch then
    vim.api.nvim_buf_set_keymap(buf, "n", "R", "", {
      noremap = true,
      silent = true,
      callback = function()
        opts.refetch()
      end,
    })
  end

  vim.cmd("rightbelow split")
  vim.api.nvim_win_set_buf(0, buf)
  return buf
end

return M
