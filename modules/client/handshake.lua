local remp = require "remp:remp"
local util = require "remp:util"
local remp_client = require "remp:client"

local M = {}

local function perform_players(data)
    for _, pdata in ipairs(data) do
        local pid = pdata[1]
        if pdata[2] then
            player.create("", pid)
            player.set_name(pid, pdata[3])

            local x, y, z = unpack(pdata[4])
            if not (math.abs(x) < 0.001
                    and math.abs(z) < 0.001
                    and math.abs(y-100) < 0.001) then
                player.set_pos(pid, x, y, z)
            end
            player.set_rot(pid, unpack(pdata[5]))
            player.set_loading_chunks(pid, false)
        else
            player.delete(pid)
        end
    end
end

function M:perform_players(data)
    perform_players(data)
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
