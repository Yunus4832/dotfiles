local function warn(message)
    ya.notify { title = "SFTP", content = message, level = "error", timeout = 6 }
end

local local_dir = ya.sync(function()
    local cwd = cx.active.current.cwd
    if not cwd.spec.is_virtual then return tostring(cwd) end
    return os.getenv("YAZI_SFTP_LOCAL") or os.getenv("HOME")
end)

local root = os.getenv("YAZI_CONFIG_HOME")
    or (os.getenv("XDG_CONFIG_HOME") or os.getenv("HOME") .. "/.config") .. "/yazi"
local helper = root .. "/plugins/sftp.yazi/connect.py"

local function history(action, address, previous)
    local output = Command("python3"):arg({ helper, action, address, previous }):output()
    if not output or not output.status.success then
        warn("无法读写最近连接")
        return ""
    end
    return output.stdout
end

-- A single-column picker keeps user, host and port together on small terminals.
local Picker = { _id = "sftp-picker" }

function Picker:new(area)
    local w = math.min(74, area.w)
    local h = math.min(#self.items + 5, area.h)
    self._area = ui.Rect {
        x = area.x + math.floor((area.w - w) / 2),
        y = area.y + math.floor((area.h - h) / 2),
        w = w, h = h,
    }
    return self
end

function Picker:reflow() return { self } end

function Picker:redraw()
    local a = self._area
    if a.w < 8 or a.h < 4 then return {} end
    local border = ui.Border(ui.Edge.ALL):area(a):style(th.input.border)
        :title(ui.Line(" SFTP · 最近连接 "):align(ui.Align.CENTER))
    local elements = { ui.Clear(a), border }
    local function row(y, value, style)
        local width = a.w - 4
        local text = ui.truncate(value, { max = width })
        local padding = string.rep(" ", math.max(0, width - ui.Line(text):width()))
        elements[#elements + 1] = ui.Line(text .. padding):style(style)
            :area(ui.Rect { x = a.x + 2, y = a.y + y, w = width, h = 1 })
    end
    local count = math.max(1, a.h - 5)
    local first = math.max(1, self.index - count + 1)
    for i = first, math.min(#self.items, first + count - 1) do
        local active = i == self.index
        row(i - first + 1, (active and " › " or "   ") .. i .. "   " .. self.items[i],
            active and th.tabs.active or ui.Style())
    end
    if a.h >= 6 then
        row(a.h - 3, " j/k 选择   Enter 连接   q 返回", th.mgr.cwd)
        row(a.h - 2, " n 新建     e 编辑       d 移除", ui.Style())
    end
    return elements
end

function Picker:click() end
function Picker:scroll() end
function Picker:touch() end

local overlay = ya.sync(function(st, items, index)
    if st.menu then
        Modal:children_remove(st.menu)
        st.menu = nil
    end
    if items then
        local picker = setmetatable({ items = items, index = index }, { __index = Picker })
        st.menu = Modal:children_add(picker, 10)
    end
    ui.render()
end)

-- The synchronous Lua state is shared by setup, the load hook and tab actions.
local pending, endpoints = {}, {}
local switch_existing = ya.sync(function(_, address)
    for i, tab in ipairs(cx.tabs) do
        local spec = tab.current.cwd.spec
        if spec.scheme == "sftp" and endpoints[spec.domain] == address then
            ya.emit("tab_switch", { i - 1 })
            return true
        end
    end
    return false
end)

local native_tab = ya.sync(function(_, alias, address, previous)
    local target = "sftp://" .. alias
    local ok, url = pcall(Url, target)
    if not ok or url.spec.scheme ~= "sftp" then return false end
    endpoints[alias] = address
    for i, tab in ipairs(cx.tabs) do
        local spec = tab.current.cwd.spec
        if spec.scheme == "sftp" and spec.domain == alias then
            ya.emit("tab_switch", { i - 1 })
            return true
        end
    end
    if #cx.tabs >= 9 then
        warn("标签页已满，请先关闭一个标签页")
        return true
    end
    pending[alias] = { address, previous }
    ya.emit("tab_create", { target })
    return true
end)

local function failure(code)
    local messages = {
        [2] = "地址格式：用户名@主机:端口，例如 phone@192.168.1.2:8022",
        [3] = "服务器未响应，请检查地址、端口和共享状态",
        [4] = "主机指纹与记录不符，已取消连接",
        [5] = "未找到可用密钥，请配置 SSH Agent 或 ~/.ssh/pocketsftp",
    }
    warn(messages[code] or "无法启动 SFTP 会话")
end

local function input(previous)
    local address, event = ya.input {
        title = previous and " 编辑并连接 · 用户@主机:端口 " or " SFTP · 用户@主机:端口 ",
        value = previous or "",
        pos = { "center", w = 64 },
    }
    if event == 1 and address and not address:match("^%s*$") then
        return (address:match("^%s*(.-)%s*$"):gsub("^sftp://", ""))
    end
end

local function choose(items, index)
    local keys = { "j", "<Down>", "k", "<Up>", "<Enter>", "l", "<Right>", "n", "e", "d", "q", "<Esc>" }
    local cands = {}
    for i = 1, #items do keys[#keys + 1] = tostring(i) end
    for i, key in ipairs(keys) do cands[i] = { on = key } end
    while true do
        overlay(items, index)
        local key = keys[ya.which { cands = cands, silent = true } or 0]
        if key == "j" or key == "<Down>" then
            index = index % #items + 1
        elseif key == "k" or key == "<Up>" then
            index = (index - 2) % #items + 1
        else
            overlay()
            return key, index
        end
    end
end

local function select_address()
    local items, index = {}, 1
    for address in history("--list"):gmatch("[^\n]+") do items[#items + 1] = address end
    if #items == 0 then return input() end
    while #items > 0 do
        local key
        key, index = choose(items, index)
        if not key or key == "q" or key == "<Esc>" then return end
        if key == "n" or key == "e" then
            local previous = key == "e" and items[index] or nil
            local address = input(previous)
            if address then return address, previous end
        elseif key == "d" then
            if ya.confirm {
                title = ui.Line(" 移除连接记录？ "),
                body = ui.Text(items[index] .. "\n仅移除本机历史，保留密钥和手机配对。"),
                pos = { "center", w = 60, h = 7 },
            } then
                history("--forget", items[index])
                table.remove(items, index)
                index = math.min(index, #items)
            end
        else
            return items[tonumber(key) or index]
        end
    end
end

return {
    setup = function(_, labels)
        endpoints = labels
        local alias = os.getenv("YAZI_SFTP_SESSION")
        if alias then
            endpoints[alias] = os.getenv("YAZI_SFTP_ENDPOINT")
            pending[alias] = { endpoints[alias], os.getenv("YAZI_SFTP_PREVIOUS") }
            ya.emit("tab_switch", { 1 })
        end
        ps.sub("load", function(ev)
            local spec = ev.url.spec
            if spec.scheme ~= "sftp" then return end
            local item = pending[spec.domain]
            if not item then return end
            local done, err = ev.stage()
            if not done then return end
            pending[spec.domain] = nil
            if not err then ya.async(function() history("--remember", item[1], item[2]) end) end
        end)
    end,
    entry = function()
        local address, previous = select_address()
        if not address then return end
        if address:match("^[^@]*:.-@") then return warn("请勿在地址中输入密码") end
        if not previous and switch_existing(address) then return end
        local result, problem = Command("python3"):arg({ helper, "--native", root, address }):output()
        if not result then return warn(tostring(problem)) end
        if result.status.success then
            local service = ya.json_decode(result.stdout)
            if native_tab(service.alias, service.address, previous) then return end
        elseif result.status.code ~= 6 then
            return failure(result.status.code)
        end

        -- A service outside the startup VFS inventory needs its own config.
        local dir = local_dir()
        local permit = ui.hide()
        local status, err = Command("python3")
            :arg({ helper, root, address, dir, previous })
            :stdin(Command.INHERIT):stdout(Command.INHERIT):stderr(Command.INHERIT):status()
        permit:drop()
        if not status then warn(tostring(err))
        elseif status.code == 73 then
            -- Use the normal manager action so unfinished tasks still prompt.
            ya.emit("quit", { no_cwd_file = true })
        elseif not status.success then failure(status.code) end
    end,
}
