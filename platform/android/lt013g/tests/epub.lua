package.path = "base/?.lua;frontend/?.lua;" .. package.path
local ffi = require("ffi")
ffi.loadlib = function(name) return ffi.load(name) end
if ffi.os == "Linux" then ffi.libc = ffi.libc or "gnu" end
local guard = require("document/epubguard")
local function read(name)
    local f = assert(io.open(name,"rb"))
    local b = f:read("*a")
    f:close()
    return b
end
local function check(data, expected)
    local p = arg[1].."/fixture.EPUB.part"
    local f = assert(io.open(p,"wb"))
    f:write(data); f:close()
    assert(guard.download(p) == (expected ~= false))
    assert(read(p) == (expected or data))
    os.remove(p)
end
local original = read(arg[1].."/sample.epub")
local function header(s)
    return "HTTP/1.1 200 OK\r\nContent-Type: application/epub+zip\r\nContent-Length: "..#s.."\r\n\r\n"
end
local function insert(s, n, h)
    return s:sub(1,n)..(h or header(s))..s:sub(n+1)
end
assert(guard.intact(arg[1].."/sample.epub"))
assert(guard.download("not-a-book.pdf.part"))
check(original,original)
check(insert(original,122),original)
check(insert(original,300,"HTTP/1.1 200 OK\r\nContent-Type: application/epub+zip\r\nContent-Length: 2\r\n\r\n"),false)
check(original:sub(1,-5),false)
check("<html>login</html>",false)
check(insert(original:gsub("idref","IDREF"),300),false)
local commented = original:sub(1,-3).."\3\0abc"
check(commented,commented)
-- Use a longer fixture created by Python for split headers.
local large = read(arg[1].."/boundary.epub")
for _,i in ipairs({65520,65535,65536,65537,128816}) do check(insert(large,i),large) end
print("EPUB valid, malformed, truncated, CRC, comments, boundary cases OK")
