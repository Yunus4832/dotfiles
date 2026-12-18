--- @sync entry
return {
    entry = function()
        local file = cx.active.current.hovered
        if file then
            ya.emit(file.cha.is_dir and "enter" or "open", {})
        end
    end,
}
