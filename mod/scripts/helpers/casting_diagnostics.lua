local M = {}

-- A bounded session journal; a successful Lua call alone does not prove that
-- the injector actually wrote its data file.
function M.new(deps)
    local session = deps.session
    local filename = "natural_casting_diagnostics_" .. session .. ".json"
    local events, traces = {}, {}
    local revision, saved = 0, -1
    local lastStatus
    local function report(message)
        if message ~= lastStatus then
            lastStatus = message
            deps.status(message)
        end
    end
    local function append(items, limit, item)
        if not deps.enabled() then return end
        if #items >= limit then table.remove(items, 1) end
        items[#items+1] = item
        revision = revision + 1
    end
    return {
        event = function(message, intended)
            append(events, 2000, {time=os.clock(), message=message, intended=intended})
        end,
        trace = function(trace) append(traces, 512, trace) end,
        flush = function()
            if not deps.enabled() or revision == saved then return end
            local snapshot = {schema=2, version=deps.version, session=session, revision=revision,
                events=events, traces=traces}
            local ok, result = pcall(deps.write, filename, snapshot, 0)
            if ok and result ~= false then
                local readOk, data = pcall(deps.read, filename)
                if readOk and type(data) == "table" and data.session == session and data.revision == revision then
                    saved = revision
                    report("Recording " .. filename)
                    return
                end
                result = "read-back verification failed"
            end
            report("Diagnostic write failed: " .. tostring(result))
        end,
    }
end

return M
