local provider = require("telemetry.providers.prometheus")

describe("prometheus render_query_result", function()
  it("renders vector results with sorted labelsets", function()
    local lines = provider.render_query_result({
      data = {
        resultType = "vector",
        result = {
          { metric = { __name__ = "up", job = "prometheus", instance = "a" }, value = { "1", "1" } },
          { metric = { __name__ = "b" }, value = { "2", "0" } },
        },
      },
    })
    assert.are.equal(2, #lines)
    assert.truthy(lines[1]:find("^up{instance=a,job=prometheus}%s+1$"))
    assert.truthy(lines[2]:find("^b%s+0$"))
  end)

  it("renders scalar results", function()
    local lines = provider.render_query_result({ data = { resultType = "scalar", result = { "1774000000", "42" } } })
    assert.truthy(lines[1]:find("42$"))
  end)

  it("returns empty for empty data.result (review: no data first-class)", function()
    assert.are.same({}, provider.render_query_result({ data = { resultType = "vector", result = {} } }))
    assert.are.same({}, provider.render_query_result({}))
    assert.are.same({}, provider.render_query_result(nil))
  end)

  it("exposes the provider metadata contract", function()
    assert.are.equal("prometheus", provider.metadata().type)
  end)
end)
