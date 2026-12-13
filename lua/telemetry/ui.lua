local M = {}

-- stubs, real implementations in task 3
function M.picker(_, _, on_choose)
  if on_choose then
    on_choose(nil)
  end
end

function M.show_result(_) end

function M.choose_window(on_range)
  if on_range then
    on_range({ label = "1h", from = os.time() - 3600, to = os.time() })
  end
end

function M.error(msg)
  vim.notify("[telemetry.nvim] " .. tostring(msg), vim.log.levels.ERROR)
end

return M
