-- Use descriptive tabs only in windows containing an SFTP location.
local endpoints = {}
require("sftp"):setup(endpoints)

local function server(url)
    if url.spec.scheme ~= "sftp" then return end
    return endpoints[url.spec.domain] or url.spec.domain
end

local cwd = Header.cwd
function Header:cwd()
    local url = self._current.cwd
    local host = server(url)
    if not host then return cwd(self) end
    local path = tostring(url.path)
    if path == "." or path == "" then path = "/" end
    local text = host .. "  " .. path .. self:flags()
    return ui.Span(ui.truncate(text, { max = math.max(0, self._area.w - self._right_width), rtl = true })):style(th.mgr.cwd)
end

local redraw = Tabs.redraw
function Tabs:redraw()
    local remote = false
    for _, tab in ipairs(cx.tabs) do
        if server(tab.current.cwd) then remote = true; break end
    end
    if not remote or #cx.tabs < 2 then return redraw(self) end

    -- Match Yazi's shared outer border and inset active tab.
    local style = self:style()
    local outer, inner = th.tabs.sep_outer, th.tabs.sep_inner
    local lines = { ui.Line(outer.open):fg(style.inactive:bg()) }
    local pos = lines[1]:width()
    local width = math.floor(self:inner_width() / #cx.tabs)
    for i, tab in ipairs(cx.tabs) do
        local host = server(tab.current.cwd)
        local label = host and ("SFTP " .. host:gsub("^.-@", ""))
            or (tab.current.cwd.spec.is_virtual and tab.name or "本地 " .. tab.name)
        local name = ui.truncate(string.format(" %d %s ", i, label), { max = width })
        if i == cx.tabs.idx then
            lines[#lines + 1] = ui.Line {
                ui.Span(inner.open):fg(style.active:bg()):bg(style.inactive:bg()),
                ui.Span(name):style(style.active),
                ui.Span(inner.close):fg(style.active:bg()):bg(style.inactive:bg()),
            }
        else
            lines[#lines + 1] = ui.Line(name):style(style.inactive)
        end
        self._offsets[i], pos = pos, pos + lines[#lines]:width()
    end
    lines[#lines + 1] = ui.Line(outer.close):fg(style.inactive:bg())
    return ui.Line(lines):area(self._area)
end
