local remp = require "remp:remp"
local util = require "remp:util"

local M = {
    logins = {},
    loaded_chunks = {}
}

function M:init(conn)
    if conn then
        self.conn = conn
        self.pid = conn.pid
    end

    local logins_file = pack.shared_file("remp", "logins.json")
    if file.exists(logins_file) then
        self.logins = json.parse(file.read(logins_file))
    end
end

function M:is_init()
    return self.conn ~= nil
end

function M:save_login(server_uuid, client_uuid)
    self.logins[server_uuid] = client_uuid

    local logins_file = pack.shared_file("remp", "logins.json")
    file.write(logins_file, json.tostring(self.logins, true))
end

--- Retrieve saved client UUID for server
--- @return string | nil
function M:get_login(server_uuid)
    return self.logins[server_uuid]
end

function M:chat(message)
    self.conn:send(remp.OPCODE_CHAT, {message})
end

function M:submit_command(text)
    self.conn:send(remp.OPCODE_COMMAND, {text})
end

function M:leave()
    self.conn:send(remp.OPCODE_LEAVE, {})
    self.conn:close()
end

function M:movement(pid)
    self.conn:send(remp.OPCODE_MOVEMENT, {
        {player.get_pos(pid)},
        {player.get_rot(pid)},
    })
end

function M:block_event(x, y, z, eventid, id, states)
    self.conn:send(remp.OPCODE_BLOCK_EVENT, {
        x, y, z, eventid, id, states
    })
    self:mark_chunk_loaded(util.get_chunk(x, z))
end

function M:has_chunk(x, z)
    return table.has(self.loaded_chunks, util.chunk_id(x, z))
end

function M:mark_chunk_loaded(x, z)
    table.insert(self.loaded_chunks, util.chunk_id(x, z))
end

function M:send_chunk(x, z, chunk_data)
    self.conn:send(remp.OPCODE_CHUNK, {
        x, z, chunk_data
    })
end

function M:ping(id)
    self.conn:send(remp.OPCODE_PING, {id})
end

return M
