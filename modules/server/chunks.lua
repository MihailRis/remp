local util = require "remp:util"
local remp = require "remp:remp"

local modchunks_file = pack.data_file("remp", "modified_chunks.json")
local modified_chunks = {}
local chunks_data = {}

local STATUS_OK = 0
local STATUS_DIRTY = 1
local STATUS_CANCELLED = 2

local M = {}

function M:load()
    if file.exists(modchunks_file) then
        modified_chunks = json.parse(file.read(modchunks_file)).chunks
        for chunkid, status in pairs(modified_chunks) do
            if status == STATUS_OK then
                local cx, cz = util.chunk_from_id(chunkid)
                local data = world.get_chunk_data(cx, cz)
                if data then
                    chunks_data[chunkid] = data
                end
            else
                modified_chunks[chunkid] = nil
            end
        end
    end
end

function M:save()
    for chunkid, data in pairs(chunks_data) do
        local cx, cz = util.chunk_from_id(chunkid)
        world.save_chunk_data(cx, cz, data)
    end
    file.write(modchunks_file, json.tostring({chunks=modified_chunks}, true))
end

function M:store(cx, cz, data)
    local chunkid = util.chunk_id(cx, cz)
    chunks_data[chunkid] = data
    modified_chunks[chunkid] = STATUS_OK
end

function M:mark_dirty(cx, cz)
    modified_chunks[util.chunk_id(cx, cz)] = STATUS_DIRTY
end

function M:mark_cancelled(cx, cz)
    modified_chunks[util.chunk_id(cx, cz)] = STATUS_CANCELLED
end

function M:is_ok(chunkid)
    return modified_chunks[chunkid] == STATUS_OK
end

function M:is_cancelled(chunkid)
    return modified_chunks[chunkid] == STATUS_CANCELLED
end

function M:get_modified_chunks()
    return modified_chunks
end

function M:get_data(chunkid)
    return chunks_data[chunkid]
end

local function request_chunk(client, chunkid, x, z, clients)
    client:send(remp.OPCODE_REQUEST_CHUNK, {x, z})
    for i=1,20 do
        coroutine.yield()
        if not table.has(clients, client)
            or M:is_ok(chunkid)
            or M:is_cancelled(chunkid) then
            break
        end
    end
end

function M:send_requests(conn, sent, requests, client_supplier, clients)
    for chunkid, status in pairs(modified_chunks) do
        if table.has(sent, chunkid) then
            goto continue
        end
        local x, z = util.chunk_from_id(chunkid)
        local data = chunks_data[chunkid]
        if status == STATUS_OK then
            conn:send(remp.OPCODE_CHUNK, {x, z, data})
            table.insert(sent, chunkid)
        else
            local client = client_supplier(conn.uuid)
            if client then
                local co = coroutine.create(request_chunk)
                coroutine.resume(co, client, chunkid, x, z, clients)
                table.insert(requests, {chunkid, co})
            elseif data ~= nil then
                conn:send(remp.OPCODE_CHUNK, {x, z, data})
            end
        end
        ::continue::
    end
end

function M:wait_requests(requests)
    while #requests > 0 do
        coroutine.yield()
        local remaining = {}
        for _, request in ipairs(requests) do
            local chunkid, co = unpack(request)
            if coroutine.status(co) ~= "dead" then
                local success, err = coroutine.resume(co)
                if not success then
                    debug.error("chunk request error: "..err)
                else
                    table.insert(remaining, {chunkid, co})
                end
            end
        end
        requests = remaining
    end
end

function M:send_initial(conn, max_attempts, client_supplier, clients)
    local total_required = table.count_pairs(modified_chunks)
    local sent = {}
    local requests = {}
    local attempts = max_attempts

    while attempts > 0 do
        if #sent == total_required then
            debug.log(string.format("all %s chunks are sent", total_required))
            break
        end
        self:send_requests(conn, sent, requests, client_supplier, clients)
        debug.log(string.format(
            "attempt #%s -> sent %s chunk requests",
            (max_attempts-attempts), #requests))
        self:wait_requests(requests)
        attempts = attempts - 1
    end

    if #sent < total_required then
        self:send_requests(conn, sent, requests, function() end, clients)
        debug.log(string.format(
            "sending rest saved chunks -> sent %s chunk requests", #requests))
        self:wait_requests(requests)
    end
end

return M
