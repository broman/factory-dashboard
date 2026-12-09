-- Factory dashboard entry point; other computer programs remain untouched.
package.path = "/factory/?.lua;/factory/?/init.lua;" .. package.path
local ok, err = pcall(function() require("dashboard").run() end)
if not ok then
  term.setBackgroundColor(colors.black)
  term.setTextColor(colors.red)
  print("Factory dashboard stopped: " .. tostring(err))
  print("Run startup to retry; dashboard_v1.lua is preserved.")
end
