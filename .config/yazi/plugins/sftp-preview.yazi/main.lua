local M = {}
local text_ext = {}
for ext in ("txt md markdown log csv tsv json yaml yml toml ini conf xml html css js ts py rs go lua sh zsh c h cpp cs java kt"):gmatch("%S+") do
    text_ext[ext] = true
end

-- Read small, uncached text directly; never write a preview over a local edit.
local function text_preview(file)
    local size = file.cha.len
    local ext = tostring(file.url.name):lower():match("%.([^.]+)$")
    if size > 65536 or not text_ext[ext] then return end
    local fd = fs.access():read(true):open(file.url)
    if not fd then return end
    local parts, left = {}, size
    while left > 0 do
        local data = fd:read(left)
        if not data or #data == 0 then break end
        parts[#parts + 1], left = data, left - #data
    end
    ya.drop(fd)
    local text = table.concat(parts)
    if left > 0 or text:find("%z") or not utf8.len(text) then return end
    return text:gsub("\r\n", "\n"):gsub("\t", "    "):gsub("[%z\1-\9\11-\31\127]", "")
end

function M:peek(job)
    local file = job.file
    if file.url.spec.scheme ~= "sftp" then return require("vfs"):peek(job) end
    local text
    if job.mime == "vfs/stale" then
        text = "远程文件已变化\n按 i 确认更新预览缓存"
    elseif file.cha.len == 0 then
        text = "空文件 · 0 B"
    else
        text = text_preview(file) or "按 i 下载并预览\n按 Enter 下载并打开"
    end
    local lines = {}
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
    local skip = math.min(job.skip, math.max(0, #lines - job.area.h))
    if skip < job.skip then
        ya.emit("peek", { skip, only_if = file.url, upper_bound = true })
        return
    end
    local visible = table.concat(lines, "\n", skip + 1, math.min(#lines, skip + job.area.h))
    ya.preview_widget(job, ui.Text(visible):area(job.area):wrap(ui.Wrap.YES))
end

function M:seek(job) require("code"):seek(job) end

local current = ya.sync(function()
    local file = cx.active.current.hovered
    if file and file.url.spec.scheme == "sftp" and not file.cha.is_dir then
        return file.url, file.cache and tostring(file.cache)
    end
end)

function M:entry()
    local url, cache = current()
    if not url then return end
    if cache and fs.cha(Url(cache)) and not ya.confirm {
        title = ui.Line(" 更新预览缓存？ "),
        body = ui.Text("将替换本地缓存。若有尚未上传的编辑，请先备份。"),
        pos = { "center", w = 56, h = 7 },
    } then return end
    ya.emit("download", { url })
end

return M
