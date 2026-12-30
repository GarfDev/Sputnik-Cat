local cache, meta, versions, custom, calls = {}, {}, {}, {}, {}
local function img(w,h)
 return {getWidth=function()return w end, getHeight=function()return h end}
end
package.loaded.cache={new=function(_,opts)
 assert(opts.slots==12)
 return {check=function(_,k)return cache[k] end,insert=function(_,k,v)cache[k]=v end}
end}
package.loaded.docsettings={findCustomCoverFile=function(_,p)return custom[p] end}
package.loaded["ui/renderimage"]={scaleBlitBuffer=function(_,b,w,h,free)
 assert(free and math.max(w,h)<=261);return img(math.floor(w+.5),math.floor(h+.5))end}
package.loaded["libs/libkoreader-lfs"]={attributes=function(p)
 if p=="missing" then return end
 return {modification=versions[p] or 10, size=180, mode="file"}
end}
package.loaded.bookinfomanager={getBookInfo=function(_,p,covers)return meta[p] end}
package.loaded["document/epubguard"]={intact=function(p)return p~="bad.epub" end}
package.loaded["apps/filemanager/filemanagerbookinfo"]={getCoverImage=function(_,doc,p)
 assert(not doc)
 calls[p]=(calls[p] or 0)+1
 if p=="none.azw" then return end
 if p=="error.pdf" then error("bad document") end
 return img(800,1200)
end}
local c=dofile("frontend/ui/shelfcover.lua")
local a,w,h=c.get("title.epub")
assert(a and w==173 and h==260)
assert(c.get("title.epub")==a and calls["title.epub"]==1)
versions["title.epub"]=11
assert(c.get("title.epub")~=a and calls["title.epub"]==2)
meta["cached.epub"]={cover_bb=img(100,150)}
assert(c.get("cached.epub")==meta["cached.epub"].cover_bb and not calls["cached.epub"])
meta["hidden.epub"]={ignore_cover='Y'}
for _,p in ipairs{"missing","bad.epub","guide.html","hidden.epub"} do assert(not c.get(p) and not calls[p]) end
assert(not c.get("error.pdf"))
assert(not c.get("none.azw") and not c.get("none.azw") and calls["none.azw"]==1)
custom["guide.html"]="cover.jpg"
assert(c.get("guide.html"))
print("Cover fallback, scaling, cache, invalidation, hidden, custom and error cases passed")
package.loaded.datastorage={getFullDataDir=function()return "/reader" end}
local remote="/reader/calibre-books/"..string.rep("a",32).."/book.azw"
local lookup=package.loaded["libs/libkoreader-lfs"]
local attrs=lookup.attributes
local ready=false
lookup.attributes=function(p)
 if p==remote then return end
 if p==c.thumbPath(string.rep("a",32)) and not ready then return end
 return attrs(p)
end
local t=img(48,64)
local jpg = "\255\216" .. string.rep("a", 44) .. "\255\217"
local delayed = jpg .. "HTTP/1.1 200 OK\r\nContent-Length: 48\r\n\r\n"
assert(c.cleanThumb(delayed)==jpg and not c.cleanThumb(jpg:sub(1,-3)))
local old_open=io.open
io.open=function(p)
 assert(p==c.thumbPath(string.rep("a",32)))
 return {read=function()return delayed end,close=function()end}
end
package.loaded["ui/renderimage"].renderImageData=function(_,data,n)
 assert(data==jpg and n==48)
 return t
end
assert(not c.get(remote))
ready=true
assert(c.get(remote)==t)
assert(c.get(remote)==t and not calls[remote])
print("Offline Calibre thumbnail, before download, no native open OK")
lookup.attributes=attrs
package.loaded["apps/filemanager/filemanagerbookinfo"].getCoverImage=function()error("bad AZW")end
assert(c.get(remote)==t)
io.open=old_open
print("AZW exception fallback and HTTP trailer passed")
