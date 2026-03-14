-- SETUP
local PLUGIN_NAME = "Namyts's Automatic Bookmark"

local options = {
    playlist_path = "", -- optional custom path, use \\ instead of \
    bookmark_filename = "bookmark"
}

function descriptor()
    return {
        title = PLUGIN_NAME,
        version = "1.1",
        author = "Namyts",
        description = [[
            When a video is paused, save an M3U playlist with all future episodes in the folder, and the timestamp of the current episode.
        ]],
        capabilities = {"playing-listener", "input-listener"},
    }
end

-- HELPERS
local function log(text)
    if text ~= nil then
        vlc.msg.info(("[%s]: %s"):format(PLUGIN_NAME, text))
    end
end

local function splitByRegex(text, regex)
    return text:gsub(regex, ""), text:match(regex)
end

local function splitPathAndFile(path)
    return splitByRegex(path, "[^\\/]+$")
end

local function splitFileAndExtension(file)
    return splitByRegex(file, "%.[^.]+$")
end

local function normalize_path(uri)
    -- Decode URI → normal path
    local path = vlc.strings.decode_uri(uri)

    -- Remove file:/// prefix (Windows)
    path = path:gsub("^file:///", "")

    -- Convert forward slashes to backslashes
    path = path:gsub("/", "\\")

    return path
end

local function safe_m3u_filename(name)
    if vlc.strings.encode_uri then
        return vlc.strings.encode_uri(name)
    end

	log("Using fallback safe name encoder")
    return (name:gsub("([^A-Za-z0-9_%-%.~ ])", function(c)
        return string.format("%%%02X", string.byte(c))
    end):gsub(" ", "%%20"))
end


-- CORE LOGIC
local function writeBookmark()
    log("Triggered bookmark write")

    local item = vlc.input.item()
    if not item then
        log("No input item found")
        return
    end

    local fullPath = normalize_path(item:uri())
    local videoDirectory, videoFile = splitPathAndFile(fullPath)
    local videoBase, videoExt = splitFileAndExtension(videoFile)

    log("Directory: " .. videoDirectory)
    log("File: " .. videoFile)

    local files = vlc.io.readdir(videoDirectory)
    if not files then
        log("Could not read directory")
        return
    end

    table.sort(files)

    local block = {}

    -- Timestamp
    local play_time = vlc.var.get(vlc.object.input(), "time") / 1000000
    table.insert(block, "#EXTVLCOPT:start-time=" .. play_time)

    -- Build playlist
    local activated = false
    for _, f in ipairs(files) do
        local base, ext = splitFileAndExtension(f)

		if(videoFile == f) then
			activated = true
		end

        if ext == videoExt and activated then
			log("Adding: " .. f)
            table.insert(block, safe_m3u_filename(f))
        end
    end

    local fileString = table.concat(block, "\n")
    log("Playlist:\n" .. fileString)

    -- Write file
    local bookmark = ("%s.m3u"):format(options.bookmark_filename)
    os.remove(bookmark)

    local f = io.open(bookmark, "w")
    if not f then
        log("Failed to open bookmark file for writing")
        return
    end

    f:write(fileString)
    f:close()

    log("Bookmark written successfully")
end

-- HANDLERS
function activate()
end

function deactivate()
    local ok, msg = pcall(writeBookmark)
    if not ok then
        log("[ERROR in deactivate]: " .. msg)
    end
end

function playing_changed()
    if vlc.playlist.status() == "paused" then
        local ok, msg = pcall(writeBookmark)
        if not ok then
            log("[ERROR in pause]: " .. msg)
        end
    end
end

function open()
    vlc.activate()
end
