local remp = require "remp:remp"
local accounts = require "remp:accounts"

local M = {}

function M:create_account()
    local pid = player.create("")
    player.set_loading_chunks(pid, false)
    return accounts:create(pid)
end

function M:log_in(conn, clients, on_logged_in)
    if conn.uuid == nil then
        conn.uuid = self:create_account()
    elseif not accounts:exists(conn.uuid) then
        debug.log("attempt to join as non-existing account "..conn.uuid)
        conn:disconnect(remp.ERR_NO_ACCOUNT)
        return false
    elseif accounts:is_banned(conn.uuid) then
        debug.log("attempt to join as banned account "..conn.uuid)
        conn:disconnect(remp.ERR_BANNED)
        return false
    end

    for _, client in ipairs(clients) do
        if client.uuid == conn.uuid and client.addressStr ~= conn.addressStr then
            debug.log("attempt to join as already logged-in user "..conn.uuid)
            conn:disconnect(remp.ERR_ALREADY_ONLINE)
            return false
        end
    end

    conn.pid = accounts:on_login(conn.uuid, conn.username)
    conn.full_username = string.format("%s[%s]", conn.username, conn.pid)

    if on_logged_in then
        on_logged_in(conn)
    end
    return true
end

function M:accept_join(conn, clients, on_logged_in)
    local opcode, object = conn:recvWait()
    if opcode ~= remp.OPCODE_JOIN then
        conn:close()
        return false
    end

    conn.uuid = object.uuid
    conn.username = object.username
    return self:log_in(conn, clients, on_logged_in)
end

function M:on_disconnect(conn, on_disconnected)
    accounts:on_logout(conn.uuid)
    if on_disconnected then
        on_disconnected(conn)
    end
end

return M
