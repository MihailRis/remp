local remp = require "remp:remp"
local util = require "remp:util"
local remp_client = require "remp:client"
local players = require "remp:client/players"

local M = {}

function M:perform_players(data)
    players:apply(data)
end

function M:run(app, conn)
    remp_client:init()

    local server_uuid = conn.server_uuid
    local local_player
    local chunks_data = {}

    while conn.socket:is_alive() do
        local opcode, data = conn:recvWait(5)
        if not opcode then
            error("Connection refused")
        end

        if opcode == remp.OPCODE_WORLD then
            local generator, seed, packs, pid, uuid, daytime = unpack(data)
            remp_client:save_login(server_uuid, uuid)

            conn.pid = pid
            local_player = pid

            app.reset_content()
            app.config_packs(packs)
            app.load_content()

            app.new_world("", tostring(seed), generator, pid)
            player.set_loading_chunks(pid, false)
            time.post_runnable(function()
                world.set_day_time(daytime)
            end)
        elseif opcode == remp.OPCODE_CHUNK then
            table.insert(chunks_data, data)
            remp_client:mark_chunk_loaded(util.get_chunk(data[1], data[2]))
        elseif opcode == remp.OPCODE_PLAYERS then
            self:perform_players(data)
            player.set_loading_chunks(local_player, true)
            break
        elseif opcode == remp.OPCODE_DISCONNECT then
            return false, "Connection refused: "..data[1], chunks_data
        else
            debug.warning(
                string.format("unhandled packet %s %s", opcode, json.tostring(data)))
        end

        app.tick()
    end

    if not world.is_open() then
        error("Connection refused")
    end

    return chunks_data
end

return M
