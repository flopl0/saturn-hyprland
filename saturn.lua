hl.layer_rule({name="saturn-blur", match={namespace="^saturn$"}, blur=true, no_anim=true})
local function send(action)
    hl.dispatch(hl.dsp.event("saturn-" .. action))
end
local watchdog
local function stopWatch()
    if watchdog then watchdog:set_enabled(false) end
    watchdog = nil
end
local function finish(action)
    stopWatch()
    hl.dispatch(hl.dsp.submap("reset"))
    send(action)
end
local function watch()
    if hl.get_current_submap() ~= "saturn" then stopWatch(); return end
    if not (hl.is_key_down("Super_L") or hl.is_key_down("Super_R")) then
        finish("accept")
    end
end
-- The initial Super press precedes the submap. Match its release across both modes.
for _, key in ipairs({"Super_L", "Super_R"}) do
    hl.bind(key, function()
        if watchdog and hl.get_current_submap() == "saturn" then finish("accept") end
    end, {release=true, ignore_mods=true, non_consuming=true, transparent=true, submap_universal=true})
end
local function open(hold)
    stopWatch()
    hl.dispatch(hl.dsp.submap("saturn"))
    send("open")
    if hold then watchdog = hl.timer(watch, {timeout=100, type="repeat"}) end
end
hl.bind("SUPER + Tab", function() open(true) end)
hl.bind("SUPER + SHIFT + Tab", function() open(false) end)
hl.define_submap("saturn", function()
    hl.bind("Tab", function() send("next") end)
    hl.bind("SHIFT + Tab", function() send("prev") end)
    hl.bind("SUPER + Tab", function() send("next") end)
    hl.bind("SUPER + SHIFT + Tab", function() send("prev") end)
    hl.bind("Escape", function() finish("cancel") end, {ignore_mods=true})
    hl.bind("Return", function() finish("accept") end, {ignore_mods=true})
end)
