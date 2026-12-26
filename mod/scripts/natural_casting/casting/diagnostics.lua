local M = {}

local MAX_PENDING = 2000 -- records kept while the file cannot be written

-- The journal of one game session: one JSON object per line. Each flush adds only the new lines, so writing costs the
-- same however long the session is, and the lines before a crash stay on the disk.
-- deps: session, version, enabled(), encode(record), append(filename, text) returns true when written, status(message).
function M.new(deps)
    local filename = "natural_casting_diagnostics_" .. deps.session .. ".jsonl"
    local pending, lastStatus = {}, nil

    local function report(message)
        if message == lastStatus then return end
        lastStatus = message
        deps.status(message)
    end

    local function add(record)
        local ok, line = pcall(deps.encode, record)
        if not ok or line == "" then report("Diagnostic record failed: " .. tostring(line)); return end -- UEVR answers "" on an error
        if #pending >= MAX_PENDING then table.remove(pending, 1) end
        pending[#pending+1] = line
    end

    local journal = {}

    function journal.record(kind, record)
        if not deps.enabled() then return end
        record.kind = kind
        record.time = record.time or os.clock()
        add(record)
    end

    function journal.flush()
        if not deps.enabled() or #pending == 0 then return end
        local ok, written = pcall(deps.append, filename, table.concat(pending, "\n") .. "\n")
        if ok and written == true then
            pending = {}
            report("Recording " .. filename)
        else
            report("Diagnostic write failed: " .. tostring(written))
        end
    end

    journal.record("session", {schema=3, version=deps.version, session=deps.session})
    return journal
end

return M
