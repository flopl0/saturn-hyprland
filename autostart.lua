local saturn = os.getenv("HOME") .. "/.config/quickshell/saturn"
dofile(saturn .. "/saturn.lua")
hl.on("hyprland.start", function()
    hl.exec_cmd('qs -n -p "$HOME/.config/quickshell/saturn"')
end)
