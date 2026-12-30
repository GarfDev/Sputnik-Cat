-- CRengine preserves chromatic text on Android when preserving illustration
-- colors. Its page is still presented through an inverted framebuffer.
local Palette = {}
local day = {
    ink="24272B", link="006464", quote="42554D", rail="88A296",
    source="536353", marker="92441E", note="545966",
}
local night = {
    ink="E8E6E1", link="7BDAD3", quote="C3D9C9", rail="749889",
    source="AFCAAE", marker="FFBA83", note="BBC2D0",
}
local css = [[
body { color: $ink; text-align: start; }
p { text-indent: 0; orphans: 2; widows: 2; }
p + p { margin-top: 0.53em; }
h1, h2, h3, h4 { page-break-after: avoid; text-indent: 0; }
h1 {
    font-size: 1.53em; font-weight: normal;
    text-align: center; margin: 0.87em 0 0.92em;
}
h2, h3 { margin: 1em 0 0.62em; text-align: start; }
h2 { font-size: 1.26em; }
h3 { font-size: 1.12em; }
blockquote, epigraph {
    margin: 0.92em 0.75em 0.92em 0;
    border-left: 0.075em solid $rail !important;
    padding: 0.05em 0 0.05em 0.92em;
    font-size: 0.96em; font-style: italic;
    text-align: start;
}
blockquote:dir(rtl), epigraph:dir(rtl) {
    margin: 0.95em 0 0.95em 0.45em;
    border-left: none !important;
    border-right: 0.075em solid $rail !important;
    padding: 0.05em 0.92em 0.05em 0;
}
blockquote p, epigraph p { text-indent: 0; }
blockquote, blockquote p, q, epigraph, epigraph p, .blockquote, .quote { color: $quote !important; }
blockquote cite, blockquote footer, epigraph text-author {
    display: block; margin-top: 0.43em; font-size: 0.82em;
    font-style: normal; color: $source !important; text-indent: 0;
    page-break-before: avoid;
}
aside[role~="doc-footnote"], aside[type~="footnote"] {
    margin-top: 1.35em; padding-top: 0.68em; border-top: 1px solid $rail;
    font-size: 0.81em; text-align: start;
}
aside[role~="doc-footnote"] + aside[role~="doc-footnote"],
aside[type~="footnote"] + aside[type~="footnote"] { margin-top: 0.35em; padding-top: 0; border-top: none; }
aside[type~="footnote"], aside[role~="doc-footnote"], [role~="doc-endnote"], .footnote, .endnote,
[type~="footnote"] p, [role~="doc-footnote"] p, [role~="doc-endnote"] p,
.footnote p, .endnote p, body[name="notes"] p { color: $note !important; text-indent: 0; }
a[href], a[href] * { color: $link !important; }
a[href] { text-decoration: underline !important; }
a[role~="doc-noteref"], a[type~="noteref"], sup a[href] { padding-left: 0.12em; }
a[type~="noteref"], a[type~="note"], a[role~="doc-noteref"], a.footnote-ref,
a.noteref, sup a[href], a[href] sup, a[type~="noteref"] *, a[role~="doc-noteref"] * {
    color: $marker !important; text-decoration: none !important; font-weight: bold;
}
]]
function Palette.css(dark, keep_colors)
    local colors = dark and night or day
    return (css:gsub("%$(%a+)", function(role)
        local c = assert(colors[role])
        if dark and not keep_colors then c = string.format("%06X", 0xFFFFFF - tonumber(c, 16)) end
        return "#" .. c
    end))
end
function Palette.popup(dark)
    -- MuPDF renders this panel, with inversion handled by the screen.
    local ink = dark and "29231D" or "38404A"
    local link = dark and "84252C" or day.link
    return "body, p { color: #"..ink.."; line-height: 1.42 !important; } a { color: #"..link.."; }"
end
return Palette
