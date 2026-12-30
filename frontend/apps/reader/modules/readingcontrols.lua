local ButtonDialog = require("ui/widget/buttondialog")
local Device = require("device")
local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local _ = require("gettext")

local ReadingControls = {}

function ReadingControls.register(menu)
    if not Device:isAndroidHome() then return end

    local function showControls()
        local ui = menu.ui
        local dialog
        local function action(label, callback)
            return {
                text = label,
                align = "center",
                height = Device.screen:scaleBySize(47),
                font_bold = false,
                font_size = 18,
                callback = function()
                    UIManager:close(dialog)
                    callback()
                end,
            }
        end
        local function face(name, path)
            local choice = action(name, function()
                ui.font:onSetFont(name)
                ui.font:addToRecentlySelectedList(name)
            end)
            choice.font_face = path
            choice.font_size = 21
            -- The dialog closes before onSetFont reflows the page. Its checkmark
            -- is painted when the dialog opens, never over the closed page.
            choice.no_refresh_checkmark = true
            choice.checked_func = function() return ui.font.font_face == name end
            return choice
        end
        local faces
        if ui.font and ui.document.provider == "crengine" then
            faces = {
                face("Source Serif 4", "sourceserif/SourceSerif4-Regular.ttf"),
                face("Literata", "literata/Literata-Regular.ttf"),
            }
        end
        dialog = ButtonDialog:new{
            width_factor = 0.82,
            reading_panel = true,
            use_info_style = false,
            title_align = "center",
            title = ui.doc_props and ui.doc_props.display_title or _("Reading"),
            buttons = {
                { action(_("Back to library"), function() ui:onHome() end) },
                {
                    action(_("Table of contents"), function() ui:handleEvent(Event:new("ShowToc")) end),
                    action(_("Bookmarks"), function() ui:handleEvent(Event:new("ShowBookmark")) end),
                },
                {
                    action(_("Font & layout"), function() ui:handleEvent(Event:new("ShowConfigMenu")) end),
                    action(Device.screen.night_mode and _("Light mode") or _("Night mode"), function()
                        UIManager:broadcastEvent(Event:new("ToggleNightMode"))
                    end),
                },
                { action(_("All reading tools"), function() menu:onShowMenu() end) },
                faces,
            },
        }
        UIManager:show(dialog)
        return true
    end

    menu.ui:registerTouchZones({
        {
            id = "garfreader_reading_controls",
            ges = "tap",
            screen_zone = { ratio_x = 0.3, ratio_y = 0.3, ratio_w = 0.4, ratio_h = 0.4 },
            overrides = { "tap_forward", "tap_backward" },
            handler = showControls,
        },
    })
end

return ReadingControls
