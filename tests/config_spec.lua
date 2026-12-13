local config = require("telemetry.config")

local function with_dir(name, content, fn)
  local base = vim.fn.getcwd() .. "/scratch/config_spec"
  vim.fn.mkdir(base .. "/" .. name, "p")
  local path = base .. "/" .. name .. "/.telemetry.lua"
  local fh = io.open(path, "w")
  fh:write(content)
  fh:close()
  local original = vim.fn.fnamemodify(vim.fn.getcwd(), ":p")
  vim.cmd("lcd " .. base .. "/" .. name)
  fn()
  vim.cmd("lcd " .. original)
  vim.fn.delete(base, "rf")
end

describe("config.resolve", function()
  after_each(function()
    config.setup({})
  end)

  it("returns global sources in order, dropping invalid entries", function()
    config.setup({
      sources = {
        { name = "no-type" },
        { type = "loki", name = "homelab", url = "http://localhost:3100" },
        "junk",
        { type = "prom", name = "homelab", url = "http://localhost:9090" },
      },
    })
    local srcs = config.resolve()
    assert.are.equal(2, #srcs)
    assert.are.equal("loki", srcs[1].type)
    assert.are.equal("prom", srcs[2].type)
    assert.are.falsy(srcs[1].dev)
  end)

  it("includes a broken project-local .telemetry.lua as a notice, with no error", function()
    with_dir("broken", "this is not lua ((( \n", function()
      local srcs = config.resolve()
      local notice = nil
      for _, s in ipairs(srcs) do
        if s.type == "notice" then
          notice = s
        end
      end
      assert.truthy(notice)
      assert.truthy(notice.message:find("telemetry.lua", 1, true))
    end)
  end)

  it("loads a valid project-local .telemetry.lua with dev=true, dropping its invalid entries", function()
    local content = 'return {{ type = "exposition", name = "benthos-umh", url = "http://localhost:4195/metrics" }, { name = "invalid" }}\n'
    with_dir("proj", content, function()
      local srcs = config.resolve()
      local dev = nil
      for _, s in ipairs(srcs) do
        if s.name == "benthos-umh" then
          dev = s
        end
      end
      assert.truthy(dev)
      assert.truthy(dev.dev)
      assert.are.equal(1, #srcs)
    end)
  end)

  it("deduplicates by type:name with global winning over dev source", function()
    config.setup({ sources = { { type = "loki", name = "x", url = "http://global" } } })
    with_dir("dup", 'return {{ type = "loki", name = "x", url = "http://devfile" }}\n', function()
      local count = 0
      for _, s in ipairs(config.resolve()) do
        if s.type == "loki" and s.name == "x" then
          count = count + 1
          assert.are.equal("http://global", s.url)
        end
      end
      assert.are.equal(1, count)
    end)
  end)
end)
