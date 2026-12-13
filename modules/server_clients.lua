local remp = require "remp:remp"

local M = {
    clients = {}
}

function M:broadcast(opcode, data, ignore_uuid)
    for _, client in ipairs(self.clients) do
        if client.uuid ~= ignore_uuid then
            client:send(opcode, data)
        end
    end
end

function M:get_player_name(pid)
    return gui.escape_markup("md", player.get_name(pid))
end

function M:create_player_data(client)
    return {
        client.pid,
        true,
        client.full_username,
        {player.get_pos(client.pid)},
        {player.get_rot(client.pid)}
    }
end

function M:get_players_data()
    local players_data = {}
    for _, client in ipairs(self.clients) do
        if client.pid and client.full_username then
            table.insert(players_data, self:create_player_data(client))
        end
    end
    return players_data
end

function M:random_client(except_uuid)
    if #self.clients == 0
        or (#self.clients == 1 and self.clients[1].uuid == except_uuid) then
        return nil
    end

    while true do
        local client = self.clients[math.random(1, #self.clients)]
        if client.uuid ~= except_uuid then
            return client
        end
    end
end

function M:on_join(conn)
    player.set_name(conn.pid, conn.full_username)
    self:broadcast(remp.OPCODE_CHAT, {
        "**"..self:get_player_name(conn.pid).." joined the game**"
    })
    self:broadcast(remp.OPCODE_PLAYERS, {
        self:create_player_data(conn)
    }, conn.uuid)
end

function M:on_leave(conn)
    self:broadcast(remp.OPCODE_CHAT, {
        "**"..self:get_player_name(conn.pid).." left the game**"
    })
    self:broadcast(remp.OPCODE_PLAYERS, {{conn.pid, false}}, conn.uuid)
end

-- clients-related, idk
function M:setup_commands()
    console.add_command(
        "chat text:str",
        "Send chat message",
        function(args)
            self:broadcast(remp.OPCODE_CHAT, {
                string.format(
                    "**%s:** %s[#      ]",
                    self:get_player_name(console.get("player")),
                    args[1]
                )
            })
        end
    )
end

return M
