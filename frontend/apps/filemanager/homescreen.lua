local BD = require("ui/bidi")
local Blitbuffer = require("ffi/blitbuffer")
local Button = require("ui/widget/button")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local DocSettings = require("docsettings")
local DocumentRegistry = require("document/documentregistry")
local Event = require("ui/event")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local IconButton = require("ui/widget/iconbutton")
local Cover = require("ui/shelfcover")
local BookInfo = require("apps/filemanager/filemanagerbookinfo")
local ImageWidget = require("ui/widget/imagewidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local LineWidget = require("ui/widget/linewidget")
local ProgressWidget = require("ui/widget/progresswidget")
local ReadHistory = require("readhistory")
local RightContainer = require("ui/widget/container/rightcontainer")
local Size = require("ui/size")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local filemanagerutil = require("apps/filemanager/filemanagerutil")
local lfs = require("libs/libkoreader-lfs")
local util = require("util")
local _ = require("gettext")
local T = require("ffi/util").template

local Screen = Device.screen

-- Colors for a single home layout. Android inverts the rendered surface
-- at presentation time. Supply the inverse of each requested night color.
local function rgb(r, g, b)
    local color = Blitbuffer.ColorRGB32(r, g, b, 255)
    return Screen.night_mode and color:invert() or color
end
local PANEL, BORDER, INK, SECONDARY, ACCENT, BUTTON_INK, TRACK, COVER_INK, COVER_MUTED
local function setPalette()
    local night = Screen.night_mode
    PANEL = night and Blitbuffer.Color8(226) or Blitbuffer.COLOR_WHITE
    BORDER = night and Blitbuffer.Color8(195) or Blitbuffer.Color8(207)
    INK = night and Blitbuffer.Color8(12) or Blitbuffer.COLOR_BLACK
    SECONDARY = night and Blitbuffer.Color8(67) or Blitbuffer.Color8(98)
    ACCENT = night and rgb(191,214,152) or rgb(78,95,46)
    BUTTON_INK = night and Blitbuffer.Color8(229) or Blitbuffer.COLOR_WHITE
    TRACK = night and Blitbuffer.Color8(178) or Blitbuffer.Color8(225)
    COVER_INK = rgb(255,252,244)
    COVER_MUTED = rgb(244,236,219)
end

-- The stock progress bar paints its fill in grayscale even on RGB screens.
local ReadingProgress = ProgressWidget:extend{}
function ReadingProgress:paintTo(bb, x, y)
    local radius = math.floor(self.height / 2)
    bb:paintRoundedRect(x,y,self.width,self.height,self.bgcolor,radius)
    local filled = math.floor(self.width * math.min(1, math.max(0,self.percentage or 0)) + 0.5)
    if filled > 0 then
        local start = BD.mirroredUILayout() and x+self.width-filled or x
        bb:paintRoundedRectRGB32(start,y,filled,self.height,self.fillcolor,math.min(radius, math.floor(filled/2)))
    end
end

local BOOK_PALETTES = {
    { bg = Blitbuffer.ColorRGB32(91, 103, 57, 255),  spine = Blitbuffer.ColorRGB32(67, 77, 41, 255) },  -- Deep Olive
    { bg = Blitbuffer.ColorRGB32(156, 82, 59, 255),  spine = Blitbuffer.ColorRGB32(119, 59, 40, 255) }, -- Terracotta
    { bg = Blitbuffer.ColorRGB32(59, 77, 97, 255),   spine = Blitbuffer.ColorRGB32(42, 56, 71, 255) },  -- Slate Navy
    { bg = Blitbuffer.ColorRGB32(58, 99, 92, 255),   spine = Blitbuffer.ColorRGB32(41, 72, 66, 255) },  -- Forest Teal
    { bg = Blitbuffer.ColorRGB32(107, 69, 89, 255),  spine = Blitbuffer.ColorRGB32(78, 48, 64, 255) },  -- Plum
    { bg = Blitbuffer.ColorRGB32(140, 107, 50, 255), spine = Blitbuffer.ColorRGB32(104, 78, 34, 255) }, -- Warm Ochre
}

local function paletteForTitle(title)
    local sum = 0
    for i = 1, #(title or "") do
        sum = (sum * 31 + title:byte(i)) % 997
    end
    local swatch = BOOK_PALETTES[(sum % #BOOK_PALETTES) + 1]
    if Screen.night_mode then
        return { bg = swatch.bg:invert(), spine = swatch.spine:invert() }
    end
    return swatch
end

local function buildEditorialCover(book, w, h, title_font_size)
    local pal = paletteForTitle(book.title)
    local spine_w = Screen:scaleBySize(7)
    local groove_w = Screen:scaleBySize(1)
    local body_w = w - spine_w - groove_w - 2 * Size.border.thin
    local pad = Screen:scaleBySize(8)
    local text_w = body_w - 2 * pad

    local spine = LineWidget:new{
        background = pal.spine:getColor8(),
        dimen = Geom:new{ w = spine_w, h = h - 2 * Size.border.thin },
    }
    local groove = LineWidget:new{
        background = COVER_MUTED,
        dimen = Geom:new{ w = groove_w, h = h - 2 * Size.border.thin },
    }
    local cover_body = FrameContainer:new{
        width = body_w,
        height = h - 2 * Size.border.thin,
        background = pal.bg,
        bordersize = 0,
        padding = pad,
        margin = 0,
        VerticalGroup:new{
            align = "center",
            TextWidget:new{
                text = book.ext or "BOOK",
                face = Font:getFace("xx_smallinfofont", 10),
                fgcolor = COVER_MUTED,
            },
            VerticalSpan:new{ width = Screen:scaleBySize(4) },
            LineWidget:new{
                background = COVER_MUTED,
                dimen = Geom:new{ w = math.floor(text_w * 0.45), h = Size.line.thin },
            },
            VerticalSpan:new{ width = Screen:scaleBySize(8) },
            CenterContainer:new{
                dimen = Geom:new{ w = text_w, h = math.max(Screen:scaleBySize(36), h - Screen:scaleBySize(56)) },
                TextBoxWidget:new{
                    text = book.title,
                    face = Font:getFace("smallinfofontbold", title_font_size or 13),
                    width = text_w,
                    alignment = "center",
                    max_lines = 4,
                    fgcolor = COVER_INK,
                    bgcolor = pal.bg,
                },
            },
        },
    }

    return FrameContainer:new{
        width = w,
        height = h,
        bordersize = Size.border.thin,
        color = pal.spine:getColor8(),
        background = pal.bg,
        radius = 0,
        padding = 0,
        margin = 0,
        HorizontalGroup:new{
            align = "top",
            spine,
            groove,
            cover_body,
        },
    }
end

local function cleanFilenameTitle(filepath)
    local _, filename = util.splitFilePathName(filepath)
    local name = filename:gsub("%.[^%.]+$", "")
    return name:gsub("[_%.]+", " ")
end

local function getFileExt(filepath)
    local ext = util.getFileNameSuffix(filepath)
    return ext and ext:upper() or "BOOK"
end

local BookCard = InputContainer:extend{
    width = 200,
    height = 220,
    book = nil,
    ui = nil,
    on_tap = nil,
    on_hold = nil,
}

function BookCard:init()
    self.dimen = Geom:new{ w = self.width, h = self.height }
    self.ges_events = {
        Tap = {
            GestureRange:new{ ges = "tap", range = self.dimen },
        },
        Hold = {
            GestureRange:new{ ges = "hold", range = self.dimen },
        },
    }

    local pad = Screen:scaleBySize(8)
    local inner_w = self.width - 2 * pad - 2 * Size.border.thin
    local cover_h = math.floor(self.height * 0.58)

    local cover_widget
    local cover_bb, original_w, original_h = Cover.get(self.book.file)
    if cover_bb then
        local scale_factor = math.min(inner_w / original_w, cover_h / original_h)
        local img = ImageWidget:new{
            image = cover_bb,
            image_disposable = false,
            scale_factor = scale_factor,
        }
        cover_widget = CenterContainer:new{
            dimen = Geom:new{ w = inner_w, h = cover_h },
            FrameContainer:new{
                bordersize = Size.border.thin,
                color = BORDER,
                padding = 0,
                margin = 0,
                img,
            },
        }
    else
        local book_w = math.min(inner_w, math.floor(cover_h * 0.74))
        cover_widget = CenterContainer:new{
            dimen = Geom:new{ w = inner_w, h = cover_h },
            buildEditorialCover(self.book, book_w, cover_h, 12),
        }
    end

    local title_w = TextBoxWidget:new{
        text = self.book.title,
        face = Font:getFace("smallinfofontbold", 13),
        width = inner_w,
        height = Screen:scaleBySize(38), height_adjust = true, height_overflow_show_ellipsis = true,
        fgcolor = INK,
        bgcolor = PANEL,
    }

    local sub_text = ""
    if self.book.authors and self.book.authors ~= "" then
        sub_text = self.book.authors:gsub("[\r\n]+", ", ")
    elseif self.book.percent and self.book.percent > 0 then
        sub_text = string.format("%d%%", math.floor(self.book.percent * 100 + 0.5))
    else
        sub_text = self.book.ext or ""
    end

    local sub_w = TextWidget:new{
        text = sub_text,
        face = Font:getFace("xx_smallinfofont", 11),
        max_width = inner_w, padding = 0,
        fgcolor = SECONDARY,
        bgcolor = PANEL,
    }

    local card_content = VerticalGroup:new{
        align = "left",
        cover_widget,
        VerticalSpan:new{ width = Screen:scaleBySize(6) },
        title_w,
        VerticalSpan:new{ width = Screen:scaleBySize(2) },
        sub_w,
    }
    if self.book.percent and self.book.percent > 0 then
        table.insert(card_content, VerticalSpan:new{ width = Screen:scaleBySize(4) })
        table.insert(card_content, ReadingProgress:new{
            width = inner_w,
            height = Screen:scaleBySize(4),
            percentage = self.book.percent,
            margin_h = 0, margin_v = 0,
            bgcolor = TRACK,
            fillcolor = ACCENT,
            bordercolor = BORDER,
            bordersize = 0,
            radius = Screen:scaleBySize(2),
        })
    end

    self[1] = FrameContainer:new{
        width = self.width,
        height = self.height,
        background = PANEL,
        color = BORDER,
        bordersize = Size.border.thin,
        radius = Screen:scaleBySize(10),
        padding = pad,
        margin = 0,
        card_content,
    }
end

function BookCard:onTap()
    if self.on_tap then
        self.on_tap(self.book)
    end
    return true
end

function BookCard:onHold()
    if self.on_hold then
        self.on_hold(self.book)
    end
    return true
end

local HomeScreen = InputContainer:extend{
    name = "homescreen",
    ui = nil,
    root_path = nil,
    page = 1,
    per_page = 4,
    books = nil,
}

function HomeScreen:init()
    self.dimen = Screen:getSize()
    self.ges_events = {
        Swipe = {
            GestureRange:new{ ges = "swipe", range = self.dimen },
        },
    }
    self:refresh()
end

function HomeScreen:_resolveBookMeta(filepath)
    local title = cleanFilenameTitle(filepath)
    local authors = ""
    local percent

    if self.ui and self.ui.coverbrowser then
        local ok, info = pcall(function()
            local BookInfoManager = require("bookinfomanager")
            return BookInfoManager:getBookInfo(filepath, false)
        end)
        if ok and info then
            if info.title and info.title ~= "" then
                title = info.title
            end
            if info.authors and info.authors ~= "" then
                authors = info.authors
            end
        end
    end

    if DocSettings:hasSidecarFile(filepath) then
        local ds = DocSettings:open(filepath)
        if ds then
            percent = ds:readSetting("percent_finished")
            local props = ds:readSetting("doc_props")
            if props then
                if (not title or title == cleanFilenameTitle(filepath)) and props.title and props.title ~= "" then
                    title = props.title
                end
                if authors == "" and props.authors and props.authors ~= "" then
                    authors = props.authors
                end
            end
        end
    end

    if (title == "Bìa sau" or title == "Back Cover") and filepath:find("/calibre-books/", 1, true) then
        title = cleanFilenameTitle(filepath)
    end
    return {
        file = filepath,
        title = BookInfo.getCustomProp("title", filepath) or title,
        authors = authors,
        percent = percent,
        ext = getFileExt(filepath),
    }
end

function HomeScreen:_scanBooks()
    local books = {}
    local seen = {}

    local function addBook(filepath)
        if not filepath or seen[filepath] then return end
        if lfs.attributes(filepath, "mode") ~= "file" then return end
        if not DocumentRegistry:hasProvider(filepath) then return end
        seen[filepath] = true
        table.insert(books, self:_resolveBookMeta(filepath))
    end

    -- Recent books first
    for _, item in ipairs(ReadHistory.hist or {}) do
        addBook(item.file)
    end

    -- Scan root_path recursively (up to depth 4, max 120 books)
    local function scanDir(dir, depth)
        if not dir or depth > 4 or #books >= 120 then return end
        local ok, iter, dir_obj = pcall(lfs.dir, dir)
        if not ok then return end
        local subdirs = {}
        local files = {}
        for entry in iter, dir_obj do
            if entry:sub(1, 1) ~= "." then
                local full = dir .. "/" .. entry
                local mode = lfs.attributes(full, "mode")
                if mode == "file" then
                    table.insert(files, full)
                elseif mode == "directory" then
                    table.insert(subdirs, full)
                end
            end
        end
        table.sort(files)
        for _, f in ipairs(files) do
            if #books >= 120 then break end
            addBook(f)
        end
        table.sort(subdirs)
        for _, d in ipairs(subdirs) do
            if #books >= 120 then break end
            scanDir(d, depth + 1)
        end
    end

    scanDir(self.root_path, 0)
    self.books = books
end

function HomeScreen:_buildHeader(w, h)
    local pad_h = Screen:scaleBySize(14)
    local icon_size = Screen:scaleBySize(28)
    local icon_pad = Screen:scaleBySize(6)

    local count = self.books and #self.books or 0
    local subtitle_text = count == 1 and _("1 book") or T(_("%1 books"), count)

    local net = Device:retrieveNetworkInfo()
    if net then subtitle_text = subtitle_text .. "  ·  " .. net end
    local title_group = VerticalGroup:new{
        align = "left",
        HorizontalGroup:new{
            align = "center",
            TextWidget:new{
                text = "Sputnik Cat",
                face = Font:getFace("tfont", 22),
                fgcolor = INK,
            },
            HorizontalSpan:new{ width = Screen:scaleBySize(6) },
            ImageWidget:new{
                file = "resources/sputnik-ninja.png",
                alpha = true,
                width = Screen:scaleBySize(22),
                height = Screen:scaleBySize(22),
            },
        },
        TextWidget:new{
            text = subtitle_text,
            face = Font:getFace("xx_smallinfofont", 13),
            fgcolor = SECONDARY,
        },
    }

    local actions = HorizontalGroup:new{
        align = "center",
        IconButton:new{
            icon = "appbar.filebrowser",
            alpha = true,
            width = icon_size,
            height = icon_size,
            padding = icon_pad,
            callback = function()
                if self.ui and self.ui.showFolderBrowser then
                    self.ui:showFolderBrowser()
                end
            end,
        },
        HorizontalSpan:new{ width = Screen:scaleBySize(4) },
        IconButton:new{
            icon = "wifi",
            alpha = true,
            width = icon_size,
            height = icon_size,
            padding = icon_pad,
            callback = function()
                require("android").openWifiSettings()
            end,
        },
        HorizontalSpan:new{ width = Screen:scaleBySize(4) },
        IconButton:new{
            icon = "appbar.search",
            alpha = true,
            width = icon_size,
            height = icon_size,
            padding = icon_pad,
            callback = function()
                UIManager:broadcastEvent(Event:new("DiscoverCalibre"))
            end,
        },
        HorizontalSpan:new{ width = Screen:scaleBySize(4) },
        IconButton:new{
            icon = "appbar.menu",
            alpha = true,
            width = icon_size,
            height = icon_size,
            padding = icon_pad,
            callback = function()
                if self.ui and self.ui.menu then
                    self.ui.menu:onShowMenu()
                end
            end,
        },
    }

    if self.ui and self.ui.ink_knight and not self.ui.simpleui then
        table.insert(actions, #actions - 1, HorizontalSpan:new{ width = Screen:scaleBySize(4) })
        table.insert(actions, #actions - 1, IconButton:new{
            icon = "appbar.chess",
            alpha = true,
            width = icon_size,
            height = icon_size,
            padding = icon_pad,
            callback = function() self.ui.ink_knight:open() end,
        })
    end

    local row_w = w - 2 * pad_h
    local actions_w = actions:getSize().w
    local left_w = row_w - actions_w

    return FrameContainer:new{
        width = w,
        height = h,
        padding_left = pad_h,
        padding_right = pad_h,
        padding_top = Screen:scaleBySize(8),
        padding_bottom = Screen:scaleBySize(6),
        bordersize = 0,
        background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{
            HorizontalGroup:new{
                align = "center",
                LeftContainer:new{
                    dimen = Geom:new{ w = left_w, h = h - Screen:scaleBySize(18) },
                    title_group,
                },
                RightContainer:new{
                    dimen = Geom:new{ w = actions_w, h = h - Screen:scaleBySize(18) },
                    actions,
                },
            },
            VerticalSpan:new{ width = Screen:scaleBySize(6) },
            LineWidget:new{
                background = BORDER,
                dimen = Geom:new{ w = row_w, h = Size.line.thin },
            },
        },
    }
end

function HomeScreen:_buildHeroBanner(w, h)
    local pad_h = Screen:scaleBySize(14)
    local card_w = w - 2 * pad_h
    local hero = self.books and self.books[1]

    if not hero then
        return CenterContainer:new{
            dimen = Geom:new{ w = w, h = h },
            FrameContainer:new{
                width = card_w,
                height = h - Screen:scaleBySize(12),
                background = PANEL,
                color = BORDER,
                bordersize = Size.border.thin,
                radius = Screen:scaleBySize(12),
                padding = Screen:scaleBySize(16),
                CenterContainer:new{
                    dimen = Geom:new{ w = card_w - Screen:scaleBySize(32), h = h - Screen:scaleBySize(44) },
                    VerticalGroup:new{
                        align = "center",
                        TextWidget:new{
                            text = _("Your library is empty"),
                            face = Font:getFace("tfont", 18),
                            fgcolor = INK,
                        },
                        VerticalSpan:new{ width = Screen:scaleBySize(8) },
                        TextBoxWidget:new{
                            text = _("Find and download ebooks from a Calibre server on your Wi-Fi network."),
                            bgcolor = PANEL,
                            face = Font:getFace("smallinfofont", 14),
                            width = card_w - Screen:scaleBySize(48),
                            alignment = "center",
                            fgcolor = SECONDARY,
                        },
                        VerticalSpan:new{ width = Screen:scaleBySize(14) },
                        Button:new{
                            text = _("Find calibre on this network"),
                            background = Screen.night_mode and Blitbuffer.Color8(185) or Blitbuffer.Color8(225),
                            bordersize = 0,
                            radius = Screen:scaleBySize(18),
                            padding_h = Screen:scaleBySize(18),
                            padding_v = Screen:scaleBySize(10),
                            callback = function()
                                UIManager:broadcastEvent(Event:new("DiscoverCalibre"))
                            end,
                        },
                    },
                },
            },
        }
    end

    local card_pad = Screen:scaleBySize(12)
    local cover_w = Screen:scaleBySize(92)
    local cover_h = h - Screen:scaleBySize(36)
    local cover_widget

    local cover_bb, original_w, original_h = Cover.get(hero.file)
    if cover_bb then
        local scale_factor = math.min(cover_w / original_w, cover_h / original_h)
        local img = ImageWidget:new{
            image = cover_bb,
            image_disposable = false,
            scale_factor = scale_factor,
        }
        cover_widget = CenterContainer:new{
            dimen = Geom:new{ w = cover_w, h = cover_h },
            FrameContainer:new{
                bordersize = Size.border.thin,
                color = BORDER,
                padding = 0,
                margin = 0,
                img,
            },
        }
    else
        cover_widget = buildEditorialCover(hero, cover_w, cover_h, 12)
    end

    local info_w = card_w - 2 * card_pad - cover_w - Screen:scaleBySize(18)
    local pct = hero.percent and math.floor(hero.percent * 100 + 0.5) or 0

    local progress_row = HorizontalGroup:new{
        align = "center",
        ReadingProgress:new{
            width = math.max(Screen:scaleBySize(80), info_w - Screen:scaleBySize(48)),
            height = Screen:scaleBySize(5),
            percentage = hero.percent or 0,
            margin_h = 0, margin_v = 0,
            bgcolor = TRACK,
            fillcolor = ACCENT,
            bordercolor = TRACK,
            bordersize = 0,
            radius = Screen:scaleBySize(3),
        },
        HorizontalSpan:new{ width = Screen:scaleBySize(8) },
        TextWidget:new{
            text = string.format("%d%%", pct),
            face = Font:getFace("xx_smallinfofont", 12),
            fgcolor = SECONDARY,
        },
    }

    local read_btn = FrameContainer:new{
        background = ACCENT,
        bordersize = 0,
        radius = Screen:scaleBySize(16),
        padding_left = Screen:scaleBySize(16),
        padding_right = Screen:scaleBySize(16),
        padding_top = Screen:scaleBySize(7),
        padding_bottom = Screen:scaleBySize(7),
        TextWidget:new{
            text = pct > 0 and _("Continue reading") or _("Read now"),
            face = Font:getFace("smallinfofontbold", 14),
            fgcolor = BUTTON_INK,
        },
    }

    local info_group = VerticalGroup:new{
        align = "left",
        TextWidget:new{
            text = _("READING NOW"),
            face = Font:getFace("xx_smallinfofont", 11),
            fgcolor = ACCENT,
        },
        VerticalSpan:new{ width = Screen:scaleBySize(4) },
        TextBoxWidget:new{
            text = hero.title,
            face = Font:getFace("tfont", 17),
            width = info_w,
            height = Screen:scaleBySize(48), height_adjust = true, height_overflow_show_ellipsis = true,
            fgcolor = INK,
            bgcolor = PANEL,
        },
        VerticalSpan:new{ width = Screen:scaleBySize(3) },
        TextWidget:new{
            text = (hero.authors and hero.authors ~= "") and hero.authors:gsub("[\r\n]+", ", ") or (hero.ext or ""),
            face = Font:getFace("xx_smallinfofont", 12),
            max_width = info_w, padding = 0,
            fgcolor = SECONDARY,
            bgcolor = PANEL,
        },
        VerticalSpan:new{ width = Screen:scaleBySize(4) },
        progress_row,
        VerticalSpan:new{ width = Screen:scaleBySize(5) },
        read_btn,
    }

    local hero_card = InputContainer:new{
        dimen = Geom:new{ w = card_w, h = h - Screen:scaleBySize(10) },
        FrameContainer:new{
            width = card_w,
            height = h - Screen:scaleBySize(10),
            background = PANEL,
            color = BORDER,
            bordersize = Size.border.thin,
            radius = Screen:scaleBySize(12),
            padding = card_pad,
            HorizontalGroup:new{
                align = "center",
                cover_widget,
                HorizontalSpan:new{ width = Screen:scaleBySize(16) },
                info_group,
            },
        },
    }
    hero_card.ges_events = {
        Tap = { GestureRange:new{ ges = "tap", range = hero_card.dimen } },
    }
    hero_card.onTap = function()
        filemanagerutil.openFile(self.ui, hero.file)
        return true
    end

    return CenterContainer:new{
        dimen = Geom:new{ w = w, h = h },
        hero_card,
    }
end

function HomeScreen:refresh()
    self:_scanBooks()
    self:buildUI()
end

function HomeScreen:paintTo(bb, x, y)
    -- Rebuild color-dependent widgets from the existing library when a menu
    -- toggles night mode. Do not scan storage again or reset the current page.
    if self.layout_night ~= Screen.night_mode then self:buildUI() end
    InputContainer.paintTo(self, bb, x, y)
end

function HomeScreen:buildUI()
    self.layout_night = Screen.night_mode
    setPalette()
    local w, h = self.dimen.w, self.dimen.h
    local header_h = Screen:scaleBySize(64)
    local hero_h = Screen:scaleBySize(192)
    local footer_h = #self.books > self.per_page + 1 and Screen:scaleBySize(44) or 0
    local section_label_h = Screen:scaleBySize(34)
    local opds = self.ui and self.ui.opds
    local calibre_h = opds and opds:getCalibreShelfHeight() or 0
    local grid_h = math.max(Screen:scaleBySize(80), h - header_h - hero_h - footer_h - section_label_h - calibre_h)

    local shelf_books = {}
    for i = 2, #(self.books or {}) do
        table.insert(shelf_books, self.books[i])
    end
    -- If only 1 book exists, also show it or leave shelf clean
    local total_pages = math.max(1, math.ceil(#shelf_books / self.per_page))
    if self.page > total_pages then self.page = total_pages end
    if self.page < 1 then self.page = 1 end

    local pad_h = Screen:scaleBySize(14)
    local gap = Screen:scaleBySize(10)
    local card_w = math.floor((w - 2 * pad_h - gap) / 2)
    local card_h = math.floor((grid_h - gap) / 2)

    local rows = VerticalGroup:new{ align = "center" }
    local start_idx = (self.page - 1) * self.per_page + 1

    for r = 0, 1 do
        local row_group = HorizontalGroup:new{ align = "top" }
        for c = 0, 1 do
            local idx = start_idx + r * 2 + c
            local book = shelf_books[idx]
            if book then
                local card = BookCard:new{
                    width = card_w,
                    height = card_h,
                    book = book,
                    ui = self.ui,
                    on_tap = function(b)
                        filemanagerutil.openFile(self.ui, b.file)
                    end,
                    on_hold = function(b)
                        if self.ui and self.ui.file_chooser and self.ui.file_chooser.showFileDialog then
                            self.ui.file_chooser:showFileDialog({
                                path = b.file,
                                is_file = true,
                            })
                        end
                    end,
                }
                table.insert(row_group, card)
            else
                table.insert(row_group, HorizontalSpan:new{ width = card_w })
            end
            if c == 0 then
                table.insert(row_group, HorizontalSpan:new{ width = gap })
            end
        end
        table.insert(rows, row_group)
        if r == 0 then
            table.insert(rows, VerticalSpan:new{ width = gap })
        end
    end

    local section_header = FrameContainer:new{
        width = w,
        height = section_label_h,
        padding_left = pad_h,
        padding_right = pad_h,
        padding_top = Screen:scaleBySize(4),
        padding_bottom = 0,
        bordersize = 0,
        background = Blitbuffer.COLOR_WHITE,
        LeftContainer:new{
            dimen = Geom:new{ w = w - 2 * pad_h, h = section_label_h - Screen:scaleBySize(4) },
            TextWidget:new{
                text = _("LIBRARY"),
                face = Font:getFace("xx_smallinfofont", 11),
                fgcolor = ACCENT,
            },
        },
    }

    local footer = CenterContainer:new{
        dimen = Geom:new{ w = w, h = footer_h },
        HorizontalGroup:new{
            align = "center",
            Button:new{
                text = "<",
                enabled = self.page > 1,
                bordersize = 0,
                default_background = Blitbuffer.COLOR_WHITE,
                callback = function()
                    if self.page > 1 then
                        self.page = self.page - 1
                        self:buildUI()
                        UIManager:setDirty(self, "ui")
                    end
                end,
            },
            HorizontalSpan:new{ width = Screen:scaleBySize(16) },
            TextWidget:new{
                text = T(_("Page %1 of %2"), self.page, total_pages),
                face = Font:getFace("xx_smallinfofont", 13),
                fgcolor = SECONDARY,
            },
            HorizontalSpan:new{ width = Screen:scaleBySize(16) },
            Button:new{
                text = ">",
                enabled = self.page < total_pages,
                bordersize = 0,
                default_background = Blitbuffer.COLOR_WHITE,
                callback = function()
                    if self.page < total_pages then
                        self.page = self.page + 1
                        self:buildUI()
                        UIManager:setDirty(self, "ui")
                    end
                end,
            },
        },
    }

    self[1] = FrameContainer:new{
        width = w,
        height = h,
        padding = 0,
        margin = 0,
        bordersize = 0,
        background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{
            align = "center",
            self:_buildHeader(w, header_h),
            self:_buildHeroBanner(w, hero_h),
            section_header,
            opds and opds:buildCalibreShelf(w, function()
                self:buildUI()
                UIManager:setDirty(self, "ui")
            end) or VerticalSpan:new{ width = 0 },
            CenterContainer:new{
                dimen = Geom:new{ w = w, h = grid_h },
                rows,
            },
            footer_h > 0 and footer or VerticalSpan:new{ width = 0 },
        },
    }
end

function HomeScreen:onSwipe(arg, ges)
    local direction = BD.flipDirectionIfMirroredUILayout(ges.direction)
    local shelf_count = math.max(0, #(self.books or {}) - 1)
    local total_pages = math.max(1, math.ceil(shelf_count / self.per_page))
    if direction == "west" and self.page < total_pages then
        self.page = self.page + 1
        self:buildUI()
        UIManager:setDirty(self, "ui")
        return true
    elseif direction == "east" and self.page > 1 then
        self.page = self.page - 1
        self:buildUI()
        UIManager:setDirty(self, "ui")
        return true
    end
    return false
end

return HomeScreen
