local DEFAULTS_STR = [[
# REMP server configuration
port=60019
world_name="server"
world_seed="2025"
generator="core:default"
max_client_load=1e4
max_chunk_request_attempts=10
content=["base"]
]]

local config_file = pack.shared_file("remp", "config.toml")
local defaults = toml.parse(DEFAULTS_STR)

local M = {}

function M:create()
    if not file.exists(config_file) then
        file.write(config_file, DEFAULTS_STR)
        print("\nConfiguration generated. See "..string.escape(config_file).."\n")
        return true
    end
    return false
end

function M:load()
    if not file.exists(config_file) then
        return nil
    end

    local readconfig = toml.parse(file.read(config_file))
    self.values = setmetatable(readconfig, {__index=defaults})
    return self.values
end

function M:load_or_create()
    if not file.exists(config_file) then
        self:create()
        return nil
    end
    return self:load()
end

function M:save(values)
    file.write(config_file, toml.tostring(values or self.values or defaults))
end

return M
