app.reconfig_packs({"remp"}, {})
app.load_content()

local server_config = require "remp:server/config"
local config = server_config:load_or_create()
if not config then
    return
end

local server_world = require "remp:server/world"
server_world:prepare(config)

local server_runtime = require "remp:server/runtime"
server_runtime:start(config)
