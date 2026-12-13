-- implemented in task 5
return {
  metadata = function()
    return { type = "prometheus", description = "Prometheus/mimir instant queries" }
  end,
  open = function(ctx)
    require("telemetry.ui").error("prometheus provider not implemented yet")
    return ctx
  end,
}
