-- SETUP
local PLUGIN_NAME = "Namyts's Automatic Bookmark"
local bookmarkFilename = "bookmark.m3u8"

function descriptor()
    return {
        title = PLUGIN_NAME,
        version = "2.0",
        author = "Namyts",
		url = "https://github.com/Namyts/vlc-auto-resume",
        description = [[
            When a video is paused, save an M3U8 playlist with all future episodes in the folder, and the timestamp of the current episode.
        ]],
        capabilities = {"playing-listener", "input-listener"}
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
    return splitByRegex(path, "[^/]+$")
end

local function splitFileAndExtension(file)
    return splitByRegex(file, "%.[^.]+$")
end

local function convertFromVlcFormat(uri) -- VLC inputs uri with a file prefix
    local path = vlc.strings.decode_uri(uri)
    path = path:gsub("^file:///", "")
    return path
end

-- CORE LOGIC
local function writeBookmark()
    log("Triggered bookmark write")

	-- Get current file info
    local item = vlc.input.item()
    if not item then
        log("No input item found")
        return
    end

    local fullPath = convertFromVlcFormat(item:uri())
    local videoDirectory, videoFile = splitPathAndFile(fullPath)
    local videoBase, videoExt = splitFileAndExtension(videoFile)
	log("Directory: " .. videoDirectory)
    log("File: " .. videoFile)

	-- Get current timestamp
	local play_time = vlc.var.get(vlc.object.input(), "time") / 1000000

	-- Get other files in this directory
    local files = vlc.io.readdir(videoDirectory)
    if not files then
        log("Could not read directory")
        return
    end
    table.sort(files) -- sort all files alphabetically

    -- Build playlist
    local lines = {}
    table.insert(lines, "#EXTVLCOPT:start-time=" .. play_time)
   
    local activated = false
    for _, f in ipairs(files) do
        local _, ext = splitFileAndExtension(f)

		if(videoFile == f) then -- start with the current file
			activated = true
		end

        if ext == videoExt and activated then
			log("Adding: " .. f)
            table.insert(lines, f)
        end
    end

    local fileString = table.concat(lines, "\n")
    log("Playlist:\n" .. fileString)

    -- Write to file
    local bookmark = videoDirectory .. "/" .. bookmarkFilename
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
