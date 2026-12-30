-- Only render titles that are visible. Scanning the library must not open
-- every document or keep full size JPEGs alive on the Tab 3.
local Cache = require("cache")
local DocSettings = require("docsettings")
local RenderImage = require("ui/renderimage")
local lfs = require("libs/libkoreader-lfs")
local thumbs = Cache:new{ slots = 12 }
local Cover = {}

-- Calibre file directories are keyed by the acquisition URL. Store catalog
-- thumbnails separately, so offline covers also work before a book is opened.
function Cover.thumbPath(id)
    return require("datastorage"):getFullDataDir() .. "/cache/sputnik-" .. id .. ".thumb"
end

function Cover.cleanThumb(data)
    -- A delayed HTTP status and headers may follow a complete image.
    local at = data:find("HTTP/1.[01] 200 ")
    if at and tonumber(data:sub(at):lower():match("\r\ncontent%-length: *(%d+)\r\n")) == at-1 then
        data = data:sub(1,at-1)
    end
    if data:sub(1,2) == "\255\216" and data:sub(-2) == "\255\217" then return data end
    if data:sub(1,8) == "\137PNG\r\n\26\n" and data:sub(-8,-5) == "IEND" then return data end
end

local function thumbnail(path)
    local id = path:match("/calibre%-books/(%x+)/[^/]+$")
    if not id or #id ~= 32 then return end
    local name = Cover.thumbPath(id)
    local stat = lfs.attributes(name)
    if not stat or stat.size < 32 or stat.size > 262144 then return end
    local key = table.concat({name,stat.modification,stat.size}, "\0")
    local hit = thumbs:check(key)
    if hit then return hit.image end
    local f = io.open(name, "rb")
    if not f then return end
    local data = f:read(262144)
    f:close()
    if not data then return end
    data = Cover.cleanThumb(data)
    if not data then return end
    local bb = RenderImage:renderImageData(data, #data)
    thumbs:insert(key, {image=bb})
    return bb
end

local function read(path)
    local custom = DocSettings:findCustomCoverFile(path)
    local key = custom or path
    local stat = lfs.attributes(key)
    if not stat or stat.mode ~= "file" or stat.size == 0 then return end
    key = table.concat({key, stat.modification, stat.size}, "\0")
    local hit = thumbs:check(key)
    if hit then return hit.image end

    local ok, manager = pcall(require, "bookinfomanager")
    local info = ok and manager:getBookInfo(path, not custom)
    if info and (info.ignore_cover or info.in_progress and tonumber(info.in_progress) > 0) then return false end
    local bb = info and info.cover_bb
    if not bb then
        if not custom then
            local ext = path:lower():match("%.([^./]+)$")
            if ext == "html" or ext == "htm" or ext == "txt" then return end
            if (ext == "epub" or ext == "epub3") and not require("document/epubguard").intact(path) then return end
        end
        -- Uses the native metadata-only reader, including custom sidecar art.
        bb = require("apps/filemanager/filemanagerbookinfo"):getCoverImage(nil, path)
    end
    if bb then
        local w, h = bb:getWidth(), bb:getHeight()
        if w <= 0 or h <= 0 then return end
        local s = math.min(180 / w, 260 / h)
        if s < 1 then
            bb = RenderImage:scaleBlitBuffer(bb, math.max(1,w*s), math.max(1,h*s), true)
        end
    end
    thumbs:insert(key, {image=bb})
    return bb
end

function Cover.get(path)
    if not path then return end
    local ok, bb = pcall(read, path)
    if ok and bb == false then return end
    -- Unsupported/malformed AZW files can throw while querying native metadata.
    -- Isolate the fallback so those exceptions cannot hide catalog covers.
    if not ok or not bb then
        ok, bb = pcall(thumbnail, path)
        if not ok then require("logger").warn("Shelf thumbnail unavailable") end
    end
    if ok and bb then return bb, bb:getWidth(), bb:getHeight() end
end

return Cover
