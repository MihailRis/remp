app.reconfig_packs({"remp"}, {})
app.load_content()

local server_config = require "remp:server/config"
local config = server_config:load_or_create()
if not config then
    return
end

local server_world = require "remp:server/world"
server_world:prepare(config)

local remp     = require "remp:remp"
local packets  = require "remp:packets"
local accounts = require "remp:accounts"
local chunks   = require "remp:server/chunks"
local login    = require "remp:server/login"
local clients  = require "remp:server/clients"
local world_handler = require "remp:server/world_handler"

chunks:load()
accounts:load()
accounts:save()

local Connection = packets.Connection

clients:setup_commands()

events.on("remp:save_world", function ()
    chunks:save()
    accounts:save()
end)

local function on_client_disconnect(conn)
    login:on_disconnect(conn, function()
        clients:on_leave(conn)
    end)
end

-- Open a server
local server = network.tcp_open(config.port, function (socket)
    local conn = Connection:new(socket)
    local client_ip, _ = socket:get_address()
    if accounts:is_ip_banned(client_ip) then
        debug.log("attempt to join from banned IP "..client_ip)
        conn:close()
        return
    end
    conn:send(remp.OPCODE_SERVER, {
        uuid=accounts.server_uuid
    })
    conn.co = coroutine.create(function()
        local logged_in = login:accept_join(conn, clients.clients, function()
            server_world:send_initial(conn, config, chunks, clients)
            clients:on_join(conn)
        end)
        if not logged_in then
            return
        end
        world_handler:run(conn, config, clients, chunks)
    end)
    table.insert(clients.clients, conn)
end)

local dead_clients = {}
-- Main loop
while true do -- stop the server with SIGTERM (kill or systemctl stop)
    for i, client in ipairs(clients.clients) do
        local success, err = coroutine.resume(client.co)
        if not success then
            debug.error("client coroutine error: "..err)
            client:disconnect(remp.ERR_INTERNAL)
            table.insert(dead_clients, i)
        end
        if not client:isAlive() then
            table.insert(dead_clients, i)
            goto continue
        end
        ::continue::
    end
    for i = #dead_clients, 1, -1 do
        local index = dead_clients[i]
        local client = clients.clients[index]
        table.remove(clients.clients, index)
        if client and client.full_username then
            on_client_disconnect(client)
        end
        app.save_world()
    end
    if #dead_clients > 0 then
        dead_clients = {}
    end
    app.tick()
end
