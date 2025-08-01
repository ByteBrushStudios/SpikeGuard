-- SpikeGuard Version Management Module
-- Handles version checking and update notifications

local VersionManager = {}

-- Current version information
VersionManager.CurrentVersion = "1.0.0"
VersionManager.GitHubRepo = "ByteBrushStudios/SpikeGuard"
VersionManager.UpdateCheckURL = "https://api.github.com/repos/ByteBrushStudios/SpikeGuard/releases/latest"
VersionManager.FallbackURL = "https://api.github.com/repos/ByteBrushStudios/SpikeGuard/releases"

-- Internal state
local lastVersionCheck = 0
local versionCheckInterval = 3600000 -- 1 hour in milliseconds
local latestVersion = nil
local updateAvailable = false

-- Function to parse version string into comparable numbers
function VersionManager.ParseVersion(versionString)
    local major, minor, patch = versionString:match("(%d+)%.(%d+)%.(%d+)")
    if not major then return nil end
    return {
        major = tonumber(major),
        minor = tonumber(minor),
        patch = tonumber(patch),
        string = versionString
    }
end

-- Function to compare two version objects
function VersionManager.CompareVersions(current, latest)
    if not current or not latest then return false end
    
    if latest.major > current.major then return true end
    if latest.major < current.major then return false end
    
    if latest.minor > current.minor then return true end
    if latest.minor < current.minor then return false end
    
    if latest.patch > current.patch then return true end
    
    return false
end

-- Function to perform HTTP version check with improved error handling
function VersionManager.CheckForUpdates(callback)
    callback = callback or function() end
    
    -- Use FXServer's HTTP client with improved error handling
    PerformHttpRequest(VersionManager.UpdateCheckURL, function(statusCode, responseText, headers)
        if statusCode == 200 then
            local success, data = pcall(json.decode, responseText)
            if success and data.tag_name then
                local remoteVersion = data.tag_name:gsub("^v", "") -- Remove 'v' prefix if present
                local currentVer = VersionManager.ParseVersion(VersionManager.CurrentVersion)
                local latestVer = VersionManager.ParseVersion(remoteVersion)
                
                if latestVer then
                    latestVersion = latestVer.string
                    updateAvailable = VersionManager.CompareVersions(currentVer, latestVer)
                    
                    if updateAvailable then
                        print(string.format("^3[SpikeGuard]^7 Update available! Current: v%s, Latest: v%s", 
                            VersionManager.CurrentVersion, latestVersion))
                        print(string.format("^3[SpikeGuard]^7 Download: https://github.com/%s/releases/latest", 
                            VersionManager.GitHubRepo))
                        
                        -- Store update info for status reporting
                        VersionManager.UpdateInfo = {
                            available = true,
                            current = VersionManager.CurrentVersion,
                            latest = latestVersion,
                            url = data.html_url or string.format("https://github.com/%s/releases/latest", VersionManager.GitHubRepo),
                            published_at = data.published_at,
                            name = data.name
                        }
                    else
                        print(string.format("^2[SpikeGuard]^7 Version up to date (v%s)", VersionManager.CurrentVersion))
                        VersionManager.UpdateInfo = {
                            available = false,
                            current = VersionManager.CurrentVersion,
                            latest = latestVersion
                        }
                    end
                    
                    pcall(callback, true, updateAvailable, latestVersion)
                else
                    print("^1[SpikeGuard]^7 Failed to parse version from GitHub response")
                    pcall(callback, false, false, nil)
                end
            else
                print(string.format("^1[SpikeGuard]^7 Failed to parse GitHub API response: %s", responseText))
                pcall(callback, false, false, nil)
            end
        else
            -- If the specific release endpoint fails, try the general releases endpoint
            print(string.format("^3[SpikeGuard]^7 Primary version check failed (HTTP %d), trying fallback...", statusCode))
            
            PerformHttpRequest(VersionManager.FallbackURL, function(fbStatusCode, fbResponseText, fbHeaders)
                if fbStatusCode == 200 then
                    local success, data = pcall(json.decode, fbResponseText)
                    if success and type(data) == "table" and #data > 0 then
                        -- Find the most recent release
                        local latestRelease = data[1] -- Releases are sorted by date
                        
                        if latestRelease and latestRelease.tag_name then
                            local remoteVersion = latestRelease.tag_name:gsub("^v", "")
                            local currentVer = VersionManager.ParseVersion(VersionManager.CurrentVersion)
                            local latestVer = VersionManager.ParseVersion(remoteVersion)
                            
                            if latestVer then
                                latestVersion = latestVer.string
                                updateAvailable = VersionManager.CompareVersions(currentVer, latestVer)
                                
                                if updateAvailable then
                                    print(string.format("^3[SpikeGuard]^7 Update available! Current: v%s, Latest: v%s", 
                                        VersionManager.CurrentVersion, latestVersion))
                                    print(string.format("^3[SpikeGuard]^7 Download: https://github.com/%s/releases/latest", 
                                        VersionManager.GitHubRepo))
                                    
                                    -- Store update info for status reporting
                                    VersionManager.UpdateInfo = {
                                        available = true,
                                        current = VersionManager.CurrentVersion,
                                        latest = latestVersion,
                                        url = latestRelease.html_url,
                                        published_at = latestRelease.published_at,
                                        name = latestRelease.name
                                    }
                                else
                                    print(string.format("^2[SpikeGuard]^7 Version up to date (v%s)", VersionManager.CurrentVersion))
                                    VersionManager.UpdateInfo = {
                                        available = false,
                                        current = VersionManager.CurrentVersion,
                                        latest = latestVersion
                                    }
                                end
                                
                                pcall(callback, true, updateAvailable, latestVersion)
                                return
                            end
                        end
                    end
                    
                    print("^1[SpikeGuard]^7 Failed to parse version from fallback response")
                    pcall(callback, false, false, nil)
                else
                    print(string.format("^1[SpikeGuard]^7 All version checks failed. Using cached version info."))
                    pcall(callback, false, false, nil)
                end
            end, "GET", "", {
                ["User-Agent"] = string.format("SpikeGuard/%s FXServer", VersionManager.CurrentVersion)
            })
        end
    end, "GET", "", {
        ["User-Agent"] = string.format("SpikeGuard/%s FXServer", VersionManager.CurrentVersion)
    })
end

-- Function to check if it's time for a version check
function VersionManager.ShouldCheckVersion()
    local currentTime = GetGameTimer()
    return (currentTime - lastVersionCheck) >= versionCheckInterval
end

-- Function to perform scheduled version check
function VersionManager.ScheduledVersionCheck()
    if VersionManager.ShouldCheckVersion() then
        lastVersionCheck = GetGameTimer()
        VersionManager.CheckForUpdates(function(success, updateAvailable, latestVersion)
            if success and updateAvailable then
                -- Trigger event for other systems to handle update notification
                TriggerEvent('spikeguard:updateAvailable', {
                    current = VersionManager.CurrentVersion,
                    latest = latestVersion,
                    info = VersionManager.UpdateInfo
                })
            end
        end)
    end
end

-- Function to get current version info
function VersionManager.GetVersionInfo()
    return {
        current = VersionManager.CurrentVersion,
        latest = latestVersion,
        update_available = updateAvailable,
        last_check = lastVersionCheck,
        update_info = VersionManager.UpdateInfo or {}
    }
end

-- Function to manually trigger version check (for console commands)
function VersionManager.ManualVersionCheck()
    print("^3[SpikeGuard]^7 Checking for updates...")
    VersionManager.CheckForUpdates(function(success, updateAvailable, latestVersion)
        if not success then
            print("^1[SpikeGuard]^7 Failed to check for updates. Please check your internet connection.")
        end
    end)
end

-- Initialize version manager
function VersionManager.Initialize()
    print(string.format("^2[SpikeGuard]^7 Version Manager initialized (v%s)", VersionManager.CurrentVersion))
    
    -- Perform initial version check after a delay to allow server to fully start
    CreateThread(function()
        Wait(10000) -- Wait 10 seconds after resource start
        VersionManager.CheckForUpdates()
    end)
    
    -- Set up periodic version checks
    CreateThread(function()
        while true do
            Wait(60000) -- Check every minute if it's time for update check
            VersionManager.ScheduledVersionCheck()
        end
    end)
end

return VersionManager
