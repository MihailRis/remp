local remp = require "remp:remp"

local M = {}

function M:prepare(config)
    if world.exists(config.world_name) then
        app.open_world(config.world_name)
        return
    end
    app.reconfig_packs({unpack(config.content), "remp"}, {})
    app.new_world(config.world_name, config.world_seed, config.generator)
    app.save_world()
end

function M:save()
    app.save_world()
end

function M:send_initial(conn, config, chunks, clients)
    conn:send(remp.OPCODE_WORLD, {
        world.get_generator(),
        world.get_seed(),
        pack.get_installed(),
        conn.pid,
        conn.uuid,
        world.get_day_time()
    })

    chunks:send_initial(
        conn,
        config.max_chunk_request_attempts,
        function(except_uuid)
            return clients:random_client(except_uuid)
        end,
        clients.clients
    )

    conn:send(remp.OPCODE_PLAYERS, clients:get_players_data())
end

return M
