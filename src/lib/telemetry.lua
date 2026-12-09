-- Local snapshots share a future collector-friendly envelope.
-- No modem, Rednet listener, or remote control is enabled in this release.
local M = {protocol="factory.telemetry", version=1}
function M.localSnapshot(data)
  return {protocol=M.protocol, version=M.version, source="local-me-bridge", payload=data}
end
return M
