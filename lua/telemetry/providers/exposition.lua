-- implemented in task 4
return {
  metadata = function()
    return { type = "exposition", description = "Raw /metrics endpoints (project-local dev sources)" }
  end,
  open = function(ctx)
    require("telemetry.ui").error("exposition provider not implemented yet")
    return ctx
  end,
}
