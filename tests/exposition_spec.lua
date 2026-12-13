local provider = require("telemetry.providers.exposition")
local parser = require("telemetry.providers.exposition.parser")

describe("exposition provider renderers", function()
  it("renders the metric list with type padding", function()
    local metrics = parser.parse('# TYPE up gauge\nup 1\nhttp_errors_total 5\n')
    local lines = provider.list_lines(metrics)
    assert.are.equal(2, #lines)
    assert.truthy(lines[1]:find("^gauge%s+up$"))
    assert.truthy(lines[2]:find("^%s+http_errors_total$"))
  end)

  it("renders family samples as name{labels}  value", function()
    local metrics = parser.parse('temp{room="cellar"} 18.5\nno_labels 1\n')
    local lines = provider.sample_lines(metrics[1])
    assert.are.equal("  temp{room=cellar}  18.5", lines[1])
    assert.are.equal("  no_labels  1", provider.sample_lines(metrics[2])[1])
  end)

  it("exposes the provider metadata contract", function()
    assert.are.equal("exposition", provider.metadata().type)
  end)
end)

describe("exposition provider open", function()
  it("shows a clean error for an unreachable endpoint", function()
    local before = #vim.v.oldfiles
    provider.open({
      source = { type = "exposition", name = "dead", url = "http://localhost:99997" },
    })
    local after = #vim.v.oldfiles
    assert.are.equal(before, after)
  end)
end)
