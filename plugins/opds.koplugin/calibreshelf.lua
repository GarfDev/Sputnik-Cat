local Blitbuffer = require("ffi/blitbuffer")
local Button = require("ui/widget/button")
local ButtonDialog = require("ui/widget/buttondialog")
local CalibreDiscovery = require("calibrediscovery")
local DataStorage = require("datastorage")
local Device = require("device")
local Geom = require("ui/geometry")
local InfoMessage = require("ui/widget/infomessage")
local InputDialog = require("ui/widget/inputdialog")
local LeftContainer = require("ui/widget/container/leftcontainer")
local NetworkMgr = require("ui/network/manager")
local OPDSBrowser = require("opdsbrowser")
local Trapper = require("ui/trapper")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local lfs = require("libs/libkoreader-lfs")
local md5 = require("ffi/sha2").md5
local url = require("socket.url")
local util = require("util")
local _ = require("gettext")

local Shelf = {}
local key = "calibre_home"
local book_limit = 3
local Screen = Device.screen
local CenterContainer = require("ui/widget/container/centercontainer")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local IconWidget = require("ui/widget/iconwidget")
local row_height = Screen:scaleBySize(48)

local function getScheme(address)
    local parsed = url.parse(address or "")
    if parsed and parsed.host and not parsed.userinfo
        and (parsed.scheme == "http" or parsed.scheme == "https") then
        return parsed.scheme
    end
end

local function newBrowser(server)
    return OPDSBrowser:extend{
        syncing = true, -- list books without requesting the search descriptor
        root_catalog_username = server.username,
        root_catalog_password = server.password,
    }
end

local function getBook(item)
    local best, best_rank
    for _, acquisition in ipairs(item.acquisitions or {}) do
        if not acquisition.count and acquisition.type ~= "borrow" and getScheme(acquisition.href) then
            local format = OPDSBrowser.getFiletype(acquisition)
            local rank = format == "epub" and 1 or format == "pdf" and 3 or 2
            if format and (not best_rank or rank < best_rank) then
                best_rank = rank
                best = { title = item.title, author = item.author, url = acquisition.href, format = format }
            end
        end
    end
    return best
end

-- Only on explicit catalog fetch, in the existing cancellable subprocess.
-- Never open a connection while painting a card or send credentials off-origin.
local function cacheThumb(browser, server, item, book)
    if not item.thumbnail or not getScheme(item.thumbnail) then return end
    local from, to = url.parse(server.url), url.parse(item.thumbnail)
    if from.host ~= to.host or from.port ~= to.port or from.scheme ~= to.scheme then return end
    local client = browser:getHttpClient()
    local socketutil = require("socketutil")
    local chunks, bytes = {}, 0
    socketutil:set_timeout(2, 4)
    local ok, code = pcall(client.request, client, {
        url = item.thumbnail, username = server.username, password = server.password,
        headers = {["Accept-Encoding"]="identity"},
        sink = function(chunk)
            if chunk then
                bytes = bytes + #chunk
                if bytes > 262144 then return nil, "thumbnail too large" end
                chunks[#chunks+1] = chunk
            end
            return 1
        end,
    })
    socketutil:reset_timeout()
    if not ok or code ~= 200 or bytes < 32 or bytes > 262144 then return end
    local data = require("ui/shelfcover").cleanThumb(table.concat(chunks))
    if not data then return end
    bytes = #data
    local file = require("ui/shelfcover").thumbPath(md5(book.url))
    local tmp = file .. ".part"
    if not util.writeToFile(data, tmp) or lfs.attributes(tmp,"size") ~= bytes or not os.rename(tmp, file) then
        os.remove(tmp)
    end
end

function Shelf.fetch(server)
    local browser = newBrowser(server)
    local address = server.url
    local catalog = browser:parseFeed(address, true)
    if not catalog then return end

    local function getItems()
        if catalog.is_opds2 then return browser:genItemTableFromCatalog2(catalog, address) end
        return browser:genItemTableFromCatalog(catalog, address)
    end

    local items = getItems()
    for _, item in ipairs(items) do
        -- Calibre encodes "Onewest" in the navigation path, independently of its UI language.
        local path = item.url and url.parse(item.url).path
        if path and path:lower():match("/navcatalog/4f6e6577657374$") then
            address = item.url
            catalog = browser:parseFeed(address, true)
            if not catalog then return end
            items = getItems()
            break
        end
    end

    local books = {}
    for _, item in ipairs(items) do
        local book = getBook(item)
        if book then
            books[#books + 1] = book
            pcall(cacheThumb, browser, server, item, book)
        end
        if #books == book_limit then break end
    end
    return { books = books, browse_url = address }
end

function Shelf.get(manager)
    manager:loadSettings()
    return manager.settings:readSetting(key, {})
end

local function withCredentials(manager, server)
    for _, saved in ipairs(manager.servers) do
        if saved.url == server.url then return saved end
    end
    return server
end

function Shelf.refresh(manager, server, on_changed)
    NetworkMgr:runWhenConnected(function()
        Trapper:wrap(function()
            local completed, result = Trapper:dismissableRunInSubprocess(function()
                return Shelf.fetch(withCredentials(manager, server))
            end, _("Loading Calibre books…"))
            if not completed then return end
            if not result then
                UIManager:show(InfoMessage:new{ text = _("Could not load the Calibre library.") })
                return
            end
            result.server = { title = server.title, url = server.url }
            manager.settings:saveSetting(key, result):flush()
            on_changed()
        end)
    end)
end

local function enterAddress(manager, on_changed)
    local dialog
    dialog = InputDialog:new{
        title = _("Calibre Content Server"),
        input = "http://",
        hint = "http://192.168.1.10:8080/opds",
        buttons = {{
            { text = _("Cancel"), callback = function() UIManager:close(dialog) end },
            { text = _("Connect"), is_enter_default = true, callback = function()
                local address = util.trim(dialog:getInputText())
                if not getScheme(address) then
                    UIManager:show(InfoMessage:new{ text = _("Enter an HTTP or HTTPS Calibre address.") })
                    return
                end
                local parsed = url.parse(address)
                if not parsed.path or parsed.path == "/" then
                    parsed.path = "/opds"
                    address = url.build(parsed)
                end
                UIManager:close(dialog)
                Shelf.refresh(manager, { title = _("Calibre"), url = address }, on_changed)
            end },
        }},
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

local function chooseServer(manager, on_changed, catalogs)
    local dialog
    local buttons = {}
    for _, catalog in ipairs(catalogs) do
        buttons[#buttons + 1] = {{ text = ("%s (%s)"):format(catalog.text, catalog.url), callback = function()
            UIManager:close(dialog)
            Shelf.refresh(manager, { title = catalog.text, url = catalog.url }, on_changed)
        end }}
    end
    buttons[#buttons + 1] = {{ text = _("Enter address"), callback = function()
        UIManager:close(dialog)
        enterAddress(manager, on_changed)
    end }}
    dialog = ButtonDialog:new{
        title = #catalogs > 0 and _("Choose a Calibre server") or _("No Calibre server found on this network"),
        buttons = buttons,
    }
    UIManager:show(dialog)
end

function Shelf.connect(manager, on_changed)
    NetworkMgr:runWhenConnected(function()
        Trapper:wrap(function()
            local completed, catalogs = Trapper:dismissableRunInSubprocess(
                CalibreDiscovery.find, _("Finding Calibre on this network…"))
            if not completed then return end
            if catalogs and #catalogs == 1 then
                local catalog = catalogs[1]
                Shelf.refresh(manager, { title = catalog.text, url = catalog.url }, on_changed)
            else
                chooseServer(manager, on_changed, catalogs or {})
            end
        end)
    end)
end

local function downloadPath(book)
    -- The ID prevents collisions across servers and books with the same title.
    local dir = DataStorage:getFullDataDir() .. "/calibre-books/" .. md5(book.url)
    local filename = util.replaceAllInvalidChars(book.title or _("Untitled")) .. "." .. book.format
    local file = dir .. "/" .. util.getSafeFilename(filename, dir)
    return file, dir
end

function Shelf.openBook(manager, server, book)
    local file, dir = downloadPath(book)
    local function open()
        if manager.opds_browser then
            manager:openDownloadedFile(file)
        else
            manager.ui:openFile(file)
        end
    end
    if (lfs.attributes(file, "size") or 0) > 0 then
        open()
        return
    end
    NetworkMgr:runWhenConnected(function()
        if manager.calibre_download then return end
        if not util.makePath(dir) then
            UIManager:show(InfoMessage:new{ text = _("Could not create the Calibre downloads folder.") })
            return
        end
        manager.calibre_download = true
        local progress = InfoMessage:new{ text = _("Downloading from Calibre…") }
        UIManager:show(progress)
        UIManager:nextTick(function()
            local source = withCredentials(manager, server)
            local browser = newBrowser(source)
            local temporary = file .. ".part"
            local from, to = url.parse(source.url), url.parse(book.url)
            local same_origin = from.scheme == to.scheme and from.host == to.host and from.port == to.port
            local ok, downloaded = pcall(browser.downloadFile, browser, temporary, book.url,
                same_origin and source.username or nil, same_origin and source.password or nil)
            manager.calibre_download = nil
            UIManager:close(progress)
            if ok and downloaded then
                local checked, valid = pcall(require("document/epubguard").download, temporary)
                if not checked or not valid then
                    os.remove(temporary)
                    UIManager:show(InfoMessage:new{
                        text = "Bản EPUB tải từ Calibre bị lỗi. Chạm vào sách để tải lại.",
                    })
                    return
                end
            end
            if ok and downloaded and (lfs.attributes(temporary, "size") or 0) > 0 and os.rename(temporary, file) then
                open()
            else
                os.remove(temporary)
                if not ok or downloaded then
                    UIManager:show(InfoMessage:new{ text = _("Could not save the Calibre book.") })
                end
            end
        end)
    end)
end

function Shelf.getHeight(manager)
    local data = Shelf.get(manager)
    return row_height * (1 + (data.books and #data.books or 0))
end

function Shelf.build(manager, width, on_changed)
    local data = Shelf.get(manager)
    local rows = VerticalGroup:new{}
    local function add(text, callback, hold_callback, book)
        local gutter = Screen:scaleBySize(14)
        local inset = Screen:scaleBySize(12)
        local icon = Screen:scaleBySize(20)
        local gap = Screen:scaleBySize(10)
        local first = #rows == 0
        local label_width = width - 2 * (gutter + inset + icon + gap)
        local button = Button:new{
            text = text, align = "left", width = width - 2 * gutter,
            max_width = label_width + 2 * inset,
            height = row_height - Screen:scaleBySize(6),
            text_font_size = first and 15 or 13, text_font_bold = first,
            bordersize = 0, radius = Screen:scaleBySize(9),
            default_background = Screen.night_mode and Blitbuffer.Color8(226) or Blitbuffer.Color8(242),
            padding_v = 0, padding_h = inset,
            callback = callback, hold_callback = hold_callback,
        }
        local art
        if book then
            local file = downloadPath(book)
            do
                local bb, w, h = require("ui/shelfcover").get(file)
                if bb then
                    local height = Screen:scaleBySize(34)
                    art = CenterContainer:new{
                        dimen = Geom:new{w=icon, h=height},
                        require("ui/widget/imagewidget"):new{
                            image=bb, image_disposable=false, scale_factor=math.min(icon/w, height/h),
                        },
                    }
                end
            end
        end
        button.label_container.dimen.w = label_width
        button.frame[1] = HorizontalGroup:new{
            align = "center",
            art or IconWidget:new{ icon = first and "appbar.search" or "book.opened", alpha = true, width = icon, height = icon },
            HorizontalSpan:new{width = gap},
            button.label_container,
            HorizontalSpan:new{width = gap},
            IconWidget:new{ icon = "chevron.right", alpha = true, width = icon, height = icon },
        }
        rows[#rows+1] = CenterContainer:new{
            dimen = Geom:new{ w = width, h = row_height },
            button,
        }
    end
    if data.server then
        add(_("Calibre · Browse all"), function()
            manager:setupOPDSBrowser()
            UIManager:show(manager.opds_browser)
            local server = withCredentials(manager, data.server)
            local browser = manager.opds_browser
            local selectItem = browser.onMenuSelect
            function browser:onMenuSelect(item)
                local book = getBook(item)
                if book then
                    Shelf.openBook(manager, data.server, book)
                    return true
                end
                return selectItem(self, item)
            end
            manager.opds_browser:onMenuSelect{
                text = server.title, url = data.browse_url or server.url,
                username = server.username, password = server.password,
            }
        end, function()
            local dialog
            dialog = ButtonDialog:new{
                title = _("Calibre"),
                buttons = {
                    {{ text = _("Refresh books"), callback = function()
                        UIManager:close(dialog)
                        Shelf.refresh(manager, withCredentials(manager, data.server), on_changed)
                    end }},
                    {{ text = _("Find another server"), callback = function()
                        UIManager:close(dialog)
                        Shelf.connect(manager, on_changed)
                    end }},
                },
            }
            UIManager:show(dialog)
        end)
        for _, book in ipairs(data.books or {}) do
            add(book.title, function() Shelf.openBook(manager, data.server, book) end, nil, book)
        end
    else
        add(_("Calibre · Find library"), function() Shelf.connect(manager, on_changed) end)
    end
    return rows
end

function Shelf.installSimpleUI()
    local FileManager = require("apps/filemanager/filemanager")
    local fm = FileManager.instance
    if not fm or not fm.simpleui then return end

    local previous_path = package.path
    if fm.simpleui.path then package.path = fm.simpleui.path .. "/?.lua;" .. previous_path end
    local ok, modules, home, layout, settings = pcall(function()
        return require("modules/sui_moduleregistry"), require("screens/sui_homescreen"),
            require("infra/sui_layout"), require("infra/sui_store")
    end)
    package.path = previous_path
    if not ok or not modules.register or modules.get("garfreader_calibre") then return end

    local function manager()
        local active = FileManager.instance
        return active and active.opds
    end

    local id = "garfreader_calibre"
    local prefix = "simpleui_hs_"
    modules.register{
        id = id,
        name = _("Calibre"),
        category = "books",
        enabled_key = id .. "_enabled",
        default_on = false,
        getHeight = function()
            local opds = manager()
            return opds and Shelf.getHeight(opds) or 0
        end,
        build = function(width)
            local opds = manager()
            if opds then return Shelf.build(opds, width, home.refreshNow) end
        end,
    }

    if not settings:get("garfreader_calibre_added") then
        local current = layout.load(prefix, "simpleui_layout")
        local first = current.pages[1]
        if first and not modules.isEnabled(modules.get(id), prefix) then
            table.insert(first.modules, math.min(2, #first.modules + 1), id)
            layout.save(current, prefix, "simpleui_layout", "hs", { silent = true })
        end
        settings:set("garfreader_calibre_added", true)
    end
    home.refreshNow()
end

return Shelf
