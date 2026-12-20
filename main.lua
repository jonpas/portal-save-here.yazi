--- @since 26.9.1

-- Paste the save placeholder of xdg-desktop-portal-termfilechooser into the current directory.
--
-- In a save dialog the portal opens yazi on a placeholder file. With nothing yanked, this plugin
-- moves that placeholder into the current directory (adding `_1`, `_2`, ... if the name is taken),
-- so it can be opened to save there. Otherwise it pastes as usual.
--
-- A moved placeholder is unknown to the portal, which only removes it from its original path on
-- cancel. A detached watcher removes it once yazi exits (also when the window is closed), unless
-- it was chosen as the save target.

local MARKER = "* xdg-desktop-portal-termfilechooser instructions *"

-- How long to wait for a saving application to write the file, if the result was already consumed
local SAVE_GRACE = 30

-- Runs detached from yazi: $0 = yazi PID, $1 = chooser file, $2 = moved placeholder, $3 = marker, $4 = grace
local WATCHER = [[
pid=$0 chooser=$1 moved=$2 marker=$3 grace=$4
while kill -0 "$pid" 2>/dev/null; do sleep 0.1; done
if [ -s "$chooser" ]; then
    # Selection not yet consumed by the portal: kept if the placeholder was chosen
    grep -qxF -- "$moved" "$chooser" && exit 0
elif [ ! -e "$chooser" ]; then
    # Outcome unknown (portal already consumed it): a saving application overwrites the placeholder
    sleep "$grace"
fi
[ "$(head -n 1 -- "$moved" 2>/dev/null)" = "$marker" ] && rm -f -- "$moved"
]]

local get_state = ya.sync(function()
    return #cx.yanked, cx.active.current.cwd
end)

-- Placeholder of the current save dialog, if yazi was opened on one and it was not moved yet
local function placeholder()
    if not rt.args.chooser_file or #rt.args.entries ~= 1 then
        return nil
    end

    local url = Url(tostring(rt.args.entries[1]))
    local cha = fs.cha(url)
    if not cha or cha.is_dir then
        return nil
    end

    -- Only ever touch the portal's own placeholder, never a real file (e.g. from yazi.nvim)
    local file = io.open(tostring(url), "r")
    if not file then
        return nil
    end
    local first_line = file:read("l")
    file:close()

    return first_line == MARKER and url or nil
end

-- First free path in dir: name.ext, name_1.ext, name_2.ext, ... (same scheme as the portal)
local function free_path(dir, name)
    local stem, ext = name:match("^(.+)(%.[^.]+)$")
    if not stem then -- no extension, or a dotfile like .bashrc
        stem, ext = name, ""
    end

    local candidate, n = dir:join(name), 0
    while fs.cha(candidate) do
        n = n + 1
        candidate = dir:join(stem .. "_" .. n .. ext)
    end
    return candidate
end

local function watch(moved)
    Command("sh")
        :arg({
            "-c",
            'setsid -f sh -c "$0" "$PPID" "$1" "$2" "$3" "$4" </dev/null >/dev/null 2>&1',
            WATCHER,
            tostring(rt.args.chooser_file),
            tostring(moved),
            MARKER,
            tostring(SAVE_GRACE),
        })
        :status()
end

local function paste(args)
    ya.emit("paste", { force = args.force or nil, follow = args.follow or nil })
end

return {
    entry = function(_, job)
        local yanked, cwd = get_state()
        local src = yanked == 0 and placeholder()
        if not src then
            return paste(job.args)
        end

        if src.parent == cwd then -- already here
            return ya.emit("reveal", { src })
        end

        local target = free_path(cwd, src.name)
        local status = Command("mv"):arg({ "-n", "--", tostring(src), tostring(target) }):status()
        if not status or not status.success or not fs.cha(target) then
            return ya.notify {
                title = "portal-save-here",
                content = "Could not move placeholder to " .. tostring(target),
                timeout = 5,
                level = "error",
            }
        end

        watch(target)
        ya.emit("reveal", { target })
    end,
}
