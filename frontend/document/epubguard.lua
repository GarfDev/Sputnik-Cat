-- Detect the Calibre response whose HTTP headers arrived inside the ZIP.
-- Only unpublished Calibre .part files are eligible for repair.
local Guard = {}
local function little(s, i, n)
    local v = 0
    for j = i+n-1, i, -1 do v = v*256 + s:byte(j) end
    return v
end

-- Read the ZIP end record, including any archive comment. Do not infer a
-- missing header from strings in images or chapters of a valid archive.
local function probe(f)
    local size = f:seek("end")
    if not size or size < 22 or not f:seek("set", 0) or f:read(4) ~= "PK\3\4" then return end
    local offset = math.max(0, size - 65557)
    if not f:seek("set", offset) then return end
    local tail = f:read(size - offset)
    if not tail or #tail ~= size-offset then return end
    local pos = 1
    while true do
        local i = tail:find("PK\5\6", pos, true)
        if not i or i+21 > #tail then return end
        if i+21+little(tail, i+20, 2) == #tail then
            local count = little(tail, i+10, 2)
            local bytes = little(tail, i+12, 4)
            local start = little(tail, i+16, 4)
            if count == 65535 or start == 4294967295 or bytes == 4294967295
                    or (i > 20 and tail:sub(i-20,i-17) == "PK\6\7") then
                return 0 -- let the native ZIP64 reader decide
            end
            if count == 0 or bytes < count*46 or start+bytes > offset+i-1 then return end
            local gap = offset+i-1-start-bytes
            if not f:seek("set", start+gap) or f:read(4) ~= "PK\1\2" then return end
            return gap, size, count
        end
        pos = i+4
    end
end

function Guard.intact(path)
    local f = io.open(path, "rb")
    if not f then return false end
    local gap = probe(f)
    f:close()
    return gap == 0
end

local function verify(path, count)
    if not Guard.intact(path) then return false end
    local reader = require("ffi/archiver").Reader:new()
    if not reader:open(path) then return false end
    local ffi = require("ffi")
    local lib = ffi.loadlib("archive", "13")
    local buf = ffi.new("uint8_t[65536]")
    local function scan()
        local container, package, total = false, false, 0
        for item in reader:iterate() do
            if reader.index > count then return false end
            local length = 0
            while true do
                local n = tonumber(lib.archive_read_data(reader.archive, buf, 65536))
                if n < 0 then return false end -- includes CRC errors
                if n == 0 then break end
                length, total = length+n, total+n
                if total > 512*1024*1024 then return false end
            end
            if length ~= tonumber(item.size) then return false end
            if item.path == "META-INF/container.xml" and length > 0 then container = true end
            if item.path:lower():match("%.opf$") and length > 0 then package = true end
        end
        return not reader.err and reader.size == count and container and package
    end
    local ok, result = pcall(scan)
    reader:close()
    return ok and result
end

local function copyWithoutHeader(f, out, gap, size)
    if not f:seek("set", 0) then return false end
    local carry, removed = "", false
    while true do
        local chunk = f:read(65536)
        if not chunk then break end
        if not removed then
            chunk = carry .. chunk
            local i = chunk:find("HTTP/1.[01] 200 ")
            if i and i+gap-1 <= #chunk then
                local h = chunk:sub(i, i+gap-1):lower()
                if h:find("\r\n\r\n", 1, true) ~= gap-3
                    or tonumber(h:match("\r\ncontent%-length: *(%d+)\r\n")) ~= size-gap
                    or not h:find("\r\ncontent%-type: *application/epub%+zip") then return false end
                chunk = chunk:sub(1,i-1) .. chunk:sub(i+gap)
                removed = true
            else
                carry = chunk:sub(-gap)
                chunk = chunk:sub(1,-gap-1)
            end
        end
        if not out:write(chunk) then return false end
    end
    return removed
end

function Guard.download(path)
    if not path:lower():match("%.epub3?%.part$") then return true end
    local f = io.open(path, "rb")
    if not f then return false end
    local gap, size, count = probe(f)
    if not gap or gap < 48 or gap > 16384 then f:close(); return gap == 0 end
    local temp = path .. ".checking"
    local out = io.open(temp, "wb")
    if not out then f:close(); return false end
    local ok, copied = pcall(copyWithoutHeader, f, out, gap, size)
    f:close()
    local closed = out:close()
    if ok and copied and closed and verify(temp, count) and os.rename(temp, path) then return true end
    os.remove(temp)
    return false
end
return Guard
