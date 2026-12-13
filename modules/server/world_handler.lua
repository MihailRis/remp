local remp = require "remp:remp"
local util = require "remp:util"

local M = {}

function M:run(conn, config, clients, chunks)
    local max_packets_per_tick = 20

    while conn:isAlive() do
        if (conn:available() or 0) > config.max_client_load then
            conn:disconnect(remp.ERR_OVERLOAD)
            break
        end

        for i=1,max_packets_per_tick do
            local opcode, object = conn:recv()
            if not opcode then
                break
            end

            if opcode == remp.OPCODE_CHAT then
                local full_msg = "**"..conn.full_username..":** "..object[1]
                clients:broadcast(remp.OPCODE_CHAT, {full_msg})
            elseif opcode == remp.OPCODE_LEAVE then
                conn:close()
                return
            elseif opcode == remp.OPCODE_MOVEMENT then
                player.set_pos(conn.pid, unpack(object[1]))
                player.set_rot(conn.pid, unpack(object[2]))
                clients:broadcast(remp.OPCODE_MOVEMENT, {
                    conn.pid, object[1], object[2],
                }, conn.uuid)
            elseif opcode == remp.OPCODE_BLOCK_EVENT then
                local x, z = object[1], object[3]
                local cx, cz = util.get_chunk(x, z)
                chunks:mark_dirty(cx, cz)
                clients:broadcast(remp.OPCODE_BLOCK_EVENT, {
                    conn.pid, unpack(object),
                }, conn.uuid)
            elseif opcode == remp.OPCODE_CHUNK then
                local cx, cz = object[1], object[2]
                if object[3] then
                    chunks:store(cx, cz, object[3])
                else
                    chunks:mark_cancelled(cx, cz)
                end
            elseif opcode == remp.OPCODE_COMMAND then
                -- FIXME
                -- local text = object[1]
                -- console.set("player", conn.pid)
                -- local status, result = pcall(console.execute, text)
                -- if result then
                --     conn:send(remp.OPCODE_CHAT, {result})
                -- end
            elseif opcode == remp.OPCODE_PING then
                local id = object[1]
                conn:send(remp.OPCODE_PING, {id})
            end
        end

        coroutine.yield()
    end
end

return M
