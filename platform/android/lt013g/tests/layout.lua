local f = assert(io.open("frontend/apps/reader/modules/readerconfig.lua"))
local code = f:read("*a"):match("(function ReaderConfig:onReadSettings.-)function ReaderConfig:onSaveSettings")
f:close()
ReaderConfig, CreOptions = {}, {prefix="copt"}
Device={isAndroidHome=function()return true end}
local function settings(t)
 return setmetatable(t,{__index={
 readSetting=function(a,k) return a[k] end, isTrue=function(a,k) return a[k]==true end,
 has=function(a,k)return a[k]~=nil end, saveSetting=function(a,k,v)a[k]=v end,makeTrue=function(a,k)a[k]=true end}})
end
assert(loadstring(code))()
local function check(x,y,leading,change,font,override,options,flag)
 local doc=settings{font_face=font or "Noto Serif",sputnik_print_v2=flag}
 local c={h_page_margins={x,x},t_page_margin=y,b_page_margin=y,line_spacing=leading,font_size=22,word_spacing={95,75},loadSettings=function()end}
 G_reader_settings=settings(override or {})
 ReaderConfig.onReadSettings({options=options or CreOptions,configurable=c}, doc)
 if change then
  assert(doc.font_face=="Source Serif 4" and c.font_size==22 and c.h_page_margins[1]==50 and c.line_spacing==115 and c.word_spacing[1]==100)
 else
  assert(doc.font_face==(font or "Noto Serif") and c.font_size==22 and c.h_page_margins[1]==x and c.line_spacing==leading)
 end
end
check(10,15,100,true)
check(30,20,115,true)
check(30,20,115,false,"FreeSerif")
check(22,15,100,false)
check(30,20,105,false)
check(30,20,115,false,nil,{copt_font_size=22})
check(30,20,115,false,nil,{cre_font="Noto Serif"})
check(30,20,115,false,nil,nil,{prefix="kopt"})
check(30,20,115,false,nil,nil,nil,true)
print("9 layout migration checks passed")
