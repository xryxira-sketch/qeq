local __crimsonRunOK, __crimsonRunError = pcall(function()
local CrimsonScope = {}
CrimsonScope.Players =  game:GetService("Players")
CrimsonScope.UIS =  game:GetService("UserInputService")
CrimsonScope.TS =  game:GetService("TweenService")
CrimsonScope.Workspace =  game:GetService("Workspace")
CrimsonScope.ReplicatedStorage =  game:GetService("ReplicatedStorage")
CrimsonScope.HttpService =  game:GetService("HttpService")

CrimsonScope.Player =  CrimsonScope.Players.LocalPlayer
CrimsonScope.PlayerGui =  CrimsonScope.Player:WaitForChild("PlayerGui")

if shared.UnfoundGUI and shared.UnfoundGUI.Destroy then
    pcall(shared.UnfoundGUI.Destroy)
end

do
    local old = CrimsonScope.PlayerGui:FindFirstChild("UnfoundCrimsonGUI")

    if old then
        old:Destroy()
    end
end

CrimsonScope.Connections =  {}
CrimsonScope.UI =  {}
CrimsonScope.Storage =  {}

CrimsonScope.UI.Connect = function(signal,callback)
    local connection = signal:Connect(callback)
    CrimsonScope.Connections[#CrimsonScope.Connections+1] = connection
    return connection
end

CrimsonScope.T =  {
    Background = Color3.fromRGB(10,12,17),
    Panel = Color3.fromRGB(14,17,23),
    Sidebar = Color3.fromRGB(12,15,21),
    Card = Color3.fromRGB(21,26,35),
    Hover = Color3.fromRGB(27,32,43),
    Border = Color3.fromRGB(48,55,68),

    Red = Color3.fromRGB(227,38,62),
    BrightRed = Color3.fromRGB(255,62,82),
    DarkRed = Color3.fromRGB(104,20,33),

    White = Color3.fromRGB(240,238,233),
    Muted = Color3.fromRGB(144,154,171),
    Dim = Color3.fromRGB(102,111,128),

    Track = Color3.fromRGB(48,52,62),
    Knob = Color3.fromRGB(245,245,250),
    KnobOff = Color3.fromRGB(170,175,186),
    Amber = Color3.fromRGB(230,165,80),
    Green = Color3.fromRGB(50,215,115),
    Blue = Color3.fromRGB(48,178,255),
}

CrimsonScope.BASE_W =  840
CrimsonScope.BASE_H =  565
CrimsonScope.HEADER_H =  54
CrimsonScope.SIDEBAR_W =  178
CrimsonScope.FOOTER_H =  30
CrimsonScope.CORNER =  14
CrimsonScope.MINI_SIZE =  62
CrimsonScope.EDGE_MARGIN =  8

CrimsonScope.Storage.PresetFile = "Unfound_Crimson_Preset.json"

CrimsonScope.Storage.GetExecutorFunction = function(name)
    local environments = {}
    local seen = {}
    local function addEnvironment(environment)
        if type(environment) == "table" and not seen[environment] then
            seen[environment] = true
            environments[#environments + 1] = environment
        end
    end

    pcall(function()
        if type(getgenv) == "function" then addEnvironment(getgenv()) end
    end)
    pcall(function()
        if type(getfenv) == "function" then
            addEnvironment(getfenv(0))
            addEnvironment(getfenv(1))
        end
    end)
    pcall(function()
        if type(getrenv) == "function" then addEnvironment(getrenv()) end
    end)
    pcall(function() addEnvironment(_G) end)
    pcall(function() addEnvironment(shared) end)

    local function readFrom(environment)
        local ok, value = pcall(function() return environment[name] end)
        if ok and type(value) == "function" then return value end
        return nil
    end

    for _, environment in ipairs(environments) do
        local value = readFrom(environment)
        if value then return value end
        if name == "readfile" or name == "writefile" then
            local ok, nested = pcall(function()
                local synApi = environment.syn
                if type(synApi) == "table" and type(synApi.io) == "table" then
                    return synApi.io[name]
                end
                return nil
            end)
            if ok and type(nested) == "function" then return nested end
        end
    end
    return nil
end

CrimsonScope.Storage.ReadPersistentPreset = function()
    local read = CrimsonScope.Storage.GetExecutorFunction("readfile")
    if not read then
        return nil, "File storage unavailable; session storage only."
    end

    local isfile = CrimsonScope.Storage.GetExecutorFunction("isfile")
    if isfile then
        local ok, exists = pcall(isfile, CrimsonScope.Storage.PresetFile)
        if not ok or not exists then
            return nil, "No saved preset file found."
        end
    end

    local ok, contents = pcall(read, CrimsonScope.Storage.PresetFile)
    if not ok or type(contents) ~= "string" or contents == "" then
        return nil, "Could not read the preset file."
    end

    local decodeOK, preset = pcall(function()
        return CrimsonScope.HttpService:JSONDecode(contents)
    end)
    if decodeOK and type(preset) == "table" then
        return preset, "Persistent preset found."
    end
    return nil, "Preset file is invalid JSON."
end

CrimsonScope.Storage.WritePersistentPreset = function(preset)
    local write = CrimsonScope.Storage.GetExecutorFunction("writefile")
    if not write then
        return false, "This environment has no writefile(); saved for this session only."
    end

    local encodeOK, contents = pcall(function()
        return CrimsonScope.HttpService:JSONEncode(preset)
    end)
    if not encodeOK then
        return false, "Could not encode the preset."
    end

    local writeOK, writeResult = pcall(write, CrimsonScope.Storage.PresetFile, contents)
    if not writeOK or writeResult == false then
        return false, "File write failed: " .. tostring(writeResult)
    end
    return true, "Saved to " .. CrimsonScope.Storage.PresetFile
end

CrimsonScope.Storage.ProfileLibraryFile = "Unfound_Crimson_Profiles.json"
CrimsonScope.Storage.MaxNamedProfiles = 16

CrimsonScope.Storage.NormalizeProfileLibrary = function(value)
    if type(value) ~= "table" then
        return nil
    end
    if type(value.Profiles) ~= "table" then
        return nil
    end

    local normalized = {
        Version = 1,
        ActiveProfile = type(value.ActiveProfile) == "string" and value.ActiveProfile or nil,
        AutoLoad = value.AutoLoad ~= false,
        Profiles = {},
    }

    local count = 0
    for name, preset in pairs(value.Profiles) do
        if type(name) == "string" and #name > 0
            and type(preset) == "table"
            and type(preset.Categories) == "table"
            and type(preset.Settings) == "table" then
            normalized.Profiles[name] = preset
            count += 1
            if count >= CrimsonScope.Storage.MaxNamedProfiles then
                break
            end
        end
    end

    if normalized.ActiveProfile and not normalized.Profiles[normalized.ActiveProfile] then
        normalized.ActiveProfile = nil
    end
    return normalized
end

CrimsonScope.ServerProfileRemoteWaited =  false
CrimsonScope.CachedServerProfileRemote =  nil

CrimsonScope.Storage.GetServerProfileRemote = function()
    local remote = CrimsonScope.ReplicatedStorage:FindFirstChild("UnfoundCrimsonPresetRemote")
    if not remote and not CrimsonScope.ServerProfileRemoteWaited then
        CrimsonScope.ServerProfileRemoteWaited = true
        remote = CrimsonScope.ReplicatedStorage:WaitForChild("UnfoundCrimsonPresetRemote", 1.5)
    end
    if remote and remote:IsA("RemoteFunction") then
        CrimsonScope.CachedServerProfileRemote = remote
        return remote
    end
    return CrimsonScope.CachedServerProfileRemote
end

CrimsonScope.BootProfileServerReadStatus =  nil

CrimsonScope.Storage.ReadPersistentProfileLibrary = function()

    local serverRemote = CrimsonScope.Storage.GetServerProfileRemote()
    if serverRemote then
        local serverOK, response = pcall(function()
            return serverRemote:InvokeServer({Action = "LoadLibrary"})
        end)
        if serverOK and type(response) == "table" and response.Success == true then
            local serverLibrary = CrimsonScope.Storage.NormalizeProfileLibrary(response.Library)
            if serverLibrary then
                return serverLibrary, response.Message or "Server DataStore preset library loaded."
            end
        elseif serverOK and type(response) == "table" and response.Message then

            CrimsonScope.BootProfileServerReadStatus = tostring(response.Message)
        elseif not serverOK then
            CrimsonScope.BootProfileServerReadStatus = "Server preset service unavailable: " .. tostring(response)
        end
    end

    local read = CrimsonScope.Storage.GetExecutorFunction("readfile")
    if not read then
        return nil, "Named preset file storage unavailable; session library only."
    end

    local isfile = CrimsonScope.Storage.GetExecutorFunction("isfile")
    if isfile then
        local ok, exists = pcall(isfile, CrimsonScope.Storage.ProfileLibraryFile)
        if not ok or not exists then
            return nil, "No named preset library file found yet."
        end
    end

    local ok, contents = pcall(read, CrimsonScope.Storage.ProfileLibraryFile)
    if not ok or type(contents) ~= "string" or contents == "" then
        return nil, "Could not read the named preset library."
    end

    local decodedOK, decoded = pcall(function()
        return CrimsonScope.HttpService:JSONDecode(contents)
    end)
    if not decodedOK then
        return nil, "Named preset library contains invalid JSON."
    end

    local normalized = CrimsonScope.Storage.NormalizeProfileLibrary(decoded)
    if not normalized then
        return nil, "Named preset library has an unsupported structure."
    end
    return normalized, "Named preset library loaded."
end

CrimsonScope.Storage.WritePersistentProfileLibrary = function(library)
    local normalized = CrimsonScope.Storage.NormalizeProfileLibrary(library)
    if not normalized then
        return false, "Profile library failed validation."
    end

    local encodeOK, contents = pcall(function()
        return CrimsonScope.HttpService:JSONEncode(normalized)
    end)
    if not encodeOK then
        return false, "Could not encode named presets."
    end

    local serverRemote = CrimsonScope.Storage.GetServerProfileRemote()
    if serverRemote then
        local serverOK, response = pcall(function()
            return serverRemote:InvokeServer({
                Action = "SaveLibrary",
                Library = normalized,
            })
        end)
        if serverOK and type(response) == "table" and response.Success == true then
            shared.UnfoundCrimsonProfileLibrary = normalized
            return true, response.Message or "Saved to the game's server DataStore."
        end
        local serverMessage = serverOK and type(response) == "table"
            and tostring(response.Message or "Server rejected the profile library.")
            or ("Server save failed: " .. tostring(response))
        shared.UnfoundCrimsonProfileLibrary = normalized

        local write = CrimsonScope.Storage.GetExecutorFunction("writefile")
        if not write then
            return false, serverMessage .. " Session copy retained."
        end
        local encodeOK, contents = pcall(function()
            return CrimsonScope.HttpService:JSONEncode(normalized)
        end)
        if not encodeOK then
            return false, "Could not encode named presets after server save failure. " .. serverMessage
        end
        local writeOK, writeResult = pcall(write, CrimsonScope.Storage.ProfileLibraryFile, contents)
        if writeOK and writeResult ~= false then
            return true, "Saved to local profile file; server save unavailable. " .. serverMessage
        end
        return false, serverMessage .. " Local file fallback also failed; session copy retained."
    end

    local write = CrimsonScope.Storage.GetExecutorFunction("writefile")
    if not write then
        shared.UnfoundCrimsonProfileLibrary = normalized
        return false, "Saved to this live client session only; add the server preset service or use an environment with writefile()."
    end

    local writeOK, writeResult = pcall(write, CrimsonScope.Storage.ProfileLibraryFile, contents)
    if not writeOK or writeResult == false then
        shared.UnfoundCrimsonProfileLibrary = normalized
        return false, "File write failed; a session copy was retained: " .. tostring(writeResult)
    end

    shared.UnfoundCrimsonProfileLibrary = normalized
    return true, "Saved named presets to " .. CrimsonScope.Storage.ProfileLibraryFile
end

CrimsonScope.BootProfileLibrary, CrimsonScope.BootProfileLibraryStatus =  CrimsonScope.Storage.ReadPersistentProfileLibrary()
if not CrimsonScope.BootProfileLibrary and CrimsonScope.BootProfileServerReadStatus then
    CrimsonScope.BootProfileLibraryStatus = CrimsonScope.BootProfileServerReadStatus .. " File/session fallback will be used."
end
CrimsonScope.ProfileLibrary =  CrimsonScope.Storage.NormalizeProfileLibrary(
    CrimsonScope.BootProfileLibrary or shared.UnfoundCrimsonProfileLibrary
) or {
    Version = 1,
    ActiveProfile = nil,
    AutoLoad = true,
    Profiles = {},
}
shared.UnfoundCrimsonProfileLibrary = CrimsonScope.ProfileLibrary
CrimsonScope.BootNamedProfileName =  CrimsonScope.ProfileLibrary.AutoLoad ~= false
    and CrimsonScope.ProfileLibrary.ActiveProfile or nil
CrimsonScope.BootNamedPreset =  CrimsonScope.BootNamedProfileName
    and CrimsonScope.ProfileLibrary.Profiles[CrimsonScope.BootNamedProfileName] or nil

CrimsonScope.BootPreset, CrimsonScope.BootPresetStatus =  CrimsonScope.Storage.ReadPersistentPreset()

CrimsonScope.State =  {
    Master = true,

    Categories = {
        Creatures = true,
        Weapons = false,
        Ammo = false,
        Armor = false,
        Hazmat = false,
        Shields = false,
        Backpacks = false,
        Terminals = false,
        ["Old PCs"] = false,
        QuestItems = true,
        Food = false,
        Drinks = false,
        Adrenaline = false,
        Medical = false,
        MycoStim = false,
        Crafting = false,
        Resources = false,
        Upgrades = false,
        Flames = false,
        Furniture = false,
        Beartraps = false,
        Barricades = false,
        Pallets = false,
        Vents = false,
        Unknown = false,
        Players = false,
    },

    Settings = {
        Names = true,
        Distance = true,
        AlwaysOnTop = true,
        IgnoreFurniture = true,
        LocationText = true,
        LocationMarkers = true,
        LocationXray = true,
        LocationDistance = true,
        LocationLabelSize = 17,
        LocationMaxDistance = 6000,

        HumanoidValidation = true,
        ExcludePlayers = true,
        PlayerHealthText = true,
        CreatureDirectionMode = "Behind Only",
        CreatureBehindAlert = true,
        EntityDetectorEnabled = true,
        EntityDetectorStyle = "Crimson",
        EntityDetectorPosition = {0.5, 0, 0, 54},
        EntityDetectorWidth = 340,
        EntityDetectorHeight = 64,
        EntityDetectorOpacity = 96,
        EntityDetectorCornerRadius = 10,
        EntityDetectorAccentHex = "",
        EntityDetectorRange = 1600,
        EntityDetectorOccludedOnly = false,
        EntityDetectorRequireAggro = false,
        AimAssistEnabled = false,
        AimAssistFOV = 150,
        AimAssistRange = 1200,
        AimAssistShowFOV = false,
        AimAssistSmoothing = 18,
        AimAssistRequireLOS = true,
        AimAssistHeadOnly = false,
        ThirdPersonEnabled = false,
        ThirdPersonMinZoom = 8,
        ThirdPersonMaxZoom = 26,
        ForceFOV = false,
        CameraFOV = 80,
        ThreatRadarEnabled = false,
        ThreatRadarRange = 450,
        OffscreenCreatureIndicators = false,
        OffscreenItemIndicators = false,
        Show3DBoxes = false,
        Max3DBoxes = 60,

        MaxDistance = 5000,
        RefreshRate = 8,
        ReducedMotion = false,
        AutoLoadPreset = CrimsonScope.ProfileLibrary.AutoLoad ~= false,
        PerformanceProfile = "Medium",
        AdaptiveThrottle = true,
        StreamBurstGuard = true,
        PairHighlightsWithLabels = false,
        CrowdedLabelManagement = false,
        LabelScope = "Full",
        ShowHelperDiagnostics = false,

        OutlineOnly = false,
        ShowCategory = false,
        ShowConfidence = false,
        HealthBars = true,
        HealthPercentage = true,
        LabelSize = 13,
        LabelOffset = 27,
        FillOpacity = 16,
        MaxLabels = 96,
        MaxHighlights = 180,
        ScanBatchSize = 18,
        ScanDelayMs = 45,
        ScanBudgetMs = 2.0,
        UpdateBatchSize = 28,
        InterfaceScale = 100,
        UITheme = "Crimson",
        UIAccentHex = "",
        UIDensity = "Comfortable",
        UICornerRadius = 10,
        UIAnimationSpeed = 100,
        UISidebarWidth = 178,
        ESPColorOverrides = {},
    },
}

CrimsonScope.FactoryDefaults =  {
    Master = CrimsonScope.State.Master,
    Categories = table.clone(CrimsonScope.State.Categories),
    Settings = table.clone(CrimsonScope.State.Settings),
}
CrimsonScope.FactoryDefaults.Settings.ESPColorOverrides = {}
CrimsonScope.FactoryDefaults.Settings.EntityDetectorPosition = table.clone(CrimsonScope.State.Settings.EntityDetectorPosition)

do
    local saved = nil
    if CrimsonScope.ProfileLibrary.AutoLoad ~= false then
        saved = CrimsonScope.BootNamedPreset or CrimsonScope.BootPreset or shared.UnfoundCrimsonPreset
    end
    if type(saved) == "table" then
        shared.UnfoundCrimsonPreset = saved
        CrimsonScope.State.Settings.AutoLoadPreset = saved.AutoLoad ~= false

        if saved.AutoLoad ~= false then
            if type(saved.Master) == "boolean" then
                CrimsonScope.State.Master = saved.Master
            end

            if type(saved.Categories) == "table" then
                for name, current in pairs(CrimsonScope.State.Categories) do
                    local value = saved.Categories[name]
                    if type(value) == "boolean" then
                        CrimsonScope.State.Categories[name] = value
                    end
                end

                local legacyFoodWater = saved.Categories.FoodWater
                if type(saved.Categories.Food) ~= "boolean" then
                    CrimsonScope.State.Categories.Food = legacyFoodWater == true
                end
                if type(saved.Categories.Drinks) ~= "boolean" then
                    CrimsonScope.State.Categories.Drinks = legacyFoodWater == true
                end

                if saved.Categories.Furniture == nil then
                    CrimsonScope.State.Categories.Furniture = saved.Categories.Cabinets == true
                end

                if tonumber(saved.Version) == 4 and type(saved.Categories.Furniture) == "boolean" then
                    for _, categoryName in ipairs({"Beartraps", "Barricades", "Pallets"}) do
                        if type(saved.Categories[categoryName]) ~= "boolean" then
                            CrimsonScope.State.Categories[categoryName] = saved.Categories.Furniture
                        end
                    end
                end
            end

            if type(saved.Settings) == "table" then
                for name, current in pairs(CrimsonScope.State.Settings) do
                    if name ~= "AutoLoadPreset" then
                        local value = saved.Settings[name]
                        if type(value) == type(current) then
                            CrimsonScope.State.Settings[name] = value
                        end
                    end
                end
            end

            if (tonumber(saved.Version) or 0) < 13
                and type(CrimsonScope.State.Settings.ESPColorOverrides) == "table" then
                -- v4 baseline: old saved gun-blue overrides are retired; later custom colors are allowed.
                CrimsonScope.State.Settings.ESPColorOverrides.Weapons = nil
                CrimsonScope.State.Settings.ESPColorOverrides.FoodWater = nil
            end

            local validDetectorStyles = {
                Crimson = true, Minimal = true, Compact = true, Alert = true,
            }
            if not validDetectorStyles[CrimsonScope.State.Settings.EntityDetectorStyle] then
                CrimsonScope.State.Settings.EntityDetectorStyle = "Crimson"
            end
            local detectorPosition = CrimsonScope.State.Settings.EntityDetectorPosition
            if type(detectorPosition) ~= "table" or #detectorPosition < 4 then
                detectorPosition = {0.5, 0, 0, 54}
            end
            CrimsonScope.State.Settings.EntityDetectorPosition = {
                math.clamp(tonumber(detectorPosition[1]) or 0.5, 0, 1),
                math.clamp(tonumber(detectorPosition[2]) or 0, -4000, 4000),
                math.clamp(tonumber(detectorPosition[3]) or 0, 0, 1),
                math.clamp(tonumber(detectorPosition[4]) or 54, -4000, 4000),
            }

            CrimsonScope.State.Settings.MaxDistance = math.clamp(
                tonumber(CrimsonScope.State.Settings.MaxDistance) or 2000, 50, 5000
            )
            CrimsonScope.State.Settings.LocationMaxDistance = math.clamp(
                tonumber(CrimsonScope.State.Settings.LocationMaxDistance) or 6000, 250, 10000
            )
            CrimsonScope.State.Settings.LocationLabelSize = math.clamp(
                math.floor(tonumber(CrimsonScope.State.Settings.LocationLabelSize) or 17), 12, 22
            )
            CrimsonScope.State.Settings.RefreshRate = math.clamp(
                tonumber(CrimsonScope.State.Settings.RefreshRate) or 8, 1, 30
            )
            CrimsonScope.State.Settings.LabelSize = math.clamp(
                math.floor(tonumber(CrimsonScope.State.Settings.LabelSize) or 13), 10, 18
            )
            CrimsonScope.State.Settings.MaxLabels = math.clamp(
                math.floor(tonumber(CrimsonScope.State.Settings.MaxLabels) or 42), 8, 160
            )
            CrimsonScope.State.Settings.MaxHighlights = math.clamp(
                math.floor(tonumber(CrimsonScope.State.Settings.MaxHighlights) or 180), 12, 300
            )
            CrimsonScope.State.Settings.ScanBatchSize = math.clamp(
                math.floor(tonumber(CrimsonScope.State.Settings.ScanBatchSize) or 24), 10, 100
            )
            CrimsonScope.State.Settings.ScanBudgetMs = math.clamp(
                tonumber(CrimsonScope.State.Settings.ScanBudgetMs) or 2.5, 1, 8
            )
            CrimsonScope.State.Settings.ScanDelayMs = math.clamp(
                math.floor(tonumber(CrimsonScope.State.Settings.ScanDelayMs) or 20), 10, 150
            )
            CrimsonScope.State.Settings.UpdateBatchSize = math.clamp(
                math.floor(tonumber(CrimsonScope.State.Settings.UpdateBatchSize) or 40), 10, 80
            )
            CrimsonScope.State.Settings.LabelOffset = math.clamp(
                math.floor(tonumber(CrimsonScope.State.Settings.LabelOffset) or 27), 10, 50
            )
            CrimsonScope.State.Settings.FillOpacity = math.clamp(
                math.floor(tonumber(CrimsonScope.State.Settings.FillOpacity) or 16), 5, 35
            )
            local directionMode = CrimsonScope.State.Settings.CreatureDirectionMode
            if directionMode ~= "Off" and directionMode ~= "Behind Only"
                and directionMode ~= "4-Way" and directionMode ~= "8-Way" then
                CrimsonScope.State.Settings.CreatureDirectionMode = "Behind Only"
            end
            if type(CrimsonScope.State.Settings.PlayerHealthText) ~= "boolean" then
                CrimsonScope.State.Settings.PlayerHealthText = true
            end
            if type(CrimsonScope.State.Settings.CreatureBehindAlert) ~= "boolean" then
                CrimsonScope.State.Settings.CreatureBehindAlert = true
            end
            local profile = CrimsonScope.State.Settings.PerformanceProfile
            if type(saved.Settings) == "table" and saved.Settings.PerformanceProfile == nil then

                CrimsonScope.State.Settings.PerformanceProfile = "Custom"
            elseif profile ~= "Light" and profile ~= "Medium" and profile ~= "High"
                and profile ~= "Extreme" and profile ~= "Custom" then
                CrimsonScope.State.Settings.PerformanceProfile = "Medium"
            end

            -- v3.2.19 and older paired outlines to visible labels. That hid
            -- item outlines whenever labels were off-screen or crowded out.
            if (tonumber(saved.Version) or 0) < 9 then
                CrimsonScope.State.Settings.PairHighlightsWithLabels = false
            end
            if (tonumber(saved.Version) or 0) < 12 then
                CrimsonScope.State.Settings.LabelScope = "Full"
                CrimsonScope.State.Settings.CrowdedLabelManagement = false
                CrimsonScope.State.Settings.Names = true
                CrimsonScope.State.Settings.Distance = true
                CrimsonScope.State.Settings.MaxLabels = math.max(96, tonumber(CrimsonScope.State.Settings.MaxLabels) or 96)
                CrimsonScope.State.Settings.MaxHighlights = math.max(104, tonumber(CrimsonScope.State.Settings.MaxHighlights) or 104)
            end
        end
    end
end

-- Start the scanner on launch; its in-session master switch remains available.
CrimsonScope.State.Master = true

CrimsonScope.State.Settings.ExcludePlayers = true
CrimsonScope.State.Settings.HealthBars = true
CrimsonScope.State.Settings.HealthPercentage = true
if type(CrimsonScope.State.Settings.PairHighlightsWithLabels) ~= "boolean" then
    CrimsonScope.State.Settings.PairHighlightsWithLabels = false
end
if CrimsonScope.State.Settings.LabelScope ~= "Compact" and CrimsonScope.State.Settings.LabelScope ~= "Balanced"
    and CrimsonScope.State.Settings.LabelScope ~= "Full" then
    CrimsonScope.State.Settings.LabelScope = "Balanced"
end
CrimsonScope.State.Settings.EntityDetectorRange = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.EntityDetectorRange) or 1600), 200, 5000)
CrimsonScope.State.Settings.AimAssistFOV = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.AimAssistFOV) or 150), 30, 500)
CrimsonScope.State.Settings.AimAssistRange = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.AimAssistRange) or 1200), 100, 5000)
CrimsonScope.State.Settings.AimAssistSmoothing = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.AimAssistSmoothing) or 18), 5, 40)
CrimsonScope.State.Settings.InterfaceScale = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.InterfaceScale) or 100), 75, 125)
CrimsonScope.State.Settings.EntityDetectorWidth = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.EntityDetectorWidth) or 340), 220, 480)
CrimsonScope.State.Settings.EntityDetectorHeight = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.EntityDetectorHeight) or 64), 44, 110)
CrimsonScope.State.Settings.EntityDetectorOpacity = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.EntityDetectorOpacity) or 96), 20, 100)
CrimsonScope.State.Settings.EntityDetectorCornerRadius = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.EntityDetectorCornerRadius) or 10), 0, 22)
CrimsonScope.State.Settings.UICornerRadius = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.UICornerRadius) or 10), 0, 22)
CrimsonScope.State.Settings.UIAnimationSpeed = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.UIAnimationSpeed) or 100), 0, 200)
CrimsonScope.State.Settings.UISidebarWidth = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.UISidebarWidth) or 178), 140, 230)
if CrimsonScope.State.Settings.UITheme ~= "Crimson" and CrimsonScope.State.Settings.UITheme ~= "Obsidian"
    and CrimsonScope.State.Settings.UITheme ~= "Arctic" and CrimsonScope.State.Settings.UITheme ~= "Emerald"
    and CrimsonScope.State.Settings.UITheme ~= "Violet" then
    CrimsonScope.State.Settings.UITheme = "Crimson"
end
if CrimsonScope.State.Settings.UIDensity ~= "Compact" and CrimsonScope.State.Settings.UIDensity ~= "Comfortable"
    and CrimsonScope.State.Settings.UIDensity ~= "Spacious" then
    CrimsonScope.State.Settings.UIDensity = "Comfortable"
end
for _, hexKey in ipairs({"UIAccentHex", "EntityDetectorAccentHex"}) do
    local hexValue = tostring(CrimsonScope.State.Settings[hexKey] or ""):gsub("#", "")
    if hexValue ~= "" and not hexValue:match("^%x%x%x%x%x%x$") then
        hexValue = ""
    end
    CrimsonScope.State.Settings[hexKey] = string.upper(hexValue)
end
CrimsonScope.State.Settings.ThreatRadarRange = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.ThreatRadarRange) or 450), 100, 1500)
CrimsonScope.State.Settings.Max3DBoxes = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.Max3DBoxes) or 60), 10, 120)
CrimsonScope.State.Settings.CameraFOV = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.CameraFOV) or 80), 50, 120)
for _, settingName in ipairs({"EntityDetectorEnabled", "EntityDetectorOccludedOnly", "EntityDetectorRequireAggro", "AimAssistEnabled", "AimAssistShowFOV", "AimAssistRequireLOS", "AimAssistHeadOnly", "ThreatRadarEnabled", "OffscreenCreatureIndicators", "OffscreenItemIndicators", "ThirdPersonEnabled", "ForceFOV", "Show3DBoxes"}) do
    if type(CrimsonScope.State.Settings[settingName]) ~= "boolean" then
        CrimsonScope.State.Settings[settingName] = settingName == "EntityDetectorEnabled" or settingName == "AimAssistShowFOV" or settingName == "AimAssistRequireLOS"
    end
end
-- Camera control is opt-in on every launch; old presets cannot silently force it on.
CrimsonScope.State.Settings.ThirdPersonEnabled = false
CrimsonScope.State.Settings.AimAssistEnabled = false
-- Keep ESP depth consistent across launches and discard saved edge-item overlays.
CrimsonScope.State.Settings.AlwaysOnTop = true
CrimsonScope.State.Settings.OffscreenItemIndicators = false
-- Preserve the configured/default AimAssistHeadOnly preference.

CrimsonScope.ApplyingPreset =  false

CrimsonScope.Hooks =  {
    Master = function(value) end,
    Category = function(name,value) end,
    Setting = function(name,value) end,
}

CrimsonScope.Interface =  {
    State = CrimsonScope.State,
    Hooks = CrimsonScope.Hooks,
    RunService = game:GetService("RunService"),
}

CrimsonScope.Categories =  {

    {"Creatures","◉",Color3.fromRGB(245,248,255),"Entity detection"},
    {"Weapons","⌁",Color3.fromRGB(255,54,86),"Weapons and melee"},
    {"Ammo","▤",Color3.fromRGB(0,210,255),"Ammunition"},
    {"Armor","⬡",Color3.fromRGB(255,190,45),"Helmets, vests and body armor"},
    {"Hazmat","☣",Color3.fromRGB(190,240,55),"Hazmat and chemical-protection suits"},
    {"Shields","◈",Color3.fromRGB(103,132,255),"Riot and defensive shields"},
    {"Backpacks","▣",Color3.fromRGB(190,108,255),"Small, medium and large backpacks"},
    {"Terminals","▤",Color3.fromRGB(255,162,38),"Admin and interactive terminals"},
    {"Old PCs","▣",Color3.fromRGB(76,190,235),"Legacy computers and workstations"},
    {"QuestItems","⚑",Color3.fromRGB(255,211,91),"Quest objectives, story clues, files, notes and cassettes","Quest Items"},
    {"Food","●",Color3.fromRGB(166,107,63),"Food and edible supplies"},
    {"Drinks","◒",Color3.fromRGB(35,73,145),"Water, beverages and drink supplies"},
    {"Adrenaline","ϟ",Color3.fromRGB(255,91,164),"Adrenaline items"},
    {"Medical","+",Color3.fromRGB(55,220,150),"Medical supplies"},
    {"MycoStim","✣",Color3.fromRGB(160,220,105),"MycoStim and symbiosis-related items"},
    {"Crafting","⚒",Color3.fromRGB(235,166,72),"Scrap, nails, gunpowder and recipe components"},
    {"Resources","◆",Color3.fromRGB(20,180,160),"General materials and components"},
    {"Upgrades","✧",Color3.fromRGB(245,91,185),"Equipment"},
    {"Flames","♨",Color3.fromRGB(255,104,43),"Fire"},
    {"Furniture","▦",Color3.fromRGB(30,215,196),"Wardrobes, closets, lockers and storage furniture"},
    {"Beartraps","⌑",Color3.fromRGB(255,92,72),"Bear traps, ground traps and snares"},
    {"Barricades","▥",Color3.fromRGB(160,176,196),"Barricades, blockades and defensive barriers"},
    {"Pallets","▤",Color3.fromRGB(190,139,86),"Wooden, cargo and stacked pallets"},
    {"Vents","▤",Color3.fromRGB(120,183,190),"Air vents, ducts, grilles and ventilation shafts"},
    {"Unknown","?",Color3.fromRGB(180,190,208),"Marked but not yet classified objects"},
    {"Players","♟",Color3.fromRGB(255,105,180),"Other players — name and HP text, no health bar"},
}

CrimsonScope.CategoryDisplayNames =  {
    QuestItems = "Quest Items",
}

CrimsonScope.Entities =  {
    "Infected", "Husk", "Watcher", "Bacteria", "Skinwalker", "Worker",
    "Mourner", "Small Spider", "Spider", "Big Spider",
    "Arachia", "Broodmother", "Swarmling", "Ceiling Crawler",
    "Impersonator", "Jumper", "Sick Ones", "Smiling Figure", "Webbing Creatures",
}

CrimsonScope.Events =  {
    "Crimson Hours","Mutated Forms","Lights Out",
    "Extermination Order","Bloodhunt","Forehead Growth",
}

CrimsonScope.Locations =  {
    "Industrial Zone","Concrete Zone","Crooked Pillar Room",
    "House","House Inside","Ramps","Small Pillars",
    "Sparta Hole","Staircase","Stop Hole","The Holes",
    "The Middle","The Black Pillars","Windowed Room",
    "Parking Lot",
}

CrimsonScope.CategoryColor =  {}
CrimsonScope.CategoryDefaultColors =  {}

for _,entry in ipairs(CrimsonScope.Categories) do
    CrimsonScope.CategoryColor[entry[1]] = entry[3]
    CrimsonScope.CategoryDefaultColors[entry[1]] = entry[3]
end

CrimsonScope.ParseHexColor = function(value)
    if type(value) ~= "string" then return nil end
    local hex = value:gsub("#", ""):gsub("%s", "")
    if not hex:match("^%x%x%x%x%x%x$") then return nil end
    return Color3.fromRGB(
        tonumber(hex:sub(1, 2), 16),
        tonumber(hex:sub(3, 4), 16),
        tonumber(hex:sub(5, 6), 16)
    )
end

CrimsonScope.ReadESPColorOverride = function(value)
    if type(value) ~= "table" then return nil end
    local red, green, blue = tonumber(value[1]), tonumber(value[2]), tonumber(value[3])
    if not red or not green or not blue then return nil end
    return Color3.fromRGB(
        math.floor(math.clamp(red,0,255)+0.5),
        math.floor(math.clamp(green,0,255)+0.5),
        math.floor(math.clamp(blue,0,255)+0.5)
    )
end

for categoryName, value in pairs(CrimsonScope.State.Settings.ESPColorOverrides or {}) do
    if CrimsonScope.CategoryColor[categoryName] then
        local customColor = CrimsonScope.ReadESPColorOverride(value)
        if customColor then CrimsonScope.CategoryColor[categoryName] = customColor end
    end
end

CrimsonScope.ESPColorChoices =  {
    Color3.fromRGB(255,74,91), Color3.fromRGB(255,174,66),
    Color3.fromRGB(255,220,83), Color3.fromRGB(69,196,143),
    Color3.fromRGB(54,185,222), Color3.fromRGB(83,132,255),
    Color3.fromRGB(170,112,255), Color3.fromRGB(255,105,190),
    Color3.fromRGB(230,235,245), Color3.fromRGB(130,145,165),
}

CrimsonScope.SaveESPColorOverride = function(categoryName, color)
    local red = math.floor(color.R * 255 + 0.5)
    local green = math.floor(color.G * 255 + 0.5)
    local blue = math.floor(color.B * 255 + 0.5)
    CrimsonScope.State.Settings.ESPColorOverrides[categoryName] = {red,green,blue}
    CrimsonScope.CategoryColor[categoryName] = color
    if CrimsonScope.Interface.SetCategoryColor then
        CrimsonScope.Interface.SetCategoryColor(categoryName,color)
    end
end

CrimsonScope.UI.New = function(class,parent,props)
    local object = Instance.new(class)

    for key,value in pairs(props or {}) do
        object[key] = value
    end

    object.Parent = parent
    return object
end

CrimsonScope.UI.Corner = function(parent,radius)
    return CrimsonScope.UI.New("UICorner",parent,{
        CornerRadius = UDim.new(0,radius)
    })
end

CrimsonScope.UI.Stroke = function(parent,color,thickness,transparency)
    return CrimsonScope.UI.New("UIStroke",parent,{
        Color = color,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    })
end

CrimsonScope.UI.Pad = function(parent,top,bottom,left,right)
    return CrimsonScope.UI.New("UIPadding",parent,{
        PaddingTop = UDim.new(0,top),
        PaddingBottom = UDim.new(0,bottom),
        PaddingLeft = UDim.new(0,left),
        PaddingRight = UDim.new(0,right),
    })
end

CrimsonScope.UI.layoutCounter = 0

CrimsonScope.UI.Next = function()
    CrimsonScope.UI.layoutCounter += 1
    return CrimsonScope.UI.layoutCounter
end

CrimsonScope.UI.IsPointerDown = function(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
end

CrimsonScope.UI.IsPointerMove = function(input)
    return input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
end

CrimsonScope.UI.Active = setmetatable({},{__mode = "k"})

CrimsonScope.UI.StopTweens = function(object)
    local slots = CrimsonScope.UI.Active[object]

    if not slots then
        return
    end

    for property,tween in pairs(slots) do
        slots[property] = nil
        tween:Cancel()
    end
end

CrimsonScope.UI.MakeTween = function(object,duration,style,properties,direction)
    local speed = 1
    if CrimsonScope.State and CrimsonScope.State.Settings then
        speed = math.clamp((tonumber(CrimsonScope.State.Settings.UIAnimationSpeed) or 100) / 100, 0, 2)
        if CrimsonScope.State.Settings.ReducedMotion then
            speed = math.min(speed, 0.35)
        end
    end
    duration = math.max(0, (tonumber(duration) or 0) * speed)
    if duration <= 0.01 then
        CrimsonScope.UI.StopTweens(object)
        for property, value in pairs(properties) do
            pcall(function() object[property] = value end)
        end
        return nil
    end

    local slots = CrimsonScope.UI.Active[object]

    if not slots then
        slots = {}
        CrimsonScope.UI.Active[object] = slots
    end

    for property in pairs(properties) do
        local running = slots[property]

        if running then
            slots[property] = nil
            running:Cancel()
        end
    end

    local tween = CrimsonScope.TS:Create(
        object,
        TweenInfo.new(
            duration,
            style or Enum.EasingStyle.Quart,
            direction or Enum.EasingDirection.Out
        ),
        properties
    )

    for property in pairs(properties) do
        slots[property] = tween
    end

    tween:Play()
    return tween
end

CrimsonScope.UI.Text = function(parent,value,size,color,bold,wrap)
    return CrimsonScope.UI.New("TextLabel",parent,{
        BackgroundTransparency = 1,
        Text = value,
        TextSize = size,
        TextColor3 = color,
        Font = bold and Enum.Font.GothamBold
            or Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        TextWrapped = wrap == true,
        TextTruncate = wrap and Enum.TextTruncate.None
            or Enum.TextTruncate.AtEnd,
    })
end

CrimsonScope.UI.Feel = function(face,normal,hover,onEnter,onLeave)
    local scale = CrimsonScope.UI.New("UIScale",face,{
        Scale = 1,
    })

    face.MouseEnter:Connect(function()
        CrimsonScope.UI.MakeTween(face,0.12,Enum.EasingStyle.Quad,{
            BackgroundColor3 = hover,
        })

        if onEnter then
            onEnter()
        end
    end)

    face.MouseLeave:Connect(function()
        CrimsonScope.UI.MakeTween(face,0.14,Enum.EasingStyle.Quad,{
            BackgroundColor3 = normal,
        })

        CrimsonScope.UI.MakeTween(scale,0.12,Enum.EasingStyle.Quad,{
            Scale = 1,
        })

        if onLeave then
            onLeave()
        end
    end)

    face.InputBegan:Connect(function(input)
        if CrimsonScope.UI.IsPointerDown(input) then
            CrimsonScope.UI.MakeTween(scale,0.07,Enum.EasingStyle.Quad,{
                Scale = 0.94,
            })
        end
    end)

    face.InputEnded:Connect(function(input)
        if CrimsonScope.UI.IsPointerDown(input) then
            CrimsonScope.UI.MakeTween(scale,0.2,Enum.EasingStyle.Back,{
                Scale = 1,
            })
        end
    end)

    return scale
end

CrimsonScope.UI.IconShapes = {}

CrimsonScope.UI.IconShapes.dashboard = function(P)
    P(0.29,0.29,0.38,0.38,{round = 0.22})
    P(0.71,0.29,0.38,0.38,{round = 0.22})
    P(0.29,0.71,0.38,0.38,{round = 0.22})
    P(0.71,0.71,0.38,0.38,{round = 0.22})
end

CrimsonScope.UI.IconShapes.scanner = function(P)
    P(0.5,0.5,0.76,0.76,{hollow = true,round = 0.5})
    P(0.5,0.5,0.2,0.2,{round = 0.5})
    P(0.64,0.36,0.34,0.08,{rot = -45,round = 0.5})
end

CrimsonScope.UI.IconShapes.entities = function(P)
    P(0.5,0.3,0.3,0.3,{round = 0.5})
    P(0.5,0.76,0.66,0.36,{round = 0.5})
end

CrimsonScope.UI.IconShapes.events = function(P)
    P(0.5,0.5,0.78,0.78,{hollow = true,round = 0.5})
    P(0.5,0.35,0.09,0.3,{round = 0.5})
    P(0.62,0.5,0.28,0.09,{round = 0.5})
end

CrimsonScope.UI.IconShapes.locations = function(P)
    P(0.5,0.4,0.52,0.52,{hollow = true,round = 0.5,thick = 1.8})
    P(0.5,0.4,0.16,0.16,{round = 0.5})
    P(0.5,0.74,0.2,0.2,{rot = 45,round = 0.1})
end

CrimsonScope.UI.IconShapes.settings = function(P)
    P(0.5,0.22,0.84,0.08,{round = 0.5})
    P(0.5,0.5,0.84,0.08,{round = 0.5})
    P(0.5,0.78,0.84,0.08,{round = 0.5})
    P(0.7,0.22,0.26,0.26,{round = 0.5})
    P(0.3,0.5,0.26,0.26,{round = 0.5})
    P(0.62,0.78,0.26,0.26,{round = 0.5})
end

CrimsonScope.UI.IconShapes.creatures = function(P)
    P(0.5,0.5,0.9,0.52,{hollow = true,round = 0.5})
    P(0.5,0.5,0.24,0.24,{round = 0.5})
end

CrimsonScope.UI.IconShapes.weapons = function(P)
    P(0.57,0.43,0.74,0.12,{rot = -45,round = 0.5})
    P(0.38,0.62,0.34,0.1,{rot = 45,round = 0.5})
    P(0.26,0.74,0.13,0.13,{round = 0.5})
end

CrimsonScope.UI.IconShapes.ammo = function(P)
    P(0.32,0.44,0.24,0.6,{round = 0.5})
    P(0.68,0.44,0.24,0.6,{round = 0.5})
    P(0.5,0.84,0.8,0.1,{round = 0.4})
end

CrimsonScope.UI.IconShapes.armor = function(P)
    P(0.5,0.36,0.66,0.5,{round = 0.2})
    P(0.5,0.62,0.46,0.46,{rot = 45,round = 0.08})
end

CrimsonScope.UI.IconShapes.hazmat = function(P)
    P(0.5,0.25,0.48,0.34,{hollow = true,round = 0.3,thick = 1.7})
    P(0.5,0.43,0.28,0.12,{round = 0.18})
    P(0.5,0.66,0.5,0.4,{hollow = true,round = 0.16,thick = 1.7})
    P(0.22,0.64,0.16,0.34,{round = 0.35})
    P(0.78,0.64,0.16,0.34,{round = 0.35})
    P(0.39,0.91,0.13,0.16,{round = 0.25})
    P(0.61,0.91,0.13,0.16,{round = 0.25})
end

CrimsonScope.UI.IconShapes.terminals = function(P)
    P(0.5,0.42,0.76,0.52,{hollow = true,round = 0.12,thick = 1.7})
    P(0.5,0.77,0.12,0.22,{round = 0.3})
    P(0.34,0.9,0.44,0.08,{round = 0.4})
    P(0.5,0.42,0.38,0.06,{round = 0.3})
end

CrimsonScope.UI.IconShapes["old pcs"] = function(P)
    P(0.5,0.42,0.76,0.54,{hollow = true,round = 0.08,thick = 1.7})
    P(0.5,0.42,0.48,0.06,{round = 0.3})
    P(0.5,0.78,0.11,0.22,{round = 0.3})
    P(0.5,0.91,0.44,0.07,{round = 0.3})
end

CrimsonScope.UI.IconShapes.drinks = function(P)
    P(0.42,0.5,0.46,0.66,{round = 0.14})
    P(0.76,0.48,0.24,0.32,{hollow = true,round = 0.5})
end

CrimsonScope.UI.IconShapes.food = function(P)
    P(0.5,0.6,0.62,0.6,{round = 0.5})
    P(0.52,0.22,0.07,0.2,{rot = 15,round = 0.5})
    P(0.68,0.2,0.22,0.12,{rot = -20,round = 0.5})
end

CrimsonScope.UI.IconShapes.foodwater = function(P)
    P(0.34,0.55,0.28,0.48,{round = 0.18})
    P(0.34,0.25,0.13,0.1,{round = 0.2})
    P(0.7,0.66,0.34,0.34,{round = 0.5})
    P(0.7,0.46,0.06,0.13,{rot = -20,round = 0.4})
end

CrimsonScope.UI.IconShapes.adrenaline = function(P)
    P(0.58,0.27,0.24,0.44,{rot = 18,round = 0.12})
    P(0.43,0.64,0.26,0.42,{rot = 18,round = 0.12})
end

CrimsonScope.UI.IconShapes.medical = function(P)
    P(0.5,0.5,0.76,0.24,{round = 0.2})
    P(0.5,0.5,0.24,0.76,{round = 0.2})
end

CrimsonScope.UI.IconShapes.mycostim = function(P)
    P(0.5,0.52,0.42,0.64,{hollow = true,round = 0.45,thick = 1.8})
    P(0.5,0.34,0.13,0.13,{round = 0.5})
    P(0.34,0.55,0.09,0.09,{round = 0.5})
    P(0.66,0.55,0.09,0.09,{round = 0.5})
    P(0.5,0.74,0.09,0.09,{round = 0.5})
end

CrimsonScope.UI.IconShapes.crafting = function(P)

    P(0.35,0.34,0.17,0.42,{rot = -42,round = 0.22})
    P(0.43,0.48,0.14,0.57,{rot = -42,round = 0.25})
    P(0.63,0.68,0.44,0.15,{rot = -42,round = 0.25})
    P(0.72,0.29,0.27,0.17,{rot = -42,round = 0.22})
end

CrimsonScope.UI.IconShapes.resources = function(P)
    P(0.5,0.5,0.56,0.56,{hollow = true,rot = 45,round = 0.08})
    P(0.5,0.5,0.26,0.26,{rot = 45,round = 0.08})
end

CrimsonScope.UI.IconShapes.upgrades = function(P)
    P(0.35,0.36,0.44,0.1,{rot = -45,round = 0.5})
    P(0.65,0.36,0.44,0.1,{rot = 45,round = 0.5})
    P(0.35,0.64,0.44,0.1,{rot = -45,round = 0.5})
    P(0.65,0.64,0.44,0.1,{rot = 45,round = 0.5})
end

CrimsonScope.UI.IconShapes.flames = function(P)
    P(0.5,0.62,0.56,0.56,{round = 0.5})
    P(0.5,0.4,0.3,0.3,{rot = 45,round = 0.08})
end

CrimsonScope.UI.IconShapes.furniture = function(P)
    P(0.5,0.5,0.68,0.84,{hollow = true,round = 0.08,thick = 1.7})
    P(0.5,0.36,0.56,0.07,{round = 0.3})
    P(0.5,0.65,0.56,0.07,{round = 0.3})
    P(0.72,0.5,0.06,0.13,{round = 0.5})
end

CrimsonScope.UI.IconShapes.beartraps = function(P)
    P(0.5,0.5,0.76,0.76,{hollow = true,round = 0.5,thick = 1.8})
    P(0.5,0.5,0.76,0.1,{round = 0.5})
    P(0.28,0.5,0.08,0.34,{round = 0.4})
    P(0.72,0.5,0.08,0.34,{round = 0.4})
    P(0.5,0.22,0.16,0.12,{round = 0.4})
end

CrimsonScope.UI.IconShapes.barricades = function(P)
    P(0.5,0.32,0.88,0.14,{round = 0.2})
    P(0.5,0.55,0.88,0.14,{round = 0.2})
    P(0.28,0.77,0.14,0.28,{round = 0.2})
    P(0.72,0.77,0.14,0.28,{round = 0.2})
    P(0.5,0.55,0.1,0.58,{round = 0.2})
end

CrimsonScope.UI.IconShapes.pallets = function(P)
    P(0.5,0.25,0.84,0.13,{round = 0.18})
    P(0.5,0.49,0.84,0.13,{round = 0.18})
    P(0.5,0.73,0.84,0.13,{round = 0.18})
    P(0.29,0.88,0.16,0.13,{round = 0.15})
    P(0.71,0.88,0.16,0.13,{round = 0.15})
end

CrimsonScope.UI.IconShapes.vents = function(P)
    P(0.5,0.5,0.82,0.78,{hollow = true,round = 0.1,thick = 1.8})
    P(0.5,0.29,0.62,0.075,{round = 0.35})
    P(0.5,0.43,0.62,0.075,{round = 0.35})
    P(0.5,0.57,0.62,0.075,{round = 0.35})
    P(0.5,0.71,0.62,0.075,{round = 0.35})
end

CrimsonScope.UI.IconShapes.backpacks = function(P)
    P(0.5,0.54,0.58,0.66,{hollow = true,round = 0.22,thick = 1.8})
    P(0.5,0.18,0.28,0.18,{hollow = true,round = 0.5,thick = 1.6})
    P(0.5,0.49,0.36,0.15,{round = 0.2})
    P(0.5,0.72,0.28,0.1,{round = 0.3})
end

CrimsonScope.UI.IconShapes.shields = function(P)
    P(0.5,0.48,0.72,0.78,{hollow = true,round = 0.2,thick = 1.8})
    P(0.5,0.42,0.08,0.48,{round = 0.5})
    P(0.5,0.42,0.42,0.08,{round = 0.5})
end

CrimsonScope.UI.IconShapes.unknown = function(P)
    P(0.5,0.5,0.72,0.72,{hollow = true,round = 0.5,thick = 1.8})
    P(0.5,0.38,0.08,0.3,{round = 0.5})
    P(0.5,0.68,0.09,0.09,{round = 0.5})
end

CrimsonScope.UI.IconShapes.questitems = function(P)
    P(0.5,0.5,0.72,0.72,{hollow = true,round = 0.12,thick = 1.8})
    P(0.5,0.32,0.42,0.08,{round = 0.3})
    P(0.5,0.51,0.36,0.07,{round = 0.3})
    P(0.5,0.69,0.25,0.07,{round = 0.3})
end

CrimsonScope.UI.IconShapes.players = function(P)
    P(0.5,0.27,0.3,0.3,{round = 0.5})
    P(0.5,0.73,0.62,0.38,{round = 0.5})
    P(0.5,0.73,0.76,0.56,{hollow = true,round = 0.3,thick = 1.4})
end

CrimsonScope.UI.IconShapes.classes = function(P)
    P(0.5,0.5,0.72,0.72,{hollow = true,rot = 45,round = 0.08,thick = 1.8})
    P(0.5,0.5,0.28,0.28,{round = 0.08})
end

CrimsonScope.UI.IconShapes.roadmap = function(P)
    P(0.22,0.5,0.1,0.68,{round = 0.4})
    P(0.5,0.5,0.1,0.68,{round = 0.4})
    P(0.78,0.5,0.1,0.68,{round = 0.4})
    P(0.36,0.28,0.3,0.08,{rot = 25,round = 0.5})
    P(0.64,0.72,0.3,0.08,{rot = 25,round = 0.5})
end

CrimsonScope.UI.IconShapes.gamepasses = function(P)
    P(0.5,0.5,0.78,0.58,{hollow = true,round = 0.16,thick = 1.7})
    P(0.5,0.5,0.12,0.42,{round = 0.4})
    P(0.35,0.35,0.14,0.14,{round = 0.5})
    P(0.65,0.65,0.14,0.14,{round = 0.5})
end

CrimsonScope.UI.IconShapes.performance = function(P)
    P(0.22,0.72,0.12,0.4,{round = 0.2})
    P(0.5,0.5,0.12,0.62,{round = 0.2})
    P(0.78,0.3,0.12,0.78,{round = 0.2})
end

CrimsonScope.UI.IconShapes.utilities = function(P)
    P(0.5,0.5,0.76,0.76,{hollow = true,round = 0.18,thick = 1.7})
    P(0.5,0.5,0.30,0.30,{round = 0.5})
    P(0.5,0.15,0.08,0.18,{round = 0.3})
    P(0.5,0.85,0.08,0.18,{round = 0.3})
    P(0.15,0.5,0.18,0.08,{round = 0.3})
    P(0.85,0.5,0.18,0.08,{round = 0.3})
end

CrimsonScope.UI.IconShapes.minimize = function(P)
    P(0.5,0.5,0.72,0.12,{round = 0.5})
end

CrimsonScope.UI.IconShapes.close = function(P)
    P(0.5,0.5,0.84,0.12,{rot = 45,round = 0.5})
    P(0.5,0.5,0.84,0.12,{rot = -45,round = 0.5})
end

CrimsonScope.UI.IconShapes.chevron = function(P)
    P(0.34,0.5,0.5,0.12,{rot = 45,round = 0.5})
    P(0.66,0.5,0.5,0.12,{rot = -45,round = 0.5})
end

CrimsonScope.UI.Icon = function(parent,kind,color,size)
    local holder = CrimsonScope.UI.New("Frame",parent,{
        Name = "Icon",
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(size,size),
    })

    local parts = {}

    local function P(x,y,w,h,opt)
        opt = opt or {}

        local piece = CrimsonScope.UI.New("Frame",holder,{
            AnchorPoint = Vector2.new(0.5,0.5),
            Position = UDim2.fromScale(x,y),
            Size = UDim2.fromScale(w,h),
            BackgroundColor3 = color,
            BackgroundTransparency = opt.hollow and 1 or 0,
            BorderSizePixel = 0,
            Rotation = opt.rot or 0,
        })

        if opt.round then
            CrimsonScope.UI.New("UICorner",piece,{
                CornerRadius = UDim.new(opt.round,0),
            })
        end

        local outline

        if opt.hollow then
            outline = CrimsonScope.UI.New("UIStroke",piece,{
                Color = color,
                Thickness = opt.thick or 1.5,
                ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
            })
        end

        parts[#parts+1] = {
            Piece = piece,
            Outline = outline,
        }
    end

    local build = CrimsonScope.UI.IconShapes[kind]

    if build then
        build(P)
    end

    local api = {
        Frame = holder,
    }

    function api.SetColor(newColor,animate)
        for _,part in ipairs(parts) do
            local target = part.Outline or part.Piece
            local property = part.Outline and "Color" or "BackgroundColor3"

            if animate then
                CrimsonScope.UI.MakeTween(target,0.16,Enum.EasingStyle.Quad,{
                    [property] = newColor,
                })
            else
                CrimsonScope.UI.StopTweens(target)
                target[property] = newColor
            end
        end
    end

    return api
end

CrimsonScope.UI.Logo = function(parent,size)
    local box = CrimsonScope.UI.New("Frame",parent,{
        Name = "Logo",
        Size = UDim2.fromOffset(size,size),
        BackgroundColor3 = Color3.fromRGB(19,12,17),
        BorderSizePixel = 0,
        ClipsDescendants = true,
    })
    CrimsonScope.UI.Corner(box,math.floor(size*0.29))
    CrimsonScope.UI.Stroke(box,CrimsonScope.T.BrightRed,1.25,0.22)

    local scale = size / 32
    local function mark(x,y,w,h,color,rotation,radius)
        local part = CrimsonScope.UI.New("Frame",box,{
            AnchorPoint = Vector2.new(0.5,0.5),
            Position = UDim2.fromOffset(x*scale,y*scale),
            Size = UDim2.fromOffset(w*scale,h*scale),
            BackgroundColor3 = color,
            BorderSizePixel = 0,
            Rotation = rotation or 0,
        })
        CrimsonScope.UI.Corner(part,(radius or 2)*scale)
        return part
    end

    local c = CrimsonScope.T.BrightRed
    mark(9,8,7,2,c,0,1)
    mark(8,9,2,7,c,0,1)
    mark(23,8,7,2,c,0,1)
    mark(24,9,2,7,c,0,1)
    mark(9,24,7,2,c,0,1)
    mark(8,23,2,7,c,0,1)
    mark(23,24,7,2,c,0,1)
    mark(24,23,2,7,c,0,1)

    mark(16,16,10,10,CrimsonScope.T.Red,45,1)
    mark(16,16,3,3,CrimsonScope.T.White,0,1)
    mark(16,16,18,1.2,Color3.fromRGB(255,122,135),0,1)

    local accent = CrimsonScope.UI.New("Frame",box,{
        Position = UDim2.new(0,0,1,-2),
        Size = UDim2.new(1,0,0,2),
        BackgroundColor3 = CrimsonScope.T.Red,
        BorderSizePixel = 0,
    })
    return box
end

CrimsonScope.GUI =  CrimsonScope.UI.New("ScreenGui",CrimsonScope.PlayerGui,{
    Name = "UnfoundCrimsonGUI",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 100,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})

CrimsonScope.WantedItems =  shared.UnfoundCrimsonWantedItems
if type(CrimsonScope.WantedItems) ~= "table" then
    CrimsonScope.WantedItems = {}
    shared.UnfoundCrimsonWantedItems = CrimsonScope.WantedItems
end

CrimsonScope.MAX_WANTED_ITEMS =  20
CrimsonScope.MAX_WANTED_NAME_LENGTH =  48
CrimsonScope.WantedToastToken =  0
CrimsonScope.WantedNotifiedTargets =  setmetatable({}, {__mode = "k"})
CrimsonScope.WantedLastToastByName =  {}
CrimsonScope.WantedRefreshCallback = nil

CrimsonScope.NormalizeWantedName = function(value)
    if type(value) ~= "string" then
        return ""
    end
    local normalized = string.lower(value)
    normalized = normalized:gsub("(%a)(%d)", "%1 %2")
    normalized = normalized:gsub("(%d)(%a)", "%1 %2")
    normalized = normalized:gsub("[^%w]+", " ")
    normalized = normalized:gsub("%s+", " ")
    normalized = normalized:gsub("^%s+", ""):gsub("%s+$", "")
    return normalized
end

CrimsonScope.CleanWantedName = function(value)
    if type(value) ~= "string" then
        return nil
    end
    local cleaned = value:gsub("[%c]", " "):gsub("%s+", " ")
    cleaned = cleaned:gsub("^%s+", ""):gsub("%s+$", "")
    if cleaned == "" then
        return nil
    end
    return string.sub(cleaned, 1, CrimsonScope.MAX_WANTED_NAME_LENGTH)
end

do
    local sanitized = {}
    local seen = {}
    for _, value in ipairs(CrimsonScope.WantedItems) do
        local cleaned = CrimsonScope.CleanWantedName(value)
        local key = cleaned and CrimsonScope.NormalizeWantedName(cleaned) or ""
        if key ~= "" and not seen[key] and #sanitized < CrimsonScope.MAX_WANTED_ITEMS then
            seen[key] = true
            sanitized[#sanitized + 1] = cleaned
        end
    end
    table.clear(CrimsonScope.WantedItems)
    for _, value in ipairs(sanitized) do
        CrimsonScope.WantedItems[#CrimsonScope.WantedItems + 1] = value
    end
end

CrimsonScope.FindWantedMatch = function(candidate)
    local candidateKey = CrimsonScope.NormalizeWantedName(candidate)
    if candidateKey == "" then
        return nil, nil
    end
    local paddedCandidate = " " .. candidateKey .. " "
    for _, wantedName in ipairs(CrimsonScope.WantedItems) do
        local wantedKey = CrimsonScope.NormalizeWantedName(wantedName)
        if wantedKey ~= "" then
            if candidateKey == wantedKey
                or string.find(paddedCandidate, " " .. wantedKey .. " ", 1, true) then
                return wantedName, wantedKey
            end
        end
    end
    return nil, nil
end

function CrimsonScope.Interface.GetWantedItems()
    local copy = {}
    for index, value in ipairs(CrimsonScope.WantedItems) do
        copy[index] = value
    end
    return copy
end

function CrimsonScope.Interface.AddWantedItem(value)
    local cleaned = CrimsonScope.CleanWantedName(value)
    if not cleaned then
        return false, "Enter an item name first."
    end
    local key = CrimsonScope.NormalizeWantedName(cleaned)
    for _, existing in ipairs(CrimsonScope.WantedItems) do
        if CrimsonScope.NormalizeWantedName(existing) == key then
            return false, "That item is already on your watchlist."
        end
    end
    if #CrimsonScope.WantedItems >= CrimsonScope.MAX_WANTED_ITEMS then
        return false, "Watchlist is full (20 items). Remove one before adding another."
    end
    CrimsonScope.WantedItems[#CrimsonScope.WantedItems + 1] = cleaned
    for _, targetNotifications in pairs(CrimsonScope.WantedNotifiedTargets) do
        targetNotifications[key .. ":World"] = nil
        targetNotifications[key .. ":Inventory"] = nil
        targetNotifications[key .. ":Equipped"] = nil
    end
    CrimsonScope.WantedLastToastByName[key .. ":World"] = nil
    CrimsonScope.WantedLastToastByName[key .. ":Inventory"] = nil
    CrimsonScope.WantedLastToastByName[key .. ":Equipped"] = nil
    shared.UnfoundCrimsonWantedItems = CrimsonScope.WantedItems
    if CrimsonScope.WantedRefreshCallback then
        CrimsonScope.WantedRefreshCallback()
    end
    if CrimsonScope.Interface.OnWantedItemAdded then
        pcall(CrimsonScope.Interface.OnWantedItemAdded, cleaned)
    end
    return true, "Watching for " .. cleaned .. "."
end

function CrimsonScope.Interface.RemoveWantedItem(value)
    local key = CrimsonScope.NormalizeWantedName(value)
    if key == "" then
        return false
    end
    for index = #CrimsonScope.WantedItems, 1, -1 do
        if CrimsonScope.NormalizeWantedName(CrimsonScope.WantedItems[index]) == key then
            table.remove(CrimsonScope.WantedItems, index)
            if CrimsonScope.Interface.ActiveWantedPointerName == key and CrimsonScope.Interface.HideWantedPointer then
                CrimsonScope.Interface.HideWantedPointer()
            end
            shared.UnfoundCrimsonWantedItems = CrimsonScope.WantedItems
            if CrimsonScope.WantedRefreshCallback then
                CrimsonScope.WantedRefreshCallback()
            end
            return true
        end
    end
    return false
end

function CrimsonScope.Interface.ClearWantedItems()
    table.clear(CrimsonScope.WantedItems)
    if CrimsonScope.Interface.HideWantedPointer then CrimsonScope.Interface.HideWantedPointer() end
    table.clear(CrimsonScope.WantedNotifiedTargets)
    table.clear(CrimsonScope.WantedLastToastByName)
    shared.UnfoundCrimsonWantedItems = CrimsonScope.WantedItems
    if CrimsonScope.WantedRefreshCallback then
        CrimsonScope.WantedRefreshCallback()
    end
    return true
end

CrimsonScope.WantedToast =  CrimsonScope.UI.New("CanvasGroup", CrimsonScope.GUI, {
    Name = "WantedItemToast",
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, -94),
    Size = UDim2.new(1, -24, 0, 82),
    BackgroundTransparency = 1,
    GroupTransparency = 1,
    Visible = false,
    ZIndex = 200,
})
CrimsonScope.UI.New("UISizeConstraint", CrimsonScope.WantedToast, {
    MinSize = Vector2.new(280, 82),
    MaxSize = Vector2.new(410, 82),
})

CrimsonScope.WantedToastBody =  CrimsonScope.UI.New("Frame", CrimsonScope.WantedToast, {
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = CrimsonScope.T.Panel,
    BorderSizePixel = 0,
    ZIndex = 201,
})
CrimsonScope.UI.Corner(CrimsonScope.WantedToastBody, 12)
CrimsonScope.WantedToastStroke =  CrimsonScope.UI.Stroke(CrimsonScope.WantedToastBody, CrimsonScope.T.BrightRed, 1.5, 0.05)

CrimsonScope.WantedToastAccent =  CrimsonScope.UI.New("Frame", CrimsonScope.WantedToastBody, {
    Position = UDim2.fromOffset(0, 10),
    Size = UDim2.fromOffset(4, 62),
    BackgroundColor3 = CrimsonScope.T.BrightRed,
    BorderSizePixel = 0,
    ZIndex = 202,
})
CrimsonScope.UI.Corner(CrimsonScope.WantedToastAccent, 3)

CrimsonScope.WantedToastIcon =  CrimsonScope.UI.New("Frame", CrimsonScope.WantedToastBody, {
    Position = UDim2.fromOffset(15, 17),
    Size = UDim2.fromOffset(46, 46),
    BackgroundColor3 = CrimsonScope.T.DarkRed,
    BorderSizePixel = 0,
    ZIndex = 202,
})
CrimsonScope.UI.Corner(CrimsonScope.WantedToastIcon, 10)
CrimsonScope.WantedToastIconLabel =  CrimsonScope.UI.Text(CrimsonScope.WantedToastIcon, "!", 25, CrimsonScope.T.White, true)
CrimsonScope.WantedToastIconLabel.Size = UDim2.fromScale(1, 1)
CrimsonScope.WantedToastIconLabel.TextXAlignment = Enum.TextXAlignment.Center
CrimsonScope.WantedToastIconLabel.ZIndex = 203

CrimsonScope.WantedToastTitle =  CrimsonScope.UI.Text(CrimsonScope.WantedToastBody, "WANTED ITEM FOUND", 10, CrimsonScope.T.BrightRed, true)
CrimsonScope.WantedToastTitle.Position = UDim2.fromOffset(73, 11)
CrimsonScope.WantedToastTitle.Size = UDim2.new(1, -88, 0, 17)
CrimsonScope.WantedToastTitle.ZIndex = 203

CrimsonScope.WantedToastName =  CrimsonScope.UI.Text(CrimsonScope.WantedToastBody, "Item", 17, CrimsonScope.T.White, true)
CrimsonScope.WantedToastName.Position = UDim2.fromOffset(73, 29)
CrimsonScope.WantedToastName.Size = UDim2.new(1, -88, 0, 23)
CrimsonScope.WantedToastName.ZIndex = 203

CrimsonScope.WantedToastDetail =  CrimsonScope.UI.Text(CrimsonScope.WantedToastBody, "Detected nearby", 11, CrimsonScope.T.Muted, false)
CrimsonScope.WantedToastDetail.Position = UDim2.fromOffset(73, 54)
CrimsonScope.WantedToastDetail.Size = UDim2.new(1, -88, 0, 17)
CrimsonScope.WantedToastDetail.ZIndex = 203

function CrimsonScope.Interface.ShowWantedToast(name, detail, color, eventTitle)
    CrimsonScope.WantedToastToken += 1
    local token = CrimsonScope.WantedToastToken
    color = typeof(color) == "Color3" and color or CrimsonScope.T.BrightRed
    CrimsonScope.WantedToastTitle.Text = eventTitle or "WANTED ITEM FOUND"
    CrimsonScope.WantedToastTitle.TextColor3 = color
    CrimsonScope.WantedToastName.Text = tostring(name or "Unknown item")
    CrimsonScope.WantedToastDetail.Text = tostring(detail or "Detected")
    CrimsonScope.WantedToastAccent.BackgroundColor3 = color
    CrimsonScope.WantedToastStroke.Color = color
    CrimsonScope.WantedToastIcon.BackgroundColor3 = color:Lerp(CrimsonScope.T.Background, 0.72)
    CrimsonScope.WantedToast.Position = UDim2.new(0.5, 0, 0, -94)
    CrimsonScope.WantedToast.Visible = true
    CrimsonScope.UI.StopTweens(CrimsonScope.WantedToast)
    CrimsonScope.WantedToast.GroupTransparency = 1
    CrimsonScope.UI.MakeTween(CrimsonScope.WantedToast, 0.22, Enum.EasingStyle.Quart, {
        Position = UDim2.new(0.5, 0, 0, 18),
        GroupTransparency = 0,
    })
    task.delay(4.2, function()
        if token ~= CrimsonScope.WantedToastToken or not CrimsonScope.WantedToast.Parent then
            return
        end
        CrimsonScope.UI.MakeTween(CrimsonScope.WantedToast, 0.24, Enum.EasingStyle.Quad, {
            Position = UDim2.new(0.5, 0, 0, -94),
            GroupTransparency = 1,
        })
        task.delay(0.27, function()
            if token == CrimsonScope.WantedToastToken and CrimsonScope.WantedToast.Parent then
                CrimsonScope.WantedToast.Visible = false
            end
        end)
    end)
end

do
    local pointerState = {Target = nil, Position = nil, Name = "", Expires = 0}
    local pointerRoot = CrimsonScope.UI.New("Frame", CrimsonScope.GUI, {
        Name = "WantedItemDirectionPointer",
        Size = UDim2.fromScale(1,1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Visible = false,
        Active = false,
        ZIndex = 220,
    })
    local pointerLine = CrimsonScope.UI.New("Frame", pointerRoot, {
        Name = "DirectionLine",
        AnchorPoint = Vector2.new(0,0.5),
        Position = UDim2.fromOffset(0,0),
        Size = UDim2.fromOffset(0,2),
        BackgroundColor3 = CrimsonScope.T.BrightRed,
        BorderSizePixel = 0,
        ZIndex = 220,
    })
    local pointerDot = CrimsonScope.UI.New("Frame", pointerRoot, {
        Name = "TargetMarker",
        AnchorPoint = Vector2.new(0.5,0.5),
        Size = UDim2.fromOffset(13,13),
        BackgroundColor3 = CrimsonScope.T.BrightRed,
        BorderSizePixel = 0,
        ZIndex = 222,
    })
    CrimsonScope.UI.Corner(pointerDot,7)
    CrimsonScope.UI.Stroke(pointerDot,CrimsonScope.T.White,1,0.12)
    local pointerLabel = CrimsonScope.UI.Text(pointerRoot,"WANTED ITEM",11,CrimsonScope.T.White,true)
    pointerLabel.BackgroundColor3 = CrimsonScope.T.Panel
    pointerLabel.BackgroundTransparency = 0.08
    pointerLabel.Size = UDim2.fromOffset(190,24)
    pointerLabel.TextXAlignment = Enum.TextXAlignment.Center
    pointerLabel.ZIndex = 223
    CrimsonScope.UI.Corner(pointerLabel,6)
    CrimsonScope.UI.Stroke(pointerLabel,CrimsonScope.T.BrightRed,1,0.18)

    local function resolvePointerPart(target)
        if not target or not target.Parent then return nil end
        if target:IsA("BasePart") then return target end
        if target:IsA("Model") and target.PrimaryPart then return target.PrimaryPart end
        local head = target:FindFirstChild("Head",true)
        if head and head:IsA("BasePart") then return head end
        return target:FindFirstChildWhichIsA("BasePart",true)
    end

    CrimsonScope.Interface.HideWantedPointer = function()
        pointerState.Target = nil
        pointerState.Position = nil
        pointerState.Expires = 0
        CrimsonScope.Interface.ActiveWantedPointerName = nil
        pointerRoot.Visible = false
    end

    CrimsonScope.Interface.ShowWantedPointer = function(name,target)
        local part = resolvePointerPart(target)
        if not part then return false end
        pointerState.Target = target
        pointerState.Position = part.Position
        pointerState.Name = tostring(name or "Wanted item")
        pointerState.Expires = math.huge
        CrimsonScope.Interface.ActiveWantedPointerName = CrimsonScope.NormalizeWantedName(pointerState.Name)
        pointerLabel.Text = "WANTED  •  " .. string.sub(pointerState.Name,1,24)
        pointerRoot.Visible = true
        return true
    end

    CrimsonScope.UI.Connect(game:GetService("RunService").RenderStepped,function()
        if not pointerRoot.Parent then return end
        if not CrimsonScope.State.Master or os.clock() > pointerState.Expires then
            if pointerRoot.Visible then CrimsonScope.Interface.HideWantedPointer() end
            return
        end
        local camera = CrimsonScope.Workspace.CurrentCamera
        local target = pointerState.Target
        if not camera or not target or not target.Parent
            or not target:IsDescendantOf(CrimsonScope.Workspace) then
            if pointerRoot.Visible then CrimsonScope.Interface.HideWantedPointer() end
            return
        end
        local part = resolvePointerPart(target)
        if not part or not part.Parent or not part:IsDescendantOf(CrimsonScope.Workspace) then
            if pointerRoot.Visible then CrimsonScope.Interface.HideWantedPointer() end
            return
        end
        pointerState.Position = part.Position
        local point = camera:WorldToViewportPoint(pointerState.Position)
        local viewport = camera.ViewportSize
        local center = Vector2.new(viewport.X*0.5, viewport.Y*0.58)
        local targetPoint = Vector2.new(point.X,point.Y)
        local direction = targetPoint-center
        if point.Z <= 0 then direction = -direction end
        if direction.Magnitude < 1 then direction = Vector2.new(0,-1) end
        local margin = 26
        local edgeX = math.max(1,viewport.X*0.5-margin)
        local edgeY = math.max(1,viewport.Y*0.5-margin)
        local destination
        if point.Z > 0 and point.X >= margin and point.X <= viewport.X-margin
            and point.Y >= margin and point.Y <= viewport.Y-margin then
            -- On-screen targets get the actual world-projected position. The
            -- previous code used a one-pixel factor here, pinning the marker
            -- beside the center instead of at the wanted item.
            destination = targetPoint
        else
            local unit = direction.Unit
            local factor = math.min(
                edgeX/math.max(0.001,math.abs(unit.X)),
                edgeY/math.max(0.001,math.abs(unit.Y))
            )
            destination = center + unit * factor
        end
        destination = Vector2.new(
            math.clamp(destination.X,margin,viewport.X-margin),
            math.clamp(destination.Y,margin,viewport.Y-margin)
        )
        local delta = destination-center
        pointerLine.Position = UDim2.fromOffset(center.X,center.Y)
        pointerLine.Size = UDim2.fromOffset(delta.Magnitude,2)
        pointerLine.Rotation = math.deg(math.atan2(delta.Y,delta.X))
        pointerDot.Position = UDim2.fromOffset(destination.X,destination.Y)
        local labelX = destination.X < viewport.X*0.5 and 14 or -204
        local labelY = destination.Y < viewport.Y*0.5 and 12 or -36
        pointerLabel.Position = UDim2.fromOffset(math.clamp(destination.X+labelX,4,viewport.X-194), math.clamp(destination.Y+labelY,4,viewport.Y-28))
        pointerRoot.Visible = true
    end)
end

function CrimsonScope.Interface.NotifyWantedItem(name, categoryName, distance, target, eventType)
    local wantedName, wantedKey = CrimsonScope.FindWantedMatch(name)
    if not wantedName then
        return false
    end

    local eventKey = eventType or "World"
    if target then
        local targetNotifications = CrimsonScope.WantedNotifiedTargets[target]
        if not targetNotifications then
            targetNotifications = {}
            CrimsonScope.WantedNotifiedTargets[target] = targetNotifications
        end
        local dedupeKey = wantedKey .. ":" .. eventKey
        if targetNotifications[dedupeKey] then
            return false
        end
        targetNotifications[dedupeKey] = true
    end

    local now = os.clock()
    local cooldownKey = wantedKey .. ":" .. eventKey
    if now - (CrimsonScope.WantedLastToastByName[cooldownKey] or -math.huge) < 2.0 then
        return false
    end
    CrimsonScope.WantedLastToastByName[cooldownKey] = now

    local detail
    if eventKey == "Equipped" then
        detail = "Equipped by you"
    elseif eventKey == "Inventory" then
        detail = "Added to your inventory"
    else
        detail = tostring(categoryName or "Item")
        if tonumber(distance) then
            detail = detail .. "  •  " .. tostring(math.floor(distance + 0.5)) .. " studs"
        else
            detail = detail .. "  •  detected"
        end
    end

    CrimsonScope.Interface.ShowWantedToast(
        wantedName,
        detail,
        CrimsonScope.CategoryColor[categoryName] or CrimsonScope.T.BrightRed,
        eventKey == "Equipped" and "WANTED ITEM EQUIPPED"
            or eventKey == "Inventory" and "WANTED ITEM ACQUIRED"
            or "WANTED ITEM FOUND"
    )
    if eventKey == "World" and target and CrimsonScope.Interface.ShowWantedPointer then
        CrimsonScope.Interface.ShowWantedPointer(wantedName,target)
    elseif eventKey ~= "World" and CrimsonScope.Interface.HideWantedPointer then
        CrimsonScope.Interface.HideWantedPointer()
    end
    return true, wantedName
end

CrimsonScope.CreatureAlertHUD =  CrimsonScope.UI.New("Frame",CrimsonScope.GUI,{
    Name = "CreatureBehindAlert",
    AnchorPoint = Vector2.new(0.5,0),
    Position = UDim2.new(0.5,0,0,12),
    Size = UDim2.fromOffset(310,34),
    BackgroundColor3 = Color3.fromRGB(43,13,20),
    BackgroundTransparency = 0.08,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 80,
})
CrimsonScope.UI.Corner(CrimsonScope.CreatureAlertHUD,9)
CrimsonScope.UI.Stroke(CrimsonScope.CreatureAlertHUD,Color3.fromRGB(255,65,95),1,0.12)
CrimsonScope.CreatureAlertText =  CrimsonScope.UI.Text(CrimsonScope.CreatureAlertHUD,"CREATURE BEHIND YOU",11,Color3.fromRGB(255,225,232),true)
CrimsonScope.CreatureAlertText.Position = UDim2.fromOffset(10,0)
CrimsonScope.CreatureAlertText.Size = UDim2.new(1,-20,1,0)
CrimsonScope.CreatureAlertText.TextXAlignment = Enum.TextXAlignment.Center
CrimsonScope.CreatureAlertText.ZIndex = 81

do
CrimsonScope.detectorSavedPosition =  CrimsonScope.State.Settings.EntityDetectorPosition or {0.5, 0, 0, 54}
CrimsonScope.EntityDetectorHUD =  CrimsonScope.UI.New("CanvasGroup", CrimsonScope.GUI, {
    Name = "EntityDetectorHUD",
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(
        tonumber(CrimsonScope.detectorSavedPosition[1]) or 0.5,
        tonumber(CrimsonScope.detectorSavedPosition[2]) or 0,
        tonumber(CrimsonScope.detectorSavedPosition[3]) or 0,
        tonumber(CrimsonScope.detectorSavedPosition[4]) or 54
    ),
    Size = UDim2.fromOffset(340, 64),
    BackgroundTransparency = 1,
    GroupTransparency = 1,
    Visible = false,
    Active = true,
    ZIndex = 88,
})
CrimsonScope.EntityDetectorBody =  CrimsonScope.UI.New("Frame", CrimsonScope.EntityDetectorHUD, {
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = CrimsonScope.T.Panel,
    BorderSizePixel = 0,
    ZIndex = 89,
})
CrimsonScope.UI.Corner(CrimsonScope.EntityDetectorBody, 10)
CrimsonScope.EntityDetectorBorder =  CrimsonScope.UI.Stroke(CrimsonScope.EntityDetectorBody, Color3.fromRGB(76, 205, 190), 1.2, 0.12)
CrimsonScope.EntityDetectorAccent =  CrimsonScope.UI.New("Frame", CrimsonScope.EntityDetectorBody, {
    Size = UDim2.new(0, 4, 1, -16),
    Position = UDim2.fromOffset(0, 8),
    BackgroundColor3 = Color3.fromRGB(76, 205, 190),
    BorderSizePixel = 0,
    ZIndex = 90,
})
CrimsonScope.UI.Corner(CrimsonScope.EntityDetectorAccent, 3)
CrimsonScope.EntityDetectorTitle =  CrimsonScope.UI.Text(CrimsonScope.EntityDetectorBody, "ENTITY DETECTOR", 10, Color3.fromRGB(100, 230, 211), true)
CrimsonScope.EntityDetectorTitle.Position = UDim2.fromOffset(14, 7)
CrimsonScope.EntityDetectorTitle.Size = UDim2.new(1, -24, 0, 16)
CrimsonScope.EntityDetectorTitle.ZIndex = 91
CrimsonScope.EntityDetectorMain =  CrimsonScope.UI.Text(CrimsonScope.EntityDetectorBody, "No nearby creature", 14, CrimsonScope.T.White, true)
CrimsonScope.EntityDetectorMain.Position = UDim2.fromOffset(14, 24)
CrimsonScope.EntityDetectorMain.Size = UDim2.new(1, -24, 0, 20)
CrimsonScope.EntityDetectorMain.ZIndex = 91
CrimsonScope.EntityDetectorMeta =  CrimsonScope.UI.Text(CrimsonScope.EntityDetectorBody, "WAITING FOR SCANNER", 10, CrimsonScope.T.Muted, true)
CrimsonScope.EntityDetectorMeta.Position = UDim2.fromOffset(14, 44)
CrimsonScope.EntityDetectorMeta.Size = UDim2.new(1, -24, 0, 14)
CrimsonScope.EntityDetectorMeta.ZIndex = 91

-- The transparent top strip is the dedicated drag handle, so panel text never
-- steals the pointer and the main Crimson window keeps its own independent drag state.
CrimsonScope.EntityDetectorDragHandle =  CrimsonScope.UI.New("TextButton", CrimsonScope.EntityDetectorBody, {
    Name = "DetectorDragHandle",
    Position = UDim2.fromOffset(0, 0),
    Size = UDim2.new(1, 0, 0, 27),
    BackgroundTransparency = 1,
    Text = "",
    AutoButtonColor = false,
    Active = true,
    ZIndex = 93,
})

-- A tactile grip makes the tracker drag region discoverable on touch screens.
CrimsonScope.EntityDetectorGrip = CrimsonScope.UI.New("Frame", CrimsonScope.EntityDetectorBody, {
    Name = "DetectorDragGrip",
    Position = UDim2.new(1, -13, 0, 6),
    Size = UDim2.fromOffset(4, 14),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ZIndex = 92,
})
for gripIndex = 0, 2 do
    local gripDot = CrimsonScope.UI.New("Frame", CrimsonScope.EntityDetectorGrip, {
        Position = UDim2.fromOffset(0, gripIndex * 5),
        Size = UDim2.fromOffset(4, 4),
        BackgroundColor3 = CrimsonScope.T.Dim,
        BorderSizePixel = 0,
        ZIndex = 92,
    })
    CrimsonScope.UI.Corner(gripDot, 4)
end

CrimsonScope.EntityDetectorStylePresets =  {
    Crimson = {
        Width = 340, Height = 64, Background = CrimsonScope.T.Panel, BackgroundTransparency = 0,
        Border = Color3.fromRGB(76, 205, 190), BorderTransparency = 0.12,
        Accent = Color3.fromRGB(76, 205, 190), AccentWidth = 4,
        Title = Color3.fromRGB(100, 230, 211), Main = CrimsonScope.T.White, Meta = CrimsonScope.T.Muted,
        TitleSize = 10, MainSize = 14, MetaSize = 10,
        TitleY = 7, MainY = 24, MetaY = 44, DragHeight = 24,
        Corner = 10, BorderThickness = 1.2,
    },
    Minimal = {
        Width = 300, Height = 48, Background = Color3.fromRGB(10, 13, 18), BackgroundTransparency = 0.28,
        Border = Color3.fromRGB(145, 160, 178), BorderTransparency = 0.62,
        Accent = Color3.fromRGB(224, 231, 240), AccentWidth = 2,
        Title = Color3.fromRGB(186, 197, 211), Main = Color3.fromRGB(250, 250, 252), Meta = Color3.fromRGB(155, 166, 180),
        TitleSize = 8, MainSize = 12, MetaSize = 9,
        TitleY = 3, MainY = 17, MetaY = 33, DragHeight = 20,
        Corner = 7, BorderThickness = 1,
    },
    Compact = {
        Width = 258, Height = 44, Background = Color3.fromRGB(8, 12, 18), BackgroundTransparency = 0.08,
        Border = Color3.fromRGB(45, 135, 190), BorderTransparency = 0.28,
        Accent = Color3.fromRGB(0, 190, 235), AccentWidth = 3,
        Title = Color3.fromRGB(90, 206, 235), Main = Color3.fromRGB(242, 248, 255), Meta = Color3.fromRGB(132, 158, 184),
        TitleSize = 8, MainSize = 12, MetaSize = 8,
        TitleY = 2, MainY = 15, MetaY = 31, DragHeight = 18,
        Corner = 6, BorderThickness = 1,
    },
    Alert = {
        Width = 360, Height = 70, Background = Color3.fromRGB(37, 12, 18), BackgroundTransparency = 0.04,
        Border = Color3.fromRGB(255, 91, 91), BorderTransparency = 0.05,
        Accent = Color3.fromRGB(255, 65, 75), AccentWidth = 5,
        Title = Color3.fromRGB(255, 150, 120), Main = Color3.fromRGB(255, 246, 240), Meta = Color3.fromRGB(236, 178, 165),
        TitleSize = 10, MainSize = 16, MetaSize = 10,
        TitleY = 8, MainY = 27, MetaY = 49, DragHeight = 25,
        Corner = 11, BorderThickness = 1.4,
    },
}

CrimsonScope.ApplyEntityDetectorPosition = function(position, persist)
    if type(position) ~= "table" then
        position = {0.5, 0, 0, 54}
    end
    local xScale = math.clamp(tonumber(position[1]) or 0.5, 0, 1)
    local xOffset = math.clamp(tonumber(position[2]) or 0, -4000, 4000)
    local yScale = math.clamp(tonumber(position[3]) or 0, 0, 1)
    local yOffset = math.clamp(tonumber(position[4]) or 54, -4000, 4000)

    local camera = CrimsonScope.Workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize or Vector2.zero
    if viewport.X > 0 and viewport.Y > 0 then
        local width = CrimsonScope.EntityDetectorHUD.AbsoluteSize.X > 0 and CrimsonScope.EntityDetectorHUD.AbsoluteSize.X or 340
        local height = CrimsonScope.EntityDetectorHUD.AbsoluteSize.Y > 0 and CrimsonScope.EntityDetectorHUD.AbsoluteSize.Y or 64
        local absoluteX = math.clamp(xScale * viewport.X + xOffset, width * 0.5 + 6, math.max(width * 0.5 + 6, viewport.X - width * 0.5 - 6))
        local absoluteY = math.clamp(yScale * viewport.Y + yOffset, 6, math.max(6, viewport.Y - height - 6))
        xOffset = absoluteX - xScale * viewport.X
        yOffset = absoluteY - yScale * viewport.Y
    end

    CrimsonScope.EntityDetectorHUD.Position = UDim2.new(xScale, xOffset, yScale, yOffset)
    CrimsonScope.State.Settings.EntityDetectorPosition = {xScale, xOffset, yScale, yOffset}
    if persist == true and CrimsonScope.SaveDetectorPosition then
        CrimsonScope.SaveDetectorPosition()
    end
end

CrimsonScope.ApplyEntityDetectorStyle = function(styleName)
    local style = CrimsonScope.EntityDetectorStylePresets[styleName] or CrimsonScope.EntityDetectorStylePresets.Crimson
    if not CrimsonScope.EntityDetectorStylePresets[styleName] then
        styleName = "Crimson"
    end
    CrimsonScope.State.Settings.EntityDetectorStyle = styleName

    local customWidth = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.EntityDetectorWidth) or style.Width), 220, 480)
    local customHeight = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.EntityDetectorHeight) or style.Height), 44, 110)
    local opacity = math.clamp(tonumber(CrimsonScope.State.Settings.EntityDetectorOpacity) or 96, 20, 100) / 100
    local customCorner = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.EntityDetectorCornerRadius) or style.Corner), 0, 22)
    local customAccent = CrimsonScope.ParseHexColor(CrimsonScope.State.Settings.EntityDetectorAccentHex)
    if customAccent then
        style = table.clone(style)
        style.Accent = customAccent
        style.Border = customAccent
        style.Title = customAccent
    end
    CrimsonScope.EntityDetectorHUD.Size = UDim2.fromOffset(customWidth, customHeight)
    local detectorBackground = styleName == "Crimson" and CrimsonScope.T.Panel or style.Background
    local detectorMainText = styleName == "Crimson" and CrimsonScope.T.White or style.Main
    local detectorMetaText = styleName == "Crimson" and CrimsonScope.T.Muted or style.Meta
    CrimsonScope.EntityDetectorBody.BackgroundColor3 = detectorBackground
    CrimsonScope.EntityDetectorBody.BackgroundTransparency = 1 - ((1 - style.BackgroundTransparency) * opacity)
    CrimsonScope.EntityDetectorBorder.Color = style.Border
    CrimsonScope.EntityDetectorBorder.Transparency = style.BorderTransparency
    CrimsonScope.EntityDetectorBorder.Thickness = style.BorderThickness
    CrimsonScope.EntityDetectorAccent.BackgroundColor3 = style.Accent
    CrimsonScope.EntityDetectorAccent.Size = UDim2.new(0, style.AccentWidth, 1, -16)
    CrimsonScope.EntityDetectorAccent.Position = UDim2.fromOffset(0, 8)
    CrimsonScope.EntityDetectorTitle.TextColor3 = style.Title
    CrimsonScope.EntityDetectorTitle.TextSize = style.TitleSize
    CrimsonScope.EntityDetectorTitle.Position = UDim2.fromOffset(14, style.TitleY)
    CrimsonScope.EntityDetectorTitle.Size = UDim2.new(1, -24, 0, 16)
    CrimsonScope.EntityDetectorMain.TextColor3 = detectorMainText
    CrimsonScope.EntityDetectorMain.TextSize = style.MainSize
    CrimsonScope.EntityDetectorMain.Position = UDim2.fromOffset(14, style.MainY)
    CrimsonScope.EntityDetectorMain.Size = UDim2.new(1, -24, 0, 20)
    CrimsonScope.EntityDetectorMeta.TextColor3 = detectorMetaText
    CrimsonScope.EntityDetectorMeta.TextSize = style.MetaSize
    CrimsonScope.EntityDetectorMeta.Position = UDim2.fromOffset(14, style.MetaY)
    CrimsonScope.EntityDetectorMeta.Size = UDim2.new(1, -24, 0, 14)
    CrimsonScope.EntityDetectorDragHandle.Size = UDim2.new(1, 0, 0, style.DragHeight)
    CrimsonScope.EntityDetectorBody:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, customCorner)
    local currentPosition = CrimsonScope.EntityDetectorHUD.Position
    CrimsonScope.ApplyEntityDetectorPosition({
        currentPosition.X.Scale, currentPosition.X.Offset,
        currentPosition.Y.Scale, currentPosition.Y.Offset,
    }, false)
    if CrimsonScope.Interface.RefreshEntityDetectorStyleButtons then
        CrimsonScope.Interface.RefreshEntityDetectorStyleButtons()
    end
end

CrimsonScope.Interface.SetEntityDetectorStyle = CrimsonScope.ApplyEntityDetectorStyle
CrimsonScope.Interface.SetEntityDetectorPosition = CrimsonScope.ApplyEntityDetectorPosition
CrimsonScope.ApplyEntityDetectorStyle(CrimsonScope.State.Settings.EntityDetectorStyle)
CrimsonScope.ApplyEntityDetectorPosition(CrimsonScope.State.Settings.EntityDetectorPosition, false)

CrimsonScope.detectorDrag =  {
    Active = false,
    Input = nil,
    Start = Vector2.zero,
    StartPosition = CrimsonScope.EntityDetectorHUD.Position,
}

CrimsonScope.EntityDetectorDragHandle.InputBegan:Connect(function(input)
    if input.UserInputType ~= Enum.UserInputType.MouseButton1
        and input.UserInputType ~= Enum.UserInputType.Touch then
        return
    end
    CrimsonScope.detectorDrag.Active = true
    CrimsonScope.detectorDrag.Input = input
    CrimsonScope.detectorDrag.Start = Vector2.new(input.Position.X, input.Position.Y)
    CrimsonScope.detectorDrag.StartPosition = CrimsonScope.EntityDetectorHUD.Position
end)

CrimsonScope.UI.Connect(CrimsonScope.UIS.InputChanged, function(input)
    if not CrimsonScope.detectorDrag.Active then return end
    local isMouseMove = input.UserInputType == Enum.UserInputType.MouseMovement
    local isTouchMove = input.UserInputType == Enum.UserInputType.Touch and input == CrimsonScope.detectorDrag.Input
    if not isMouseMove and not isTouchMove then return end

    local pointer = Vector2.new(input.Position.X, input.Position.Y)
    local delta = pointer - CrimsonScope.detectorDrag.Start
    local start = CrimsonScope.detectorDrag.StartPosition
    CrimsonScope.ApplyEntityDetectorPosition({
        start.X.Scale,
        start.X.Offset + delta.X,
        start.Y.Scale,
        start.Y.Offset + delta.Y,
    }, false)
end)

CrimsonScope.UI.Connect(CrimsonScope.UIS.InputEnded, function(input)
    local endedMouse = input.UserInputType == Enum.UserInputType.MouseButton1
    local endedTouch = input.UserInputType == Enum.UserInputType.Touch and input == CrimsonScope.detectorDrag.Input
    if not CrimsonScope.detectorDrag.Active or (not endedMouse and not endedTouch) then return end
    CrimsonScope.detectorDrag.Active = false
    CrimsonScope.detectorDrag.Input = nil
    local position = CrimsonScope.EntityDetectorHUD.Position
    CrimsonScope.ApplyEntityDetectorPosition({
        position.X.Scale, position.X.Offset, position.Y.Scale, position.Y.Offset,
    }, true)
end)

CrimsonScope.AimOverlay =  CrimsonScope.UI.New("Frame", CrimsonScope.GUI, {
    Name = "MonsterAimOverlay",
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 150,
    Active = false,
})
CrimsonScope.AimFOVRing =  CrimsonScope.UI.New("Frame", CrimsonScope.AimOverlay, {
    Name = "AimFOVRing",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(300, 300),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ZIndex = 150,
})
CrimsonScope.UI.Corner(CrimsonScope.AimFOVRing, 500)
CrimsonScope.UI.Stroke(CrimsonScope.AimFOVRing, Color3.fromRGB(255, 70, 95), 1.3, 0.22)

CrimsonScope.Interface.EntityDetectorHUD = CrimsonScope.EntityDetectorHUD
CrimsonScope.Interface.EntityDetectorAccent = CrimsonScope.EntityDetectorAccent
CrimsonScope.Interface.EntityDetectorMain = CrimsonScope.EntityDetectorMain
CrimsonScope.Interface.EntityDetectorMeta = CrimsonScope.EntityDetectorMeta
CrimsonScope.Interface.AimOverlay = CrimsonScope.AimOverlay
CrimsonScope.Interface.AimFOVRing = CrimsonScope.AimFOVRing
CrimsonScope.RadarHUD =  CrimsonScope.UI.New("Frame", CrimsonScope.GUI, {
    Name = "ThreatRadarHUD",
    AnchorPoint = Vector2.new(1,1),
    Position = UDim2.new(1,-18,1,-52),
    Size = UDim2.fromOffset(174,174),
    BackgroundColor3 = CrimsonScope.T.Panel,
    BackgroundTransparency = 0.06,
    BorderSizePixel = 0,
    Visible = false,
    Active = false,
    ZIndex = 160,
})
CrimsonScope.UI.Corner(CrimsonScope.RadarHUD,12)
CrimsonScope.UI.Stroke(CrimsonScope.RadarHUD,CrimsonScope.T.Border,1,0.2)
CrimsonScope.RadarTitle =  CrimsonScope.UI.Text(CrimsonScope.RadarHUD,"THREAT RADAR",9,CrimsonScope.T.Muted,true)
CrimsonScope.RadarTitle.Position = UDim2.fromOffset(10,5)
CrimsonScope.RadarTitle.Size = UDim2.new(1,-20,0,15)
CrimsonScope.RadarTitle.ZIndex = 161
CrimsonScope.RadarDisk =  CrimsonScope.UI.New("Frame",CrimsonScope.RadarHUD,{
    Name = "RadarDisk",
    AnchorPoint = Vector2.new(0.5,0.5),
    Position = UDim2.new(0.5,0,0.56,0),
    Size = UDim2.fromOffset(132,132),
    BackgroundColor3 = Color3.fromRGB(8,14,19),
    BackgroundTransparency = 0.06,
    BorderSizePixel = 0,
    ZIndex = 161,
})
CrimsonScope.UI.Corner(CrimsonScope.RadarDisk,100)
CrimsonScope.UI.Stroke(CrimsonScope.RadarDisk,Color3.fromRGB(68,118,123),1,0.3)
CrimsonScope.RadarRingA =  CrimsonScope.UI.New("Frame",CrimsonScope.RadarDisk,{AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),Size=UDim2.fromScale(0.66,0.66),BackgroundTransparency=1,BorderSizePixel=0,ZIndex=162})
CrimsonScope.UI.Corner(CrimsonScope.RadarRingA,100)
CrimsonScope.UI.Stroke(CrimsonScope.RadarRingA,Color3.fromRGB(56,90,98),1,0.55)
CrimsonScope.RadarRingB =  CrimsonScope.UI.New("Frame",CrimsonScope.RadarDisk,{AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),Size=UDim2.fromScale(0.33,0.33),BackgroundTransparency=1,BorderSizePixel=0,ZIndex=162})
CrimsonScope.UI.Corner(CrimsonScope.RadarRingB,100)
CrimsonScope.UI.Stroke(CrimsonScope.RadarRingB,Color3.fromRGB(56,90,98),1,0.6)
CrimsonScope.RadarAxisV =  CrimsonScope.UI.New("Frame",CrimsonScope.RadarDisk,{AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),Size=UDim2.new(0,1,0,116),BackgroundColor3=Color3.fromRGB(56,90,98),BackgroundTransparency=0.6,BorderSizePixel=0,ZIndex=162})
CrimsonScope.RadarAxisH =  CrimsonScope.UI.New("Frame",CrimsonScope.RadarDisk,{AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),Size=UDim2.new(0,116,0,1),BackgroundColor3=Color3.fromRGB(56,90,98),BackgroundTransparency=0.6,BorderSizePixel=0,ZIndex=162})
CrimsonScope.RadarCenter =  CrimsonScope.UI.New("Frame",CrimsonScope.RadarDisk,{AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),Size=UDim2.fromOffset(8,8),BackgroundColor3=CrimsonScope.T.White,BorderSizePixel=0,ZIndex=164})
CrimsonScope.UI.Corner(CrimsonScope.RadarCenter,8)
CrimsonScope.RadarDots =  {}
for index=1,18 do
    local dot = CrimsonScope.UI.New("Frame",CrimsonScope.RadarDisk,{Name="ThreatDot"..index,AnchorPoint=Vector2.new(0.5,0.5),Size=UDim2.fromOffset(7,7),BackgroundColor3=CrimsonScope.T.BrightRed,BorderSizePixel=0,Visible=false,ZIndex=165})
    CrimsonScope.UI.Corner(dot,8)
    CrimsonScope.UI.Stroke(dot,CrimsonScope.T.White,1,0.45)
    CrimsonScope.RadarDots[index] = dot
end
CrimsonScope.OffscreenOverlay =  CrimsonScope.UI.New("Frame",CrimsonScope.GUI,{
    Name = "OffscreenCreatureOverlay",
    Size = UDim2.fromScale(1,1),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Visible = false,
    Active = false,
    ZIndex = 170,
})
CrimsonScope.OffscreenArrows =  {}
for index=1,12 do
    local arrow = CrimsonScope.UI.New("TextLabel",CrimsonScope.OffscreenOverlay,{
        Name = "ThreatArrow"..index,
        AnchorPoint = Vector2.new(0.5,0.5),
        Size = UDim2.fromOffset(30,30),
        BackgroundColor3 = CrimsonScope.T.Panel,
        BackgroundTransparency = 0.12,
        BorderSizePixel = 0,
        Text = "▲",
        TextColor3 = CrimsonScope.T.BrightRed,
        TextSize = 20,
        Font = Enum.Font.GothamBold,
        Visible = false,
        ZIndex = 171,
    })
    CrimsonScope.UI.Corner(arrow,15)
    CrimsonScope.UI.Stroke(arrow,CrimsonScope.T.BrightRed,1,0.25)
    CrimsonScope.OffscreenArrows[index] = arrow
end
CrimsonScope.Interface.ThreatRadarHUD = CrimsonScope.RadarHUD
CrimsonScope.Interface.RadarDisk = CrimsonScope.RadarDisk
CrimsonScope.Interface.RadarDots = CrimsonScope.RadarDots
CrimsonScope.Interface.OffscreenOverlay = CrimsonScope.OffscreenOverlay
CrimsonScope.Interface.OffscreenArrows = CrimsonScope.OffscreenArrows

CrimsonScope.ItemOffscreenOverlay =  CrimsonScope.UI.New("Frame",CrimsonScope.GUI,{
    Name = "OffscreenItemOverlay",
    Size = UDim2.fromScale(1,1),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Visible = false,
    Active = false,
    ZIndex = 172,
})
CrimsonScope.ItemOffscreenArrows =  {}
for index=1,8 do
    local marker = CrimsonScope.UI.New("TextLabel",CrimsonScope.ItemOffscreenOverlay,{
        Name = "ItemArrow"..index,
        AnchorPoint = Vector2.new(0.5,0.5),
        Size = UDim2.fromOffset(28,28),
        BackgroundColor3 = CrimsonScope.T.Panel,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        Text = "▲",
        TextColor3 = Color3.fromRGB(255,190,45),
        TextSize = 18,
        Font = Enum.Font.GothamBold,
        Visible = false,
        ZIndex = 173,
    })
    CrimsonScope.UI.Corner(marker,14)
    CrimsonScope.UI.Stroke(marker,CrimsonScope.T.Amber,1,0.18)
    local label = CrimsonScope.UI.New("TextLabel",CrimsonScope.ItemOffscreenOverlay,{
        Name = "ItemArrowLabel"..index,
        AnchorPoint = Vector2.new(0,0.5),
        Size = UDim2.fromOffset(132,22),
        BackgroundColor3 = CrimsonScope.T.Panel,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        Text = "ITEM",
        TextColor3 = CrimsonScope.T.White,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Center,
        Visible = false,
        ZIndex = 174,
    })
    CrimsonScope.UI.Corner(label,6)
    CrimsonScope.UI.Stroke(label,CrimsonScope.T.Border,1,0.25)
    CrimsonScope.ItemOffscreenArrows[index] = {Marker = marker, Label = label}
end
CrimsonScope.Interface.OffscreenItemOverlay = CrimsonScope.ItemOffscreenOverlay
CrimsonScope.Interface.OffscreenItemArrows = CrimsonScope.ItemOffscreenArrows

end

CrimsonScope.Viewport = function()
    local camera = CrimsonScope.Workspace.CurrentCamera
    local view = camera and camera.ViewportSize

    if not view or view.X < 200 or view.Y < 200 then
        return Vector2.new(1280,720)
    end

    return view
end

CrimsonScope.FitScale = function()
    local view = CrimsonScope.Viewport()
    local preferred = math.clamp((tonumber(CrimsonScope.State.Settings.InterfaceScale) or 100) / 100, 0.75, 1.25)

    return math.clamp(
        math.min(
            preferred,
            (view.X-24)/CrimsonScope.BASE_W,
            (view.Y-24)/CrimsonScope.BASE_H
        ),
        0.2,
        1
    )
end

CrimsonScope.ClampAxis = function(value,half,limit)
    local low = half+CrimsonScope.EDGE_MARGIN
    local high = limit-half-CrimsonScope.EDGE_MARGIN

    if low > high then
        return limit/2
    end

    return math.clamp(value,low,high)
end

CrimsonScope.ClampCenter = function(x,y,halfW,halfH)
    local view = CrimsonScope.Viewport()

    return CrimsonScope.ClampAxis(x,halfW,view.X),
        CrimsonScope.ClampAxis(y,halfH,view.Y)
end

CrimsonScope.CornerList =  {}
CrimsonScope.Fades =  {}

CrimsonScope.Ring = function(parent,color,thickness,transparency,radius,fade)
    local frame = CrimsonScope.UI.New("Frame",parent,{
        Name = "Ring",
        Size = UDim2.fromScale(1,1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    })

    local corner = CrimsonScope.UI.Corner(frame,radius)
    local stroke = CrimsonScope.UI.Stroke(frame,color,thickness,transparency)

    if fade then
        CrimsonScope.CornerList[#CrimsonScope.CornerList+1] = corner

        CrimsonScope.Fades[#CrimsonScope.Fades+1] = {
            Stroke = stroke,
            Base = transparency,
        }
    end

    return frame,stroke
end

CrimsonScope.Main =  CrimsonScope.UI.New("Frame",CrimsonScope.GUI,{
    Name = "MainWindow",
    AnchorPoint = Vector2.new(0.5,0.5),
    Position = UDim2.fromOffset(640,360),
    Size = UDim2.fromOffset(CrimsonScope.BASE_W,CrimsonScope.BASE_H),
    BackgroundColor3 = CrimsonScope.T.Background,
    BorderSizePixel = 0,
    Visible = true,
})

CrimsonScope.MainCorner =  CrimsonScope.UI.Corner(CrimsonScope.Main,CrimsonScope.CORNER)
CrimsonScope.CornerList[#CrimsonScope.CornerList+1] = CrimsonScope.MainCorner

CrimsonScope.UIScale =  CrimsonScope.UI.New("UIScale",CrimsonScope.Main,{
    Scale = 1,
})

CrimsonScope.Ring(CrimsonScope.Main,Color3.new(0,0,0),22,0.94,CrimsonScope.CORNER,true)
CrimsonScope.Ring(CrimsonScope.Main,Color3.new(0,0,0),14,0.9,CrimsonScope.CORNER,true)
CrimsonScope.Ring(CrimsonScope.Main,Color3.new(0,0,0),8,0.84,CrimsonScope.CORNER,true)

CrimsonScope.Ring(CrimsonScope.Main,CrimsonScope.T.Red,12,0.94,CrimsonScope.CORNER,true)
CrimsonScope.Ring(CrimsonScope.Main,CrimsonScope.T.Red,6,0.88,CrimsonScope.CORNER,true)
CrimsonScope.Ring(CrimsonScope.Main,CrimsonScope.T.Red,3,0.76,CrimsonScope.CORNER,true)

CrimsonScope.Surface =  CrimsonScope.UI.New("CanvasGroup",CrimsonScope.Main,{
    Name = "Surface",
    Size = UDim2.fromScale(1,1),
    BackgroundTransparency = 1,
    GroupTransparency = 0,
})

CrimsonScope.CornerList[#CrimsonScope.CornerList+1] = CrimsonScope.UI.Corner(CrimsonScope.Surface,CrimsonScope.CORNER)

CrimsonScope.Content =  CrimsonScope.UI.New("Frame",CrimsonScope.Surface,{
    Name = "Content",
    AnchorPoint = Vector2.new(0.5,0.5),
    Position = UDim2.fromScale(0.5,0.5),
    Size = UDim2.fromOffset(CrimsonScope.BASE_W,CrimsonScope.BASE_H),
    BackgroundTransparency = 1,
})

CrimsonScope.Ring(CrimsonScope.Main,CrimsonScope.T.Red,1.5,0.1,CrimsonScope.CORNER,true)

CrimsonScope.SetCorners = function(radius,duration,style,direction)
    for _,corner in ipairs(CrimsonScope.CornerList) do
        if duration and duration > 0 then
            CrimsonScope.UI.MakeTween(corner,duration,style,{
                CornerRadius = UDim.new(0,radius),
            },direction)
        else
            CrimsonScope.UI.StopTweens(corner)
            corner.CornerRadius = UDim.new(0,radius)
        end
    end
end

CrimsonScope.FadeChrome = function(duration)
    for _,item in ipairs(CrimsonScope.Fades) do
        CrimsonScope.UI.MakeTween(item.Stroke,duration,Enum.EasingStyle.Quad,{
            Transparency = 1,
        })
    end
end

CrimsonScope.ShowChrome = function(duration)
    for _,item in ipairs(CrimsonScope.Fades) do
        CrimsonScope.UI.MakeTween(item.Stroke,duration,Enum.EasingStyle.Quad,{
            Transparency = item.Base,
        })
    end
end

CrimsonScope.HideChromeInstantly = function()
    for _,item in ipairs(CrimsonScope.Fades) do
        CrimsonScope.UI.StopTweens(item.Stroke)
        item.Stroke.Transparency = 1
    end
end

CrimsonScope.ResetChrome = function()
    for _,item in ipairs(CrimsonScope.Fades) do
        CrimsonScope.UI.StopTweens(item.Stroke)
        item.Stroke.Transparency = item.Base
    end
end

CrimsonScope.WinCenter =  Vector2.new(640,360)

CrimsonScope.WindowHalf = function(scale)
    return CrimsonScope.BASE_W*scale/2,CrimsonScope.BASE_H*scale/2
end

CrimsonScope.SetWindowCenter = function(x,y)
    local halfW,halfH = CrimsonScope.WindowHalf(CrimsonScope.UIScale.Scale)

    x,y = CrimsonScope.ClampCenter(x,y,halfW,halfH)

    CrimsonScope.WinCenter = Vector2.new(x,y)
    CrimsonScope.Main.Position = UDim2.fromOffset(x,y)
end

CrimsonScope.ResetMainVisuals = function()
    CrimsonScope.UI.StopTweens(CrimsonScope.Main)
    CrimsonScope.UI.StopTweens(CrimsonScope.UIScale)
    CrimsonScope.UI.StopTweens(CrimsonScope.Surface)

    CrimsonScope.Main.Rotation = 0
    CrimsonScope.Main.Size = UDim2.fromOffset(CrimsonScope.BASE_W,CrimsonScope.BASE_H)

    CrimsonScope.UIScale.Scale = CrimsonScope.FitScale()
    CrimsonScope.Surface.GroupTransparency = 0

    CrimsonScope.SetCorners(CrimsonScope.CORNER)
    CrimsonScope.ResetChrome()
    -- Window open/close animations temporarily alter the outer chrome corners.
    -- Reapply the user's chosen global radius after the animation reset.
    if CrimsonScope.ApplyUICorners then
        CrimsonScope.ApplyUICorners(CrimsonScope.State.Settings.UICornerRadius)
    end
end

CrimsonScope.StatusPill = function(parent,width,height)
    local pill = CrimsonScope.UI.New("Frame",parent,{
        Size = UDim2.fromOffset(width,height),
        BackgroundColor3 = CrimsonScope.T.Card,
        BorderSizePixel = 0,
    })

    CrimsonScope.UI.Corner(pill,math.floor(height/2))
    CrimsonScope.UI.Stroke(pill,CrimsonScope.T.Border,1,0.35)

    local dot = CrimsonScope.UI.New("Frame",pill,{
        AnchorPoint = Vector2.new(0,0.5),
        Position = UDim2.new(0,11,0.5,0),
        Size = UDim2.fromOffset(7,7),
        BackgroundColor3 = CrimsonScope.T.Amber,
        BorderSizePixel = 0,
    })

    CrimsonScope.UI.Corner(dot,7)

    local label = CrimsonScope.UI.Text(pill,"UI PREVIEW",10,CrimsonScope.T.Muted,true)
    label.Position = UDim2.fromOffset(25,0)
    label.Size = UDim2.new(1,-30,1,0)

    local api = {
        Frame = pill,
    }

    function api.Set(connected,value)
        label.Text = value

        CrimsonScope.UI.MakeTween(dot,0.2,Enum.EasingStyle.Quad,{
            BackgroundColor3 = connected and CrimsonScope.T.Green or CrimsonScope.T.Amber,
        })

        CrimsonScope.UI.MakeTween(label,0.2,Enum.EasingStyle.Quad,{
            TextColor3 = connected and CrimsonScope.T.White or CrimsonScope.T.Muted,
        })
    end

    return api
end

CrimsonScope.HeaderButton = function(parent,kind,rightOffset,hoverColor)
    local holder = CrimsonScope.UI.New("Frame",parent,{
        AnchorPoint = Vector2.new(1,0.5),
        Position = UDim2.new(1,-rightOffset,0.5,0),
        Size = UDim2.fromOffset(30,30),
        BackgroundTransparency = 1,
    })

    local face = CrimsonScope.UI.New("TextButton",holder,{
        AnchorPoint = Vector2.new(0.5,0.5),
        Position = UDim2.fromScale(0.5,0.5),
        Size = UDim2.fromScale(1,1),
        BackgroundColor3 = CrimsonScope.T.Card,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
    })

    CrimsonScope.UI.Corner(face,8)
    CrimsonScope.UI.Stroke(face,CrimsonScope.T.Border,1,0.45)

    local icon = CrimsonScope.UI.Icon(face,kind,CrimsonScope.T.Muted,14)
    icon.Frame.AnchorPoint = Vector2.new(0.5,0.5)
    icon.Frame.Position = UDim2.fromScale(0.5,0.5)

    CrimsonScope.UI.Feel(
        face,
        CrimsonScope.T.Card,
        hoverColor,
        function()
            icon.SetColor(CrimsonScope.T.White,true)
        end,
        function()
            icon.SetColor(CrimsonScope.T.Muted,true)
        end
    )

    return face
end

CrimsonScope.Header =  CrimsonScope.UI.New("Frame",CrimsonScope.Content,{
    Name = "Header",
    Size = UDim2.new(1,0,0,CrimsonScope.HEADER_H),
    BackgroundColor3 = CrimsonScope.T.Panel,
    BorderSizePixel = 0,
})

CrimsonScope.UI.New("Frame",CrimsonScope.Header,{
    Position = UDim2.new(0,0,1,-1),
    Size = UDim2.new(1,0,0,1),
    BackgroundColor3 = CrimsonScope.T.Border,
    BorderSizePixel = 0,
})

CrimsonScope.Brand =  CrimsonScope.UI.Logo(CrimsonScope.Header,32)
CrimsonScope.Brand.Position = UDim2.fromOffset(18,11)

CrimsonScope.BrandTitle =  CrimsonScope.UI.Text(CrimsonScope.Header,"UNFOUND",15,CrimsonScope.T.White,true)
CrimsonScope.BrandTitle.Position = UDim2.fromOffset(60,9)
CrimsonScope.BrandTitle.Size = UDim2.fromOffset(150,20)

CrimsonScope.BrandSubtitle =  CrimsonScope.UI.Text(
    CrimsonScope.Header,
    "CRIMSON CONTROL CENTER",
    10,
    CrimsonScope.T.Muted,
    false
)

CrimsonScope.BrandSubtitle.Position = UDim2.fromOffset(61,29)
CrimsonScope.BrandSubtitle.Size = UDim2.fromOffset(200,14)

CrimsonScope.DragHandle =  CrimsonScope.UI.New("TextButton",CrimsonScope.Header,{
    Name = "DragHandle",
    Size = UDim2.new(1,-266,1,0),
    BackgroundTransparency = 1,
    Text = "",
    AutoButtonColor = false,
})

CrimsonScope.HeaderPill =  CrimsonScope.StatusPill(CrimsonScope.Header,118,24)
CrimsonScope.HeaderPill.Frame.AnchorPoint = Vector2.new(1,0.5)
CrimsonScope.HeaderPill.Frame.Position = UDim2.new(1,-136,0.5,0)

CrimsonScope.KeyHint =  CrimsonScope.UI.New("Frame",CrimsonScope.Header,{
    AnchorPoint = Vector2.new(1,0.5),
    Position = UDim2.new(1,-88,0.5,0),
    Size = UDim2.fromOffset(40,24),
    BackgroundColor3 = CrimsonScope.T.Card,
    BorderSizePixel = 0,
})

CrimsonScope.UI.Corner(CrimsonScope.KeyHint,6)
CrimsonScope.UI.Stroke(CrimsonScope.KeyHint,CrimsonScope.T.Border,1,0.35)

CrimsonScope.F1Label =  CrimsonScope.UI.Text(CrimsonScope.KeyHint,"F1",11,CrimsonScope.T.Muted,true)
CrimsonScope.F1Label.Size = UDim2.fromScale(1,1)
CrimsonScope.F1Label.TextXAlignment = Enum.TextXAlignment.Center

CrimsonScope.Minimize =  CrimsonScope.HeaderButton(CrimsonScope.Header,"minimize",50,CrimsonScope.T.Hover)
CrimsonScope.Close =  CrimsonScope.HeaderButton(CrimsonScope.Header,"close",14,Color3.fromRGB(88,26,36))

CrimsonScope.Sidebar =  CrimsonScope.UI.New("Frame",CrimsonScope.Content,{
    Name = "Sidebar",
    Position = UDim2.fromOffset(0,CrimsonScope.HEADER_H),
    Size = UDim2.new(0,CrimsonScope.SIDEBAR_W,1,-CrimsonScope.HEADER_H),
    BackgroundColor3 = CrimsonScope.T.Sidebar,
    BorderSizePixel = 0,
})

CrimsonScope.UI.New("Frame",CrimsonScope.Sidebar,{
    Position = UDim2.new(1,-1,0,0),
    Size = UDim2.new(0,1,1,0),
    BackgroundColor3 = CrimsonScope.T.Border,
    BorderSizePixel = 0,
})

CrimsonScope.SidebarHeading =  CrimsonScope.UI.Text(CrimsonScope.Sidebar,"WORKSPACE",10,CrimsonScope.T.Dim,true)
CrimsonScope.SidebarHeading.Position = UDim2.fromOffset(20,14)
CrimsonScope.SidebarHeading.Size = UDim2.fromOffset(120,18)

CrimsonScope.Navigation =  {
    {"Dashboard","⌂"},
    {"Scanner","◎"},
    {"Entities","◉"},
    {"Events","◷"},
    {"Locations","⌖"},
    {"Utilities","⌁"},
    {"Classes","✦"},
    {"Gamepasses","◇"},
    {"Performance","▥"},
    {"Roadmap","☷"},
    {"Settings","⚙"},
}

CrimsonScope.Pages =  {}
CrimsonScope.NavButtons =  {}

CrimsonScope.NAV_TOP =  4
CrimsonScope.NAV_STEP =  38
CrimsonScope.NAV_H =  32

CrimsonScope.NavScroll =  CrimsonScope.UI.New("ScrollingFrame", CrimsonScope.Sidebar, {
    Name = "NavigationScroll",
    Position = UDim2.fromOffset(0, 36),
    Size = UDim2.new(1, 0, 1, -104),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 2,
    ScrollBarImageColor3 = CrimsonScope.T.Red,
    ScrollingDirection = Enum.ScrollingDirection.Y,
    CanvasSize = UDim2.fromOffset(0, #CrimsonScope.Navigation * CrimsonScope.NAV_STEP + 8),
    AutomaticCanvasSize = Enum.AutomaticSize.None,
    ClipsDescendants = true,
})

CrimsonScope.Highlight =  CrimsonScope.UI.New("Frame",CrimsonScope.NavScroll,{
    Name = "Highlight",
    Position = UDim2.fromOffset(10,CrimsonScope.NAV_TOP),
    Size = UDim2.new(1,-20,0,CrimsonScope.NAV_H),
    BackgroundColor3 = CrimsonScope.T.Hover,
    BorderSizePixel = 0,
    Visible = false,
})

CrimsonScope.UI.Corner(CrimsonScope.Highlight,8)

CrimsonScope.HighlightLight =  CrimsonScope.UI.New("Frame",CrimsonScope.Highlight,{
    Size = UDim2.fromScale(1,1),
    BackgroundColor3 = CrimsonScope.T.Red,
    BorderSizePixel = 0,
})

CrimsonScope.UI.Corner(CrimsonScope.HighlightLight,8)

CrimsonScope.UI.New("UIGradient",CrimsonScope.HighlightLight,{
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0,0.76),
        NumberSequenceKeypoint.new(1,1),
    }),
})

CrimsonScope.HighlightBar =  CrimsonScope.UI.New("Frame",CrimsonScope.Highlight,{
    Position = UDim2.fromOffset(0,9),
    Size = UDim2.fromOffset(3,20),
    BackgroundColor3 = CrimsonScope.T.BrightRed,
    BorderSizePixel = 0,
})

CrimsonScope.UI.Corner(CrimsonScope.HighlightBar,3)

CrimsonScope.SidebarFooter =  CrimsonScope.UI.New("Frame",CrimsonScope.Sidebar,{
    Position = UDim2.new(0,12,1,-62),
    Size = UDim2.new(1,-24,0,50),
    BackgroundColor3 = CrimsonScope.T.Card,
    BorderSizePixel = 0,
})

CrimsonScope.UI.Corner(CrimsonScope.SidebarFooter,8)
CrimsonScope.UI.Stroke(CrimsonScope.SidebarFooter,CrimsonScope.T.Border,1,0.5)

CrimsonScope.FooterDot =  CrimsonScope.UI.New("Frame",CrimsonScope.SidebarFooter,{
    Position = UDim2.fromOffset(12,15),
    Size = UDim2.fromOffset(8,8),
    BackgroundColor3 = CrimsonScope.T.Amber,
    BorderSizePixel = 0,
})

CrimsonScope.UI.Corner(CrimsonScope.FooterDot,8)

CrimsonScope.FooterTitle =  CrimsonScope.UI.Text(CrimsonScope.SidebarFooter,"UNFOUND Crimson v4.2.0",11,CrimsonScope.T.White,true)
CrimsonScope.FooterTitle.Position = UDim2.fromOffset(28,8)
CrimsonScope.FooterTitle.Size = UDim2.new(1,-34,0,16)

CrimsonScope.FooterText =  CrimsonScope.UI.Text(CrimsonScope.SidebarFooter,"Scanner not connected",10,CrimsonScope.T.Muted,false)
CrimsonScope.FooterText.Position = UDim2.fromOffset(28,26)
CrimsonScope.FooterText.Size = UDim2.new(1,-34,0,15)

CrimsonScope.FooterBar =  CrimsonScope.UI.New("Frame",CrimsonScope.Content,{
    Name = "FooterBar",
    Position = UDim2.new(0,CrimsonScope.SIDEBAR_W,1,-CrimsonScope.FOOTER_H),
    Size = UDim2.new(1,-CrimsonScope.SIDEBAR_W,0,CrimsonScope.FOOTER_H),
    BackgroundColor3 = CrimsonScope.T.Panel,
    BorderSizePixel = 0,
})

CrimsonScope.UI.New("Frame",CrimsonScope.FooterBar,{
    Size = UDim2.new(1,0,0,1),
    BackgroundColor3 = CrimsonScope.T.Border,
    BorderSizePixel = 0,
})

CrimsonScope.FooterHint =  CrimsonScope.UI.Text(
    CrimsonScope.FooterBar,
    "Drag the title bar to move the window · F1 hides or shows it · save a profile to keep your layout.",
    11,
    CrimsonScope.T.Dim,
    false
)

CrimsonScope.FooterHint.Position = UDim2.fromOffset(18,0)
CrimsonScope.FooterHint.Size = UDim2.new(1,-230,1,0)

CrimsonScope.FooterCount =  CrimsonScope.UI.Text(CrimsonScope.FooterBar,string.format("0 of %d categories on",#CrimsonScope.Categories),11,CrimsonScope.T.Muted,true)
CrimsonScope.FooterCount.AnchorPoint = Vector2.new(1,0)
CrimsonScope.FooterCount.Position = UDim2.new(1,-16,0,0)
CrimsonScope.FooterCount.Size = UDim2.fromOffset(200,CrimsonScope.FOOTER_H)
CrimsonScope.FooterCount.TextXAlignment = Enum.TextXAlignment.Right

CrimsonScope.PageHolder =  CrimsonScope.UI.New("Frame",CrimsonScope.Content,{
    Name = "PageHolder",
    Position = UDim2.fromOffset(CrimsonScope.SIDEBAR_W+22,CrimsonScope.HEADER_H+16),
    Size = UDim2.new(1,-(CrimsonScope.SIDEBAR_W+22+18),1,-(CrimsonScope.HEADER_H+16+CrimsonScope.FOOTER_H+10)),
    BackgroundTransparency = 1,
    ClipsDescendants = true,
})

for _,entry in ipairs(CrimsonScope.Navigation) do
    local name = entry[1]

    local group = CrimsonScope.UI.New("CanvasGroup",CrimsonScope.PageHolder,{
        Name = name.."Group",
        Size = UDim2.fromScale(1,1),
        Position = UDim2.fromOffset(0,0),
        BackgroundTransparency = 1,
        GroupTransparency = 0,
        Visible = false,
    })

    local page = CrimsonScope.UI.New("ScrollingFrame",group,{
        Name = name.."Page",
        Size = UDim2.fromScale(1,1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = CrimsonScope.T.Red,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(),
    })

    CrimsonScope.UI.New("UIListLayout",page,{
        Padding = UDim.new(0,14),
        SortOrder = Enum.SortOrder.LayoutOrder,
    })

    CrimsonScope.UI.Pad(page,3,18,0,10)

    CrimsonScope.Pages[name] = {
        Group = group,
        Scroll = page,
    }
end

CrimsonScope.busy =  false
CrimsonScope.minimized =  false
CrimsonScope.windowOpen =  true

CrimsonScope.BlackHoleClose = nil
CrimsonScope.BlackHoleOpen = nil
CrimsonScope.MinimizeWindow = nil
CrimsonScope.RestoreWindow = nil
CrimsonScope.CenterWindow = nil
CrimsonScope.RefreshOverview = nil

CrimsonScope.Drag =  {
    Kind = nil,
    Input = nil,
    Start = Vector2.new(0,0),
    Origin = Vector2.new(0,0),
    Moved = false,
    Slider = nil,
    Scroll = nil,
}

CrimsonScope.BeginDrag = function(kind,input,origin)
    CrimsonScope.Drag.Kind = kind
    CrimsonScope.Drag.Input = input
    CrimsonScope.Drag.Start = Vector2.new(input.Position.X,input.Position.Y)
    CrimsonScope.Drag.Origin = origin or Vector2.new(0,0)
    CrimsonScope.Drag.Moved = false
end

CrimsonScope.EndDrag = function()
    if CrimsonScope.Drag.Slider then
        CrimsonScope.Drag.Slider.Release()
    end

    if CrimsonScope.Drag.Scroll then
        CrimsonScope.Drag.Scroll.ScrollingEnabled = true
    end

    CrimsonScope.Drag.Kind = nil
    CrimsonScope.Drag.Input = nil
    CrimsonScope.Drag.Slider = nil
    CrimsonScope.Drag.Scroll = nil
    CrimsonScope.Drag.Moved = false
end

CrimsonScope.currentPage =  nil
CrimsonScope.pageToken =  0

CrimsonScope.SelectPage = function(name,instant)
    if CrimsonScope.currentPage == name then
        return
    end

    CrimsonScope.pageToken += 1

    local token = CrimsonScope.pageToken
    local previous = CrimsonScope.currentPage
    local reduced = CrimsonScope.State.Settings.ReducedMotion
    local target = CrimsonScope.Pages[name]

    CrimsonScope.currentPage = name

    for pageName,page in pairs(CrimsonScope.Pages) do
        if pageName ~= name and pageName ~= previous then
            CrimsonScope.UI.StopTweens(page.Group)
            page.Group.Visible = false
        end
    end

    if previous then
        local old = CrimsonScope.Pages[previous]

        CrimsonScope.UI.MakeTween(old.Group,0.12,Enum.EasingStyle.Quad,{
            GroupTransparency = 1,
            Position = UDim2.fromOffset(reduced and 0 or -12,0),
        })

        task.delay(0.13,function()
            if CrimsonScope.pageToken == token then
                old.Group.Visible = false
            end
        end)
    end

    target.Scroll.CanvasPosition = Vector2.new(0,0)
    target.Group.Visible = true

    if instant then
        CrimsonScope.UI.StopTweens(target.Group)
        target.Group.GroupTransparency = 0
        target.Group.Position = UDim2.fromOffset(0,0)
    else
        target.Group.Position = UDim2.fromOffset(reduced and 0 or 14,0)
        target.Group.GroupTransparency = 1

        CrimsonScope.UI.MakeTween(target.Group,0.24,Enum.EasingStyle.Quart,{
            GroupTransparency = 0,
            Position = UDim2.fromOffset(0,0),
        })
    end

    for tabName,data in pairs(CrimsonScope.NavButtons) do
        local selected = tabName == name

        data.Selected = selected
        data.Icon.SetColor(selected and CrimsonScope.T.BrightRed or CrimsonScope.T.Muted,true)

        CrimsonScope.UI.MakeTween(data.Label,0.16,Enum.EasingStyle.Quad,{
            TextColor3 = selected and CrimsonScope.T.White or CrimsonScope.T.Muted,
        })

        CrimsonScope.UI.MakeTween(data.Button,0.12,Enum.EasingStyle.Quad,{
            BackgroundTransparency = 1,
        })
    end

    local selectedY = CrimsonScope.NAV_TOP+(CrimsonScope.NavButtons[name].Index-1)*CrimsonScope.NAV_STEP
    local visibleTop = CrimsonScope.NavScroll.CanvasPosition.Y
    local visibleBottom = visibleTop + CrimsonScope.NavScroll.AbsoluteSize.Y
    if selectedY < visibleTop then
        CrimsonScope.NavScroll.CanvasPosition = Vector2.new(0, selectedY)
    elseif selectedY + CrimsonScope.NAV_H > visibleBottom then
        CrimsonScope.NavScroll.CanvasPosition = Vector2.new(0, math.max(0, selectedY + CrimsonScope.NAV_H - CrimsonScope.NavScroll.AbsoluteSize.Y))
    end
    local goal = UDim2.fromOffset(10, selectedY)

    if instant or not CrimsonScope.Highlight.Visible then
        CrimsonScope.UI.StopTweens(CrimsonScope.Highlight)
        CrimsonScope.Highlight.Position = goal
        CrimsonScope.Highlight.Visible = true
    else
        CrimsonScope.UI.MakeTween(CrimsonScope.Highlight,0.3,Enum.EasingStyle.Quart,{
            Position = goal,
        })
    end

    if target.OnShow then
        target.OnShow()
    end
end

for index,entry in ipairs(CrimsonScope.Navigation) do
    local name = entry[1]

    local button = CrimsonScope.UI.New("TextButton",CrimsonScope.NavScroll,{
        Name = name.."Button",
        Position = UDim2.fromOffset(10,CrimsonScope.NAV_TOP+(index-1)*CrimsonScope.NAV_STEP),
        Size = UDim2.new(1,-20,0,CrimsonScope.NAV_H),
        BackgroundColor3 = CrimsonScope.T.Hover,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
    })

    CrimsonScope.UI.Corner(button,8)

    local icon = CrimsonScope.UI.Icon(button,string.lower(name),CrimsonScope.T.Muted,16)
    icon.Frame.Position = UDim2.fromOffset(16,11)

    local label = CrimsonScope.UI.Text(button,name,12,CrimsonScope.T.Muted,true)
    label.Position = UDim2.fromOffset(46,0)
    label.Size = UDim2.new(1,-52,1,0)

    local data = {
        Button = button,
        Icon = icon,
        Label = label,
        Index = index,
        Selected = false,
    }

    CrimsonScope.NavButtons[name] = data

    button.MouseEnter:Connect(function()
        if not data.Selected then
            CrimsonScope.UI.MakeTween(button,0.12,Enum.EasingStyle.Quad,{
                BackgroundTransparency = 0.55,
            })

            CrimsonScope.UI.MakeTween(label,0.12,Enum.EasingStyle.Quad,{
                TextColor3 = CrimsonScope.T.White,
            })
        end
    end)

    button.MouseLeave:Connect(function()
        if not data.Selected then
            CrimsonScope.UI.MakeTween(button,0.14,Enum.EasingStyle.Quad,{
                BackgroundTransparency = 1,
            })

            CrimsonScope.UI.MakeTween(label,0.14,Enum.EasingStyle.Quad,{
                TextColor3 = CrimsonScope.T.Muted,
            })
        end
    end)

    button.Activated:Connect(function()
        CrimsonScope.SelectPage(name)
    end)
end

CrimsonScope.PageHeader = function(parent,title,subtitle)
    -- Shared page heading treatment: a clear accent rail and consistent title/subtitle gutters.
    local frame = CrimsonScope.UI.New("Frame",parent,{
        Name = "PageHeader_" .. tostring(title):gsub("%W", ""),
        Size = UDim2.new(1,0,0,62),
        BackgroundTransparency = 1,
        LayoutOrder = CrimsonScope.UI.Next(),
    })
    local rail = CrimsonScope.UI.New("Frame",frame,{
        Name = "PageAccentRail",
        Position = UDim2.fromOffset(0,4),
        Size = UDim2.fromOffset(3,42),
        BackgroundColor3 = CrimsonScope.T.Red,
        BorderSizePixel = 0,
    })
    CrimsonScope.UI.Corner(rail,2)
    local heading = CrimsonScope.UI.Text(frame,title,20,CrimsonScope.T.White,true)
    heading.Position = UDim2.fromOffset(12,0)
    heading.Size = UDim2.new(1,-16,0,28)
    local sub = CrimsonScope.UI.Text(frame,subtitle or "",12,CrimsonScope.T.Muted,false,true)
    sub.Position = UDim2.fromOffset(12,31)
    sub.Size = UDim2.new(1,-16,0,26)
    return frame
end

CrimsonScope.Section = function(parent,title,subtitle)
    local frame = CrimsonScope.UI.New("Frame",parent,{
        Name = (title:gsub("%W","")).."Section",
        Size = UDim2.new(1,0,0,0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = CrimsonScope.T.Panel,
        BorderSizePixel = 0,
        LayoutOrder = CrimsonScope.UI.Next(),
    })

    frame:SetAttribute("CrimsonSection", true)
    CrimsonScope.UI.Corner(frame,10)
    CrimsonScope.UI.Stroke(frame,CrimsonScope.T.Border,1,0.35)
    CrimsonScope.UI.Pad(frame,16,16,16,16)

    CrimsonScope.UI.New("UIListLayout",frame,{
        Padding = UDim.new(0,12),
        SortOrder = Enum.SortOrder.LayoutOrder,
    })

    local head = CrimsonScope.UI.New("Frame",frame,{
        Size = UDim2.new(1,0,0,subtitle and 46 or 22),
        BackgroundTransparency = 1,
        LayoutOrder = CrimsonScope.UI.Next(),
    })

    local sectionRail = CrimsonScope.UI.New("Frame",head,{
        Name = "SectionAccentRail",
        Position = UDim2.fromOffset(0,2),
        Size = UDim2.fromOffset(3,16),
        BackgroundColor3 = CrimsonScope.T.Red,
        BorderSizePixel = 0,
    })
    CrimsonScope.UI.Corner(sectionRail,2)
    local heading = CrimsonScope.UI.Text(head,string.upper(title),12,CrimsonScope.T.White,true)
    heading.Position = UDim2.fromOffset(10,0)
    heading.Size = UDim2.new(1,-200,0,20)

    local actions = CrimsonScope.UI.New("Frame",head,{
        AnchorPoint = Vector2.new(1,0),
        Position = UDim2.new(1,0,0,-2),
        Size = UDim2.fromOffset(0,24),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
    })

    CrimsonScope.UI.New("UIListLayout",actions,{
        FillDirection = Enum.FillDirection.Horizontal,
        HorizontalAlignment = Enum.HorizontalAlignment.Right,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0,6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    })

    if subtitle then
        local description = CrimsonScope.UI.Text(head,subtitle,11,CrimsonScope.T.Muted,false,true)
        description.Position = UDim2.fromOffset(10,22)
        description.Size = UDim2.new(1,-14,0,22)
    end

    return frame,actions
end

CrimsonScope.Info = function(parent,value,height)
    local label = CrimsonScope.UI.Text(parent,value,12,CrimsonScope.T.Muted,false,true)

    label.Size = UDim2.new(1,0,0,height or 0)
    label.LayoutOrder = CrimsonScope.UI.Next()
    if not height then
        label.AutomaticSize = Enum.AutomaticSize.Y
    end

    return label
end

CrimsonScope.TileGrid = function(parent,columns,height,count)
    local rows = math.ceil(count/columns)
    local offsets = {[2] = -5,[3] = -6,[4] = -7}

    local grid = CrimsonScope.UI.New("Frame",parent,{
        Size = UDim2.new(1,0,0,rows*height+(rows-1)*9),
        BackgroundTransparency = 1,
        LayoutOrder = CrimsonScope.UI.Next(),
    })

    CrimsonScope.UI.New("UIGridLayout",grid,{
        CellSize = UDim2.new(1/columns,offsets[columns],0,height),
        CellPadding = UDim2.fromOffset(9,9),
        SortOrder = Enum.SortOrder.LayoutOrder,
    })

    return grid
end

CrimsonScope.Chip = function(parent,value,color,width)
    local frame = CrimsonScope.UI.New("Frame",parent,{
        Size = UDim2.fromOffset(width or 78,22),
        BackgroundColor3 = color,
        BackgroundTransparency = 0.86,
        BorderSizePixel = 0,
    })

    CrimsonScope.UI.Corner(frame,6)

    local outline = CrimsonScope.UI.Stroke(frame,color,1,0.6)

    local label = CrimsonScope.UI.Text(frame,value,10,color,true)
    label.Size = UDim2.fromScale(1,1)
    label.TextXAlignment = Enum.TextXAlignment.Center

    local api = {
        Frame = frame,
    }

    function api.Set(newValue,newColor)
        label.Text = newValue

        if newColor then
            CrimsonScope.UI.MakeTween(frame,0.2,Enum.EasingStyle.Quad,{
                BackgroundColor3 = newColor,
            })

            CrimsonScope.UI.MakeTween(outline,0.2,Enum.EasingStyle.Quad,{
                Color = newColor,
            })

            CrimsonScope.UI.MakeTween(label,0.2,Enum.EasingStyle.Quad,{
                TextColor3 = newColor,
            })
        end
    end

    return api
end

CrimsonScope.ButtonFaceStates =  setmetatable({}, {__mode = "k"})

CrimsonScope.SetButtonActive = function(face,active)
    local state = CrimsonScope.ButtonFaceStates[face]
    if not state or not face or not face.Parent then return end
    CrimsonScope.UI.MakeTween(face,0.14,Enum.EasingStyle.Quad,{
        BackgroundColor3 = active and CrimsonScope.T.DarkRed or state.Normal,
        TextColor3 = active and CrimsonScope.T.BrightRed or CrimsonScope.T.White,
    })
    if state.Outline and state.Outline.Parent then
        CrimsonScope.UI.MakeTween(state.Outline,0.14,Enum.EasingStyle.Quad,{
            Color = active and CrimsonScope.T.BrightRed or (state.Primary and CrimsonScope.T.Red or CrimsonScope.T.Border),
            Transparency = active and 0.12 or (state.Primary and 0.3 or 0.25),
        })
    end
end

CrimsonScope.ActionButton = function(parent,value,width,height,primary,callback)
    local holder = CrimsonScope.UI.New("Frame",parent,{
        Size = UDim2.fromOffset(width,height),
        BackgroundTransparency = 1,
        LayoutOrder = CrimsonScope.UI.Next(),
    })

    local normal = primary and CrimsonScope.T.DarkRed or CrimsonScope.T.Card
    local hover = primary and Color3.fromRGB(140,24,40) or CrimsonScope.T.Hover

    local face = CrimsonScope.UI.New("TextButton",holder,{
        AnchorPoint = Vector2.new(0.5,0.5),
        Position = UDim2.fromScale(0.5,0.5),
        Size = UDim2.fromScale(1,1),
        BackgroundColor3 = normal,
        BorderSizePixel = 0,
        Text = value,
        TextColor3 = CrimsonScope.T.White,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        AutoButtonColor = false,
    })

    CrimsonScope.UI.Corner(face,7)

    local outline = CrimsonScope.UI.Stroke(
        face,
        primary and CrimsonScope.T.Red or CrimsonScope.T.Border,
        1,
        primary and 0.3 or 0.25
    )
    CrimsonScope.ButtonFaceStates[face] = {Normal = normal, Primary = primary, Outline = outline}

    CrimsonScope.UI.Feel(
        face,
        normal,
        hover,
        function()
            CrimsonScope.UI.MakeTween(outline,0.12,Enum.EasingStyle.Quad,{
                Color = CrimsonScope.T.BrightRed,
            })
        end,
        function()
            CrimsonScope.UI.MakeTween(outline,0.14,Enum.EasingStyle.Quad,{
                Color = primary and CrimsonScope.T.Red or CrimsonScope.T.Border,
            })
        end
    )

    face.Activated:Connect(callback)

    return holder,face
end

CrimsonScope.MakeSwitch = function(parent,position,anchor,initial,onColor,width,height)
    width = width or 40
    height = height or 22
    onColor = onColor or CrimsonScope.T.Red

    local knobSize = height-6
    local state = initial
    local pressed = false

    local track = CrimsonScope.UI.New("Frame",parent,{
        AnchorPoint = anchor,
        Position = position,
        Size = UDim2.fromOffset(width,height),
        BackgroundColor3 = initial and onColor or CrimsonScope.T.Track,
        BorderSizePixel = 0,
    })

    CrimsonScope.UI.Corner(track,height)

    local outline = CrimsonScope.UI.Stroke(
        track,
        initial and CrimsonScope.T.BrightRed or CrimsonScope.T.Border,
        1,
        initial and 0.55 or 0.4
    )

    local knob = CrimsonScope.UI.New("Frame",track,{
        Position = UDim2.fromOffset(
            initial and (width-knobSize-3) or 3,
            3
        ),
        Size = UDim2.fromOffset(knobSize,knobSize),
        BackgroundColor3 = initial and CrimsonScope.T.Knob or CrimsonScope.T.KnobOff,
        BorderSizePixel = 0,
    })

    CrimsonScope.UI.Corner(knob,height)

    local function refresh()
        local knobWidth = pressed and (knobSize+4) or knobSize
        local x = state and (width-knobWidth-3) or 3

        CrimsonScope.UI.MakeTween(track,0.2,Enum.EasingStyle.Quart,{
            BackgroundColor3 = state and onColor or CrimsonScope.T.Track,
        })

        CrimsonScope.UI.MakeTween(outline,0.2,Enum.EasingStyle.Quart,{
            Color = state and CrimsonScope.T.BrightRed or CrimsonScope.T.Border,
            Transparency = state and 0.55 or 0.4,
        })

        CrimsonScope.UI.MakeTween(knob,0.22,Enum.EasingStyle.Back,{
            Position = UDim2.fromOffset(x,3),
            Size = UDim2.fromOffset(knobWidth,knobSize),
            BackgroundColor3 = state and CrimsonScope.T.Knob or CrimsonScope.T.KnobOff,
        })
    end

    return {
        Track = track,

        Set = function(value)
            state = value
            refresh()
        end,

        Press = function(down)
            pressed = down
            refresh()
        end,
    }
end

CrimsonScope.SwitchSetters =  {}
CrimsonScope.SliderSetters =  {}
CrimsonScope.PerformanceProfileChanged = nil

CrimsonScope.DensityControls = {}

CrimsonScope.Switch = function(parent,name,description,initial,callback,accent)
    local row = CrimsonScope.UI.New("Frame",parent,{
        Size = UDim2.new(1,0,0,60),
        BackgroundColor3 = CrimsonScope.T.Card,
        BorderSizePixel = 0,
        LayoutOrder = CrimsonScope.UI.Next(),
    })

    CrimsonScope.UI.Corner(row,8)
    CrimsonScope.UI.Stroke(row,CrimsonScope.T.Border,1,0.6)

    local title = CrimsonScope.UI.Text(row,name,13,CrimsonScope.T.White,true)
    title.Position = UDim2.fromOffset(14,10)
    title.Size = UDim2.new(1,-96,0,18)

    local sub = CrimsonScope.UI.Text(row,description or "",11,CrimsonScope.T.Muted,false)
    sub.Position = UDim2.fromOffset(14,32)
    sub.Size = UDim2.new(1,-96,0,16)

    local switch = CrimsonScope.MakeSwitch(
        row,
        UDim2.new(1,-16,0.5,0),
        Vector2.new(1,0.5),
        initial,
        accent
    )

    local hit = CrimsonScope.UI.New("TextButton",row,{
        Size = UDim2.fromScale(1,1),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
    })

    local state = initial

    local function setState(value,fire)
        state = value
        switch.Set(state)

        if fire then
            callback(state)
        end
    end

    hit.Activated:Connect(function()
        setState(not state,true)
    end)

    hit.MouseEnter:Connect(function()
        CrimsonScope.UI.MakeTween(row,0.12,Enum.EasingStyle.Quad,{
            BackgroundColor3 = CrimsonScope.T.Hover,
        })
    end)

    hit.MouseLeave:Connect(function()
        CrimsonScope.UI.MakeTween(row,0.12,Enum.EasingStyle.Quad,{
            BackgroundColor3 = CrimsonScope.T.Card,
        })
    end)

    hit.InputBegan:Connect(function(input)
        if CrimsonScope.UI.IsPointerDown(input) then
            switch.Press(true)
        end
    end)

    hit.InputEnded:Connect(function(input)
        if CrimsonScope.UI.IsPointerDown(input) then
            switch.Press(false)
        end
    end)

    CrimsonScope.SwitchSetters[name] = setState
    CrimsonScope.DensityControls[#CrimsonScope.DensityControls + 1] = {
        Kind = "Switch", Row = row, Title = title, Sub = sub,
    }
    return setState
end

CrimsonScope.Slider = function(parent,name,description,key,minValue,maxValue,step,formatter)
    local value = CrimsonScope.State.Settings[key]

    local row = CrimsonScope.UI.New("Frame",parent,{
        Size = UDim2.new(1,0,0,74),
        BackgroundColor3 = CrimsonScope.T.Card,
        BorderSizePixel = 0,
        LayoutOrder = CrimsonScope.UI.Next(),
    })

    CrimsonScope.UI.Corner(row,8)
    CrimsonScope.UI.Stroke(row,CrimsonScope.T.Border,1,0.6)

    local title = CrimsonScope.UI.Text(row,name,13,CrimsonScope.T.White,true)
    title.Position = UDim2.fromOffset(14,10)
    title.Size = UDim2.new(1,-130,0,18)

    local sub = CrimsonScope.UI.Text(row,description,11,CrimsonScope.T.Muted,false)
    sub.Position = UDim2.fromOffset(14,31)
    sub.Size = UDim2.new(1,-130,0,16)

    local readout = CrimsonScope.UI.Text(row,formatter(value),13,CrimsonScope.T.BrightRed,true)
    readout.AnchorPoint = Vector2.new(1,0)
    readout.Position = UDim2.new(1,-14,0,10)
    readout.Size = UDim2.fromOffset(110,18)
    readout.TextXAlignment = Enum.TextXAlignment.Right

    local bar = CrimsonScope.UI.New("Frame",row,{
        Position = UDim2.new(0,14,0,58),
        Size = UDim2.new(1,-28,0,6),
        BackgroundColor3 = CrimsonScope.T.Track,
        BorderSizePixel = 0,
    })

    CrimsonScope.UI.Corner(bar,6)

    local fill = CrimsonScope.UI.New("Frame",bar,{
        Size = UDim2.fromScale(0,1),
        BackgroundColor3 = CrimsonScope.T.Red,
        BorderSizePixel = 0,
    })

    CrimsonScope.UI.Corner(fill,6)

    local knob = CrimsonScope.UI.New("Frame",bar,{
        AnchorPoint = Vector2.new(0.5,0.5),
        Position = UDim2.fromScale(0,0.5),
        Size = UDim2.fromOffset(14,14),
        BackgroundColor3 = CrimsonScope.T.Knob,
        BorderSizePixel = 0,
    })

    CrimsonScope.UI.Corner(knob,14)
    CrimsonScope.UI.Stroke(knob,CrimsonScope.T.Red,2,0)

    local hit = CrimsonScope.UI.New("TextButton",row,{
        Position = UDim2.new(0,6,0,46),
        Size = UDim2.new(1,-12,0,28),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
    })

    local function apply(v,animate)
        local fraction = (v-minValue)/(maxValue-minValue)

        if animate then
            CrimsonScope.UI.MakeTween(fill,0.08,Enum.EasingStyle.Quad,{
                Size = UDim2.fromScale(fraction,1),
            })

            CrimsonScope.UI.MakeTween(knob,0.08,Enum.EasingStyle.Quad,{
                Position = UDim2.fromScale(fraction,0.5),
            })
        else
            CrimsonScope.UI.StopTweens(fill)
            CrimsonScope.UI.StopTweens(knob)
            fill.Size = UDim2.fromScale(fraction,1)
            knob.Position = UDim2.fromScale(fraction,0.5)
        end

        readout.Text = formatter(v)
    end

    apply(value,false)

    local api = {}

    function api.Set(newValue,fire,animate,exact)
        newValue = tonumber(newValue)
        if not newValue then
            return
        end
        if exact ~= true then
            newValue = math.floor(newValue/step+0.5)*step
        end
        newValue = math.clamp(newValue,minValue,maxValue)

        if newValue ~= value then
            value = newValue
            CrimsonScope.State.Settings[key] = value
            apply(value,animate == true)
            if fire then
                CrimsonScope.State.Settings.PerformanceProfile = "Custom"
                if CrimsonScope.PerformanceProfileChanged then
                    CrimsonScope.PerformanceProfileChanged("Custom")
                end
                CrimsonScope.Hooks.Setting(key,value)
            end
        end
    end

    function api.FromPointer(x)
        local width = math.max(bar.AbsoluteSize.X,1)
        local fraction = math.clamp(
            (x-bar.AbsolutePosition.X)/width,
            0,
            1
        )

        local v = minValue+fraction*(maxValue-minValue)
        v = math.floor(v/step+0.5)*step
        v = math.clamp(v,minValue,maxValue)

        api.Set(v,true,true)
    end

    CrimsonScope.SliderSetters[key] = api.Set

    function api.Release()
        CrimsonScope.UI.MakeTween(knob,0.16,Enum.EasingStyle.Quad,{
            Size = UDim2.fromOffset(14,14),
        })
    end

    hit.InputBegan:Connect(function(input)
        if not CrimsonScope.UI.IsPointerDown(input) then
            return
        end

        CrimsonScope.BeginDrag("slider",input)
        CrimsonScope.Drag.Slider = api

        local scroll = row:FindFirstAncestorOfClass("ScrollingFrame")

        if scroll then
            scroll.ScrollingEnabled = false
            CrimsonScope.Drag.Scroll = scroll
        end

        CrimsonScope.UI.MakeTween(knob,0.14,Enum.EasingStyle.Back,{
            Size = UDim2.fromOffset(18,18),
        })

        api.FromPointer(input.Position.X)
    end)

    CrimsonScope.DensityControls[#CrimsonScope.DensityControls + 1] = {
        Kind = "Slider", Row = row, Title = title, Sub = sub,
        Readout = readout, Bar = bar, Hit = hit,
    }
    return api
end

CrimsonScope.Counter = function(label,formatter)
    formatter = formatter or tostring

    local holder = CrimsonScope.UI.New("NumberValue",CrimsonScope.GUI,{
        Name = "Counter",
        Value = 0,
    })

    label.Text = formatter(0)

    holder.Changed:Connect(function(v)
        label.Text = formatter(math.floor(v+0.5))
    end)

    return function(target,animate,from)
        if from then
            CrimsonScope.UI.StopTweens(holder)
            holder.Value = from
        end

        if animate and not CrimsonScope.State.Settings.ReducedMotion then
            CrimsonScope.UI.MakeTween(holder,0.8,Enum.EasingStyle.Quart,{
                Value = target,
            })
        else
            CrimsonScope.UI.StopTweens(holder)
            holder.Value = target
        end
    end
end

CrimsonScope.StatTile = function(parent,caption,valueText,color)
    local tile = CrimsonScope.UI.New("Frame",parent,{
        BackgroundColor3 = CrimsonScope.T.Card,
        BorderSizePixel = 0,
        LayoutOrder = CrimsonScope.UI.Next(),
    })

    CrimsonScope.UI.Corner(tile,8)
    CrimsonScope.UI.Stroke(tile,CrimsonScope.T.Border,1,0.6)

    local value = CrimsonScope.UI.Text(tile,valueText,22,color or CrimsonScope.T.BrightRed,true)
    value.Position = UDim2.fromOffset(14,8)
    value.Size = UDim2.new(1,-28,0,30)

    local label = CrimsonScope.UI.Text(tile,caption,11,CrimsonScope.T.Muted,false)
    label.Position = UDim2.fromOffset(14,40)
    label.Size = UDim2.new(1,-28,0,16)

    return value
end

CrimsonScope.CategorySetters =  {}
CrimsonScope.RefreshQuickCategoryGroups = nil
CrimsonScope.ApplyingCategoryBatch =  false
CrimsonScope.CategoryColorWidgets =  {}

CrimsonScope.SetCategoryCardColor = function(name, color)
    CrimsonScope.CategoryColor[name] = color
    local widgets = CrimsonScope.CategoryColorWidgets[name]
    if widgets and widgets.Set then widgets.Set(color) end
end

CrimsonScope.CategoryCard = function(parent,entry)
    local name,glyph,color,description,displayName =
        entry[1],entry[2],entry[3],entry[4],entry[5]

    local on = CrimsonScope.State.Categories[name]

    local row = CrimsonScope.UI.New("Frame",parent,{
        BackgroundColor3 = CrimsonScope.T.Card,
        BorderSizePixel = 0,
        LayoutOrder = CrimsonScope.UI.Next(),
    })

    CrimsonScope.UI.Corner(row,8)

    local rowStroke = CrimsonScope.UI.Stroke(row,on and color or CrimsonScope.T.Border,1,on and 0.35 or 0.6)

    local colorMark = CrimsonScope.UI.New("Frame",row,{
        Position = UDim2.fromOffset(0,12),
        Size = UDim2.fromOffset(3,36),
        BackgroundColor3 = color,
        BackgroundTransparency = on and 0 or 0.65,
        BorderSizePixel = 0,
    })

    CrimsonScope.UI.Corner(colorMark,3)

    local badge = CrimsonScope.UI.New("Frame",row,{
        Position = UDim2.fromOffset(14,11),
        Size = UDim2.fromOffset(38,38),
        BackgroundColor3 = color,
        BackgroundTransparency = on and 0.78 or 0.9,
        BorderSizePixel = 0,
    })

    CrimsonScope.UI.Corner(badge,9)

    local badgeStroke = CrimsonScope.UI.Stroke(badge,color,1,on and 0.45 or 0.75)

    local icon = CrimsonScope.UI.Icon(badge,string.lower(name),color,20)
    icon.Frame.AnchorPoint = Vector2.new(0.5,0.5)
    icon.Frame.Position = UDim2.fromScale(0.5,0.5)

    local label = CrimsonScope.UI.Text(row,displayName or CrimsonScope.CategoryDisplayNames[name] or name,13,CrimsonScope.T.White,true)
    label.Position = UDim2.fromOffset(62,9)
    label.Size = UDim2.new(1,-154,0,20)

    local sub = CrimsonScope.UI.Text(row,description,11,CrimsonScope.T.Muted,false)
    sub.Position = UDim2.fromOffset(62,31)
    sub.Size = UDim2.new(1,-154,0,16)

    local switch = CrimsonScope.MakeSwitch(
        row,
        UDim2.new(1,-14,0.5,0),
        Vector2.new(1,0.5),
        on,
        CrimsonScope.T.Red,
        38,
        21
    )

    local hit = CrimsonScope.UI.New("TextButton",row,{
        Size = UDim2.new(1,-82,1,0),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
    })

    local swatch = CrimsonScope.UI.New("TextButton",row,{
        Name = "ESPColorSwatch",
        AnchorPoint = Vector2.new(1,0.5),
        Position = UDim2.new(1,-58,0.5,0),
        Size = UDim2.fromOffset(18,18),
        BackgroundColor3 = color,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = true,
        ZIndex = 3,
    })
    CrimsonScope.UI.Corner(swatch,9)
    CrimsonScope.UI.Stroke(swatch,CrimsonScope.T.White,1,0.35)
    CrimsonScope.CategoryColorWidgets[name] = {
        Mark = colorMark, Badge = badge, BadgeStroke = badgeStroke,
        Icon = icon, Swatch = swatch, RowStroke = rowStroke,
    }
    CrimsonScope.CategoryColorWidgets[name].Set = function(newColor)
        color = newColor
        colorMark.BackgroundColor3 = newColor
        badge.BackgroundColor3 = newColor
        badgeStroke.Color = newColor
        icon.SetColor(newColor,false)
        swatch.BackgroundColor3 = newColor
        if CrimsonScope.State.Categories[name] then rowStroke.Color = newColor end
    end
    swatch.Activated:Connect(function()
        local current = CrimsonScope.CategoryColor[name]
        local nextIndex = 1
        for index, choice in ipairs(CrimsonScope.ESPColorChoices) do
            if math.abs(choice.R-current.R) < 0.025
                and math.abs(choice.G-current.G) < 0.025
                and math.abs(choice.B-current.B) < 0.025 then
                nextIndex = index % #CrimsonScope.ESPColorChoices + 1
                break
            end
        end
        local nextColor = CrimsonScope.ESPColorChoices[nextIndex]
        color = nextColor
        CrimsonScope.SetCategoryCardColor(name,nextColor)
        CrimsonScope.State.Settings.ESPColorOverrides[name] = {
            math.floor(nextColor.R*255+0.5),
            math.floor(nextColor.G*255+0.5),
            math.floor(nextColor.B*255+0.5),
        }
        if CrimsonScope.Interface.SetCategoryColor then CrimsonScope.Interface.SetCategoryColor(name,nextColor) end
    end)

    local function apply(value)
        switch.Set(value)

        local rowTransparency = value and 0.35 or 0.6
        local markTransparency = value and 0 or 0.65
        local badgeTransparency = value and 0.78 or 0.9
        local strokeTransparency = value and 0.45 or 0.75
        if CrimsonScope.ApplyingCategoryBatch then
            rowStroke.Color = value and color or CrimsonScope.T.Border
            rowStroke.Transparency = rowTransparency
            colorMark.BackgroundTransparency = markTransparency
            badge.BackgroundTransparency = badgeTransparency
            badgeStroke.Transparency = strokeTransparency
            return
        end

        CrimsonScope.UI.MakeTween(rowStroke,0.18,Enum.EasingStyle.Quad,{
            Color = value and color or CrimsonScope.T.Border,
            Transparency = rowTransparency,
        })
        CrimsonScope.UI.MakeTween(colorMark,0.18,Enum.EasingStyle.Quad,{
            BackgroundTransparency = markTransparency,
        })
        CrimsonScope.UI.MakeTween(badge,0.18,Enum.EasingStyle.Quad,{
            BackgroundTransparency = badgeTransparency,
        })
        CrimsonScope.UI.MakeTween(badgeStroke,0.18,Enum.EasingStyle.Quad,{
            Transparency = strokeTransparency,
        })
    end

    local function setValue(value)
        if CrimsonScope.State.Categories[name] == value then
            return
        end

        CrimsonScope.State.Categories[name] = value
        apply(value)
        CrimsonScope.Hooks.Category(name,value)
        if not CrimsonScope.ApplyingCategoryBatch then
            CrimsonScope.RefreshOverview(true)
            if CrimsonScope.RefreshQuickCategoryGroups then
                CrimsonScope.RefreshQuickCategoryGroups()
            end
        end
    end

    CrimsonScope.CategorySetters[name] = setValue

    hit.Activated:Connect(function()
        setValue(not CrimsonScope.State.Categories[name])
    end)

    hit.MouseEnter:Connect(function()
        CrimsonScope.UI.MakeTween(row,0.12,Enum.EasingStyle.Quad,{
            BackgroundColor3 = CrimsonScope.T.Hover,
        })
    end)

    hit.MouseLeave:Connect(function()
        CrimsonScope.UI.MakeTween(row,0.12,Enum.EasingStyle.Quad,{
            BackgroundColor3 = CrimsonScope.T.Card,
        })
    end)

    hit.InputBegan:Connect(function(input)
        if CrimsonScope.UI.IsPointerDown(input) then
            switch.Press(true)
        end
    end)

    hit.InputEnded:Connect(function(input)
        if CrimsonScope.UI.IsPointerDown(input) then
            switch.Press(false)
        end
    end)
end

do
CrimsonScope.Dashboard =  CrimsonScope.Pages.Dashboard.Scroll

CrimsonScope.PageHeader(
    CrimsonScope.Dashboard,
    "Dashboard",
    "Interface status and the scanner connection."
)

CrimsonScope.hero =  CrimsonScope.UI.New("Frame",CrimsonScope.Dashboard,{
    Size = UDim2.new(1,0,0,112),
    BackgroundColor3 = CrimsonScope.T.Panel,
    BorderSizePixel = 0,
    LayoutOrder = CrimsonScope.UI.Next(),
})

CrimsonScope.UI.Corner(CrimsonScope.hero,10)
CrimsonScope.UI.Stroke(CrimsonScope.hero,CrimsonScope.T.Border,1,0.35)

CrimsonScope.heroMark =  CrimsonScope.UI.New("Frame",CrimsonScope.hero,{
    Position = UDim2.fromOffset(0,18),
    Size = UDim2.fromOffset(3,76),
    BackgroundColor3 = CrimsonScope.T.Red,
    BorderSizePixel = 0,
})

CrimsonScope.UI.Corner(CrimsonScope.heroMark,3)

CrimsonScope.heroTitle =  CrimsonScope.UI.Text(CrimsonScope.hero,"ESP core connection",15,CrimsonScope.T.White,true)
CrimsonScope.heroTitle.Position = UDim2.fromOffset(24,16)
CrimsonScope.heroTitle.Size = UDim2.new(1,-130,0,22)

CrimsonScope.heroDescription =  CrimsonScope.UI.Text(
    CrimsonScope.hero,
    "Waiting for scanner integration. The interface is in preview mode, so nothing is being scanned.",
    12,
    CrimsonScope.T.Muted,
    false,
    true
)

CrimsonScope.heroDescription.Position = UDim2.fromOffset(24,42)
CrimsonScope.heroDescription.Size = UDim2.new(1,-130,0,34)
CrimsonScope.heroDescription.TextYAlignment = Enum.TextYAlignment.Top

CrimsonScope.heroPill =  CrimsonScope.StatusPill(CrimsonScope.hero,150,24)
CrimsonScope.heroPill.Frame.Position = UDim2.fromOffset(24,78)
CrimsonScope.heroPill.Set(false,"NOT CONNECTED")

CrimsonScope.heroBadge =  CrimsonScope.UI.New("Frame",CrimsonScope.hero,{
    AnchorPoint = Vector2.new(1,0.5),
    Position = UDim2.new(1,-24,0.5,0),
    Size = UDim2.fromOffset(60,60),
    BackgroundColor3 = CrimsonScope.T.Card,
    BorderSizePixel = 0,
})

CrimsonScope.UI.Corner(CrimsonScope.heroBadge,15)
CrimsonScope.UI.Stroke(CrimsonScope.heroBadge,CrimsonScope.T.Red,1,0.55)

CrimsonScope.heroIcon =  CrimsonScope.UI.Icon(CrimsonScope.heroBadge,"scanner",CrimsonScope.T.BrightRed,30)
CrimsonScope.heroIcon.Frame.AnchorPoint = Vector2.new(0.5,0.5)
CrimsonScope.heroIcon.Frame.Position = UDim2.fromScale(0.5,0.5)

CrimsonScope.overview =  CrimsonScope.Section(
    CrimsonScope.Dashboard,
    "OVERVIEW",
    "Live state of the interface."
)

CrimsonScope.overviewGrid =  CrimsonScope.TileGrid(CrimsonScope.overview,3,64,3)

CrimsonScope.ActiveValue =  CrimsonScope.StatTile(CrimsonScope.overviewGrid,"Categories enabled","0 / " .. tostring(#CrimsonScope.Categories),CrimsonScope.T.BrightRed)
CrimsonScope.SetActiveCount =  CrimsonScope.Counter(CrimsonScope.ActiveValue,function(n)
    return string.format("%d / %d",n,#CrimsonScope.Categories)
end)

CrimsonScope.MasterValue =  CrimsonScope.StatTile(CrimsonScope.overviewGrid,"Master ESP","ON",CrimsonScope.T.BrightRed)
CrimsonScope.DetectionValue =  CrimsonScope.StatTile(CrimsonScope.overviewGrid,"Detections this session","—",CrimsonScope.T.Dim)

CrimsonScope.reference =  CrimsonScope.Section(
    CrimsonScope.Dashboard,
    "REFERENCE DATABASE",
    "Built-in lists the scanner will match against."
)

CrimsonScope.referenceGrid =  CrimsonScope.TileGrid(CrimsonScope.reference,4,64,4)
CrimsonScope.ReferenceCounters =  {}

for _,entry in ipairs({
    {#CrimsonScope.Categories,"ESP categories"},
    {#CrimsonScope.Entities,"Known entities"},
    {#CrimsonScope.Events,"Known events"},
    {#CrimsonScope.Locations,"Known locations"},
}) do
    local value = CrimsonScope.StatTile(CrimsonScope.referenceGrid,entry[2],"0",CrimsonScope.T.BrightRed)

    CrimsonScope.ReferenceCounters[#CrimsonScope.ReferenceCounters+1] = {
        Set = CrimsonScope.Counter(value),
        Target = entry[1],
    }
end

CrimsonScope.recent, CrimsonScope.recentActions =  CrimsonScope.Section(
    CrimsonScope.Dashboard,
    "RECENT DETECTIONS",
    "Newest first. Filled in by the scanner once connected."
)

CrimsonScope.EmptyDetections =  CrimsonScope.Info(
    CrimsonScope.recent,
    "No scanner connection yet. Detections will appear here as soon as the ESP engine reports them."
)

CrimsonScope.DetectionRows =  {}
CrimsonScope.detectionOrder =  1000000
CrimsonScope.detectionTotal =  0

CrimsonScope.UpdateDetectionEmpty = function()
    CrimsonScope.EmptyDetections.Visible = #CrimsonScope.DetectionRows == 0
end

function CrimsonScope.Interface.AddDetection(name,categoryName,distance)
    local color = CrimsonScope.CategoryColor[categoryName] or CrimsonScope.T.Muted
    local reduced = CrimsonScope.State.Settings.ReducedMotion

    CrimsonScope.detectionOrder -= 1

    local group = CrimsonScope.UI.New("CanvasGroup",CrimsonScope.recent,{
        Size = UDim2.new(1,0,0,42),
        BackgroundTransparency = 1,
        GroupTransparency = reduced and 0 or 1,
        LayoutOrder = CrimsonScope.detectionOrder,
    })

    local body = CrimsonScope.UI.New("Frame",group,{
        Position = UDim2.fromOffset(reduced and 0 or 26,0),
        Size = UDim2.fromScale(1,1),
        BackgroundColor3 = CrimsonScope.T.Card,
        BorderSizePixel = 0,
    })

    CrimsonScope.UI.Corner(body,8)

    local bar = CrimsonScope.UI.New("Frame",body,{
        Position = UDim2.fromOffset(0,10),
        Size = UDim2.fromOffset(3,22),
        BackgroundColor3 = color,
        BorderSizePixel = 0,
    })

    CrimsonScope.UI.Corner(bar,3)

    local nameLabel = CrimsonScope.UI.Text(body,tostring(name),13,CrimsonScope.T.White,true)
    nameLabel.Position = UDim2.fromOffset(16,0)
    nameLabel.Size = UDim2.new(0.45,-16,1,0)

    local categoryLabel = CrimsonScope.UI.Text(body,tostring(categoryName or ""),11,CrimsonScope.T.Muted,false)
    categoryLabel.Position = UDim2.new(0.45,0,0,0)
    categoryLabel.Size = UDim2.new(0.25,0,1,0)

    local distanceLabel = CrimsonScope.UI.Text(
        body,
        distance and string.format("%d studs",math.floor(distance+0.5)) or "-",
        12,
        CrimsonScope.T.White,
        true
    )

    distanceLabel.AnchorPoint = Vector2.new(1,0)
    distanceLabel.Position = UDim2.new(1,-14,0,0)
    distanceLabel.Size = UDim2.new(0.28,0,1,0)
    distanceLabel.TextXAlignment = Enum.TextXAlignment.Right

    table.insert(CrimsonScope.DetectionRows,1,group)

    while #CrimsonScope.DetectionRows > 6 do
        local oldest = table.remove(CrimsonScope.DetectionRows)
        oldest:Destroy()
    end

    CrimsonScope.UpdateDetectionEmpty()

    CrimsonScope.detectionTotal += 1
    CrimsonScope.DetectionValue.Text = tostring(CrimsonScope.detectionTotal)
    CrimsonScope.DetectionValue.TextColor3 = CrimsonScope.T.BrightRed

    if not reduced then
        CrimsonScope.UI.MakeTween(group,0.28,Enum.EasingStyle.Quad,{
            GroupTransparency = 0,
        })

        CrimsonScope.UI.MakeTween(body,0.36,Enum.EasingStyle.Quart,{
            Position = UDim2.fromOffset(0,0),
        })
    end
end

function CrimsonScope.Interface.ClearDetections()
    for _,row in ipairs(CrimsonScope.DetectionRows) do
        row:Destroy()
    end

    table.clear(CrimsonScope.DetectionRows)
    CrimsonScope.UpdateDetectionEmpty()
end

CrimsonScope.ActionButton(CrimsonScope.recentActions,"Clear",64,24,false,function()
    CrimsonScope.Interface.ClearDetections()
end)

CrimsonScope.CountActive = function()
    local count = 0

    for _,value in pairs(CrimsonScope.State.Categories) do
        if value then
            count += 1
        end
    end

    return count
end

CrimsonScope.RefreshOverview = function(animate)
    local count = CrimsonScope.CountActive()

    CrimsonScope.SetActiveCount(count,animate)

    CrimsonScope.MasterValue.Text = CrimsonScope.State.Master and "ON" or "OFF"
    CrimsonScope.MasterValue.TextColor3 = CrimsonScope.State.Master and CrimsonScope.T.BrightRed or CrimsonScope.T.Dim

    CrimsonScope.FooterCount.Text = string.format(
        "%d of %d categories on",
        count,
        #CrimsonScope.Categories
    )
end

CrimsonScope.Pages.Dashboard.OnShow = function()
    for _,item in ipairs(CrimsonScope.ReferenceCounters) do
        item.Set(item.Target,true,0)
    end

    CrimsonScope.RefreshOverview(false)
end

CrimsonScope.RefreshOverview(false)

CrimsonScope.SetCoreStatus = function(connected,value)
    CrimsonScope.HeaderPill.Set(connected,connected and "SCANNER LIVE" or "UI PREVIEW")
    CrimsonScope.heroPill.Set(connected,value or (connected and "CONNECTED" or "NOT CONNECTED"))

    CrimsonScope.UI.MakeTween(CrimsonScope.FooterDot,0.2,Enum.EasingStyle.Quad,{
        BackgroundColor3 = connected and CrimsonScope.T.Green or CrimsonScope.T.Amber,
    })

    CrimsonScope.FooterText.Text = connected and "Scanner connected" or "Scanner not connected"

    CrimsonScope.heroDescription.Text = connected
        and "The ESP engine is attached and reporting through the interface hooks."
        or "Waiting for scanner integration. The interface is in preview mode, so nothing is being scanned."
end

CrimsonScope.Interface.SetConnectionStatus = CrimsonScope.SetCoreStatus

end
do

CrimsonScope.Scanner =  CrimsonScope.Pages.Scanner.Scroll

CrimsonScope.PageHeader(
    CrimsonScope.Scanner,
    "Scanner",
    "Choose what the ESP should highlight."
)

CrimsonScope.CategoryGroup = nil

CrimsonScope.masterSection =  CrimsonScope.Section(CrimsonScope.Scanner,"MASTER CONTROL")

CrimsonScope.Switch(
    CrimsonScope.masterSection,
    "Master ESP",
    "Turns the whole overlay on or off. Your category choices are kept.",
    CrimsonScope.State.Master,
    function(value)
        CrimsonScope.State.Master = value
        CrimsonScope.Hooks.Master(value)

        if CrimsonScope.CategoryGroup then
            CrimsonScope.UI.MakeTween(CrimsonScope.CategoryGroup,0.25,Enum.EasingStyle.Quad,{
                GroupTransparency = value and 0 or 0.55,
            })
        end

        CrimsonScope.RefreshOverview(false)
    end,
    CrimsonScope.T.Red
)

CrimsonScope.categorySection, CrimsonScope.categoryActions =  CrimsonScope.Section(
    CrimsonScope.Scanner,
    "ESP CATEGORIES",
    "Each category has its own switch and color. Crafting materials, Terminals, Old PCs, Furniture, Beartraps, Barricades, Pallets and Vents remain independently toggleable."
)

CrimsonScope.SetAllCategories = function(value)
    local names = {}
    for _, entry in ipairs(CrimsonScope.Categories) do
        names[#names + 1] = entry[1]
    end
    if CrimsonScope.Interface.SetCategoriesBatch then
        return CrimsonScope.Interface.SetCategoriesBatch(names, value == true)
    end
    for _, name in ipairs(names) do
        CrimsonScope.CategorySetters[name](value == true)
    end
end

CrimsonScope.ActionButton(CrimsonScope.categoryActions,"Enable all",84,24,false,function()
    CrimsonScope.SetAllCategories(true)
end)

CrimsonScope.ActionButton(CrimsonScope.categoryActions,"Clear all",74,24,false,function()
    CrimsonScope.SetAllCategories(false)
end)

CrimsonScope.QuickCategoryGroups =  {
    {Name = "Threats", Members = {"Creatures", "Players"}},
    {Name = "Combat Gear", Members = {"Weapons", "Ammo", "Armor", "Hazmat", "Shields", "Backpacks"}},
    {Name = "Supplies", Members = {"Food", "Drinks", "Adrenaline", "Medical", "MycoStim", "Crafting", "Resources", "Upgrades"}},
    {Name = "Interactive", Members = {"Terminals", "Old PCs", "QuestItems"}},
    {Name = "World Props", Members = {"Flames", "Furniture", "Beartraps", "Barricades", "Pallets", "Vents", "Unknown"}},
}

CrimsonScope.quickSection =  CrimsonScope.Section(
    CrimsonScope.Scanner,
    "QUICK CATEGORY GROUPS",
    "Tap a group to enable all its categories, or disable the whole group. Individual switches remain separate."
)

CrimsonScope.quickGrid =  CrimsonScope.UI.New("Frame", CrimsonScope.quickSection, {
    Size = UDim2.new(1, 0, 0, 112),
    BackgroundTransparency = 1,
    LayoutOrder = CrimsonScope.UI.Next(),
})
CrimsonScope.UI.New("UIGridLayout", CrimsonScope.quickGrid, {
    CellSize = UDim2.new(0.5, -5, 0, 32),
    CellPadding = UDim2.fromOffset(8, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
})

CrimsonScope.quickGrid.Size = UDim2.new(1, 0, 0, math.ceil(#CrimsonScope.QuickCategoryGroups / 2) * 40 - 8)

CrimsonScope.QuickGroupButtons =  {}

CrimsonScope.RefreshQuickCategoryGroups = function()
    for index, group in ipairs(CrimsonScope.QuickCategoryGroups) do
        local active = 0
        for _, categoryName in ipairs(group.Members) do
            if CrimsonScope.State.Categories[categoryName] then
                active += 1
            end
        end
        local button = CrimsonScope.QuickGroupButtons[index]
        if button then
            button.Text = string.format("%s  %d/%d", group.Name, active, #group.Members)
            button.BackgroundColor3 = active == #group.Members and CrimsonScope.T.DarkRed
                or active > 0 and CrimsonScope.T.Hover or CrimsonScope.T.Card
        end
    end
end

for index, group in ipairs(CrimsonScope.QuickCategoryGroups) do
    local _, face = CrimsonScope.ActionButton(CrimsonScope.quickGrid, group.Name, 150, 32, false, function()
        local allEnabled = true
        for _, categoryName in ipairs(group.Members) do
            if not CrimsonScope.State.Categories[categoryName] then
                allEnabled = false
                break
            end
        end
        if CrimsonScope.Interface.SetCategoriesBatch then
            CrimsonScope.Interface.SetCategoriesBatch(group.Members, not allEnabled)
        else
            for _, categoryName in ipairs(group.Members) do
                local setter = CrimsonScope.CategorySetters[categoryName]
                if setter then setter(not allEnabled) end
            end
        end
        CrimsonScope.RefreshQuickCategoryGroups()
    end)
    face.TextSize = 10
    CrimsonScope.QuickGroupButtons[index] = face
end
CrimsonScope.RefreshQuickCategoryGroups()

CrimsonScope.categoryRows =  math.ceil(#CrimsonScope.Categories/2)

CrimsonScope.CategoryGroup = CrimsonScope.UI.New("CanvasGroup",CrimsonScope.categorySection,{
    Size = UDim2.new(1,0,0,CrimsonScope.categoryRows*60+(CrimsonScope.categoryRows-1)*9),
    BackgroundTransparency = 1,
    GroupTransparency = CrimsonScope.State.Master and 0 or 0.55,
    LayoutOrder = CrimsonScope.UI.Next(),
})

CrimsonScope.categoryGrid =  CrimsonScope.UI.New("Frame",CrimsonScope.CategoryGroup,{
    Size = UDim2.fromScale(1,1),
    BackgroundTransparency = 1,
})

CrimsonScope.UI.New("UIGridLayout",CrimsonScope.categoryGrid,{
    CellSize = UDim2.new(0.5,-5,0,60),
    CellPadding = UDim2.fromOffset(9,9),
    SortOrder = Enum.SortOrder.LayoutOrder,
})

for _,entry in ipairs(CrimsonScope.Categories) do
    CrimsonScope.CategoryCard(CrimsonScope.categoryGrid,entry)
end
CrimsonScope.Info(CrimsonScope.CategoryGroup,"Use the color dot on a category card to cycle that category's ESP color. Your selected colors are saved in profiles.",30)

CrimsonScope.wantedSection, CrimsonScope.wantedActions =  CrimsonScope.Section(
    CrimsonScope.Scanner,
    "WANTED ITEM NOTIFIER",
    "Track up to 20 item names. Get a prominent alert plus a persistent screen-edge direction line for a world item until it is removed or streamed out."
)

CrimsonScope.wantedInfo =  CrimsonScope.Info(
    CrimsonScope.wantedSection,
    "Examples: MycoStim, Riot Shield, Large Backpack, Medkit. Turn on the item's ESP category for world scans; inventory/equipped checks work independently.",
    32
)

CrimsonScope.wantedInputRow =  CrimsonScope.UI.New("Frame", CrimsonScope.wantedSection, {
    Size = UDim2.new(1, 0, 0, 38),
    BackgroundTransparency = 1,
    LayoutOrder = CrimsonScope.UI.Next(),
})
CrimsonScope.wantedInput =  CrimsonScope.UI.New("TextBox", CrimsonScope.wantedInputRow, {
    Position = UDim2.fromOffset(0, 0),
    Size = UDim2.new(1, -92, 1, 0),
    BackgroundColor3 = CrimsonScope.T.Card,
    BorderSizePixel = 0,
    Text = "",
    PlaceholderText = "Enter an item name to watch...",
    PlaceholderColor3 = CrimsonScope.T.Dim,
    TextColor3 = CrimsonScope.T.White,
    Font = Enum.Font.GothamMedium,
    TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left,
    ClearTextOnFocus = false,
    MultiLine = false,
    TextTruncate = Enum.TextTruncate.AtEnd,
})
CrimsonScope.UI.Corner(CrimsonScope.wantedInput, 8)
CrimsonScope.UI.Stroke(CrimsonScope.wantedInput, CrimsonScope.T.Border, 1, 0.45)
CrimsonScope.UI.Pad(CrimsonScope.wantedInput, 0, 0, 12, 10)
CrimsonScope.wantedAddHolder =  CrimsonScope.ActionButton(CrimsonScope.wantedInputRow, "Add item", 84, 38, true, function() end)
CrimsonScope.wantedAddHolder.AnchorPoint = Vector2.new(1, 0)
CrimsonScope.wantedAddHolder.Position = UDim2.new(1, 0, 0, 0)
CrimsonScope.wantedAddButton =  CrimsonScope.wantedAddHolder:FindFirstChildWhichIsA("TextButton", true)

CrimsonScope.wantedStatus =  CrimsonScope.Info(CrimsonScope.wantedSection, "Your watchlist is empty.", 22)
CrimsonScope.wantedList =  CrimsonScope.UI.New("Frame", CrimsonScope.wantedSection, {
    Size = UDim2.new(1, 0, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
    LayoutOrder = CrimsonScope.UI.Next(),
})
CrimsonScope.UI.New("UIListLayout", CrimsonScope.wantedList, {
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder,
})

CrimsonScope.wantedRows =  {}
CrimsonScope.RefreshWantedList = function()
    for _, row in ipairs(CrimsonScope.wantedRows) do
        if row and row.Parent then
            row:Destroy()
        end
    end
    table.clear(CrimsonScope.wantedRows)

    local items = CrimsonScope.Interface.GetWantedItems()
    CrimsonScope.wantedStatus.Text = string.format("WATCHING %d / %d ITEMS", #items, CrimsonScope.MAX_WANTED_ITEMS)
    if #items == 0 then
        CrimsonScope.wantedStatus.Text = "Your watchlist is empty. Add an item name above."
    end

    for index, itemName in ipairs(items) do
        local row = CrimsonScope.UI.New("Frame", CrimsonScope.wantedList, {
            Size = UDim2.new(1, 0, 0, 32),
            BackgroundColor3 = CrimsonScope.T.Card,
            BorderSizePixel = 0,
            LayoutOrder = index,
        })
        CrimsonScope.UI.Corner(row, 7)
        CrimsonScope.UI.Stroke(row, CrimsonScope.T.Border, 1, 0.6)
        local label = CrimsonScope.UI.Text(row, itemName, 12, CrimsonScope.T.White, true)
        label.Position = UDim2.fromOffset(11, 0)
        label.Size = UDim2.new(1, -98, 1, 0)
        local removeHolder = CrimsonScope.ActionButton(row, "Remove", 72, 24, false, function()
            CrimsonScope.Interface.RemoveWantedItem(itemName)
        end)
        removeHolder.AnchorPoint = Vector2.new(1, 0.5)
        removeHolder.Position = UDim2.new(1, -5, 0.5, 0)
        CrimsonScope.wantedRows[#CrimsonScope.wantedRows + 1] = row
    end
end
CrimsonScope.WantedRefreshCallback = CrimsonScope.RefreshWantedList
CrimsonScope.RefreshWantedList()

CrimsonScope.AddWantedFromInput = function()
    local ok, message = CrimsonScope.Interface.AddWantedItem(CrimsonScope.wantedInput.Text)
    CrimsonScope.wantedStatus.Text = message
    if ok then
        CrimsonScope.wantedInput.Text = ""
    end
end
if CrimsonScope.wantedAddButton then
    CrimsonScope.wantedAddButton.Activated:Connect(CrimsonScope.AddWantedFromInput)
end
CrimsonScope.wantedInput.FocusLost:Connect(function(enterPressed)
    if enterPressed then
        CrimsonScope.AddWantedFromInput()
    end
end)
CrimsonScope.ActionButton(CrimsonScope.wantedActions, "Clear list", 78, 24, false, function()
    CrimsonScope.Interface.ClearWantedItems()
    CrimsonScope.wantedStatus.Text = "Watchlist cleared."
end)

CrimsonScope.colorSection =  CrimsonScope.Section(
    CrimsonScope.Scanner,
    "COLOR SYSTEM",
    "Every category keeps its own assigned ESP color."
)

CrimsonScope.colorRow =  CrimsonScope.UI.New("Frame",CrimsonScope.colorSection,{
    Size = UDim2.new(1,0,0,22),
    BackgroundTransparency = 1,
    LayoutOrder = CrimsonScope.UI.Next(),
})

CrimsonScope.UI.New("UIListLayout",CrimsonScope.colorRow,{
    FillDirection = Enum.FillDirection.Horizontal,
    VerticalAlignment = Enum.VerticalAlignment.Center,
    Padding = UDim.new(0,12),
    SortOrder = Enum.SortOrder.LayoutOrder,
})

for _,entry in ipairs(CrimsonScope.Categories) do
    local swatch = CrimsonScope.UI.New("Frame",CrimsonScope.colorRow,{
        Size = UDim2.fromOffset(22,22),
        BackgroundColor3 = entry[3],
        BorderSizePixel = 0,
        LayoutOrder = CrimsonScope.UI.Next(),
    })

    CrimsonScope.UI.Corner(swatch,7)
    CrimsonScope.UI.Stroke(swatch,CrimsonScope.T.Border,1,0.4)
end

end
do

CrimsonScope.EntitiesPage =  CrimsonScope.Pages.Entities.Scroll
CrimsonScope.EntityRows =  {}

CrimsonScope.PageHeader(
    CrimsonScope.EntitiesPage,
    "Entities",
    "Known entity reference. Select a row for its recognition status."
)

CrimsonScope.entitySection =  CrimsonScope.Section(CrimsonScope.EntitiesPage,"KNOWN ENTITIES")

CrimsonScope.EntityRow = function(parent,name)
    local collapsedHeight = 44
    local expandedHeight = 100
    local expanded = false

    local row = CrimsonScope.UI.New("Frame",parent,{
        Size = UDim2.new(1,0,0,collapsedHeight),
        BackgroundColor3 = CrimsonScope.T.Card,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        LayoutOrder = CrimsonScope.UI.Next(),
    })

    CrimsonScope.UI.Corner(row,8)
    CrimsonScope.UI.Stroke(row,CrimsonScope.T.Border,1,0.6)

    local badge = CrimsonScope.UI.New("Frame",row,{
        Position = UDim2.fromOffset(12,7),
        Size = UDim2.fromOffset(30,30),
        BackgroundColor3 = CrimsonScope.T.Hover,
        BorderSizePixel = 0,
    })

    CrimsonScope.UI.Corner(badge,8)

    local letter = CrimsonScope.UI.Text(badge,string.sub(name,1,1),14,CrimsonScope.T.BrightRed,true)
    letter.Size = UDim2.fromScale(1,1)
    letter.TextXAlignment = Enum.TextXAlignment.Center

    local label = CrimsonScope.UI.Text(row,name,13,CrimsonScope.T.White,true)
    label.Position = UDim2.fromOffset(54,0)
    label.Size = UDim2.new(1,-190,0,collapsedHeight)

    local chip = CrimsonScope.Chip(row,"STANDBY",CrimsonScope.T.Muted,82)
    chip.Frame.AnchorPoint = Vector2.new(1,0)
    chip.Frame.Position = UDim2.new(1,-44,0,11)

    local chevron = CrimsonScope.UI.Icon(row,"chevron",CrimsonScope.T.Muted,14)
    chevron.Frame.AnchorPoint = Vector2.new(0.5,0.5)
    chevron.Frame.Position = UDim2.new(1,-24,0,22)

    CrimsonScope.UI.New("Frame",row,{
        Position = UDim2.fromOffset(14,collapsedHeight),
        Size = UDim2.new(1,-28,0,1),
        BackgroundColor3 = CrimsonScope.T.Border,
        BackgroundTransparency = 0.4,
        BorderSizePixel = 0,
    })

    local function detail(y,caption,value)
        local key = CrimsonScope.UI.Text(row,caption,11,CrimsonScope.T.Muted,false)
        key.Position = UDim2.fromOffset(54,y)
        key.Size = UDim2.fromOffset(160,16)

        local val = CrimsonScope.UI.Text(row,value,11,CrimsonScope.T.White,false)
        val.Position = UDim2.fromOffset(220,y)
        val.Size = UDim2.new(1,-234,0,16)

        return val
    end

    local statusValue = detail(54,"Recognition status","Waiting for scanner")
    detail(76,"Recognition methods","Names, metadata, tags and rig validation")

    local hit = CrimsonScope.UI.New("TextButton",row,{
        Size = UDim2.new(1,0,0,collapsedHeight),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
    })

    hit.Activated:Connect(function()
        expanded = not expanded

        CrimsonScope.UI.MakeTween(row,0.3,Enum.EasingStyle.Quart,{
            Size = UDim2.new(1,0,0,expanded and expandedHeight or collapsedHeight),
        })

        CrimsonScope.UI.MakeTween(chevron.Frame,0.3,Enum.EasingStyle.Quart,{
            Rotation = expanded and 180 or 0,
        })

        chevron.SetColor(expanded and CrimsonScope.T.BrightRed or CrimsonScope.T.Muted,true)
    end)

    hit.MouseEnter:Connect(function()
        CrimsonScope.UI.MakeTween(row,0.12,Enum.EasingStyle.Quad,{
            BackgroundColor3 = CrimsonScope.T.Hover,
        })
    end)

    hit.MouseLeave:Connect(function()
        CrimsonScope.UI.MakeTween(row,0.12,Enum.EasingStyle.Quad,{
            BackgroundColor3 = CrimsonScope.T.Card,
        })
    end)

    CrimsonScope.EntityRows[name] = {
        Chip = chip,
        Status = statusValue,
    }
end

for _,name in ipairs(CrimsonScope.Entities) do
    CrimsonScope.EntityRow(CrimsonScope.entitySection,name)
end

CrimsonScope.Info(CrimsonScope.entitySection, "Entity reference: the newer Lore Archive roster is E-01 Infected, E-02 Husk, E-03 Watcher, E-04 Bacteria, E-05 Skinwalker, E-06 Worker, E-07 Mourner, E-08 Small Spider, E-09 Spider and E-10 Big Spider. Arachia, Broodmother and Swarmling remain legacy names from the older Miraheze snapshot. Ceiling Crawler, Impersonator, Jumper, Sick Ones, Smiling Figure and Webbing Creatures are separately searchable provisional reports, not confirmed E-number entities.", 88)

function CrimsonScope.Interface.SetEntityStatus(name,value,color)
    local row = CrimsonScope.EntityRows[name]

    if row then
        row.Chip.Set(string.upper(value),color)
        row.Status.Text = value
    end
end

CrimsonScope.entitySettings =  CrimsonScope.Section(
    CrimsonScope.EntitiesPage,
    "RECOGNITION SETTINGS",
    "How the scanner decides what counts as a creature."
)

CrimsonScope.Switch(
    CrimsonScope.entitySettings,
    "Humanoid validation",
    "Detect non-player Humanoid rigs, including unnamed NPCs.",
    CrimsonScope.State.Settings.HumanoidValidation,
    function(value)
        CrimsonScope.State.Settings.HumanoidValidation = value
        CrimsonScope.Hooks.Setting("HumanoidValidation",value)
    end,
    CrimsonScope.T.Red
)

CrimsonScope.Info(
    CrimsonScope.entitySettings,
    "Your own character is always excluded. Other players can be displayed only through the separate Players category; their HP is text-only with no health bar.",
    42
)

CrimsonScope.directionSection =  CrimsonScope.Section(
    CrimsonScope.EntitiesPage,
    "CREATURE DIRECTION AWARENESS",
    "Direction is measured from your character's facing direction, not the camera angle."
)
CrimsonScope.Info(CrimsonScope.directionSection,"Choose how creature labels identify their position relative to you. Behind Only is the default.",32)

CrimsonScope.directionChoiceRow =  CrimsonScope.UI.New("Frame",CrimsonScope.directionSection,{
    Size = UDim2.new(1,0,0,34),
    BackgroundTransparency = 1,
    LayoutOrder = CrimsonScope.UI.Next(),
})
CrimsonScope.UI.New("UIListLayout",CrimsonScope.directionChoiceRow,{
    FillDirection = Enum.FillDirection.Horizontal,
    HorizontalAlignment = Enum.HorizontalAlignment.Left,
    VerticalAlignment = Enum.VerticalAlignment.Center,
    Padding = UDim.new(0,7),
    SortOrder = Enum.SortOrder.LayoutOrder,
})

CrimsonScope.directionChoiceButtons =  {}
CrimsonScope.directionChoices =  {
    {"Off","Off",56},
    {"Behind","Behind Only",86},
    {"4-Way","4-Way",74},
    {"8-Way","8-Way",74},
}
CrimsonScope.RefreshDirectionChoices = function()
    for _,choice in ipairs(CrimsonScope.directionChoiceButtons) do
        local selected = CrimsonScope.State.Settings.CreatureDirectionMode == choice.Value
        choice.Face.BackgroundColor3 = selected and CrimsonScope.T.DarkRed or CrimsonScope.T.Card
        choice.Face.TextColor3 = selected and CrimsonScope.T.White or CrimsonScope.T.Muted
        choice.Stroke.Color = selected and CrimsonScope.T.BrightRed or CrimsonScope.T.Border
        choice.Stroke.Transparency = selected and 0.16 or 0.5
    end
end
for _,option in ipairs(CrimsonScope.directionChoices) do
    local optionValue = option[2]
    local face = CrimsonScope.UI.New("TextButton",CrimsonScope.directionChoiceRow,{
        Size = UDim2.fromOffset(option[3],30),
        BackgroundColor3 = CrimsonScope.T.Card,
        BorderSizePixel = 0,
        Text = option[1],
        TextColor3 = CrimsonScope.T.Muted,
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false,
        LayoutOrder = CrimsonScope.UI.Next(),
    })
    CrimsonScope.UI.Corner(face,7)
    local outline = CrimsonScope.UI.Stroke(face,CrimsonScope.T.Border,1,0.5)
    face.Activated:Connect(function()
        CrimsonScope.State.Settings.CreatureDirectionMode = optionValue
        CrimsonScope.Hooks.Setting("CreatureDirectionMode",optionValue)
        CrimsonScope.RefreshDirectionChoices()
    end)
    CrimsonScope.directionChoiceButtons[#CrimsonScope.directionChoiceButtons+1] = {
        Face = face,
        Stroke = outline,
        Value = option[2],
    }
end
CrimsonScope.RefreshDirectionChoices()
CrimsonScope.Interface.RefreshCreatureDirectionChoices = CrimsonScope.RefreshDirectionChoices

CrimsonScope.Switch(
    CrimsonScope.directionSection,
    "Behind-you alert",
    "Show a compact top-screen warning while one or more tracked creatures are behind you.",
    CrimsonScope.State.Settings.CreatureBehindAlert,
    function(value)
        CrimsonScope.State.Settings.CreatureBehindAlert = value
        CrimsonScope.Hooks.Setting("CreatureBehindAlert",value)
    end,
    CrimsonScope.T.BrightRed
)

CrimsonScope.detectorSection =  CrimsonScope.Section(
    CrimsonScope.EntitiesPage,
    "ENTITY DETECTOR",
    "Tracks nearby creatures independently of visible Creature ESP. Uses the scanner's existing tracked entries instead of running a second Workspace scan."
)
CrimsonScope.detectorStatusInfo =  CrimsonScope.Info(CrimsonScope.detectorSection, "Detector ready. Waiting for scanner entries.", 32)
CrimsonScope.Interface.SetEntityDetectorStatus = function(message)
    if CrimsonScope.detectorStatusInfo and CrimsonScope.detectorStatusInfo.Parent then
        CrimsonScope.detectorStatusInfo.Text = tostring(message or "Detector ready.")
    end
end
CrimsonScope.Switch(
    CrimsonScope.detectorSection,
    "Automatic entity detector",
    "Show an on-screen alert when a tracked creature enters the detector range.",
    CrimsonScope.State.Settings.EntityDetectorEnabled,
    function(value)
        CrimsonScope.State.Settings.EntityDetectorEnabled = value
        CrimsonScope.Hooks.Setting("EntityDetectorEnabled", value)
    end,
    Color3.fromRGB(90, 218, 195)
)
CrimsonScope.Slider(
    CrimsonScope.detectorSection,
    "Detection range",
    "Maximum distance from your character, in studs.",
    "EntityDetectorRange",
    200,
    5000,
    50,
    function(value) return string.format("%d studs", value) end
)
CrimsonScope.Switch(
    CrimsonScope.detectorSection,
    "Require confirmed aggression",
    "Only alert when an NPC exposes an aggression / target attribute for your character.",
    CrimsonScope.State.Settings.EntityDetectorRequireAggro,
    function(value)
        CrimsonScope.State.Settings.EntityDetectorRequireAggro = value
        CrimsonScope.Hooks.Setting("EntityDetectorRequireAggro", value)
    end,
    CrimsonScope.T.Amber
)
CrimsonScope.Switch(
    CrimsonScope.detectorSection,
    "Only alert when obscured",
    "Only report a creature when a ray from your character to it is blocked.",
    CrimsonScope.State.Settings.EntityDetectorOccludedOnly,
    function(value)
        CrimsonScope.State.Settings.EntityDetectorOccludedOnly = value
        CrimsonScope.Hooks.Setting("EntityDetectorOccludedOnly", value)
    end,
    CrimsonScope.T.Blue
)
CrimsonScope.ActionButton(CrimsonScope.detectorSection, "Scan nearby creatures now", 190, 30, true, function()
    if CrimsonScope.Interface.PulseEntityDetector then
        local result = CrimsonScope.Interface.PulseEntityDetector(true)
        if type(result) == "table" and result.Name then
            CrimsonScope.Interface.SetEntityDetectorStatus(string.format("Found %s at %.0f studs.", result.Name, result.Distance or 0))
        elseif type(result) == "string" then
            CrimsonScope.Interface.SetEntityDetectorStatus(result)
        else
            CrimsonScope.Interface.SetEntityDetectorStatus("No matching tracked creatures in range.")
        end
    else
        CrimsonScope.Interface.SetEntityDetectorStatus("Scanner is still initializing.")
    end
end)

do
CrimsonScope.Info(
    CrimsonScope.detectorSection,
    "Drag the top strip to move the tracker. Position, style, dimensions and appearance are part of your saved Crimson preset.",
    34
)

CrimsonScope.detectorStyleRow =  CrimsonScope.UI.New("Frame", CrimsonScope.detectorSection, {
    Name = "DetectorStylePresets",
    Size = UDim2.new(1, 0, 0, 38),
    BackgroundTransparency = 1,
    LayoutOrder = CrimsonScope.UI.Next(),
})
CrimsonScope.UI.New("UIGridLayout", CrimsonScope.detectorStyleRow, {
    CellSize = UDim2.new(0.25, -6, 0, 30),
    CellPadding = UDim2.fromOffset(8, 0),
    FillDirectionMaxCells = 4,
    SortOrder = Enum.SortOrder.LayoutOrder,
})

CrimsonScope.detectorStyleButtons =  {}
CrimsonScope.detectorStyleNames =  {"Crimson", "Minimal", "Compact", "Alert"}
CrimsonScope.Interface.RefreshEntityDetectorStyleButtons = function()
    for styleName, record in pairs(CrimsonScope.detectorStyleButtons) do
        local selected = CrimsonScope.State.Settings.EntityDetectorStyle == styleName
        record.Face.BackgroundColor3 = selected and CrimsonScope.T.DarkRed or CrimsonScope.T.Card
        record.Face.TextColor3 = selected and CrimsonScope.T.BrightRed or CrimsonScope.T.Muted
        record.Stroke.Color = selected and CrimsonScope.T.BrightRed or CrimsonScope.T.Border
        record.Stroke.Transparency = selected and 0.12 or 0.55
    end
end

for _, styleName in ipairs(CrimsonScope.detectorStyleNames) do
    local face = CrimsonScope.UI.New("TextButton", CrimsonScope.detectorStyleRow, {
        Size = UDim2.new(0.25, -6, 0, 30),
        BackgroundColor3 = CrimsonScope.T.Card,
        BorderSizePixel = 0,
        Text = styleName,
        TextColor3 = CrimsonScope.T.Muted,
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false,
        LayoutOrder = CrimsonScope.UI.Next(),
    })
    CrimsonScope.UI.Corner(face, 7)
    local stroke = CrimsonScope.UI.Stroke(face, CrimsonScope.T.Border, 1, 0.55)
    face.Activated:Connect(function()
        local style = CrimsonScope.EntityDetectorStylePresets[styleName]
        CrimsonScope.State.Settings.EntityDetectorStyle = styleName
        CrimsonScope.State.Settings.EntityDetectorWidth = style.Width
        CrimsonScope.State.Settings.EntityDetectorHeight = style.Height
        CrimsonScope.State.Settings.EntityDetectorCornerRadius = style.Corner
        CrimsonScope.Interface.SetEntityDetectorStyle(styleName)
        CrimsonScope.Hooks.Setting("EntityDetectorStyle", styleName)
        CrimsonScope.Hooks.Setting("EntityDetectorWidth", style.Width)
        CrimsonScope.Hooks.Setting("EntityDetectorHeight", style.Height)
        CrimsonScope.Hooks.Setting("EntityDetectorCornerRadius", style.Corner)
    end)
    CrimsonScope.detectorStyleButtons[styleName] = {Face = face, Stroke = stroke}
end
CrimsonScope.Interface.RefreshEntityDetectorStyleButtons()

CrimsonScope.ActionButton(CrimsonScope.detectorSection, "Center detector panel", 166, 28, false, function()
    CrimsonScope.Interface.SetEntityDetectorPosition({0.5, 0, 0, 54}, true)
end)

CrimsonScope.Slider(
    CrimsonScope.detectorSection, "Tracker width", "Set the HUD width independently of the selected visual style.",
    "EntityDetectorWidth", 220, 480, 10, function(value) return tostring(value) .. " px" end
)
CrimsonScope.Slider(
    CrimsonScope.detectorSection, "Tracker height", "Set the HUD height; use a compact value to keep it out of the way.",
    "EntityDetectorHeight", 44, 110, 2, function(value) return tostring(value) .. " px" end
)
CrimsonScope.Slider(
    CrimsonScope.detectorSection, "Tracker opacity", "Adjust how solid the tracker background appears.",
    "EntityDetectorOpacity", 20, 100, 5, function(value) return tostring(value) .. "%" end
)
CrimsonScope.Slider(
    CrimsonScope.detectorSection, "Tracker corner radius", "Change the roundness of the tracker panel.",
    "EntityDetectorCornerRadius", 0, 22, 1, function(value) return tostring(value) .. " px" end
)

CrimsonScope.detectorAccentRow = CrimsonScope.UI.New("Frame", CrimsonScope.detectorSection, {
    Name = "DetectorAccentEditor", Size = UDim2.new(1, 0, 0, 38),
    BackgroundTransparency = 1, LayoutOrder = CrimsonScope.UI.Next(),
})
CrimsonScope.detectorAccentInput = CrimsonScope.UI.New("TextBox", CrimsonScope.detectorAccentRow, {
    Size = UDim2.new(1, -118, 1, 0), BackgroundColor3 = CrimsonScope.T.Card,
    BorderSizePixel = 0, Text = CrimsonScope.State.Settings.EntityDetectorAccentHex,
    PlaceholderText = "Tracker accent hex (RRGGBB)", PlaceholderColor3 = CrimsonScope.T.Dim,
    TextColor3 = CrimsonScope.T.White, Font = Enum.Font.Code, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false,
    LayoutOrder = CrimsonScope.UI.Next(),
})
CrimsonScope.UI.Corner(CrimsonScope.detectorAccentInput, 7)
CrimsonScope.UI.Pad(CrimsonScope.detectorAccentInput, 0, 0, 9, 9)
CrimsonScope.UI.Stroke(CrimsonScope.detectorAccentInput, CrimsonScope.T.Border, 1, 0.5)
local detectorAccentApplyHolder, detectorAccentApplyFace = CrimsonScope.ActionButton(
    CrimsonScope.detectorAccentRow, "Apply", 104, 30, false, function()
        local hex = CrimsonScope.detectorAccentInput.Text:gsub("#", ""):gsub("%s", "")
        if hex ~= "" and not CrimsonScope.ParseHexColor(hex) then
            CrimsonScope.namedPresetStatus.Text = "Tracker accent needs six hex characters, such as 4CE6D3."
            return
        end
        CrimsonScope.State.Settings.EntityDetectorAccentHex = string.upper(hex)
        CrimsonScope.Interface.SetEntityDetectorStyle(CrimsonScope.State.Settings.EntityDetectorStyle)
        CrimsonScope.Hooks.Setting("EntityDetectorAccentHex", CrimsonScope.State.Settings.EntityDetectorAccentHex)
        CrimsonScope.detectorAccentInput.Text = string.upper(hex)
    end
)
detectorAccentApplyHolder.AnchorPoint = Vector2.new(1, 0.5)
detectorAccentApplyHolder.Position = UDim2.new(1, 0, 0.5, 0)
end

CrimsonScope.aimSection =  CrimsonScope.Section(
    CrimsonScope.EntitiesPage,
    "CREATURE AIM ASSIST",
    "Camera assistance for recognized creatures only. The game camera remains in control unless you separately enable Force Third Person. It never targets player characters."
)
CrimsonScope.aimStatusInfo =  CrimsonScope.Info(CrimsonScope.aimSection, "Aim assist is OFF. Camera control remains normal.", 32)
CrimsonScope.Interface.SetAimAssistStatus = function(message)
    if CrimsonScope.aimStatusInfo and CrimsonScope.aimStatusInfo.Parent then
        CrimsonScope.aimStatusInfo.Text = tostring(message or "Aim assist standby.")
    end
end
CrimsonScope.Switch(
    CrimsonScope.aimSection,
    "Enable monster aim assist",
    "Smoothly tracks recognized hostile creatures using the current game camera. It does not force third person, alter zoom, or capture the mouse. Merchants, traders, vendors, friendly NPCs and player characters are excluded.",
    CrimsonScope.State.Settings.AimAssistEnabled,
    function(value)
        CrimsonScope.State.Settings.AimAssistEnabled = value
        CrimsonScope.Hooks.Setting("AimAssistEnabled", value)
        if not value then
            CrimsonScope.Interface.SetAimAssistStatus("Aim assist OFF. Camera control returned to normal.")
        end
    end,
    CrimsonScope.T.BrightRed
)
CrimsonScope.Switch(
    CrimsonScope.aimSection,
    "Show aim FOV circle",
    "Show or hide the FOV guide independently. This circle alone never enables aim assist or changes your camera mode.",
    CrimsonScope.State.Settings.AimAssistShowFOV,
    function(value)
        CrimsonScope.State.Settings.AimAssistShowFOV = value
        CrimsonScope.Hooks.Setting("AimAssistShowFOV", value)
    end,
    CrimsonScope.T.Red
)
CrimsonScope.Slider(
    CrimsonScope.aimSection,
    "FOV radius",
    "Screen-space radius around the center of the screen.",
    "AimAssistFOV",
    30,
    500,
    10,
    function(value) return string.format("%d px", value) end
)
CrimsonScope.Slider(
    CrimsonScope.aimSection,
    "Maximum aim range",
    "Maximum world distance from the camera to a creature Head.",
    "AimAssistRange",
    100,
    5000,
    50,
    function(value) return string.format("%d studs", value) end
)
CrimsonScope.Slider(
    CrimsonScope.aimSection,
    "Camera smoothing",
    "Lower values move more gently; higher values turn toward the target faster.",
    "AimAssistSmoothing",
    5,
    40,
    1,
    function(value) return string.format("%d%%", value) end
)
CrimsonScope.Switch(
    CrimsonScope.aimSection,
    "Require line of sight",
    "Do not aim through walls or other obstructions.",
    CrimsonScope.State.Settings.AimAssistRequireLOS,
    function(value)
        CrimsonScope.State.Settings.AimAssistRequireLOS = value
        CrimsonScope.Hooks.Setting("AimAssistRequireLOS", value)
    end,
    CrimsonScope.T.Blue
)
CrimsonScope.Switch(
    CrimsonScope.aimSection,
    "Prefer head targeting",
    "Prefer the head when present; automatically falls back to torso or root parts on headless creature rigs.",
    CrimsonScope.State.Settings.AimAssistHeadOnly,
    function(value)
        CrimsonScope.State.Settings.AimAssistHeadOnly = value
        CrimsonScope.Hooks.Setting("AimAssistHeadOnly", value)
    end,
    CrimsonScope.T.Amber
)

CrimsonScope.playerESPSection =  CrimsonScope.Section(
    CrimsonScope.EntitiesPage,
    "PLAYER ESP OPTIONS",
    "Players is a separate category on the Scanner page. Your character is never included."
)
CrimsonScope.Switch(
    CrimsonScope.playerESPSection,
    "Show player HP text",
    "Display current / maximum HP beside the player's name. Never creates a health bar.",
    CrimsonScope.State.Settings.PlayerHealthText,
    function(value)
        CrimsonScope.State.Settings.PlayerHealthText = value
        CrimsonScope.Hooks.Setting("PlayerHealthText",value)
    end,
    Color3.fromRGB(255,105,180)
)
CrimsonScope.Info(CrimsonScope.playerESPSection,"Player labels use DisplayName and @Username, plus HP text when the option above is enabled. The Players toggle is independent from creature detection.",36)

CrimsonScope.threatVisualSection =  CrimsonScope.Section(
    CrimsonScope.EntitiesPage,
    "VISUAL THREAT TOOLS",
    "These tools reuse the scanner's indexed creature and item lists; they do not start a second Workspace scan."
)
CrimsonScope.Switch(
    CrimsonScope.threatVisualSection,
    "Threat radar",
    "Show nearby recognized creatures on a minimap, even when Creature ESP outlines are off.",
    CrimsonScope.State.Settings.ThreatRadarEnabled,
    function(value)
        CrimsonScope.State.Settings.ThreatRadarEnabled = value
        CrimsonScope.Hooks.Setting("ThreatRadarEnabled",value)
    end,
    Color3.fromRGB(76,205,190)
)
CrimsonScope.Slider(
    CrimsonScope.threatVisualSection,
    "Radar range",
    "Maximum distance displayed on the threat radar.",
    "ThreatRadarRange",
    100,
    1500,
    25,
    function(value) return string.format("%d studs",value) end
)
CrimsonScope.Switch(
    CrimsonScope.threatVisualSection,
    "Off-screen creature indicators",
    "Show direction arrows at the screen edge for recognized monsters outside the camera view.",
    CrimsonScope.State.Settings.OffscreenCreatureIndicators,
    function(value)
        CrimsonScope.State.Settings.OffscreenCreatureIndicators = value
        CrimsonScope.Hooks.Setting("OffscreenCreatureIndicators",value)
    end,
    CrimsonScope.T.Amber
)
CrimsonScope.Switch(
    CrimsonScope.threatVisualSection,
    "3D bounding boxes",
    "Draw a 3D box around tracked world objects. Creature and player targets are capped separately by the shared budget.",
    CrimsonScope.State.Settings.Show3DBoxes,
    function(value)
        CrimsonScope.State.Settings.Show3DBoxes = value
        CrimsonScope.Hooks.Setting("Show3DBoxes",value)
    end,
    CrimsonScope.T.Blue
)
CrimsonScope.Slider(
    CrimsonScope.threatVisualSection,
    "Maximum 3D boxes",
    "Limit simultaneous adornments to control rendering cost.",
    "Max3DBoxes",
    10,
    120,
    5,
    function(value) return string.format("%d boxes",value) end
)
CrimsonScope.Info(CrimsonScope.threatVisualSection,"The radar and edge indicators only use recognized / explicitly tagged monster targets. Player characters and merchants are excluded.",38)

end
do

CrimsonScope.EventsPage =  CrimsonScope.Pages.Events.Scroll

CrimsonScope.PageHeader(CrimsonScope.EventsPage,"Events","Unfound event reference.")

CrimsonScope.eventSection =  CrimsonScope.Section(CrimsonScope.EventsPage,"EVENT DATABASE")
CrimsonScope.eventGrid =  CrimsonScope.TileGrid(CrimsonScope.eventSection,2,52,#CrimsonScope.Events)

for _,name in ipairs(CrimsonScope.Events) do
    local card = CrimsonScope.UI.New("Frame",CrimsonScope.eventGrid,{
        BackgroundColor3 = CrimsonScope.T.Card,
        BorderSizePixel = 0,
        LayoutOrder = CrimsonScope.UI.Next(),
    })

    CrimsonScope.UI.Corner(card,8)
    CrimsonScope.UI.Stroke(card,CrimsonScope.T.Border,1,0.6)

    local badge = CrimsonScope.UI.New("Frame",card,{
        Position = UDim2.fromOffset(12,10),
        Size = UDim2.fromOffset(32,32),
        BackgroundColor3 = CrimsonScope.T.Red,
        BackgroundTransparency = 0.86,
        BorderSizePixel = 0,
    })

    CrimsonScope.UI.Corner(badge,8)
    CrimsonScope.UI.Stroke(badge,CrimsonScope.T.Red,1,0.6)

    local icon = CrimsonScope.UI.Icon(badge,"events",CrimsonScope.T.BrightRed,16)
    icon.Frame.AnchorPoint = Vector2.new(0.5,0.5)
    icon.Frame.Position = UDim2.fromScale(0.5,0.5)

    local label = CrimsonScope.UI.Text(card,name,13,CrimsonScope.T.White,true)
    label.Position = UDim2.fromOffset(56,0)
    label.Size = UDim2.new(1,-66,1,0)
end

end
do

CrimsonScope.ClassesPage =  CrimsonScope.Pages.Classes.Scroll
CrimsonScope.PageHeader(CrimsonScope.ClassesPage,"Classes","Class tiers, perks, and progression reference.")

CrimsonScope.classesIntro =  CrimsonScope.Section(CrimsonScope.ClassesPage,"REFERENCE STATUS","Based on the uploaded UNFOUND class tracker v8.")
CrimsonScope.Info(CrimsonScope.classesIntro,"The reference lists 28 of 29 classes as documented. The Dreamer is listed, but its perk remains undiscovered. Prices marked estimated in the source remain estimates.",42)

CrimsonScope.commonSection =  CrimsonScope.Section(CrimsonScope.ClassesPage,"COMMON  /  49.9% TOTAL POOL")
CrimsonScope.Info(CrimsonScope.commonSection,[=[Quiet Walker — Silent Steps: footsteps are 10% quieter.
Athlete — Second Wind: stamina regenerates 10% faster.
Roll buyout: 90 CR each. Direct Shop: 300 CR (R$25).]=])

CrimsonScope.uncommonSection =  CrimsonScope.Section(CrimsonScope.ClassesPage,"UNCOMMON  /  28.0% TOTAL POOL")
CrimsonScope.Info(CrimsonScope.uncommonSection,[=[Technician — Quick Fix: terminal scans are 20% faster; repairs sometimes keep the circuit board.
Medic — Emergency Care: healing items work 15% better; one fewer slap to revive a teammate.
Twitch — Shake It Off: each jump fills the worm shake meter 50% more.
Barterer — Haggle: Merchant charges 10% less.
Nomad — Pack Up: Free Roam base beacon can be moved again after half the wait.]=])

CrimsonScope.rareSection =  CrimsonScope.Section(CrimsonScope.ClassesPage,"RARE  /  16.0% TOTAL POOL")
CrimsonScope.Info(CrimsonScope.rareSection,[=[Gunsmith — Steady Hands: reloads 15% faster; recoil climbs 15% less.
Lightbearer — High Beam: flashlight batteries last 30% longer; holding the beam on an Infected for 1 s staggers it.
Antibody — Thick Blood: worm infestation fills 30% slower.
Exterminator — Scorched: fire/explosives deal 20% more damage to worm swarms; burning worms burn 2 s longer.
Fortifier — Reinforced: Free Roam base beacon has 40% more HP.
Researcher — Entity Analyst: seeing an entity fills its Survival Index entry for the squad.
Hacker — Backdoor: old PCs are more often still logged in; one password hint per run.
Phantom — Ghost Steps: footsteps 18% quieter; quieter crouch-walking; stamina regenerates 5% faster.
Pack Mule — Heavy Duty: one extra backpack slot.]=])

CrimsonScope.epicSection =  CrimsonScope.Section(CrimsonScope.ClassesPage,"EPIC  /  5.0% TOTAL POOL")
CrimsonScope.Info(CrimsonScope.epicSection,[=[Decoy — Misdirection: thrown items are 50% louder; own noise builds 15% slower.
Nightwatch — Predator Sense: heartbeat plays while an entity is within 40 studs.
Engineer — Improviser: batteries, circuit boards, and glowsticks get one extra use.
Spotter — Marked: monsters aimed at with sights are outlined for the squad for 8 s.
Pathfinder — Long Haul: sprinting drains 20% less stamina; stamina regenerates 15% faster.]=])

CrimsonScope.legendarySection =  CrimsonScope.Section(CrimsonScope.ClassesPage,"LEGENDARY  /  1.0% TOTAL POOL")
CrimsonScope.Info(CrimsonScope.legendarySection,[=[Veteran — Been Here Before / Composure: sprinting drains 20% less stamina; fear effects wear off 25% faster.
Lifeline — Nobody Left Behind: revive teammates from twice as far; they return at 50% health.
Shadow — Dead Silence / Fade Away: footsteps 40% quieter; stamina regenerates 20% faster and drains 10% slower.
Berserker — Blood Rage: below 30% health, melee damage +30%; low health or a hurt leg never slow you.
The Unseen — Now You Don't See Me: after a slide, +50% speed for 3 s and invisible to monsters for 5 s (75 s cooldown).
Host — Symbiosis: death never bursts into worms; hidden swarms never ambush; MycoStim keeps worms off twice as long.]=])

CrimsonScope.mythicalSection =  CrimsonScope.Section(CrimsonScope.ClassesPage,"MYTHICAL  /  0.1% TOTAL POOL")
CrimsonScope.Info(CrimsonScope.mythicalSection,[=[The Last Survivor — Not Today / Super Strength: once per 30 min, a hit that would drop you to 5 HP leaves you at 5 with temporary invisibility, speed, stamina, and injured-sprint benefits; melee +25%, ranged +15% damage.
The Dreamer — perk/effect TBD in the uploaded tracker.]=])

end
do

CrimsonScope.RoadmapPage =  CrimsonScope.Pages.Roadmap.Scroll
CrimsonScope.PageHeader(CrimsonScope.RoadmapPage,"Project Roadmap","Smarter Scanner foundation first, then the five original phases.")

CrimsonScope.roadmapIntro =  CrimsonScope.Section(CrimsonScope.RoadmapPage,"PROJECT ORDER","Preserve working systems and complete phases in sequence.")
CrimsonScope.Info(CrimsonScope.roadmapIntro,"PRELIMINARY FOUNDATION → PHASE 1 → PHASE 2 → PHASE 3 → PHASE 4 → PHASE 5. Completion is not assumed: each item must be verified in the intended Roblox experience before being marked done.",44)

CrimsonScope.foundationSection =  CrimsonScope.Section(CrimsonScope.RoadmapPage,"PRELIMINARY  /  SMARTER SCANNER FOUNDATION")
CrimsonScope.Info(CrimsonScope.foundationSection,[=[IN PROGRESS
• Cabinets is retired and no longer a standalone target category; storage furniture is detected under Furniture. Terminals and Old PCs stay separate.
• Beartraps, Barricades, Pallets and Vents are independent ESP categories with their own aliases, tags, metadata, colors and toggles.
• Furniture recognizes Wardrobe, Closet, Locker, Dresser, Drawers, Bookshelf, Shelves, Storage Rack, Armoire, Coat Rack, Trunk, and related types. Cabinet is not a target alias.
• Add Shields recognition, including Riot, Police, SWAT, Ballistic, Tactical, Combat, Tower, Portable, and generic Shield variants.
• Add an independent Hazmat category for Hazmat, Chemical, Biohazard, Radiation, NBC / CBRN, Gas Protection and Decontamination suits.
• Accept explicit tags, typed metadata and boolean markers such as ESP_HazmatSuit, HazmatType, SuitType and IsHazmatSuit.
• Add opt-in Unknown Objects review based on tags, attributes, or unrecognized Tools.
• Furniture, Beartraps, Barricades, Pallets and Vents have separate category state and visuals. Quick Groups can enable them together without merging their individual controls.
• Keep uncertain matches reviewable rather than silently misclassifying them.]=])

CrimsonScope.phase1Section =  CrimsonScope.Section(CrimsonScope.RoadmapPage,"PHASE 1  /  STABILITY")
CrimsonScope.Info(CrimsonScope.phase1Section,[=[CODE PATCHED / RUNTIME TEST REQUIRED
• Fixed expansion-cap ordering: a model is not marked expanded until its child-expansion job is safely queued.
• Drain and compact the expansion queue when empty so head/tail indices do not grow indefinitely.
• Limit consecutive priority-lane work to eight items while regular/expansion work is waiting, preventing background-scan starvation during continuous streaming.
• Expose main, priority and expansion queue depths separately; record expansion high-watermark and scan-burst time.
• Reproduce and measure streaming-burst lag; verify queue caps and paced overflow recovery.
• Verify watcher cleanup, target removal/re-addition, duplicate tracking, labels and Highlights.
• Test preset save, read, auto-load, invalid-file handling and session fallback.
• Do not claim recovery of instances Roblox has not replicated to the client.]=])

CrimsonScope.phase2Section =  CrimsonScope.Section(CrimsonScope.RoadmapPage,"PHASE 2  /  SCANNER INTELLIGENCE")
CrimsonScope.Info(CrimsonScope.phase2Section,[=[CODE PATCHED / RUNTIME TEST REQUIRED
• Item aliases now use specificity-aware matching, preferring exact and longer phrases over generic aliases.
• Each tracked target stores classification confidence, method, matched name and readable evidence.
• Optional confidence percentages can be shown in world labels.
• Scanner page now has a live classification-intelligence panel and a bounded Unknown review list.
• Added session-scoped exact-name classification memory with approval / forget APIs; broad substring learning is deliberately avoided.
• DebugClassify / DebugEntity expose confidence, method and evidence for targeted inspection.
• Duplicate target re-registration is counted as a merge instead of creating another tracked entry.
• Runtime verification and real map-specific alias review remain required.]=])

CrimsonScope.phase3Section =  CrimsonScope.Section(CrimsonScope.RoadmapPage,"PHASE 3  /  VISUAL UPGRADES + CROWDED ESP")
CrimsonScope.Info(CrimsonScope.phase3Section,[=[CODE PATCHED / RUNTIME TEST REQUIRED
• Creature direction modes: Off, Behind Only, 4-Way and 8-Way, plus a behind-you alert independent from the main window.
• Separate Players ESP with DisplayName / @Username and current/max HP text; player health bars are never created and the local character is hard-excluded.
• Budgeted 3D boxes, optional threat radar and off-screen creature indicators are implemented.
• Compact / Balanced / Full label scopes, screen-space overlap rejection, wanted-item label priority and category-priority highlight allocation reduce visual pile-ups.
• Labels and outlines can be paired; hidden, off-screen or crowded labels no longer leave extra outlines when pairing is enabled.
• Remaining: nearby-object grouping, more advanced distance-based detail and longer real-map crowding tests.]=])

CrimsonScope.phase4Section =  CrimsonScope.Section(CrimsonScope.RoadmapPage,"PHASE 4  /  PERFORMANCE LABORATORY")
CrimsonScope.Info(CrimsonScope.phase4Section,[=[CODE PATCHED / RUNTIME TUNING REQUIRED
• Live scan rate, queue depths / overflow, active labels / highlights / boxes, update cost, aim / detector / threat work, adaptive scale and worker errors are exposed.
• Light / Medium / High / Extreme apply distinct range, scan batch, scan budget, yield delay, visual batch, label and highlight caps.
• Adaptive workload scaling adjusts scan, aim, detector and threat work when visual costs rise; stream burst coalescing and per-worker error isolation are active.
• Remaining: longer device-specific soak tests, per-category budget controls and tuning against crowded live maps. Extreme can reduce FPS on slower clients.]=])

CrimsonScope.phase5Section =  CrimsonScope.Section(CrimsonScope.RoadmapPage,"PHASE 5  /  CUSTOMIZATION")
CrimsonScope.Info(CrimsonScope.phase5Section,[=[CODE PATCHED / PERSISTENCE TEST REQUIRED
• Named profiles support up to 16 entries with save, explicit overwrite, load, delete, JSON import / export and auto-load.
• Persistence uses the optional game-server RemoteFunction / DataStore service or executor file APIs; without either, changes are session-only and the status reports that limitation.
• Profile loading synchronizes scanner settings, performance sliders, label scope and outline pairing.
• Remaining: theme editing, per-category color customization and migration tests across older preset formats.]=])

CrimsonScope.Info(CrimsonScope.Section(CrimsonScope.RoadmapPage,"WORKING RULES","How the project is maintained."),"Keep the Crimson GUI. Preserve existing working scanner features. Make incremental changes to the latest integrated source. Do not declare a fix complete until it has been tested in Roblox runtime.",48)

end
do

CrimsonScope.LocationsPage =  CrimsonScope.Pages.Locations.Scroll

CrimsonScope.PageHeader(
    CrimsonScope.LocationsPage,
    "Locations",
    "Independent blue location ESP with optional through-wall markers."
)

CrimsonScope.locationControlSection, CrimsonScope.locationControlActions =  CrimsonScope.Section(
    CrimsonScope.LocationsPage,
    "LOCATION ESP CONTROLS",
    "These controls affect locations only, not item or creature ESP."
)

CrimsonScope.ActionButton(CrimsonScope.locationControlActions,"Rescan locations",112,24,true,function()
    if type(CrimsonScope.Interface.Rescan) == "function" then
        CrimsonScope.Interface.Rescan()
    end
end)

CrimsonScope.Switch(
    CrimsonScope.locationControlSection,
    "Location names",
    "Display the recognized area name above its location anchor.",
    CrimsonScope.State.Settings.LocationText,
    function(value)
        CrimsonScope.State.Settings.LocationText = value
        CrimsonScope.Hooks.Setting("LocationText", value)
    end,
    CrimsonScope.T.Blue
)

CrimsonScope.Switch(
    CrimsonScope.locationControlSection,
    "Location outlines",
    "Draw a blue outline around tagged or recognized Model, Folder and BasePart anchors.",
    CrimsonScope.State.Settings.LocationMarkers,
    function(value)
        CrimsonScope.State.Settings.LocationMarkers = value
        CrimsonScope.Hooks.Setting("LocationMarkers", value)
    end,
    CrimsonScope.T.Blue
)

CrimsonScope.Switch(
    CrimsonScope.locationControlSection,
    "Through-wall X-ray",
    "Keep location outlines and labels visible through walls.",
    CrimsonScope.State.Settings.LocationXray,
    function(value)
        CrimsonScope.State.Settings.LocationXray = value
        CrimsonScope.Hooks.Setting("LocationXray", value)
    end,
    CrimsonScope.T.Blue
)

CrimsonScope.Switch(
    CrimsonScope.locationControlSection,
    "Location distance",
    "Show how many studs away each recognized location is.",
    CrimsonScope.State.Settings.LocationDistance,
    function(value)
        CrimsonScope.State.Settings.LocationDistance = value
        CrimsonScope.Hooks.Setting("LocationDistance", value)
    end,
    CrimsonScope.T.Blue
)

CrimsonScope.Slider(
    CrimsonScope.locationControlSection,
    "Location draw distance",
    "Separate range from item and creature ESP; up to 10,000 studs.",
    "LocationMaxDistance",
    250,
    10000,
    250,
    function(v)
        return string.format("%d studs", v)
    end
)

CrimsonScope.Slider(
    CrimsonScope.locationControlSection,
    "Location label size",
    "Make area names larger than ordinary item labels.",
    "LocationLabelSize",
    12,
    22,
    1,
    function(v)
        return string.format("%d px", v)
    end
)

CrimsonScope.Info(
    CrimsonScope.locationControlSection,
    "Location anchors are recognized by known area names, ESP_Location / DevESP_Location tags, IsLocation=true, or a known LocationName / AreaName / ZoneName / RegionName attribute. Roblox streaming can still remove objects that are not currently replicated to your client.",
    54
)

CrimsonScope.locationSection =  CrimsonScope.Section(
    CrimsonScope.LocationsPage,
    "LOCATION DATABASE",
    "Recognized zone Models, Folders and BasePart anchors can have a blue outline and beacon label."
)

CrimsonScope.locationStatusInfo =  CrimsonScope.Info(
    CrimsonScope.locationSection,
    "Detected location anchors: waiting for scanner...",
    34
)

CrimsonScope.locationGrid =  CrimsonScope.TileGrid(CrimsonScope.locationSection,3,40,#CrimsonScope.Locations)

for _,name in ipairs(CrimsonScope.Locations) do
    local chip = CrimsonScope.UI.New("Frame",CrimsonScope.locationGrid,{
        BackgroundColor3 = CrimsonScope.T.Card,
        BorderSizePixel = 0,
        LayoutOrder = CrimsonScope.UI.Next(),
    })

    CrimsonScope.UI.Corner(chip,8)
    CrimsonScope.UI.Stroke(chip,CrimsonScope.T.Border,1,0.6)

    local pin = CrimsonScope.UI.Icon(chip,"locations",CrimsonScope.T.Blue,16)
    pin.Frame.AnchorPoint = Vector2.new(0,0.5)
    pin.Frame.Position = UDim2.new(0,12,0.5,0)

    local label = CrimsonScope.UI.Text(chip,name,12,CrimsonScope.T.White,true)
    label.Position = UDim2.fromOffset(36,0)
    label.Size = UDim2.new(1,-44,1,0)
end

task.spawn(function()
    while CrimsonScope.GUI and CrimsonScope.GUI.Parent do
        local getStats = CrimsonScope.Interface.GetScannerStats
        if type(getStats) == "function" then
            local ok, stats = pcall(getStats)
            if ok and type(stats) == "table" then
                local count = stats.CategoryCounts and stats.CategoryCounts.Locations or 0
                local scanRate = tonumber(stats.ScanRate) or 0
                local queue = tonumber(stats.Queue) or 0
                local expansion = tonumber(stats.ExpansionQueue) or 0
                CrimsonScope.locationStatusInfo.Text = string.format(
                    "Detected location anchors: %d    Scan rate: %.0f/s\nMain queue: %d    Expansion queue: %d",
                    count, scanRate, queue, expansion
                )
            else
                CrimsonScope.locationStatusInfo.Text = "Location diagnostics unavailable; use Rescan locations after the scanner connects."
            end
        else
            CrimsonScope.locationStatusInfo.Text = "Waiting for the scanner engine to connect..."
        end
        task.wait(1)
    end
end)

end

-- Shared handles: the Settings UI and scanner engine are built in separate
-- lexical blocks, so these must live at chunk scope for hooks and cleanup.
CrimsonScope.ThirdPersonController = nil
CrimsonScope.thirdPersonStatusInfo = nil
CrimsonScope.thirdPersonSwitchSetter = nil
CrimsonScope.ApplyForcedFieldOfView = nil
CrimsonScope.SetForcedFOVEnabled = nil

do

CrimsonScope.SettingsPage =  CrimsonScope.Pages.Settings.Scroll

CrimsonScope.PageHeader(
    CrimsonScope.SettingsPage,
    "Settings",
    "Visual preferences, camera behavior, performance and interface behavior."
)

CrimsonScope.interfaceSection =  CrimsonScope.Section(
    CrimsonScope.SettingsPage,
    "INTERFACE CUSTOMIZATION",
    "Adjust the window size and per-category ESP colors."
)
CrimsonScope.Slider(
    CrimsonScope.interfaceSection,
    "Interface scale",
    "Choose a comfortable window size. The layout still shrinks automatically on smaller screens.",
    "InterfaceScale",
    75,
    125,
    5,
    function(value) return string.format("%d%%",value) end
)
CrimsonScope.Slider(CrimsonScope.interfaceSection, "Sidebar width", "Resize the navigation rail without changing the scanner page layout.",
    "UISidebarWidth", 140, 230, 2, function(value) return tostring(value) .. " px" end)

CrimsonScope.UIThemePresets = {
    Crimson = table.clone(CrimsonScope.T),
    Obsidian = {
        Background = Color3.fromRGB(7, 9, 14), Panel = Color3.fromRGB(12, 15, 22),
        Sidebar = Color3.fromRGB(9, 12, 18), Card = Color3.fromRGB(19, 23, 32),
        Hover = Color3.fromRGB(27, 33, 45), Border = Color3.fromRGB(48, 58, 76),
        Red = Color3.fromRGB(190, 38, 62), BrightRed = Color3.fromRGB(255, 65, 91),
        DarkRed = Color3.fromRGB(75, 15, 28), White = Color3.fromRGB(245, 246, 250),
        Muted = Color3.fromRGB(147, 160, 180), Dim = Color3.fromRGB(99, 111, 132),
        Track = Color3.fromRGB(50, 56, 69), Knob = Color3.fromRGB(246, 247, 250),
        KnobOff = Color3.fromRGB(171, 180, 192), Amber = Color3.fromRGB(235, 171, 84),
        Green = Color3.fromRGB(57, 211, 128), Blue = Color3.fromRGB(68, 174, 255),
    },
    Arctic = {
        Background = Color3.fromRGB(8, 15, 24), Panel = Color3.fromRGB(13, 23, 35),
        Sidebar = Color3.fromRGB(10, 19, 30), Card = Color3.fromRGB(20, 34, 49),
        Hover = Color3.fromRGB(29, 48, 66), Border = Color3.fromRGB(54, 83, 109),
        Red = Color3.fromRGB(27, 126, 194), BrightRed = Color3.fromRGB(70, 184, 255),
        DarkRed = Color3.fromRGB(13, 57, 91), White = Color3.fromRGB(237, 246, 255),
        Muted = Color3.fromRGB(153, 178, 202), Dim = Color3.fromRGB(103, 132, 158),
        Track = Color3.fromRGB(48, 68, 88), Knob = Color3.fromRGB(245, 250, 255),
        KnobOff = Color3.fromRGB(170, 190, 207), Amber = Color3.fromRGB(240, 181, 95),
        Green = Color3.fromRGB(70, 218, 169), Blue = Color3.fromRGB(90, 193, 255),
    },
    Emerald = {
        Background = Color3.fromRGB(8, 17, 16), Panel = Color3.fromRGB(13, 24, 22),
        Sidebar = Color3.fromRGB(10, 19, 18), Card = Color3.fromRGB(20, 34, 31),
        Hover = Color3.fromRGB(29, 48, 42), Border = Color3.fromRGB(52, 83, 72),
        Red = Color3.fromRGB(25, 140, 100), BrightRed = Color3.fromRGB(66, 220, 157),
        DarkRed = Color3.fromRGB(13, 61, 46), White = Color3.fromRGB(239, 248, 242),
        Muted = Color3.fromRGB(153, 181, 166), Dim = Color3.fromRGB(101, 132, 116),
        Track = Color3.fromRGB(48, 69, 60), Knob = Color3.fromRGB(245, 250, 246),
        KnobOff = Color3.fromRGB(171, 191, 179), Amber = Color3.fromRGB(235, 180, 94),
        Green = Color3.fromRGB(80, 224, 143), Blue = Color3.fromRGB(85, 190, 228),
    },
    Violet = {
        Background = Color3.fromRGB(14, 11, 22), Panel = Color3.fromRGB(21, 16, 31),
        Sidebar = Color3.fromRGB(16, 12, 25), Card = Color3.fromRGB(31, 24, 44),
        Hover = Color3.fromRGB(44, 34, 59), Border = Color3.fromRGB(73, 57, 94),
        Red = Color3.fromRGB(128, 67, 190), BrightRed = Color3.fromRGB(190, 126, 255),
        DarkRed = Color3.fromRGB(61, 29, 91), White = Color3.fromRGB(247, 241, 255),
        Muted = Color3.fromRGB(178, 162, 201), Dim = Color3.fromRGB(122, 106, 148),
        Track = Color3.fromRGB(63, 53, 76), Knob = Color3.fromRGB(249, 246, 255),
        KnobOff = Color3.fromRGB(190, 179, 205), Amber = Color3.fromRGB(240, 181, 95),
        Green = Color3.fromRGB(75, 216, 151), Blue = Color3.fromRGB(103, 170, 255),
    },
}
CrimsonScope.ActiveUIThemePalette = table.clone(CrimsonScope.T)
CrimsonScope.UIThemeButtons = {}
CrimsonScope.ColorNear = function(a, b)
    return typeof(a) == "Color3" and typeof(b) == "Color3"
        and math.abs(a.R - b.R) < 0.003
        and math.abs(a.G - b.G) < 0.003
        and math.abs(a.B - b.B) < 0.003
end
CrimsonScope.ApplyUITheme = function(themeName)
    local target = CrimsonScope.UIThemePresets[themeName] or CrimsonScope.UIThemePresets.Crimson
    if not CrimsonScope.UIThemePresets[themeName] then themeName = "Crimson" end
    target = table.clone(target)
    local customAccent = CrimsonScope.ParseHexColor(CrimsonScope.State.Settings.UIAccentHex)
    if customAccent then
        target.BrightRed = customAccent
        target.Red = customAccent:Lerp(target.Background, 0.22)
        target.DarkRed = customAccent:Lerp(target.Background, 0.78)
    end
    local oldPalette = CrimsonScope.ActiveUIThemePalette or CrimsonScope.UIThemePresets.Crimson
    local properties = {"BackgroundColor3", "TextColor3", "TextStrokeColor3", "BorderColor3", "ImageColor3", "Color"}
    if CrimsonScope.GUI and CrimsonScope.GUI.Parent then
        for _, object in ipairs(CrimsonScope.GUI:GetDescendants()) do
            for _, property in ipairs(properties) do
                local readOK, current = pcall(function() return object[property] end)
                if readOK and typeof(current) == "Color3" then
                    for key, oldColor in pairs(oldPalette) do
                        if CrimsonScope.ColorNear(current, oldColor) and target[key] then
                            pcall(function() object[property] = target[key] end)
                            break
                        end
                    end
                end
            end
        end
    end
    for key, value in pairs(target) do CrimsonScope.T[key] = value end
    CrimsonScope.ActiveUIThemePalette = target
    CrimsonScope.State.Settings.UITheme = themeName
    if CrimsonScope.RefreshUIThemeButtons then CrimsonScope.RefreshUIThemeButtons() end
end

CrimsonScope.ApplyUIDensity = function(densityName)
    local values = {
        Compact = {Factor = 0.82, Padding = 12, Gap = 8, Switch = 54, Slider = 68},
        Comfortable = {Factor = 1, Padding = 16, Gap = 12, Switch = 60, Slider = 74},
        Spacious = {Factor = 1.18, Padding = 19, Gap = 15, Switch = 66, Slider = 82},
    }
    local density = values[densityName] or values.Comfortable
    if not values[densityName] then densityName = "Comfortable" end
    CrimsonScope.State.Settings.UIDensity = densityName
    if CrimsonScope.GUI and CrimsonScope.GUI.Parent then
        for _, object in ipairs(CrimsonScope.GUI:GetDescendants()) do
            if object:IsA("UIListLayout") then
                local base = object:GetAttribute("CrimsonBaseSpacing")
                if base == nil then base = object.Padding.Offset; object:SetAttribute("CrimsonBaseSpacing", base) end
                if object.Parent and object.Parent:GetAttribute("CrimsonSection") then
                    object.Padding = UDim.new(object.Padding.Scale, density.Gap)
                else
                    object.Padding = UDim.new(object.Padding.Scale, math.floor(base * density.Factor + 0.5))
                end
            elseif object:IsA("UIGridLayout") then
                local x = object:GetAttribute("CrimsonBaseGridX")
                local y = object:GetAttribute("CrimsonBaseGridY")
                if x == nil then x = object.CellPadding.X.Offset; object:SetAttribute("CrimsonBaseGridX", x) end
                if y == nil then y = object.CellPadding.Y.Offset; object:SetAttribute("CrimsonBaseGridY", y) end
                object.CellPadding = UDim2.new(object.CellPadding.X.Scale, math.floor(x * density.Factor + 0.5), object.CellPadding.Y.Scale, math.floor(y * density.Factor + 0.5))
            elseif object:IsA("UIPadding") then
                local names = {"Top", "Bottom", "Left", "Right"}
                for _, name in ipairs(names) do
                    local property = "Padding" .. name
                    local attribute = "CrimsonBase" .. name
                    local value = object:GetAttribute(attribute)
                    if value == nil then value = object[property].Offset; object:SetAttribute(attribute, value) end
                    object[property] = UDim.new(object[property].Scale, math.floor(value * density.Factor + 0.5))
                end
            end
        end
    end
    -- Section gutters are deliberately consistent, rather than accumulating uneven margins.
    for _, object in ipairs(CrimsonScope.GUI:GetDescendants()) do
        if object:GetAttribute("CrimsonSection") then
            for _, child in ipairs(object:GetChildren()) do
                if child:IsA("UIPadding") then
                    child.PaddingTop = UDim.new(0, density.Padding)
                    child.PaddingBottom = UDim.new(0, density.Padding)
                    child.PaddingLeft = UDim.new(0, density.Padding)
                    child.PaddingRight = UDim.new(0, density.Padding)
                end
            end
        end
    end
    for _, record in ipairs(CrimsonScope.DensityControls) do
        if record.Row and record.Row.Parent then
            if record.Kind == "Switch" then
                record.Row.Size = UDim2.new(1, 0, 0, density.Switch)
                record.Title.Position = UDim2.fromOffset(14, density.Switch >= 64 and 11 or 9)
                record.Sub.Position = UDim2.fromOffset(14, density.Switch >= 64 and 35 or 30)
            else
                local h = density.Slider
                record.Row.Size = UDim2.new(1, 0, 0, h)
                record.Title.Position = UDim2.fromOffset(14, 9)
                record.Sub.Position = UDim2.fromOffset(14, 30)
                record.Readout.Position = UDim2.new(1, -14, 0, 9)
                record.Bar.Position = UDim2.new(0, 14, 0, h - 16)
                record.Hit.Position = UDim2.new(0, 6, 0, h - 28)
            end
        end
    end
    if CrimsonScope.RefreshUIDensityButtons then CrimsonScope.RefreshUIDensityButtons() end
end

CrimsonScope.ApplyUICorners = function(radius)
    radius = math.clamp(math.floor(tonumber(radius) or 10), 0, 22)
    CrimsonScope.State.Settings.UICornerRadius = radius
    if CrimsonScope.GUI and CrimsonScope.GUI.Parent then
        for _, object in ipairs(CrimsonScope.GUI:GetDescendants()) do
            if object:IsA("UICorner") and not (CrimsonScope.EntityDetectorBody and object.Parent == CrimsonScope.EntityDetectorBody) then
                local base = object:GetAttribute("CrimsonBaseCorner")
                if base == nil then base = object.CornerRadius.Offset; object:SetAttribute("CrimsonBaseCorner", base) end
                if base < 100 then
                    object.CornerRadius = UDim.new(0, math.clamp(math.floor(base * radius / 10 + 0.5), 0, 100))
                end
            end
        end
    end
end

CrimsonScope.ApplySidebarWidth = function(width)
    width = math.clamp(math.floor(tonumber(width) or 178), 140, 230)
    CrimsonScope.State.Settings.UISidebarWidth = width
    CrimsonScope.SIDEBAR_W = width
    if CrimsonScope.Sidebar then
        CrimsonScope.Sidebar.Size = UDim2.new(0, width, 1, -CrimsonScope.HEADER_H)
    end
    if CrimsonScope.FooterBar then
        CrimsonScope.FooterBar.Position = UDim2.new(0, width, 1, -CrimsonScope.FOOTER_H)
        CrimsonScope.FooterBar.Size = UDim2.new(1, -width, 0, CrimsonScope.FOOTER_H)
    end
    if CrimsonScope.PageHolder then
        CrimsonScope.PageHolder.Position = UDim2.fromOffset(width + 22, CrimsonScope.HEADER_H + 16)
        CrimsonScope.PageHolder.Size = UDim2.new(1, -(width + 22 + 18), 1,
            -(CrimsonScope.HEADER_H + 16 + CrimsonScope.FOOTER_H + 10))
    end
end

CrimsonScope.themeButtonsRow = CrimsonScope.UI.New("Frame", CrimsonScope.interfaceSection, {
    Name = "ThemePresets", Size = UDim2.new(1, 0, 0, 34),
    BackgroundTransparency = 1, LayoutOrder = CrimsonScope.UI.Next(),
})
CrimsonScope.UI.New("UIListLayout", CrimsonScope.themeButtonsRow, {
    FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Left,
    VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 7),
    SortOrder = Enum.SortOrder.LayoutOrder,
})
CrimsonScope.RefreshUIThemeButtons = function()
    for themeName, face in pairs(CrimsonScope.UIThemeButtons) do
        local selected = CrimsonScope.State.Settings.UITheme == themeName
        face.BackgroundColor3 = selected and CrimsonScope.T.DarkRed or CrimsonScope.T.Card
        face.TextColor3 = selected and CrimsonScope.T.BrightRed or CrimsonScope.T.Muted
    end
end
for _, themeName in ipairs({"Crimson", "Obsidian", "Arctic", "Emerald", "Violet"}) do
    local _, face = CrimsonScope.ActionButton(CrimsonScope.themeButtonsRow, themeName, 92, 28, false, function()
        CrimsonScope.State.Settings.UIAccentHex = ""
        if CrimsonScope.accentInput then CrimsonScope.accentInput.Text = "" end
        CrimsonScope.ApplyUITheme(themeName)
        CrimsonScope.Hooks.Setting("UITheme", themeName)
    end)
    CrimsonScope.UIThemeButtons[themeName] = face
end

CrimsonScope.accentEditorRow = CrimsonScope.UI.New("Frame", CrimsonScope.interfaceSection, {
    Name = "CustomAccentEditor", Size = UDim2.new(1, 0, 0, 38),
    BackgroundTransparency = 1, LayoutOrder = CrimsonScope.UI.Next(),
})
CrimsonScope.accentInput = CrimsonScope.UI.New("TextBox", CrimsonScope.accentEditorRow, {
    Size = UDim2.new(1, -118, 1, 0), BackgroundColor3 = CrimsonScope.T.Card,
    BorderSizePixel = 0, Text = CrimsonScope.State.Settings.UIAccentHex,
    PlaceholderText = "Custom accent hex (RRGGBB)", PlaceholderColor3 = CrimsonScope.T.Dim,
    TextColor3 = CrimsonScope.T.White, Font = Enum.Font.Code, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false,
    LayoutOrder = CrimsonScope.UI.Next(),
})
CrimsonScope.UI.Corner(CrimsonScope.accentInput, 7)
CrimsonScope.UI.Pad(CrimsonScope.accentInput, 0, 0, 9, 9)
CrimsonScope.UI.Stroke(CrimsonScope.accentInput, CrimsonScope.T.Border, 1, 0.5)
local accentApplyHolder, accentApplyFace = CrimsonScope.ActionButton(CrimsonScope.accentEditorRow, "Apply", 104, 30, false, function()
    local hex = CrimsonScope.accentInput.Text:gsub("#", ""):gsub("%s", "")
    if hex ~= "" and not CrimsonScope.ParseHexColor(hex) then
        CrimsonScope.accentInput.Text = CrimsonScope.State.Settings.UIAccentHex
        CrimsonScope.presetStatus.Text = "Use exactly six hex characters, such as FF3E52."
        return
    end
    CrimsonScope.State.Settings.UIAccentHex = string.upper(hex)
    CrimsonScope.ApplyUITheme(CrimsonScope.State.Settings.UITheme)
    CrimsonScope.Hooks.Setting("UIAccentHex", CrimsonScope.State.Settings.UIAccentHex)
    CrimsonScope.accentInput.Text = string.upper(hex)
end)
accentApplyHolder.AnchorPoint = Vector2.new(1, 0.5)
accentApplyHolder.Position = UDim2.new(1, 0, 0.5, 0)

CrimsonScope.densityButtonsRow = CrimsonScope.UI.New("Frame", CrimsonScope.interfaceSection, {
    Name = "DensityPresets", Size = UDim2.new(1, 0, 0, 34),
    BackgroundTransparency = 1, LayoutOrder = CrimsonScope.UI.Next(),
})
CrimsonScope.UI.New("UIListLayout", CrimsonScope.densityButtonsRow, {
    FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Left,
    VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
})
CrimsonScope.UIDensityButtons = {}
CrimsonScope.RefreshUIDensityButtons = function()
    for name, face in pairs(CrimsonScope.UIDensityButtons) do
        local selected = CrimsonScope.State.Settings.UIDensity == name
        face.BackgroundColor3 = selected and CrimsonScope.T.DarkRed or CrimsonScope.T.Card
        face.TextColor3 = selected and CrimsonScope.T.BrightRed or CrimsonScope.T.Muted
    end
end
for _, densityName in ipairs({"Compact", "Comfortable", "Spacious"}) do
    local _, face = CrimsonScope.ActionButton(CrimsonScope.densityButtonsRow, densityName, 112, 28, false, function()
        CrimsonScope.ApplyUIDensity(densityName)
        CrimsonScope.Hooks.Setting("UIDensity", densityName)
    end)
    CrimsonScope.UIDensityButtons[densityName] = face
end

CrimsonScope.Slider(CrimsonScope.interfaceSection, "Corner roundness", "Adjust the roundness of the Crimson interface surfaces and controls.",
    "UICornerRadius", 0, 22, 1, function(value) return tostring(value) .. " px" end)
CrimsonScope.Slider(CrimsonScope.interfaceSection, "Animation speed", "Set 0% for instant transitions, or increase up to 200% for slower motion.",
    "UIAnimationSpeed", 0, 200, 10, function(value) return tostring(value) .. "%" end)

CrimsonScope.Info(CrimsonScope.interfaceSection,
    "Each Scanner category keeps its own color swatch. Tap a swatch to cycle its color; saved presets retain every category override. Theme, custom accent, spacing, roundness and animation speed are also saved.", 44)

-- Third-person controller: scriptable orbit camera enforced after the experience's
-- camera update, with collision-aware zoom and explicit mouse rotation. The controller handle is shared with engine hooks and cleanup.
CrimsonScope.ThirdPersonController = {
    Original = nil,
    Enabled = false,
    Alive = true,
    LastError = nil,
    LastStatus = nil,
    LastApply = 0,
    ApplyInterval = 0.25,
    OverrideHits = 0,
    RenderBound = false,
    RenderPriority = Enum.RenderPriority.Last.Value + 10000,
    AimLookVector = nil,
    Yaw = 0,
    Pitch = -0.12,
    Distance = 12,
    OrbitInitialized = false,
    Rotating = false,
    SavedMouseBehavior = nil,
    SavedMouseIconEnabled = nil,
    RaycastParams = nil,
    RaycastCharacter = nil,
}

CrimsonScope.ForcedFOVCamera =  nil
CrimsonScope.ForcedFOVOriginal =  nil
CrimsonScope.ForcedFOVRenderBound =  false
CrimsonScope.ApplyForcedFieldOfView = function()
    local camera = CrimsonScope.Workspace.CurrentCamera
    if CrimsonScope.State.Settings.ForceFOV and camera then
        if camera ~= CrimsonScope.ForcedFOVCamera then
            if CrimsonScope.ForcedFOVCamera and CrimsonScope.ForcedFOVOriginal then
                pcall(function() CrimsonScope.ForcedFOVCamera.FieldOfView = CrimsonScope.ForcedFOVOriginal end)
            end
            local readOK, originalFOV = pcall(function() return camera.FieldOfView end)
            CrimsonScope.ForcedFOVCamera = camera
            CrimsonScope.ForcedFOVOriginal = readOK and originalFOV or nil
        end
        local desiredFOV = math.clamp(tonumber(CrimsonScope.State.Settings.CameraFOV) or 80, 50, 120)
        pcall(function()
            if math.abs(camera.FieldOfView - desiredFOV) > 0.1 then
                camera.FieldOfView = desiredFOV
            end
        end)
    else
        if CrimsonScope.ForcedFOVCamera and CrimsonScope.ForcedFOVOriginal then
            pcall(function() CrimsonScope.ForcedFOVCamera.FieldOfView = CrimsonScope.ForcedFOVOriginal end)
        end
        CrimsonScope.ForcedFOVCamera = nil
        CrimsonScope.ForcedFOVOriginal = nil
    end
end
CrimsonScope.SetForcedFOVEnabled = function(enabled)
    if enabled == true then
        if not CrimsonScope.ForcedFOVRenderBound then
            local bindOK = pcall(function()
                CrimsonScope.Interface.RunService:BindToRenderStep(
                    "UnfoundCrimsonFOVOverride",
                    Enum.RenderPriority.Last.Value + 10002,
                    CrimsonScope.ApplyForcedFieldOfView
                )
            end)
            CrimsonScope.ForcedFOVRenderBound = bindOK
        end
    elseif CrimsonScope.ForcedFOVRenderBound then
        pcall(function()
            CrimsonScope.Interface.RunService:UnbindFromRenderStep("UnfoundCrimsonFOVOverride")
        end)
        CrimsonScope.ForcedFOVRenderBound = false
    end
    CrimsonScope.ApplyForcedFieldOfView()
end

CrimsonScope.SetThirdPersonStatus = function(message)
    CrimsonScope.ThirdPersonController.LastStatus = tostring(message or "Camera controller ready.")
    if CrimsonScope.thirdPersonStatusInfo and CrimsonScope.thirdPersonStatusInfo.Parent then
        CrimsonScope.thirdPersonStatusInfo.Text = CrimsonScope.ThirdPersonController.LastStatus
    end
end

CrimsonScope.CaptureOriginalCameraSettings = function()
    if CrimsonScope.ThirdPersonController.Original then
        return
    end

    local ok, snapshot = pcall(function()
        local camera = CrimsonScope.Workspace.CurrentCamera
        return {
            CameraMode = CrimsonScope.Player.CameraMode,
            CameraMinZoomDistance = CrimsonScope.Player.CameraMinZoomDistance,
            CameraMaxZoomDistance = CrimsonScope.Player.CameraMaxZoomDistance,
            CameraType = camera and camera.CameraType or nil,
            CameraSubject = camera and camera.CameraSubject or nil,
            CameraCFrame = camera and camera.CFrame or nil,
            MouseBehavior = CrimsonScope.UIS.MouseBehavior,
            MouseIconEnabled = CrimsonScope.UIS.MouseIconEnabled,
        }
    end)

    if ok and type(snapshot) == "table" then
        CrimsonScope.ThirdPersonController.Original = snapshot
    else
        CrimsonScope.ThirdPersonController.LastError = tostring(snapshot)
    end
end

CrimsonScope.THIRD_PERSON_RENDER_BINDING =  "UnfoundCrimsonThirdPersonOverride"

CrimsonScope.GetThirdPersonZoomValues = function()
    local minimum = math.clamp(
        math.floor(tonumber(CrimsonScope.State.Settings.ThirdPersonMinZoom) or 8),
        5,
        16
    )
    local maximum = math.clamp(
        math.floor(tonumber(CrimsonScope.State.Settings.ThirdPersonMaxZoom) or 26),
        12,
        100
    )
    if maximum < minimum + 2 then
        maximum = math.min(100, minimum + 2)
    end
    if maximum < minimum then
        minimum = math.max(5, maximum - 2)
    end
    return minimum, maximum
end

function CrimsonScope.ThirdPersonController.Apply(force)
    if not CrimsonScope.ThirdPersonController.Enabled then
        return false, "Third-person override is disabled."
    end
    local now = os.clock()
    if not force and now - CrimsonScope.ThirdPersonController.LastApply < CrimsonScope.ThirdPersonController.ApplyInterval then
        return true
    end
    CrimsonScope.ThirdPersonController.LastApply = now
    CrimsonScope.CaptureOriginalCameraSettings()
    local minimum, maximum = CrimsonScope.GetThirdPersonZoomValues()
    local modeOK, modeError = pcall(function() CrimsonScope.Player.CameraMode = Enum.CameraMode.Classic end)
    local maxOK, maxError = pcall(function() CrimsonScope.Player.CameraMaxZoomDistance = maximum end)
    local minOK, minError = pcall(function() CrimsonScope.Player.CameraMinZoomDistance = minimum end)
    local camera = CrimsonScope.Workspace.CurrentCamera
    local humanoid = CrimsonScope.Player.Character and CrimsonScope.Player.Character:FindFirstChildOfClass("Humanoid")
    local cameraTypeOK, cameraTypeError = true, nil
    local cameraSubjectOK, cameraSubjectError = true, nil
    if camera then
        cameraTypeOK, cameraTypeError = pcall(function() camera.CameraType = Enum.CameraType.Scriptable end)
        if humanoid then
            cameraSubjectOK, cameraSubjectError = pcall(function() camera.CameraSubject = humanoid end)
        end
    end
    local readOK, currentMode, currentMin, currentMax = pcall(function()
        return CrimsonScope.Player.CameraMode, CrimsonScope.Player.CameraMinZoomDistance, CrimsonScope.Player.CameraMaxZoomDistance
    end)
    if not modeOK or not maxOK or not minOK or not cameraTypeOK or not cameraSubjectOK then
        local errors = {}
        if not modeOK then table.insert(errors, "CameraMode: " .. tostring(modeError)) end
        if not maxOK then table.insert(errors, "MaxZoom: " .. tostring(maxError)) end
        if not minOK then table.insert(errors, "MinZoom: " .. tostring(minError)) end
        if not cameraTypeOK then table.insert(errors, "CameraType: " .. tostring(cameraTypeError)) end
        if not cameraSubjectOK then table.insert(errors, "CameraSubject: " .. tostring(cameraSubjectError)) end
        local message = table.concat(errors, " | ")
        CrimsonScope.ThirdPersonController.LastError = message
        CrimsonScope.SetThirdPersonStatus("Could not fully apply third-person settings: " .. message)
        return false, message
    end
    if not humanoid then
        CrimsonScope.SetThirdPersonStatus("Third-person orbit enabled; waiting for your character to spawn.")
        return true, "Waiting for character Humanoid."
    end
    if readOK and currentMode ~= Enum.CameraMode.Classic then
        CrimsonScope.SetThirdPersonStatus("The experience is resetting CameraMode; Crimson is reapplying Classic mode.")
        return true, "CameraMode is being overridden by the experience."
    end
    if camera and camera.CameraType ~= Enum.CameraType.Scriptable then
        CrimsonScope.SetThirdPersonStatus("The experience is reclaiming its camera; Crimson is reapplying Scriptable mode.")
        return true, "CameraType is being overridden by the experience."
    end
    if readOK and currentMin and currentMax
        and (math.abs(currentMin - minimum) > 0.1 or math.abs(currentMax - maximum) > 0.1) then
        CrimsonScope.SetThirdPersonStatus(string.format("Reapplying enforced %d–%d stud camera range.", minimum, maximum))
        return true
    end
    CrimsonScope.ThirdPersonController.LastError = nil
    CrimsonScope.SetThirdPersonStatus(string.format(
        "THIRD PERSON ACTIVE  •  Scriptable orbit  •  %d–%d studs. Hold RIGHT MOUSE to rotate; use the wheel to zoom.",
        minimum, maximum
    ))
    return true
end

CrimsonScope.ReleaseThirdPersonMouseCapture = function()
    CrimsonScope.ThirdPersonController.Rotating = false
    local savedBehavior = CrimsonScope.ThirdPersonController.SavedMouseBehavior
    local savedIcon = CrimsonScope.ThirdPersonController.SavedMouseIconEnabled
    CrimsonScope.ThirdPersonController.SavedMouseBehavior = nil
    CrimsonScope.ThirdPersonController.SavedMouseIconEnabled = nil
    pcall(function()
        if CrimsonScope.UIS.MouseBehavior == Enum.MouseBehavior.LockCenter then
            CrimsonScope.UIS.MouseBehavior = savedBehavior or Enum.MouseBehavior.Default
        end
        if savedIcon ~= nil then
            CrimsonScope.UIS.MouseIconEnabled = savedIcon
        end
    end)
end

CrimsonScope.InitializeThirdPersonOrbit = function(camera)
    if not camera then return end
    local look = camera.CFrame.LookVector
    CrimsonScope.ThirdPersonController.Yaw = math.atan2(-look.X, -look.Z)
    CrimsonScope.ThirdPersonController.Pitch = math.clamp(math.asin(math.clamp(look.Y, -1, 1)), -1.20, 1.15)
    local minimum, maximum = CrimsonScope.GetThirdPersonZoomValues()
    local preferred = CrimsonScope.ThirdPersonController.Distance or 12
    CrimsonScope.ThirdPersonController.Distance = math.clamp(preferred, minimum, maximum)
    CrimsonScope.ThirdPersonController.OrbitInitialized = true
end

CrimsonScope.UpdateThirdPersonOrbit = function(deltaTime)
    if not CrimsonScope.ThirdPersonController.Enabled then return end
    local camera = CrimsonScope.Workspace.CurrentCamera
    if not camera then return end
    if not CrimsonScope.ThirdPersonController.OrbitInitialized then
        CrimsonScope.InitializeThirdPersonOrbit(camera)
    end

    local character = CrimsonScope.Player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and (character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso"))
    if not root or not root:IsA("BasePart") then
        camera.CameraType = Enum.CameraType.Scriptable
        return
    end

    if CrimsonScope.ThirdPersonController.Rotating then
        local ok, mouseDelta = pcall(function()
            return CrimsonScope.UIS:GetMouseDelta()
        end)
        if ok and typeof(mouseDelta) == "Vector2" then
            local sensitivity = 0.0035
            CrimsonScope.ThirdPersonController.Yaw -= mouseDelta.X * sensitivity
            CrimsonScope.ThirdPersonController.Pitch = math.clamp(
                CrimsonScope.ThirdPersonController.Pitch - mouseDelta.Y * sensitivity,
                -1.20,
                1.15
            )
        end
    end

    local minimum, maximum = CrimsonScope.GetThirdPersonZoomValues()
    CrimsonScope.ThirdPersonController.Distance = math.clamp(
        tonumber(CrimsonScope.ThirdPersonController.Distance) or 12,
        minimum,
        maximum
    )

    local focusPart = character:FindFirstChild("Head") or root
    local pivot = focusPart.Position + Vector3.new(0, 0.25, 0)
    local cameraOffset = humanoid and humanoid.CameraOffset or Vector3.zero
    if cameraOffset.Magnitude > 0.001 then
        pivot += root.CFrame:VectorToWorldSpace(cameraOffset)
    end

    local pitch = CrimsonScope.ThirdPersonController.Pitch
    local yaw = CrimsonScope.ThirdPersonController.Yaw
    local lookDirection = Vector3.new(
        -math.sin(yaw) * math.cos(pitch),
        math.sin(pitch),
        -math.cos(yaw) * math.cos(pitch)
    )
    local offset = -lookDirection * CrimsonScope.ThirdPersonController.Distance

    if not CrimsonScope.ThirdPersonController.RaycastParams or CrimsonScope.ThirdPersonController.RaycastCharacter ~= character then
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {character}
        params.IgnoreWater = true
        CrimsonScope.ThirdPersonController.RaycastParams = params
        CrimsonScope.ThirdPersonController.RaycastCharacter = character
    end

    local rayResult = CrimsonScope.Workspace:Raycast(pivot, offset, CrimsonScope.ThirdPersonController.RaycastParams)
    if rayResult then
        local safeDistance = math.max(0.75, rayResult.Distance - 0.35)
        offset = offset.Unit * math.min(CrimsonScope.ThirdPersonController.Distance, safeDistance)
    end

    local cameraPosition = pivot + offset
    camera.CameraType = Enum.CameraType.Scriptable
    if humanoid then
        camera.CameraSubject = humanoid
    end
    local aimDirection = CrimsonScope.ThirdPersonController.AimLookVector
    if aimDirection and aimDirection.Magnitude > 0.0001 then
        camera.CFrame = CFrame.lookAt(cameraPosition, cameraPosition + aimDirection.Unit)
    else
        camera.CFrame = CFrame.lookAt(cameraPosition, pivot)
    end
    camera.Focus = CFrame.new(pivot)
end

CrimsonScope.StopThirdPersonRenderOverride = function()
    if CrimsonScope.ThirdPersonController.RenderBound then
        pcall(function()
            CrimsonScope.Interface.RunService:UnbindFromRenderStep(CrimsonScope.THIRD_PERSON_RENDER_BINDING)
        end)
    end
    CrimsonScope.ThirdPersonController.RenderBound = false
    CrimsonScope.ReleaseThirdPersonMouseCapture()
end

CrimsonScope.StartThirdPersonRenderOverride = function()
    if CrimsonScope.ThirdPersonController.RenderBound then
        return true
    end
    local runService = CrimsonScope.Interface.RunService
    if not runService then
        return false, "RunService is unavailable."
    end
    pcall(function()
        runService:UnbindFromRenderStep(CrimsonScope.THIRD_PERSON_RENDER_BINDING)
    end)
    local ok, err = pcall(function()
        runService:BindToRenderStep(
            CrimsonScope.THIRD_PERSON_RENDER_BINDING,
            CrimsonScope.ThirdPersonController.RenderPriority,
            function(deltaTime)
                if not CrimsonScope.ThirdPersonController.Enabled then
                    return
                end
                local camera = CrimsonScope.Workspace.CurrentCamera
                if not camera then
                    return
                end
                local updateOK, updateError = pcall(CrimsonScope.UpdateThirdPersonOrbit, deltaTime)
                if not updateOK then
                    CrimsonScope.ThirdPersonController.LastError = tostring(updateError)
                    CrimsonScope.SetThirdPersonStatus("Third-person orbit update failed: " .. tostring(updateError))
                end
            end
        )
    end)
    if not ok then
        return false, tostring(err)
    end
    CrimsonScope.ThirdPersonController.RenderBound = true
    return true
end

-- Right mouse drag rotates the orbit camera; wheel zoom stays within the
-- enforced third-person range. Original cursor behavior is restored on release.
CrimsonScope.UI.Connect(CrimsonScope.UIS.InputBegan, function(input)
    if not CrimsonScope.ThirdPersonController.Enabled then return end
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        if not CrimsonScope.ThirdPersonController.Rotating then
            CrimsonScope.ThirdPersonController.SavedMouseBehavior = CrimsonScope.UIS.MouseBehavior
            CrimsonScope.ThirdPersonController.SavedMouseIconEnabled = CrimsonScope.UIS.MouseIconEnabled
        end
        CrimsonScope.ThirdPersonController.Rotating = true
        CrimsonScope.ThirdPersonController.AimLookVector = nil
        pcall(function()
            CrimsonScope.UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
            CrimsonScope.UIS.MouseIconEnabled = false
        end)
    end
end)

CrimsonScope.UI.Connect(CrimsonScope.UIS.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        CrimsonScope.ReleaseThirdPersonMouseCapture()
    end
end)

CrimsonScope.UI.Connect(CrimsonScope.UIS.InputChanged, function(input)
    if not CrimsonScope.ThirdPersonController.Enabled then return end
    if input.UserInputType == Enum.UserInputType.MouseWheel then
        local minimum, maximum = CrimsonScope.GetThirdPersonZoomValues()
        local delta = tonumber(input.Position.Z) or 0
        CrimsonScope.ThirdPersonController.Distance = math.clamp(
            (CrimsonScope.ThirdPersonController.Distance or 12) - delta * 2.5,
            minimum,
            maximum
        )
    end
end)

CrimsonScope.UI.Connect(CrimsonScope.UIS.WindowFocusReleased, CrimsonScope.ReleaseThirdPersonMouseCapture)

CrimsonScope.UI.Connect(CrimsonScope.Workspace:GetPropertyChangedSignal("CurrentCamera"), function()
    if CrimsonScope.ThirdPersonController.Enabled then
        CrimsonScope.ThirdPersonController.OrbitInitialized = false
        CrimsonScope.ThirdPersonController.AimLookVector = nil
        CrimsonScope.ThirdPersonController.Apply(true)
    end
    if CrimsonScope.ApplyForcedFieldOfView then
        CrimsonScope.ApplyForcedFieldOfView()
    end
end)

CrimsonScope.UI.Connect(CrimsonScope.Player.CharacterAdded, function()
    CrimsonScope.ThirdPersonController.OrbitInitialized = false
    CrimsonScope.ThirdPersonController.RaycastParams = nil
    CrimsonScope.ThirdPersonController.RaycastCharacter = nil
    CrimsonScope.ThirdPersonController.AimLookVector = nil
    if CrimsonScope.ThirdPersonController.Enabled then
        task.defer(function()
            if CrimsonScope.ThirdPersonController.Enabled then
                CrimsonScope.ThirdPersonController.Apply(true)
            end
        end)
    end
end)

function CrimsonScope.ThirdPersonController.SetEnabled(enabled, restore)
    enabled = enabled == true

    if enabled then
        CrimsonScope.CaptureOriginalCameraSettings()
        if not CrimsonScope.ThirdPersonController.RenderBound then
            CrimsonScope.InitializeThirdPersonOrbit(CrimsonScope.Workspace.CurrentCamera)
        end
        CrimsonScope.ThirdPersonController.Enabled = true
        CrimsonScope.ThirdPersonController.AimLookVector = nil
        CrimsonScope.State.Settings.ThirdPersonEnabled = true
        local renderOK, renderError = CrimsonScope.StartThirdPersonRenderOverride()
        local applyOK, applyMessage = CrimsonScope.ThirdPersonController.Apply(true)
        if not renderOK then
            CrimsonScope.ThirdPersonController.Enabled = false
            CrimsonScope.State.Settings.ThirdPersonEnabled = false
            -- Roll back any Player camera properties changed by Apply before reporting failure.
            CrimsonScope.ThirdPersonController.SetEnabled(false, true)
            CrimsonScope.SetThirdPersonStatus("HARD OVERRIDE FAILED: render-step binding unavailable; original camera settings restored. " .. tostring(renderError))
            return false, tostring(renderError)
        end
        if not applyOK then
            CrimsonScope.ThirdPersonController.SetEnabled(false, true)
            CrimsonScope.SetThirdPersonStatus("HARD OVERRIDE FAILED: camera properties could not be applied; original settings restored. " .. tostring(applyMessage))
            return false, tostring(applyMessage)
        end
        return true, applyMessage
    end

    CrimsonScope.ThirdPersonController.Enabled = false
    CrimsonScope.ThirdPersonController.OrbitInitialized = false
    CrimsonScope.ThirdPersonController.AimLookVector = nil
    CrimsonScope.State.Settings.ThirdPersonEnabled = false
    CrimsonScope.StopThirdPersonRenderOverride()

    local snapshot = CrimsonScope.ThirdPersonController.Original
    if snapshot then
        local restoreOK, restoreError = pcall(function()
            -- Set the maximum first so Roblox does not clamp the original minimum.
            if type(snapshot.CameraMaxZoomDistance) == "number" then
                CrimsonScope.Player.CameraMaxZoomDistance = snapshot.CameraMaxZoomDistance
            end
            if type(snapshot.CameraMinZoomDistance) == "number" then
                CrimsonScope.Player.CameraMinZoomDistance = snapshot.CameraMinZoomDistance
            end
            if snapshot.CameraMode ~= nil then
                CrimsonScope.Player.CameraMode = snapshot.CameraMode
            end
            local camera = CrimsonScope.Workspace.CurrentCamera
            if camera and snapshot.CameraType ~= nil then
                camera.CameraType = snapshot.CameraType
            end
            if camera and snapshot.CameraSubject and snapshot.CameraSubject.Parent then
                camera.CameraSubject = snapshot.CameraSubject
            end
            if camera and snapshot.CameraType == Enum.CameraType.Scriptable
                and typeof(snapshot.CameraCFrame) == "CFrame" then
                camera.CFrame = snapshot.CameraCFrame
            end
            if snapshot.MouseBehavior ~= nil then
                CrimsonScope.UIS.MouseBehavior = snapshot.MouseBehavior
            end
            if snapshot.MouseIconEnabled ~= nil then
                CrimsonScope.UIS.MouseIconEnabled = snapshot.MouseIconEnabled
            end
        end)
        if not restoreOK then
            CrimsonScope.ThirdPersonController.LastError = tostring(restoreError)
            CrimsonScope.SetThirdPersonStatus("Disabled, but original camera settings could not be fully restored: " .. tostring(restoreError))
            return false, tostring(restoreError)
        end
    end

    if restore ~= false then
        CrimsonScope.ThirdPersonController.Original = nil
    end
    CrimsonScope.SetThirdPersonStatus("Third-person override OFF. Original camera settings restored.")
    return true
end

-- A low-rate monitor enforces Player camera mode / zoom limits. The high-priority
-- render-step controller owns the orbit CFrame; aim assist runs immediately after it.
task.spawn(function()
    while CrimsonScope.ThirdPersonController.Alive and CrimsonScope.GUI and CrimsonScope.GUI.Parent do
        if CrimsonScope.ThirdPersonController.Enabled then
            CrimsonScope.ThirdPersonController.Apply(false)
            CrimsonScope.ApplyForcedFieldOfView()
            task.wait(CrimsonScope.ThirdPersonController.ApplyInterval)
        elseif CrimsonScope.State.Settings.ForceFOV then
            CrimsonScope.ApplyForcedFieldOfView()
            task.wait(0.1)
        else
            task.wait(0.5)
        end
    end
end)

CrimsonScope.cameraSection =  CrimsonScope.Section(
    CrimsonScope.SettingsPage,
    "CAMERA / THIRD PERSON / FOV",
    "Third person and field-of-view overrides stay off until enabled. The orbit camera uses collision-aware distance, right-mouse rotation and wheel zoom."
)

CrimsonScope.thirdPersonStatusInfo = CrimsonScope.Info(
    CrimsonScope.cameraSection,
    "Third-person override is OFF. Enable it to take direct Scriptable camera control and force a visible orbit distance.",
    44
)

CrimsonScope.thirdPersonSwitchSetter = CrimsonScope.Switch(
    CrimsonScope.cameraSection,
    "Force third person",
    "Off by default. Reclaims the camera after normal game camera updates and keeps a visible third-person orbit distance until you turn it off.",
    CrimsonScope.State.Settings.ThirdPersonEnabled,
    function(value)
        CrimsonScope.State.Settings.ThirdPersonEnabled = value
        if CrimsonScope.Hooks and CrimsonScope.Hooks.Setting then
            CrimsonScope.Hooks.Setting("ThirdPersonEnabled", value)
        else
            CrimsonScope.ThirdPersonController.SetEnabled(value)
        end
    end,
    CrimsonScope.T.Blue
)

CrimsonScope.Slider(
    CrimsonScope.cameraSection,
    "Minimum third-person distance",
    "Prevents zooming all the way into first person. Higher values keep more of your character visible.",
    "ThirdPersonMinZoom",
    5,
    16,
    1,
    function(value) return string.format("%d studs", value) end
)

CrimsonScope.Slider(
    CrimsonScope.cameraSection,
    "Maximum camera distance",
    "How far you can zoom out while third-person override is enabled.",
    "ThirdPersonMaxZoom",
    12,
    100,
    2,
    function(value) return string.format("%d studs", value) end
)

CrimsonScope.Switch(
    CrimsonScope.cameraSection,
    "Force field of view",
    "Keep the selected camera FOV active, including after the game replaces its CurrentCamera. Turning this off restores the camera's previous FOV.",
    CrimsonScope.State.Settings.ForceFOV,
    function(value)
        CrimsonScope.State.Settings.ForceFOV = value
        CrimsonScope.Hooks.Setting("ForceFOV", value)
    end,
    CrimsonScope.T.Blue
)

CrimsonScope.Slider(
    CrimsonScope.cameraSection,
    "Forced field of view",
    "Camera FOV in degrees. The force switch must be enabled for this value to apply.",
    "CameraFOV",
    50,
    120,
    1,
    function(value) return string.format("%d°", value) end
)

CrimsonScope.cameraRestoreHolder =  CrimsonScope.ActionButton(
    CrimsonScope.cameraSection,
    "Restore original camera",
    176,
    30,
    false,
    function()
        CrimsonScope.ThirdPersonController.SetEnabled(false, true)
        if CrimsonScope.thirdPersonSwitchSetter then
            CrimsonScope.thirdPersonSwitchSetter(false, false)
        end
    end
)

CrimsonScope.visualSection =  CrimsonScope.Section(
    CrimsonScope.SettingsPage,
    "ESP VISIBILITY",
    "What is drawn on screen."
)

CrimsonScope.Switch(
    CrimsonScope.visualSection,
    "Object name labels",
    "Display detected object names.",
    CrimsonScope.State.Settings.Names,
    function(value)
        CrimsonScope.State.Settings.Names = value
        CrimsonScope.Hooks.Setting("Names",value)
    end,
    CrimsonScope.T.Red
)

CrimsonScope.Switch(
    CrimsonScope.visualSection,
    "Distance labels",
    "Show distance beside object names.",
    CrimsonScope.State.Settings.Distance,
    function(value)
        CrimsonScope.State.Settings.Distance = value
        CrimsonScope.Hooks.Setting("Distance",value)
    end,
    CrimsonScope.T.Red
)

CrimsonScope.Switch(
    CrimsonScope.visualSection,
    "Highlight depth",
    "Always on top: highlights stay visible through walls.",
    CrimsonScope.State.Settings.AlwaysOnTop,
    function(value)
        CrimsonScope.State.Settings.AlwaysOnTop = value
        CrimsonScope.Hooks.Setting("AlwaysOnTop",value)
    end,
    CrimsonScope.T.Red
)

CrimsonScope.Switch(
    CrimsonScope.visualSection,
    "Outline-only highlights",
    "Remove the translucent fill and keep category-colored outlines.",
    CrimsonScope.State.Settings.OutlineOnly,
    function(value)
        CrimsonScope.State.Settings.OutlineOnly = value
        CrimsonScope.Hooks.Setting("OutlineOnly",value)
    end,
    CrimsonScope.T.Red
)

CrimsonScope.Switch(
    CrimsonScope.visualSection,
    "Show category in labels",
    "Prefix each label with its category for easier identification.",
    CrimsonScope.State.Settings.ShowCategory,
    function(value)
        CrimsonScope.State.Settings.ShowCategory = value
        CrimsonScope.Hooks.Setting("ShowCategory",value)
    end,
    CrimsonScope.T.Red
)

CrimsonScope.Switch(
    CrimsonScope.visualSection,
    "Show classification confidence",
    "Append the scanner's confidence estimate to recognized object labels.",
    CrimsonScope.State.Settings.ShowConfidence,
    function(value)
        CrimsonScope.State.Settings.ShowConfidence = value
        CrimsonScope.Hooks.Setting("ShowConfidence", value)
    end,
    CrimsonScope.T.Blue
)

CrimsonScope.Switch(
    CrimsonScope.visualSection,
    "Prevent crowded label overlap",
    "Prioritize creatures, players and important objects when world labels compete for the same screen space. Outlines remain available for labels temporarily hidden by crowding.",
    CrimsonScope.State.Settings.CrowdedLabelManagement,
    function(value)
        CrimsonScope.State.Settings.CrowdedLabelManagement = value
        CrimsonScope.Hooks.Setting("CrowdedLabelManagement", value)
    end,
    CrimsonScope.T.Blue
)

CrimsonScope.Info(
    CrimsonScope.visualSection,
    "Labels are budgeted and prioritized. When crowded-label management is enabled, nearby text labels are spaced by suppressing lower-priority overlaps while keeping their object tracking and outlines active.",
    40
)

CrimsonScope.Info(
    CrimsonScope.visualSection,
    "Creature HP is always displayed. The scanner reads Humanoid health first, then supported Health / MaxHealth attributes when available. No manual health toggle is required.",
    42
)

CrimsonScope.labelScopeSection, CrimsonScope.labelScopeActions =  CrimsonScope.Section(
    CrimsonScope.visualSection,
    "WORLD LABEL DENSITY",
    "Choose how much text appears over the world. Object tracking and category detection continue regardless of label scope."
)
CrimsonScope.labelScopeChoices =  {}
CrimsonScope.RefreshLabelScopeChoices = function()
    local active = CrimsonScope.State.Settings.LabelScope or "Balanced"
    for scopeName, face in pairs(CrimsonScope.labelScopeChoices) do
        CrimsonScope.SetButtonActive(face, scopeName == active)
    end
end
for _, scopeName in ipairs({"Compact", "Balanced", "Full"}) do
    local _, face = CrimsonScope.ActionButton(CrimsonScope.labelScopeActions, scopeName, 78, 26, false, function()
        CrimsonScope.State.Settings.LabelScope = scopeName
        CrimsonScope.Hooks.Setting("LabelScope", scopeName)
        CrimsonScope.RefreshLabelScopeChoices()
    end)
    CrimsonScope.labelScopeChoices[scopeName] = face
end
CrimsonScope.RefreshLabelScopeChoices()
CrimsonScope.Interface.RefreshLabelScopeChoices = CrimsonScope.RefreshLabelScopeChoices

CrimsonScope.Switch(
    CrimsonScope.visualSection,
    "Only outline objects that have visible labels",
    "ON limits outlines to objects with visible labels. OFF keeps item outlines active when labels are hidden, off-screen, or crowded out.",
    CrimsonScope.State.Settings.PairHighlightsWithLabels,
    function(value)
        CrimsonScope.State.Settings.PairHighlightsWithLabels = value
        CrimsonScope.Hooks.Setting("PairHighlightsWithLabels", value)
    end,
    CrimsonScope.T.Blue
)

CrimsonScope.Info(
    CrimsonScope.labelScopeSection,
    "Compact: creatures, players, locations, terminals and old PCs, plus wanted items. Balanced: adds useful loot and supplies. Full: every enabled category may receive a label, subject to screen overlap and label budget.",
    48
)

CrimsonScope.espModeGrid =  CrimsonScope.TileGrid(CrimsonScope.visualSection, 3, 30, 5)
CrimsonScope.ApplyESPMode = function(values)
    local titles = {
        Names = "Object name labels",
        Distance = "Distance labels",
        AlwaysOnTop = "Highlight depth",
        OutlineOnly = "Outline-only highlights",
        CrowdedLabelManagement = "Prevent crowded label overlap",
        Show3DBoxes = "3D bounding boxes",
    }
    for key, value in pairs(values) do
        CrimsonScope.State.Settings[key] = value
        local title = titles[key]
        local setter = title and CrimsonScope.SwitchSetters[title]
        if setter then setter(value, false) end
        CrimsonScope.Hooks.Setting(key, value)
    end
    CrimsonScope.State.Settings.LabelScope = "Full"
    CrimsonScope.Hooks.Setting("LabelScope", "Full")
    if CrimsonScope.Interface.RefreshLabelScopeChoices then CrimsonScope.Interface.RefreshLabelScopeChoices() end
end
CrimsonScope.ActionButton(CrimsonScope.espModeGrid, "Names + distance", 118, 30, false, function()
    CrimsonScope.ApplyESPMode({Names = true, Distance = true, AlwaysOnTop = true, OutlineOnly = false,
        CrowdedLabelManagement = false, Show3DBoxes = false})
end)
CrimsonScope.ActionButton(CrimsonScope.espModeGrid, "Outline labels", 118, 30, false, function()
    CrimsonScope.ApplyESPMode({Names = true, Distance = true, AlwaysOnTop = true, OutlineOnly = true,
        CrowdedLabelManagement = false, Show3DBoxes = false})
end)
CrimsonScope.ActionButton(CrimsonScope.espModeGrid, "Full 3D ESP", 118, 30, false, function()
    CrimsonScope.SetAllCategories(true)
    CrimsonScope.ApplyESPMode({Names = true, Distance = true, AlwaysOnTop = true, OutlineOnly = false,
        CrowdedLabelManagement = false, Show3DBoxes = true})
end)

CrimsonScope.Slider(
    CrimsonScope.visualSection,
    "Label text size",
    "Adjust world-label readability without using low-resolution images.",
    "LabelSize",
    10,
    18,
    1,
    function(v)
        return string.format("%d px",v)
    end
)

CrimsonScope.Slider(
    CrimsonScope.visualSection,
    "Label height offset",
    "Raise or lower labels above detected objects.",
    "LabelOffset",
    10,
    50,
    5,
    function(v)
        return string.format("%.1f studs",v / 10)
    end
)

CrimsonScope.Slider(
    CrimsonScope.visualSection,
    "Highlight fill opacity",
    "Controls the fill strength; outline-only mode overrides this setting.",
    "FillOpacity",
    5,
    35,
    5,
    function(v)
        return string.format("%d%%",v)
    end
)

CrimsonScope.Slider(
    CrimsonScope.visualSection,
    "Maximum distance",
    "Objects farther than this are not drawn.",
    "MaxDistance",
    50,
    5000,
    50,
    function(v)
        return string.format("%d studs",v)
    end
)

CrimsonScope.performanceSection =  CrimsonScope.Section(
    CrimsonScope.SettingsPage,
    "PERFORMANCE",
    "Keep the scanner light on lower-end devices."
)

CrimsonScope.Switch(
    CrimsonScope.performanceSection,
    "Ignore furniture",
    "Avoid recognizing decorative props.",
    CrimsonScope.State.Settings.IgnoreFurniture,
    function(value)
        CrimsonScope.State.Settings.IgnoreFurniture = value
        CrimsonScope.Hooks.Setting("IgnoreFurniture",value)
    end,
    CrimsonScope.T.Red
)

CrimsonScope.Switch(
    CrimsonScope.performanceSection,
    "Adaptive performance throttle",
    "Automatically eases scanner work when its own visual-update cost rises.",
    CrimsonScope.State.Settings.AdaptiveThrottle,
    function(value)
        CrimsonScope.State.Settings.AdaptiveThrottle = value
        if not CrimsonScope.ApplyingPreset then
            CrimsonScope.State.Settings.PerformanceProfile = "Custom"
            if CrimsonScope.PerformanceProfileChanged then CrimsonScope.PerformanceProfileChanged("Custom") end
        end
        CrimsonScope.Hooks.Setting("AdaptiveThrottle",value)
    end,
    CrimsonScope.T.Red
)

CrimsonScope.Switch(
    CrimsonScope.performanceSection,
    "Stream burst guard",
    "Coalesces bursts of new streamed objects before starting the scan worker.",
    CrimsonScope.State.Settings.StreamBurstGuard,
    function(value)
        CrimsonScope.State.Settings.StreamBurstGuard = value
        if not CrimsonScope.ApplyingPreset then
            CrimsonScope.State.Settings.PerformanceProfile = "Custom"
            if CrimsonScope.PerformanceProfileChanged then CrimsonScope.PerformanceProfileChanged("Custom") end
        end
        CrimsonScope.Hooks.Setting("StreamBurstGuard",value)
    end,
    CrimsonScope.T.Red
)

CrimsonScope.Slider(
    CrimsonScope.performanceSection,
    "ESP refresh rate",
    "How often tracked ESP visuals update.",
    "RefreshRate",
    1,
    30,
    1,
    function(v)
        return string.format("%d per second",v)
    end
)

CrimsonScope.Slider(
    CrimsonScope.performanceSection,
    "Maximum world labels",
    "Hard cap for labels that survive scope, screen visibility and overlap filtering.",
    "MaxLabels",
    8,
    160,
    10,
    function(v)
        return string.format("%d labels",v)
    end
)

CrimsonScope.Slider(
    CrimsonScope.performanceSection,
    "Maximum highlights",
    "Hard cap for active Crimson outlines. Creature/player/location priority can displace lower-priority outlines.",
    "MaxHighlights",
    12,
    300,
    10,
    function(v)
        return string.format("%d",v)
    end
)

CrimsonScope.Slider(
    CrimsonScope.performanceSection,
    "Scan batch size",
    "How many new instances are classified per scan burst. Lower is smoother.",
    "ScanBatchSize",
    10,
    100,
    10,
    function(v)
        return string.format("%d objects",v)
    end
)

CrimsonScope.Slider(
    CrimsonScope.performanceSection,
    "Scan time budget",
    "Maximum classification work per burst before yielding back to Roblox.",
    "ScanBudgetMs",
    1,
    8,
    0.5,
    function(v)
        return string.format("%.1f ms", v)
    end
)

CrimsonScope.Slider(
    CrimsonScope.performanceSection,
    "Scan yield delay",
    "Pause between scan bursts. Higher values reduce short CPU spikes.",
    "ScanDelayMs",
    10,
    150,
    10,
    function(v)
        return string.format("%d ms",v)
    end
)

CrimsonScope.Slider(
    CrimsonScope.performanceSection,
    "Visual update batch",
    "Maximum targets updated per refresh tick; the scanner rotates through the full list.",
    "UpdateBatchSize",
    10,
    80,
    10,
    function(v)
        return string.format("%d objects",v)
    end
)

local profileSection = CrimsonScope.Section(
    CrimsonScope.SettingsPage,
    "PERFORMANCE PROFILES",
    "Choose a workload preset. You can still fine-tune every slider afterward."
)

CrimsonScope.PerformanceProfiles =  {
    Light = {
        MaxDistance = 1100, RefreshRate = 4, MaxLabels = 20, MaxHighlights = 36,
        ScanBatchSize = 12, ScanBudgetMs = 1.4, ScanDelayMs = 65, UpdateBatchSize = 14,
        LabelScope = "Compact", PairHighlightsWithLabels = false, AdaptiveThrottle = true, StreamBurstGuard = true,
    },
    Medium = {
        MaxDistance = 5000, RefreshRate = 8, MaxLabels = 96, MaxHighlights = 180,
        ScanBatchSize = 18, ScanBudgetMs = 2.0, ScanDelayMs = 45, UpdateBatchSize = 28,
        LabelScope = "Full", PairHighlightsWithLabels = false, AdaptiveThrottle = true, StreamBurstGuard = true,
    },
    High = {
        MaxDistance = 5000, RefreshRate = 12, MaxLabels = 128, MaxHighlights = 220,
        ScanBatchSize = 32, ScanBudgetMs = 3.2, ScanDelayMs = 25, UpdateBatchSize = 44,
        LabelScope = "Full", PairHighlightsWithLabels = false, AdaptiveThrottle = true, StreamBurstGuard = true,
    },
    Extreme = {
        MaxDistance = 5000, RefreshRate = 16, MaxLabels = 160, MaxHighlights = 300,
        ScanBatchSize = 48, ScanBudgetMs = 4.5, ScanDelayMs = 18, UpdateBatchSize = 56,
        LabelScope = "Full", PairHighlightsWithLabels = false, AdaptiveThrottle = true, StreamBurstGuard = true,
    },
}

local profileGrid = CrimsonScope.TileGrid(profileSection,4,38,4)
CrimsonScope.profileFaces =  {}
CrimsonScope.profileStatus =  CrimsonScope.Info(profileSection,"Active profile: " .. tostring(CrimsonScope.State.Settings.PerformanceProfile),28)

CrimsonScope.RefreshPerformanceProfileUI = function(name)
    local selected = name or CrimsonScope.State.Settings.PerformanceProfile or "Custom"
    for profileName,face in pairs(CrimsonScope.profileFaces) do
        local active = profileName == selected
        face.BackgroundColor3 = active and CrimsonScope.T.DarkRed or CrimsonScope.T.Card
        face.TextColor3 = active and CrimsonScope.T.BrightRed or CrimsonScope.T.White
    end
    if CrimsonScope.profileStatus then
        CrimsonScope.profileStatus.Text = "Active profile: " .. tostring(selected)
            .. (selected == "Custom" and "  |  Manual settings" or "  |  Preset values loaded")
    end
end

CrimsonScope.PerformanceProfileChanged = CrimsonScope.RefreshPerformanceProfileUI

CrimsonScope.ApplyPerformanceProfile = function(name)
    local values = CrimsonScope.PerformanceProfiles[name]
    if not values then return end

    CrimsonScope.State.Settings.PerformanceProfile = name
    for key,value in pairs(values) do
        if key == "AdaptiveThrottle" then
            CrimsonScope.State.Settings.AdaptiveThrottle = value
            local setter = CrimsonScope.SwitchSetters["Adaptive performance throttle"]
            if setter then setter(value,false) end
        elseif key == "StreamBurstGuard" then
            CrimsonScope.State.Settings.StreamBurstGuard = value
            local setter = CrimsonScope.SwitchSetters["Stream burst guard"]
            if setter then setter(value,false) end
        elseif key == "PairHighlightsWithLabels" then
            CrimsonScope.State.Settings.PairHighlightsWithLabels = value == true
            local setter = CrimsonScope.SwitchSetters["Only outline objects that have visible labels"]
            if setter then setter(value == true,false) end
        elseif CrimsonScope.SliderSetters[key] then
            CrimsonScope.SliderSetters[key](value,false,false,true)
        else
            CrimsonScope.State.Settings[key] = value
        end
    end

    for key,value in pairs(values) do
        CrimsonScope.Hooks.Setting(key,value)
    end

    CrimsonScope.RefreshPerformanceProfileUI(name)
end
CrimsonScope.Interface.ApplyPerformanceProfile = CrimsonScope.ApplyPerformanceProfile

for _,profileName in ipairs({"Light","Medium","High","Extreme"}) do
    local holder,face = CrimsonScope.ActionButton(profileGrid,profileName,86,30,false,function()
        CrimsonScope.ApplyPerformanceProfile(profileName)
    end)
    CrimsonScope.profileFaces[profileName] = face
end
CrimsonScope.RefreshPerformanceProfileUI(CrimsonScope.State.Settings.PerformanceProfile)

CrimsonScope.Info(
    profileSection,
    "Light favors smoothness. Medium is balanced. High increases range and throughput. Extreme uses the highest scan/update budgets, target-check limits and visual caps. Label collision management still prevents overlapping text; outline pairing keeps hidden labels from leaving extra outlines. Adaptive throttle eases work if the client is overloaded."
)

CrimsonScope.Info(
    CrimsonScope.performanceSection,
    "Scanner performance controls are connected when the ESP engine attaches."
)

CrimsonScope.behaviorSection =  CrimsonScope.Section(
    CrimsonScope.SettingsPage,
    "INTERFACE",
    "How this window behaves."
)

CrimsonScope.Switch(
    CrimsonScope.behaviorSection,
    "Reduced motion",
    "Replace the black-hole and sliding effects with quick fades.",
    CrimsonScope.State.Settings.ReducedMotion,
    function(value)
        CrimsonScope.State.Settings.ReducedMotion = value
        CrimsonScope.Hooks.Setting("ReducedMotion",value)
    end,
    CrimsonScope.T.Red
)

CrimsonScope.keyRow =  CrimsonScope.UI.New("Frame",CrimsonScope.behaviorSection,{
    Size = UDim2.new(1,0,0,56),
    BackgroundColor3 = CrimsonScope.T.Card,
    BorderSizePixel = 0,
    LayoutOrder = CrimsonScope.UI.Next(),
})

CrimsonScope.UI.Corner(CrimsonScope.keyRow,8)
CrimsonScope.UI.Stroke(CrimsonScope.keyRow,CrimsonScope.T.Border,1,0.6)

CrimsonScope.keyTitle =  CrimsonScope.UI.Text(CrimsonScope.keyRow,"Toggle key",13,CrimsonScope.T.White,true)
CrimsonScope.keyTitle.Position = UDim2.fromOffset(14,9)
CrimsonScope.keyTitle.Size = UDim2.new(1,-110,0,18)

CrimsonScope.keySub =  CrimsonScope.UI.Text(CrimsonScope.keyRow,"Hides the window with the black-hole effect.",11,CrimsonScope.T.Muted,false)
CrimsonScope.keySub.Position = UDim2.fromOffset(14,29)
CrimsonScope.keySub.Size = UDim2.new(1,-110,0,16)

CrimsonScope.keyChip =  CrimsonScope.Chip(CrimsonScope.keyRow,"F1",CrimsonScope.T.White,46)
CrimsonScope.keyChip.Frame.AnchorPoint = Vector2.new(1,0.5)
CrimsonScope.keyChip.Frame.Position = UDim2.new(1,-16,0.5,0)

CrimsonScope.resetRow =  CrimsonScope.UI.New("Frame",CrimsonScope.behaviorSection,{
    Size = UDim2.new(1,0,0,56),
    BackgroundColor3 = CrimsonScope.T.Card,
    BorderSizePixel = 0,
    LayoutOrder = CrimsonScope.UI.Next(),
})

CrimsonScope.UI.Corner(CrimsonScope.resetRow,8)
CrimsonScope.UI.Stroke(CrimsonScope.resetRow,CrimsonScope.T.Border,1,0.6)

CrimsonScope.resetTitle =  CrimsonScope.UI.Text(CrimsonScope.resetRow,"Window position",13,CrimsonScope.T.White,true)
CrimsonScope.resetTitle.Position = UDim2.fromOffset(14,9)
CrimsonScope.resetTitle.Size = UDim2.new(1,-130,0,18)

CrimsonScope.resetSub =  CrimsonScope.UI.Text(CrimsonScope.resetRow,"Return the window to the middle of the screen.",11,CrimsonScope.T.Muted,false)
CrimsonScope.resetSub.Position = UDim2.fromOffset(14,29)
CrimsonScope.resetSub.Size = UDim2.new(1,-130,0,16)

CrimsonScope.resetHolder =  CrimsonScope.ActionButton(CrimsonScope.resetRow,"Center",84,28,true,function()
    if CrimsonScope.CenterWindow then
        CrimsonScope.CenterWindow(true)
    end
end)

CrimsonScope.resetHolder.AnchorPoint = Vector2.new(1,0.5)
CrimsonScope.resetHolder.Position = UDim2.new(1,-14,0.5,0)

CrimsonScope.presetSection =  CrimsonScope.Section(
    CrimsonScope.SettingsPage,
    "PRESET AUTO-LOAD",
    "Restore the last active named profile when persistent storage is available."
)

CrimsonScope.autoLoadSaveToken =  0
CrimsonScope.Switch(
    CrimsonScope.presetSection,
    "Auto-load saved preset",
    "Restore the last active named profile at startup, or use the legacy/session fallback.",
    CrimsonScope.State.Settings.AutoLoadPreset,
    function(value)
        CrimsonScope.State.Settings.AutoLoadPreset = value
        local saved = shared.UnfoundCrimsonPreset
        if type(saved) == "table" then
            saved.AutoLoad = value
            CrimsonScope.Storage.WritePersistentPreset(saved)
        end
        CrimsonScope.ProfileLibrary.AutoLoad = value
        CrimsonScope.autoLoadSaveToken += 1
        local token = CrimsonScope.autoLoadSaveToken
        task.delay(1.4, function()
            if token == CrimsonScope.autoLoadSaveToken then

                CrimsonScope.Storage.WritePersistentProfileLibrary(CrimsonScope.ProfileLibrary)
            end
        end)
    end,
    CrimsonScope.T.Red
)

CrimsonScope.presetStatus =  CrimsonScope.Info(
    CrimsonScope.presetSection,
    CrimsonScope.BootNamedPreset and ("Active named profile loaded: " .. tostring(CrimsonScope.BootNamedProfileName))
        or (CrimsonScope.BootPreset and CrimsonScope.BootPresetStatus)
        or (type(shared.UnfoundCrimsonPreset) == "table" and "A session preset is available." or CrimsonScope.BootPresetStatus),
    34
)

CrimsonScope.ClonePresetValue = function(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, nested in pairs(value) do
        copy[key] = CrimsonScope.ClonePresetValue(nested)
    end
    return copy
end

CrimsonScope.CapturePreset = function()
    local preset = {
        Version = 14,
        AutoLoad = CrimsonScope.State.Settings.AutoLoadPreset,
        Master = CrimsonScope.State.Master,
        Categories = {},
        Settings = {},
    }

    for name,value in pairs(CrimsonScope.State.Categories) do
        preset.Categories[name] = value
    end
    for name,value in pairs(CrimsonScope.State.Settings) do
        if name ~= "AutoLoadPreset" then
            preset.Settings[name] = CrimsonScope.ClonePresetValue(value)
        end
    end

    return preset
end

CrimsonScope.ApplyPreset = function(preset)
    if type(preset) ~= "table" then
        CrimsonScope.presetStatus.Text = "No valid session preset was found."
        return false
    end

    CrimsonScope.ApplyingPreset = true

    if type(preset.Master) == "boolean" then
        local setter = CrimsonScope.SwitchSetters["Master ESP"]
        if setter then
            setter(preset.Master,true)
        end
    end

    if type(preset.Categories) == "table" then
        for name,value in pairs(preset.Categories) do
            if CrimsonScope.State.Categories[name] ~= nil and type(value) == "boolean" then
                local setter = CrimsonScope.CategorySetters[name]
                if setter then
                    setter(value)
                end
            end
        end

        local legacyFoodWater = preset.Categories.FoodWater
        if preset.Categories.Food == nil and type(legacyFoodWater) == "boolean" then
            local foodSetter = CrimsonScope.CategorySetters.Food
            if foodSetter then foodSetter(legacyFoodWater) end
        end
        if preset.Categories.Drinks == nil and type(legacyFoodWater) == "boolean" then
            local drinksSetter = CrimsonScope.CategorySetters.Drinks
            if drinksSetter then drinksSetter(legacyFoodWater) end
        end

        if preset.Categories.Furniture == nil
            and type(preset.Categories.Cabinets) == "boolean" then
            local furnitureSetter = CrimsonScope.CategorySetters.Furniture
            if furnitureSetter then
                furnitureSetter(preset.Categories.Cabinets)
            end
        end
        if tonumber(preset.Version) == 4 and type(preset.Categories.Furniture) == "boolean" then

            for _, categoryName in ipairs({"Beartraps", "Barricades", "Pallets"}) do
                if type(preset.Categories[categoryName]) ~= "boolean" then
                    local setter = CrimsonScope.CategorySetters[categoryName]
                    if setter then
                        setter(preset.Categories.Furniture)
                    end
                end
            end
        end
    end

    local switchNames = {
        Names = "Object name labels",
        Distance = "Distance labels",
        AlwaysOnTop = "Highlight depth",
        IgnoreFurniture = "Ignore furniture",
        HumanoidValidation = "Humanoid validation",
        ReducedMotion = "Reduced motion",
        OutlineOnly = "Outline-only highlights",
        ShowCategory = "Show category in labels",
        ShowConfidence = "Show classification confidence",
        CrowdedLabelManagement = "Prevent crowded label overlap",
        PairHighlightsWithLabels = "Only outline objects that have visible labels",
        LocationText = "Location names",
        LocationMarkers = "Location outlines",
        LocationXray = "Through-wall X-ray",
        LocationDistance = "Location distance",
        AdaptiveThrottle = "Adaptive performance throttle",
        StreamBurstGuard = "Stream burst guard",
        PlayerHealthText = "Show player HP text",
        CreatureBehindAlert = "Behind-you alert",
        EntityDetectorEnabled = "Automatic entity detector",
        EntityDetectorOccludedOnly = "Only alert when obscured",
        EntityDetectorRequireAggro = "Require confirmed aggression",
        AimAssistEnabled = "Enable monster aim assist",
        AimAssistShowFOV = "Show aim FOV circle",
        AimAssistRequireLOS = "Require line of sight",
        AimAssistHeadOnly = "Head targeting only",
        ThirdPersonEnabled = "Force third person",
        ForceFOV = "Force field of view",
    }

    if type(preset.Settings) == "table" then
        if (tonumber(preset.Version) or 0) < 13
            and type(preset.Settings.ESPColorOverrides) == "table" then
            local migratedColors = table.clone(preset.Settings.ESPColorOverrides)
            migratedColors.Weapons = nil
            migratedColors.FoodWater = nil
            preset.Settings.ESPColorOverrides = migratedColors
        end
        for key,value in pairs(preset.Settings) do
            if key == "PairHighlightsWithLabels" and (tonumber(preset.Version) or 0) < 9 then
                value = false
            end
            local current = CrimsonScope.State.Settings[key]
            if current ~= nil and key ~= "AutoLoadPreset"
                and key ~= "ExcludePlayers" and key ~= "HealthBars" and key ~= "HealthPercentage"
                and type(value) == type(current) then
                if switchNames[key] then
                    local setter = CrimsonScope.SwitchSetters[switchNames[key]]
                    if setter then
                        setter(value,true)
                    end
                elseif CrimsonScope.SliderSetters[key] then
                    CrimsonScope.SliderSetters[key](value,false,false,true)
                else
                    CrimsonScope.State.Settings[key] = value
                end
            end
        end
    end

    CrimsonScope.State.Settings.AlwaysOnTop = true
    CrimsonScope.State.Settings.OffscreenItemIndicators = false
    local alwaysOnTopSetter = CrimsonScope.SwitchSetters["Highlight depth"]
    if alwaysOnTopSetter then
        alwaysOnTopSetter(true,true)
    end
    CrimsonScope.State.Settings.ExcludePlayers = true
    CrimsonScope.State.Settings.HealthBars = true
    CrimsonScope.State.Settings.HealthPercentage = true

    if type(preset.AutoLoad) == "boolean" then
        CrimsonScope.State.Settings.AutoLoadPreset = preset.AutoLoad
        local autoSetter = CrimsonScope.SwitchSetters["Auto-load saved preset"]
        if autoSetter then
            autoSetter(preset.AutoLoad,false)
        end
    end

    CrimsonScope.ApplyingPreset = false
    if not CrimsonScope.PerformanceProfiles[CrimsonScope.State.Settings.PerformanceProfile]
        and CrimsonScope.State.Settings.PerformanceProfile ~= "Custom" then
        CrimsonScope.State.Settings.PerformanceProfile = "Custom"
    end
    CrimsonScope.RefreshPerformanceProfileUI(CrimsonScope.State.Settings.PerformanceProfile)

    CrimsonScope.Hooks.Master(CrimsonScope.State.Master)
    for key,value in pairs(CrimsonScope.State.Settings) do
        if key ~= "AutoLoadPreset" then
            CrimsonScope.Hooks.Setting(key,value)
        end
    end

    CrimsonScope.presetStatus.Text = "Saved preset restored. Scanner settings are now synchronized."
    CrimsonScope.RefreshOverview(false)
    return true
end

CrimsonScope.selectedProfileName =  CrimsonScope.ProfileLibrary.ActiveProfile or ""
CrimsonScope.namedPresetSection =  CrimsonScope.Section(
    CrimsonScope.SettingsPage,
    "NAMED PRESET LIBRARY",
    "Create, load, explicitly overwrite, delete, import and export up to 16 named configurations."
)

CrimsonScope.profileNameRow =  CrimsonScope.UI.New("Frame", CrimsonScope.namedPresetSection, {
    Size = UDim2.new(1, 0, 0, 38),
    BackgroundTransparency = 1,
    LayoutOrder = CrimsonScope.UI.Next(),
})
CrimsonScope.profileNameInput =  CrimsonScope.UI.New("TextBox", CrimsonScope.profileNameRow, {
    Position = UDim2.fromOffset(0, 0),
    Size = UDim2.new(1, -112, 1, 0),
    BackgroundColor3 = CrimsonScope.T.Card,
    BorderSizePixel = 0,
    Text = CrimsonScope.selectedProfileName,
    PlaceholderText = "Preset name (e.g. Exploration)",
    PlaceholderColor3 = CrimsonScope.T.Dim,
    TextColor3 = CrimsonScope.T.White,
    Font = Enum.Font.GothamMedium,
    TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left,
    ClearTextOnFocus = false,
    MultiLine = false,
    TextTruncate = Enum.TextTruncate.AtEnd,
})
CrimsonScope.UI.Corner(CrimsonScope.profileNameInput, 8)
CrimsonScope.UI.Stroke(CrimsonScope.profileNameInput, CrimsonScope.T.Border, 1, 0.45)
CrimsonScope.UI.Pad(CrimsonScope.profileNameInput, 0, 0, 12, 10)
CrimsonScope.saveNamedHolder =  CrimsonScope.ActionButton(CrimsonScope.profileNameRow, "Save current", 104, 38, true, function() end)
CrimsonScope.saveNamedHolder.AnchorPoint = Vector2.new(1, 0)
CrimsonScope.saveNamedHolder.Position = UDim2.new(1, 0, 0, 0)
CrimsonScope.saveNamedButton =  CrimsonScope.saveNamedHolder:FindFirstChildWhichIsA("TextButton", true)

CrimsonScope.namedPresetStatus =  CrimsonScope.Info(
    CrimsonScope.namedPresetSection,
    CrimsonScope.BootProfileLibraryStatus .. " Profiles: " .. tostring((function()
        local n = 0
        for _ in pairs(CrimsonScope.ProfileLibrary.Profiles) do n += 1 end
        return n
    end)()) .. "/" .. tostring(CrimsonScope.Storage.MaxNamedProfiles),
    32
)

CrimsonScope.savedProfileList =  CrimsonScope.UI.New("ScrollingFrame", CrimsonScope.namedPresetSection, {
    Size = UDim2.new(1, 0, 0, 142),
    BackgroundColor3 = CrimsonScope.T.Card,
    BackgroundTransparency = 0.15,
    BorderSizePixel = 0,
    ScrollBarThickness = 3,
    ScrollBarImageColor3 = CrimsonScope.T.Red,
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    CanvasSize = UDim2.new(),
    LayoutOrder = CrimsonScope.UI.Next(),
})
CrimsonScope.UI.Corner(CrimsonScope.savedProfileList, 8)
CrimsonScope.UI.Stroke(CrimsonScope.savedProfileList, CrimsonScope.T.Border, 1, 0.55)
CrimsonScope.UI.Pad(CrimsonScope.savedProfileList, 7, 7, 7, 7)
CrimsonScope.UI.New("UIListLayout", CrimsonScope.savedProfileList, {
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder,
})

CrimsonScope.savedProfileRows =  {}
CrimsonScope.CountNamedProfiles = function()
    local count = 0
    for _ in pairs(CrimsonScope.ProfileLibrary.Profiles) do
        count += 1
    end
    return count
end

CrimsonScope.DetectorSaveToken = 0
CrimsonScope.SaveDetectorPosition = function()
    CrimsonScope.DetectorSaveToken += 1
    local token = CrimsonScope.DetectorSaveToken
    task.delay(0.45, function()
        if token ~= CrimsonScope.DetectorSaveToken or not CrimsonScope.GUI or not CrimsonScope.GUI.Parent then
            return
        end
        local currentSnapshot = CrimsonScope.CapturePreset()
        local activeName = CrimsonScope.ProfileLibrary.ActiveProfile
        local activePreset = type(activeName) == "string" and activeName ~= ""
            and CrimsonScope.ProfileLibrary.Profiles[activeName] or nil
        local basePreset = type(activePreset) == "table" and activePreset
            or (type(shared.UnfoundCrimsonPreset) == "table" and shared.UnfoundCrimsonPreset)
            or currentSnapshot
        local snapshot = CrimsonScope.ClonePresetValue(basePreset)
        snapshot.Settings = type(snapshot.Settings) == "table" and snapshot.Settings or {}
        snapshot.Settings.EntityDetectorPosition = CrimsonScope.ClonePresetValue(
            currentSnapshot.Settings.EntityDetectorPosition
        )
        snapshot.SavedAt = os.time()
        if type(activePreset) == "table" then
            snapshot.ProfileName = activeName
            CrimsonScope.ProfileLibrary.Profiles[activeName] = snapshot
        end
        shared.UnfoundCrimsonPreset = snapshot
        local presetOK, presetMessage = CrimsonScope.Storage.WritePersistentPreset(snapshot)
        if type(activePreset) == "table" then
            local libraryOK, libraryMessage = CrimsonScope.PersistProfileLibrary()
            if CrimsonScope.namedPresetStatus and CrimsonScope.namedPresetStatus.Parent then
                CrimsonScope.namedPresetStatus.Text = libraryOK
                    and ("Entity Tracker position saved to '" .. activeName .. "'. " .. tostring(libraryMessage))
                    or ("Tracker position updated for this session. " .. tostring(libraryMessage))
            end
        elseif CrimsonScope.presetStatus and CrimsonScope.presetStatus.Parent then
            CrimsonScope.presetStatus.Text = presetOK and "Entity Tracker position saved." or tostring(presetMessage)
        end
    end)
end

CrimsonScope.PersistProfileLibrary = function()
    CrimsonScope.autoLoadSaveToken += 1
    CrimsonScope.ProfileLibrary.Version = 1
    shared.UnfoundCrimsonProfileLibrary = CrimsonScope.ProfileLibrary
    local ok, message = CrimsonScope.Storage.WritePersistentProfileLibrary(CrimsonScope.ProfileLibrary)
    CrimsonScope.namedPresetStatus.Text = message .. "  |  " .. tostring(CrimsonScope.CountNamedProfiles())
        .. "/" .. tostring(CrimsonScope.Storage.MaxNamedProfiles) .. " profiles"
    return ok, message
end

CrimsonScope.RefreshSavedProfileList = function()
    for _, row in ipairs(CrimsonScope.savedProfileRows) do
        if row and row.Parent then
            row:Destroy()
        end
    end
    table.clear(CrimsonScope.savedProfileRows)

    local names = {}
    for name, preset in pairs(CrimsonScope.ProfileLibrary.Profiles) do
        if type(name) == "string" and type(preset) == "table" then
            names[#names + 1] = name
        end
    end
    table.sort(names, function(a, b)
        return string.lower(a) < string.lower(b)
    end)

    if #names == 0 then
        local empty = CrimsonScope.UI.Text(CrimsonScope.savedProfileList, "No named presets yet. Save your current setup above.", 11, CrimsonScope.T.Muted, false)
        empty.Size = UDim2.new(1, -8, 0, 30)
        empty.LayoutOrder = 1
        CrimsonScope.savedProfileRows[#CrimsonScope.savedProfileRows + 1] = empty
    end

    for index, name in ipairs(names) do
        local row = CrimsonScope.UI.New("Frame", CrimsonScope.savedProfileList, {
            Size = UDim2.new(1, -4, 0, 32),
            BackgroundColor3 = name == CrimsonScope.selectedProfileName and CrimsonScope.T.Hover or CrimsonScope.T.Panel,
            BorderSizePixel = 0,
            LayoutOrder = index,
        })
        CrimsonScope.UI.Corner(row, 6)
        local selectButton = CrimsonScope.UI.New("TextButton", row, {
            Position = UDim2.fromOffset(0, 0),
            Size = UDim2.new(1, 0, 1, 0),
            BackgroundTransparency = 1,
            Text = (name == CrimsonScope.ProfileLibrary.ActiveProfile and "●  " or "   ") .. name,
            TextColor3 = name == CrimsonScope.selectedProfileName and CrimsonScope.T.BrightRed or CrimsonScope.T.White,
            Font = Enum.Font.GothamSemibold,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            AutoButtonColor = false,
        })
        CrimsonScope.UI.Pad(selectButton, 0, 0, 10, 4)
        selectButton.Activated:Connect(function()
            CrimsonScope.selectedProfileName = name
            CrimsonScope.profileNameInput.Text = name
            CrimsonScope.RefreshSavedProfileList()
            CrimsonScope.namedPresetStatus.Text = "Selected preset: " .. name
        end)

        CrimsonScope.savedProfileRows[#CrimsonScope.savedProfileRows + 1] = row
    end
end

CrimsonScope.CleanNamedProfileName = function(value)
    if type(value) ~= "string" then
        return ""
    end
    local name = value:gsub("[%c]", " "):gsub("%s+", " ")
    name = name:match("^%s*(.-)%s*$") or ""
    return name
end

CrimsonScope.FindNamedProfileKey = function(name)
    local normalized = string.lower(CrimsonScope.CleanNamedProfileName(name))
    if normalized == "" then
        return nil
    end
    for existingName in pairs(CrimsonScope.ProfileLibrary.Profiles) do
        if string.lower(CrimsonScope.CleanNamedProfileName(existingName)) == normalized then
            return existingName
        end
    end
    return nil
end

CrimsonScope.SaveNamedProfile = function(overwriteExisting)
    local name = CrimsonScope.CleanNamedProfileName(CrimsonScope.profileNameInput.Text)
    if name == "" then
        CrimsonScope.namedPresetStatus.Text = "Enter a name before saving."
        return false
    end
    if #name > 28 then
        CrimsonScope.namedPresetStatus.Text = "Preset names must be 28 characters or fewer."
        return false
    end

    local existingKey = CrimsonScope.FindNamedProfileKey(name)
    local existing = existingKey ~= nil
    if existing and overwriteExisting ~= true then
        CrimsonScope.selectedProfileName = existingKey
        CrimsonScope.profileNameInput.Text = existingKey
        CrimsonScope.namedPresetStatus.Text = "That name already exists. Select Overwrite to replace it."
        CrimsonScope.RefreshSavedProfileList()
        return false
    end
    if overwriteExisting == true and not existing then
        CrimsonScope.namedPresetStatus.Text = "Choose an existing profile to overwrite, or use Save current for a new profile."
        return false
    end
    if not existing and CrimsonScope.CountNamedProfiles() >= CrimsonScope.Storage.MaxNamedProfiles then
        CrimsonScope.namedPresetStatus.Text = "Preset library is full. Delete a profile before adding another."
        return false
    end

    local saveName = existingKey or name
    local snapshot = CrimsonScope.CapturePreset()
    snapshot.ProfileName = saveName
    snapshot.SavedAt = os.time()
    CrimsonScope.ProfileLibrary.Profiles[saveName] = snapshot
    CrimsonScope.ProfileLibrary.ActiveProfile = saveName
    CrimsonScope.ProfileLibrary.AutoLoad = CrimsonScope.State.Settings.AutoLoadPreset
    CrimsonScope.selectedProfileName = saveName
    CrimsonScope.profileNameInput.Text = saveName
    shared.UnfoundCrimsonPreset = snapshot
    local legacySaved, legacyMessage = CrimsonScope.Storage.WritePersistentPreset(snapshot)
    local librarySaved, libraryMessage = CrimsonScope.PersistProfileLibrary()
    CrimsonScope.RefreshSavedProfileList()
    if librarySaved then
        CrimsonScope.namedPresetStatus.Text = "Saved '" .. saveName .. "'. " .. tostring(libraryMessage)
    else
        CrimsonScope.namedPresetStatus.Text = "Saved '" .. saveName .. "' for this session only. " .. tostring(libraryMessage)
    end
    if not legacySaved and librarySaved then
        CrimsonScope.namedPresetStatus.Text ..= " Legacy single-preset copy unavailable; named library is saved."
    end
    return true
end

if CrimsonScope.saveNamedButton then
    CrimsonScope.saveNamedButton.Activated:Connect(CrimsonScope.SaveNamedProfile)
end
CrimsonScope.profileNameInput.FocusLost:Connect(function(enterPressed)
    if enterPressed then
        CrimsonScope.SaveNamedProfile()
    end
end)

CrimsonScope.profileActionRow =  CrimsonScope.UI.New("Frame", CrimsonScope.namedPresetSection, {
    Size = UDim2.new(1, 0, 0, 30),
    BackgroundTransparency = 1,
    LayoutOrder = CrimsonScope.UI.Next(),
})
CrimsonScope.UI.New("UIListLayout", CrimsonScope.profileActionRow, {
    FillDirection = Enum.FillDirection.Horizontal,
    HorizontalAlignment = Enum.HorizontalAlignment.Left,
    VerticalAlignment = Enum.VerticalAlignment.Center,
    Padding = UDim.new(0, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
})

CrimsonScope.ActionButton(CrimsonScope.profileActionRow, "Overwrite", 86, 26, false, function()
    if CrimsonScope.selectedProfileName ~= "" then
        CrimsonScope.profileNameInput.Text = CrimsonScope.selectedProfileName
    end
    CrimsonScope.SaveNamedProfile(true)
end)

CrimsonScope.ActionButton(CrimsonScope.profileActionRow, "Load", 64, 26, false, function()
    local preset = CrimsonScope.ProfileLibrary.Profiles[CrimsonScope.selectedProfileName]
    if not preset then
        CrimsonScope.namedPresetStatus.Text = "Select a saved profile first."
        return
    end
    CrimsonScope.ProfileLibrary.ActiveProfile = CrimsonScope.selectedProfileName
    if CrimsonScope.ApplyPreset(preset) then
        CrimsonScope.ProfileLibrary.AutoLoad = CrimsonScope.State.Settings.AutoLoadPreset
        shared.UnfoundCrimsonPreset = preset
        CrimsonScope.PersistProfileLibrary()
        CrimsonScope.RefreshSavedProfileList()
    end
end)

CrimsonScope.ActionButton(CrimsonScope.profileActionRow, "Delete", 64, 26, false, function()
    if CrimsonScope.selectedProfileName == "" or not CrimsonScope.ProfileLibrary.Profiles[CrimsonScope.selectedProfileName] then
        CrimsonScope.namedPresetStatus.Text = "Select a saved profile to delete."
        return
    end
    CrimsonScope.ProfileLibrary.Profiles[CrimsonScope.selectedProfileName] = nil
    if CrimsonScope.ProfileLibrary.ActiveProfile == CrimsonScope.selectedProfileName then
        CrimsonScope.ProfileLibrary.ActiveProfile = nil
    end
    CrimsonScope.selectedProfileName = ""
    CrimsonScope.profileNameInput.Text = ""
    CrimsonScope.PersistProfileLibrary()
    CrimsonScope.RefreshSavedProfileList()
end)

CrimsonScope.factoryResetSection =  CrimsonScope.Section(
    CrimsonScope.SettingsPage,
    "FACTORY RESET",
    "Restore default categories and settings, disable camera overrides, and clear saved profiles."
)
CrimsonScope.factoryResetInfo =  CrimsonScope.Info(
    CrimsonScope.factoryResetSection,
    "This clears saved named profiles and auto-load. Click the reset button twice within five seconds to confirm.",
    38
)
CrimsonScope.factoryResetArmedUntil =  0
CrimsonScope.factoryResetGeneration =  0
CrimsonScope.factoryResetFace = nil
CrimsonScope.factoryResetHolder = nil
CrimsonScope.factoryResetHolder, factoryResetFace = CrimsonScope.ActionButton(
    CrimsonScope.factoryResetSection,
    "Reset all settings",
    154,
    30,
    true,
    function()
        local now = os.clock()
        if now > CrimsonScope.factoryResetArmedUntil then
            CrimsonScope.factoryResetGeneration += 1
            local generation = CrimsonScope.factoryResetGeneration
            CrimsonScope.factoryResetArmedUntil = now + 5
            CrimsonScope.factoryResetFace.Text = "Confirm reset (5s)"
            CrimsonScope.factoryResetInfo.Text = "Click again within five seconds to reset settings and clear all named profiles."
            task.delay(5, function()
                if generation == CrimsonScope.factoryResetGeneration and os.clock() >= CrimsonScope.factoryResetArmedUntil then
                    CrimsonScope.factoryResetArmedUntil = 0
                    if CrimsonScope.factoryResetFace and CrimsonScope.factoryResetFace.Parent then
                        CrimsonScope.factoryResetFace.Text = "Reset all settings"
                    end
                    if CrimsonScope.factoryResetInfo and CrimsonScope.factoryResetInfo.Parent then
                        CrimsonScope.factoryResetInfo.Text = "This clears saved named profiles and auto-load. Click the reset button twice within five seconds to confirm."
                    end
                end
            end)
            return
        end

        CrimsonScope.factoryResetArmedUntil = 0
        CrimsonScope.factoryResetGeneration += 1
        CrimsonScope.factoryResetFace.Text = "Resetting..."
        CrimsonScope.State.Settings.AimAssistEnabled = false
        local aimSetter = CrimsonScope.SwitchSetters["Enable monster aim assist"]
        if aimSetter then
            aimSetter(false, false)
        end
        CrimsonScope.ThirdPersonController.SetEnabled(false, true)
        if CrimsonScope.thirdPersonSwitchSetter then
            CrimsonScope.thirdPersonSwitchSetter(false, false)
        end

        local factoryPreset = {
            Version = 14,
            AutoLoad = false,
            Master = CrimsonScope.FactoryDefaults.Master,
            Categories = table.clone(CrimsonScope.FactoryDefaults.Categories),
            Settings = table.clone(CrimsonScope.FactoryDefaults.Settings),
        }
        factoryPreset.Settings.AutoLoadPreset = false
        factoryPreset.Settings.ThirdPersonEnabled = false
        factoryPreset.Settings.AimAssistEnabled = false
        factoryPreset.Settings.ESPColorOverrides = {}

        if not CrimsonScope.ApplyPreset(factoryPreset) then
            CrimsonScope.factoryResetFace.Text = "Reset all settings"
            CrimsonScope.factoryResetInfo.Text = "Factory reset could not apply. Your saved presets were not cleared."
            return
        end
        if CrimsonScope.Interface.ClearClassificationMemory then
            CrimsonScope.Interface.ClearClassificationMemory()
        end

        CrimsonScope.ProfileLibrary.Profiles = {}
        CrimsonScope.ProfileLibrary.ActiveProfile = nil
        CrimsonScope.ProfileLibrary.AutoLoad = false
        CrimsonScope.State.Settings.AutoLoadPreset = false
        CrimsonScope.selectedProfileName = ""
        CrimsonScope.profileNameInput.Text = ""
        shared.UnfoundCrimsonPreset = factoryPreset
        local presetSaved, presetMessage = CrimsonScope.Storage.WritePersistentPreset(factoryPreset)
        local librarySaved, libraryMessage = CrimsonScope.PersistProfileLibrary()
        CrimsonScope.RefreshSavedProfileList()
        if CrimsonScope.CenterWindow then
            CrimsonScope.CenterWindow(true)
        end
        CrimsonScope.factoryResetFace.Text = "Reset all settings"
        if presetSaved and librarySaved then
            CrimsonScope.factoryResetInfo.Text = "Factory defaults restored and saved. " .. tostring(libraryMessage)
        else
            CrimsonScope.factoryResetInfo.Text = "Defaults restored for this session. Preset: "
                .. tostring(presetMessage) .. " Profile library: " .. tostring(libraryMessage)
        end
    end
)

CrimsonScope.profileJsonInput =  CrimsonScope.UI.New("TextBox", CrimsonScope.namedPresetSection, {
    Size = UDim2.new(1, 0, 0, 86),
    BackgroundColor3 = CrimsonScope.T.Card,
    BorderSizePixel = 0,
    Text = "",
    PlaceholderText = "JSON export appears here. Paste a preset JSON here to import...",
    PlaceholderColor3 = CrimsonScope.T.Dim,
    TextColor3 = CrimsonScope.T.White,
    Font = Enum.Font.Code,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = false,
    ClearTextOnFocus = false,
    MultiLine = true,
    TextTruncate = Enum.TextTruncate.None,
    LayoutOrder = CrimsonScope.UI.Next(),
})
CrimsonScope.UI.Corner(CrimsonScope.profileJsonInput, 8)
CrimsonScope.UI.Stroke(CrimsonScope.profileJsonInput, CrimsonScope.T.Border, 1, 0.55)
CrimsonScope.UI.Pad(CrimsonScope.profileJsonInput, 8, 8, 9, 9)

CrimsonScope.GetClipboardWriter = function()
    return CrimsonScope.Storage.GetExecutorFunction("setclipboard") or CrimsonScope.Storage.GetExecutorFunction("toclipboard")
end

CrimsonScope.ActionButton(CrimsonScope.profileActionRow, "Export JSON", 88, 26, false, function()
    local preset = CrimsonScope.ProfileLibrary.Profiles[CrimsonScope.selectedProfileName]
    if not preset then
        preset = CrimsonScope.CapturePreset()
    end
    local ok, json = pcall(function()
        return CrimsonScope.HttpService:JSONEncode(preset)
    end)
    if not ok then
        CrimsonScope.namedPresetStatus.Text = "Could not encode preset JSON."
        return
    end
    CrimsonScope.profileJsonInput.Text = json
    local clipboard = CrimsonScope.GetClipboardWriter()
    if clipboard then
        local copied, result = pcall(clipboard, json)
        CrimsonScope.namedPresetStatus.Text = copied and "Preset JSON exported and copied." or "Preset JSON placed in the box; clipboard failed: " .. tostring(result)
    else
        CrimsonScope.namedPresetStatus.Text = "Preset JSON placed in the box. Copy it manually."
    end
end)

CrimsonScope.ImportNamedProfile = function(overwriteExisting)
    local ok, decoded = pcall(function()
        return CrimsonScope.HttpService:JSONDecode(CrimsonScope.profileJsonInput.Text)
    end)
    if not ok or type(decoded) ~= "table" then
        CrimsonScope.namedPresetStatus.Text = "Invalid JSON. Paste a valid exported preset."
        return false
    end

    local importedName = CrimsonScope.CleanNamedProfileName(CrimsonScope.profileNameInput.Text)
    if importedName == "" then
        importedName = CrimsonScope.CleanNamedProfileName(type(decoded.ProfileName) == "string" and decoded.ProfileName or "Imported Preset")
    end
    if importedName == "" or #importedName > 28 then
        CrimsonScope.namedPresetStatus.Text = "Imported profile name must contain 1–28 characters."
        return false
    end
    if type(decoded.Categories) ~= "table" or type(decoded.Settings) ~= "table" then
        CrimsonScope.namedPresetStatus.Text = "JSON does not contain a supported Crimson preset."
        return false
    end

    local existingImportKey = CrimsonScope.FindNamedProfileKey(importedName)
    if existingImportKey and overwriteExisting ~= true then
        CrimsonScope.selectedProfileName = existingImportKey
        CrimsonScope.profileNameInput.Text = existingImportKey
        CrimsonScope.namedPresetStatus.Text = "That profile already exists. Select it, then use Overwrite JSON to replace it."
        CrimsonScope.RefreshSavedProfileList()
        return false
    end
    if overwriteExisting == true and not existingImportKey then
        CrimsonScope.namedPresetStatus.Text = "No existing profile with that name. Use Import JSON to add a new profile."
        return false
    end
    if existingImportKey and CrimsonScope.selectedProfileName ~= existingImportKey then
        CrimsonScope.selectedProfileName = existingImportKey
        CrimsonScope.profileNameInput.Text = existingImportKey
        CrimsonScope.namedPresetStatus.Text = "Select the matching profile first, then use Overwrite JSON again."
        CrimsonScope.RefreshSavedProfileList()
        return false
    end
    if not existingImportKey and CrimsonScope.CountNamedProfiles() >= CrimsonScope.Storage.MaxNamedProfiles then
        CrimsonScope.namedPresetStatus.Text = "Preset library is full. Delete a profile before importing."
        return false
    end

    local destinationName = existingImportKey or importedName
    decoded.ProfileName = destinationName
    decoded.SavedAt = os.time()
    CrimsonScope.ProfileLibrary.Profiles[destinationName] = decoded
    CrimsonScope.ProfileLibrary.ActiveProfile = destinationName
    CrimsonScope.selectedProfileName = destinationName
    CrimsonScope.profileNameInput.Text = destinationName
    shared.UnfoundCrimsonPreset = decoded
    CrimsonScope.ApplyPreset(decoded)
    CrimsonScope.ProfileLibrary.AutoLoad = CrimsonScope.State.Settings.AutoLoadPreset
    local persisted, persistMessage = CrimsonScope.PersistProfileLibrary()
    CrimsonScope.RefreshSavedProfileList()
    CrimsonScope.namedPresetStatus.Text = (existingImportKey and "Overwrote and loaded: " or "Imported and loaded: ")
        .. destinationName
        .. (persisted and "  |  " .. persistMessage or "  |  Session only: " .. persistMessage)
    return true
end

CrimsonScope.ActionButton(CrimsonScope.profileActionRow, "Import JSON", 88, 26, true, function()
    CrimsonScope.ImportNamedProfile(false)
end)

CrimsonScope.ActionButton(CrimsonScope.profileActionRow, "Overwrite JSON", 112, 26, false, function()
    CrimsonScope.ImportNamedProfile(true)
end)

CrimsonScope.RefreshSavedProfileList()

end
do

CrimsonScope.UtilitiesPage =  CrimsonScope.Pages.Utilities.Scroll
CrimsonScope.PageHeader(
    CrimsonScope.UtilitiesPage,
    "Utilities",
    "Scanner maintenance and diagnostics."
)

CrimsonScope.utilitySection, CrimsonScope.utilityActions =  CrimsonScope.Section(
    CrimsonScope.UtilitiesPage,
    "SCANNER ACTIONS",
    "Manual controls for the detection engine."
)

CrimsonScope.utilityStatus =  CrimsonScope.Info(
    CrimsonScope.utilitySection,
    "Waiting for the scanner engine to attach...",
    36
)

CrimsonScope.ActionButton(CrimsonScope.utilityActions,"Rescan",76,24,true,function()
    if CrimsonScope.Interface.Rescan then
        CrimsonScope.Interface.Rescan()
        CrimsonScope.utilityStatus.Text = "Workspace rescan queued."
    else
        CrimsonScope.utilityStatus.Text = "Scanner is not attached yet."
    end
end)

CrimsonScope.ActionButton(CrimsonScope.utilityActions,"Clear feed",82,24,false,function()
    CrimsonScope.Interface.ClearDetections()
    CrimsonScope.utilityStatus.Text = "Recent detection feed cleared."
end)

local diagnosticsSection = CrimsonScope.Section(
    CrimsonScope.UtilitiesPage,
    "LIVE DIAGNOSTICS",
    "Current scanner resource usage."
)

CrimsonScope.diagnosticsText =  CrimsonScope.Info(
    diagnosticsSection,
    "Waiting for scanner statistics...",
    112
)

task.spawn(function()
    while CrimsonScope.GUI and CrimsonScope.GUI.Parent do
        if CrimsonScope.Interface.GetScannerStats then
            local ok,stats = pcall(CrimsonScope.Interface.GetScannerStats)
            if ok and type(stats) == "table" then
                CrimsonScope.diagnosticsText.Text = string.format(
                    "Tracked: %d   Main queue: %d   Priority queue: %d\nHighlights: %d / %d own + %d observed game   Labels: %d / %d\nScan: %.0f objects/s   Burst: %.2f ms   Visual: %.2f ms\nCache: %d hits / %d misses   Repairs: %d highlights / %d labels\nFiltered: %d   Queue peak: %d   Overflow events: %d",
                    tonumber(stats.Tracked) or 0,
                    tonumber(stats.Queue) or 0,
                    tonumber(stats.PriorityQueue) or 0,
                    tonumber(stats.Highlights) or 0,
                    tonumber(stats.MaxHighlights) or 120,
                    tonumber(stats.ExternalHighlights) or 0,
                    tonumber(stats.Labels) or 0,
                    tonumber(stats.MaxLabels) or 120,
                    tonumber(stats.ScanRate) or 0,
                    tonumber(stats.LastScanBurstMs) or 0,
                    tonumber(stats.LastUpdateWorkMs) or 0,
                    tonumber(stats.NameCacheHits) or 0,
                    tonumber(stats.NameCacheMisses) or 0,
                    tonumber(stats.HighlightRepairCount) or 0,
                    tonumber(stats.LabelRepairCount) or 0,
                    tonumber(stats.CandidateFilteredCount) or 0,
                    tonumber(stats.QueueHighWatermark) or 0,
                    tonumber(stats.QueueOverflowCount) or 0
                )
            end
        end
        task.wait(2)
    end
end)


do
    local gamepassesPage = CrimsonScope.Pages.Gamepasses.Scroll
    CrimsonScope.PageHeader(gamepassesPage,"Gamepasses","Shop reference from the older Miraheze wiki snapshot.")
    local creditsSection = CrimsonScope.Section(gamepassesPage,"CREDITS","Legacy wiki prices; verify in the live Roblox shop before purchasing.")
    local creditsGrid = CrimsonScope.TileGrid(creditsSection,3,68,5)
    local credits = {
        {"100 CREDITS","40 R$"},
        {"250 CREDITS","75 R$"},
        {"500 CREDITS","145 R$"},
        {"900 CREDITS","290 R$"},
        {"1800 CREDITS","580 R$"},
    }
    for _,item in ipairs(credits) do
        local card = CrimsonScope.UI.New("Frame",creditsGrid,{BackgroundColor3=CrimsonScope.T.Card,BorderSizePixel=0})
        CrimsonScope.UI.Corner(card,8)
        CrimsonScope.UI.Stroke(card,CrimsonScope.T.Border,1,0.55)
        local title = CrimsonScope.UI.Text(card,item[1],11,CrimsonScope.T.White,true)
        title.Position = UDim2.fromOffset(10,10)
        title.Size = UDim2.new(1,-20,0,20)
        local price = CrimsonScope.UI.Text(card,item[2],12,CrimsonScope.T.Amber,true)
        price.Position = UDim2.fromOffset(10,34)
        price.Size = UDim2.new(1,-20,0,20)
    end
    local upgradeSection = CrimsonScope.Section(gamepassesPage,"UPGRADES","Names and listed prices reproduced from the older shop snapshot.")
    local upgradesGrid = CrimsonScope.TileGrid(upgradeSection,2,62,5)
    local upgrades = {
        {"Strong Flashlight","100 R$"},
        {"Private Server Admin","40 R$"},
        {"Remote Terminal","250 R$"},
        {"Entity Detector","250 R$"},
        {"Supply Beacon","60 R$"},
    }
    for _,item in ipairs(upgrades) do
        local card = CrimsonScope.UI.New("Frame",upgradesGrid,{BackgroundColor3=CrimsonScope.T.Card,BorderSizePixel=0})
        CrimsonScope.UI.Corner(card,8)
        CrimsonScope.UI.Stroke(card,CrimsonScope.T.Border,1,0.55)
        local title = CrimsonScope.UI.Text(card,item[1],12,CrimsonScope.T.White,true)
        title.Position = UDim2.fromOffset(12,7)
        title.Size = UDim2.new(1,-24,0,22)
        local price = CrimsonScope.UI.Text(card,item[2],11,CrimsonScope.T.Amber,true)
        price.Position = UDim2.fromOffset(12,32)
        price.Size = UDim2.new(1,-24,0,18)
    end
    CrimsonScope.Info(gamepassesPage,"Source note: these prices come from the exported older Miraheze wiki snapshot, which is not current store verification. This page is informational and does not access or purchase gamepasses.",50)
end

do
    local performancePage = CrimsonScope.Pages.Performance.Scroll
    CrimsonScope.PageHeader(performancePage,"Performance Lab","Live scanner workload, queue health and adaptive workload profiles.")
    local profileSection = CrimsonScope.Section(performancePage,"WORKLOAD PROFILES","Choose an actual preset workload. Manual slider changes in Settings switch the profile to Custom.")
    local profileGrid = CrimsonScope.TileGrid(profileSection,4,42,4)
    for _,profileName in ipairs({"Light","Medium","High","Extreme"}) do
        CrimsonScope.ActionButton(profileGrid,profileName,88,34,false,function()
            if CrimsonScope.Interface.ApplyPerformanceProfile then
                CrimsonScope.Interface.ApplyPerformanceProfile(profileName)
            end
        end)
    end
    local actionsSection, actions = CrimsonScope.Section(performancePage,"SCANNER CONTROLS","Maintenance actions for the currently attached scan engine.")
    local actionStatus = CrimsonScope.Info(actionsSection,"Scanner status is being initialized...",28)
    CrimsonScope.ActionButton(actions,"Rescan Workspace",132,26,true,function()
        if CrimsonScope.Interface.Rescan then
            CrimsonScope.Interface.Rescan()
            actionStatus.Text = "Workspace scan queued."
        else
            actionStatus.Text = "Scanner engine is not attached yet."
        end
    end)
    local diagnosticsSection = CrimsonScope.Section(performancePage,"LIVE PERFORMANCE METRICS","Updates from the running scanner; values are not simulated.")
    local diagnostics = CrimsonScope.Info(diagnosticsSection,"Waiting for scanner telemetry...",190)
    task.spawn(function()
        while CrimsonScope.GUI and CrimsonScope.GUI.Parent do
            local getter = CrimsonScope.Interface.GetScannerStats
            if type(getter)=="function" then
                local ok,stats = pcall(getter)
                if ok and type(stats)=="table" then
                    diagnostics.Text = string.format(
                        [=[Profile: %s   Adaptive: %s (scale %.2f)   Stream guard: %s
Tracked: %d   Creatures: %d   Queues main / priority / expansion: %d / %d / %d
Highlights: %d   Labels: %d   Suppressed scope / overlap / budget / off-screen: %d / %d / %d / %d   Boxes: %d
Scan rate: %.0f/s   Scan burst: %.2f ms   Visual: %.2f ms   EWMA load: %.2f ms   Threat: %.2f ms
Aim: %.2f ms (%d checks / %d rays)   Detector: %.2f ms
Worker errors class / expansion: %d / %d   Queue overflow: %d   Recoveries: %d   Duplicate merges: %d]=],
                        tostring(stats.PerformanceProfile or CrimsonScope.State.Settings.PerformanceProfile),
                        stats.AdaptiveThrottle and "ON" or "OFF",
                        tonumber(stats.AdaptiveScale) or 1,
                        stats.StreamBurstGuard and "ON" or "OFF",
                        tonumber(stats.Tracked) or 0,
                        tonumber(stats.CreatureTargets) or 0,
                        tonumber(stats.Queue) or 0,
                        tonumber(stats.PriorityQueue) or 0,
                        tonumber(stats.ExpansionQueue) or 0,
                        tonumber(stats.Highlights) or 0,
                        tonumber(stats.Labels) or 0,
                        tonumber(stats.LabelScopeSuppressed) or 0,
                        tonumber(stats.LabelOverlapSuppressed) or 0,
                        tonumber(stats.LabelBudgetSuppressed) or 0,
                        tonumber(stats.LabelViewportSuppressed) or 0,
                        tonumber(stats.Boxes) or 0,
                        tonumber(stats.ScanRate) or 0,
                        tonumber(stats.LastScanBurstMs) or 0,
                        tonumber(stats.LastUpdateWorkMs) or 0,
                        tonumber(stats.WorkloadEwmaMs) or 0,
                        tonumber(stats.LastThreatVisualWorkMs) or 0,
                        tonumber(stats.LastAimSearchMs) or 0,
                        tonumber(stats.AimCandidateChecks) or 0,
                        tonumber(stats.AimRaycastChecks) or 0,
                        tonumber(stats.LastEntityDetectorWorkMs) or 0,
                        tonumber(stats.ClassificationErrorCount) or 0,
                        tonumber(stats.ExpansionErrorCount) or 0,
                        tonumber(stats.QueueOverflowCount) or 0,
                        tonumber(stats.OverflowRecoveryCount) or 0,
                        tonumber(stats.DuplicateMergeCount) or 0
                    )
                    actionStatus.Text = "Scanner connected · " .. tostring(stats.EntryCount or stats.Tracked or 0) .. " tracked entries"
                end
            end
            task.wait(1)
        end
    end)
    CrimsonScope.Info(performancePage,"Light is for busy scenes and lower-end devices. Medium is balanced. High expands range and throughput. Extreme raises scan budgets, refresh and target-check limits, plus the largest visual caps. Text overlap protection remains active, and visible-label pairing avoids extra outlines. Adaptive throttling can ease workloads when the client is overloaded. Extreme may reduce FPS on slower devices.",64)
end

CrimsonScope.ApplyUITheme(CrimsonScope.State.Settings.UITheme)
CrimsonScope.ApplyUIDensity(CrimsonScope.State.Settings.UIDensity)
CrimsonScope.ApplyUICorners(CrimsonScope.State.Settings.UICornerRadius)
CrimsonScope.ApplySidebarWidth(CrimsonScope.State.Settings.UISidebarWidth)
CrimsonScope.RefreshUIThemeButtons()
CrimsonScope.RefreshUIDensityButtons()
CrimsonScope.Interface.RefreshEntityDetectorStyleButtons()
CrimsonScope.SelectPage("Dashboard",true)

end

CrimsonScope.MiniButton =  CrimsonScope.UI.New("TextButton",CrimsonScope.GUI,{
    Name = "MiniSquircle",
    AnchorPoint = Vector2.new(0.5,0.5),
    Position = UDim2.fromOffset(70,70),
    Size = UDim2.fromOffset(CrimsonScope.MINI_SIZE,CrimsonScope.MINI_SIZE),
    BackgroundColor3 = CrimsonScope.T.Background,
    BorderSizePixel = 0,
    Text = "",
    AutoButtonColor = false,
    Visible = false,
    ZIndex = 950,
})

CrimsonScope.UI.Corner(CrimsonScope.MiniButton,21)
CrimsonScope.Ring(CrimsonScope.MiniButton,CrimsonScope.T.Red,6,0.86,21,false)

CrimsonScope.MiniStroke =  CrimsonScope.UI.Stroke(CrimsonScope.MiniButton,CrimsonScope.T.BrightRed,1.5,0)

CrimsonScope.MiniLogo =  CrimsonScope.UI.Logo(CrimsonScope.MiniButton,30)
CrimsonScope.MiniLogo.AnchorPoint = Vector2.new(0.5,0.5)
CrimsonScope.MiniLogo.Position = UDim2.fromScale(0.5,0.5)

CrimsonScope.MiniScale =  CrimsonScope.UI.New("UIScale",CrimsonScope.MiniButton,{
    Scale = 1,
})

CrimsonScope.MiniButton.MouseEnter:Connect(function()
    CrimsonScope.UI.MakeTween(CrimsonScope.MiniScale,0.14,Enum.EasingStyle.Quad,{
        Scale = 1.07,
    })

    CrimsonScope.UI.MakeTween(CrimsonScope.MiniStroke,0.14,Enum.EasingStyle.Quad,{
        Thickness = 2.2,
    })
end)

CrimsonScope.MiniButton.MouseLeave:Connect(function()
    CrimsonScope.UI.MakeTween(CrimsonScope.MiniScale,0.16,Enum.EasingStyle.Quad,{
        Scale = 1,
    })

    CrimsonScope.UI.MakeTween(CrimsonScope.MiniStroke,0.16,Enum.EasingStyle.Quad,{
        Thickness = 1.5,
    })
end)

CrimsonScope.ClampMini = function(x,y)
    local half = CrimsonScope.MINI_SIZE/2
    local view = CrimsonScope.Viewport()

    return CrimsonScope.ClampAxis(x,half,view.X),
        CrimsonScope.ClampAxis(y,half,view.Y)
end

CrimsonScope.SetMiniPosition = function(x,y)
    x,y = CrimsonScope.ClampMini(x,y)
    CrimsonScope.MiniButton.Position = UDim2.fromOffset(x,y)
end

CrimsonScope.UIScale.Scale = CrimsonScope.FitScale()

do
    local view = CrimsonScope.Viewport()
    CrimsonScope.SetWindowCenter(view.X/2,view.Y/2)
end

CrimsonScope.CenterWindow = function(animate)
    if CrimsonScope.busy or CrimsonScope.minimized or not CrimsonScope.windowOpen then
        return
    end

    local view = CrimsonScope.Viewport()
    local halfW,halfH = CrimsonScope.WindowHalf(CrimsonScope.UIScale.Scale)
    local x,y = CrimsonScope.ClampCenter(view.X/2,view.Y/2,halfW,halfH)

    CrimsonScope.WinCenter = Vector2.new(x,y)

    if animate and not CrimsonScope.State.Settings.ReducedMotion then
        CrimsonScope.UI.MakeTween(CrimsonScope.Main,0.45,Enum.EasingStyle.Quart,{
            Position = UDim2.fromOffset(x,y),
        })
    else
        CrimsonScope.UI.StopTweens(CrimsonScope.Main)
        CrimsonScope.Main.Position = UDim2.fromOffset(x,y)
    end
end

CrimsonScope.VORTEX_SIZE =  700
CrimsonScope.Vortex =  {}

do
    local middle = CrimsonScope.VORTEX_SIZE/2

    local root = CrimsonScope.UI.New("Frame",CrimsonScope.GUI,{
        Name = "VortexEffect",
        AnchorPoint = Vector2.new(0.5,0.5),
        Position = UDim2.fromOffset(0,0),
        Size = UDim2.fromOffset(CrimsonScope.VORTEX_SIZE,CrimsonScope.VORTEX_SIZE),
        BackgroundTransparency = 1,
        Visible = false,
        ZIndex = 900,
    })

    local spin = CrimsonScope.UI.New("CanvasGroup",root,{
        AnchorPoint = Vector2.new(0.5,0.5),
        Position = UDim2.fromScale(0.5,0.5),
        Size = UDim2.fromScale(1,1),
        BackgroundTransparency = 1,
        GroupTransparency = 1,
    })

    local spinScale = CrimsonScope.UI.New("UIScale",spin,{
        Scale = 1,
    })

    local white = Color3.fromRGB(240,240,248)
    local pink = Color3.fromRGB(255,105,118)
    local dark = Color3.fromRGB(14,9,13)

    local blades = {
        {310,white,3},{260,pink,4},{330,dark,4},
        {280,white,3},{320,pink,4},{250,dark,4},
        {300,white,3},{270,pink,4},{340,dark,4},
    }

    for index,blade in ipairs(blades) do
        local diameter = blade[1]
        local degrees = (index-1)*40
        local phi = math.rad(degrees)

        local ring = CrimsonScope.UI.New("Frame",spin,{
            AnchorPoint = Vector2.new(0.5,0.5),
            Position = UDim2.fromOffset(
                middle+math.cos(phi)*diameter/2,
                middle+math.sin(phi)*diameter/2
            ),
            Size = UDim2.fromOffset(diameter,diameter),
            BackgroundTransparency = 1,
            Rotation = degrees+250,
        })

        CrimsonScope.UI.Corner(ring,diameter)

        local stroke = CrimsonScope.UI.Stroke(ring,blade[2],blade[3],0.05)

        CrimsonScope.UI.New("UIGradient",stroke,{
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0,1),
                NumberSequenceKeypoint.new(0.58,1),
                NumberSequenceKeypoint.new(0.74,0.45),
                NumberSequenceKeypoint.new(0.9,0.05),
                NumberSequenceKeypoint.new(1,0),
            }),
        })
    end

    local core = CrimsonScope.UI.New("Frame",root,{
        AnchorPoint = Vector2.new(0.5,0.5),
        Position = UDim2.fromScale(0.5,0.5),
        Size = UDim2.fromOffset(0,0),
        BackgroundColor3 = Color3.fromRGB(2,2,5),
        BorderSizePixel = 0,
    })

    CrimsonScope.UI.Corner(core,40)

    local coreStroke = CrimsonScope.UI.Stroke(core,CrimsonScope.T.BrightRed,2,0)

    local token = 0

    function CrimsonScope.Vortex.Stop()
        token += 1

        CrimsonScope.UI.StopTweens(spin)
        CrimsonScope.UI.StopTweens(spinScale)
        CrimsonScope.UI.StopTweens(core)

        root.Visible = false
        spin.GroupTransparency = 1
        core.Size = UDim2.fromOffset(0,0)
    end

    function CrimsonScope.Vortex.Play(position,mode)
        CrimsonScope.Vortex.Stop()

        local mine = token

        root.Position = UDim2.fromOffset(position.X,position.Y)
        root.Visible = true
        spin.Rotation = 0
        coreStroke.Transparency = 0

        if mode == "close" then
            spinScale.Scale = 0.2

            CrimsonScope.UI.MakeTween(spin,0.14,Enum.EasingStyle.Quad,{
                GroupTransparency = 0,
            })

            CrimsonScope.UI.MakeTween(spinScale,0.34,Enum.EasingStyle.Quint,{
                Scale = 1,
            })

            CrimsonScope.UI.MakeTween(spin,0.95,Enum.EasingStyle.Linear,{
                Rotation = -420,
            })

            CrimsonScope.UI.MakeTween(core,0.3,Enum.EasingStyle.Back,{
                Size = UDim2.fromOffset(26,26),
            })

            task.delay(0.42,function()
                if token ~= mine then
                    return
                end

                CrimsonScope.UI.MakeTween(spinScale,0.5,Enum.EasingStyle.Quint,{
                    Scale = 0.03,
                },Enum.EasingDirection.In)

                CrimsonScope.UI.MakeTween(spin,0.4,Enum.EasingStyle.Quad,{
                    GroupTransparency = 1,
                },Enum.EasingDirection.In)

                CrimsonScope.UI.MakeTween(core,0.4,Enum.EasingStyle.Quint,{
                    Size = UDim2.fromOffset(0,0),
                },Enum.EasingDirection.In)
            end)
        else
            spinScale.Scale = 0.1
            spin.Rotation = 300

            CrimsonScope.UI.MakeTween(spin,0.12,Enum.EasingStyle.Quad,{
                GroupTransparency = 0,
            })

            CrimsonScope.UI.MakeTween(spinScale,0.4,Enum.EasingStyle.Quint,{
                Scale = 1,
            })

            CrimsonScope.UI.MakeTween(spin,0.9,Enum.EasingStyle.Linear,{
                Rotation = 0,
            })

            CrimsonScope.UI.MakeTween(core,0.22,Enum.EasingStyle.Back,{
                Size = UDim2.fromOffset(18,18),
            })

            task.delay(0.42,function()
                if token ~= mine then
                    return
                end

                CrimsonScope.UI.MakeTween(spinScale,0.5,Enum.EasingStyle.Quad,{
                    Scale = 1.55,
                })

                CrimsonScope.UI.MakeTween(spin,0.42,Enum.EasingStyle.Quad,{
                    GroupTransparency = 1,
                })

                CrimsonScope.UI.MakeTween(core,0.3,Enum.EasingStyle.Quad,{
                    Size = UDim2.fromOffset(0,0),
                })
            end)
        end

        task.delay(1.05,function()
            if token == mine then
                root.Visible = false
            end
        end)
    end
end

CrimsonScope.RefreshViewport = function()
    if CrimsonScope.busy then
        return
    end

    if CrimsonScope.minimized then
        CrimsonScope.SetMiniPosition(
            CrimsonScope.MiniButton.Position.X.Offset,
            CrimsonScope.MiniButton.Position.Y.Offset
        )
    else
        CrimsonScope.UIScale.Scale = CrimsonScope.FitScale()
        CrimsonScope.SetWindowCenter(CrimsonScope.WinCenter.X,CrimsonScope.WinCenter.Y)
    end
end

CrimsonScope.BlackHoleClose = function()
    if CrimsonScope.busy or not CrimsonScope.windowOpen or CrimsonScope.minimized then
        return
    end

    CrimsonScope.busy = true
    CrimsonScope.EndDrag()
    CrimsonScope.UI.StopTweens(CrimsonScope.Main)

    local s = CrimsonScope.FitScale()
    local center = CrimsonScope.WinCenter

    CrimsonScope.UIScale.Scale = s

    if CrimsonScope.State.Settings.ReducedMotion then
        CrimsonScope.UI.MakeTween(CrimsonScope.Surface,0.16,Enum.EasingStyle.Quad,{
            GroupTransparency = 1,
        })

        CrimsonScope.UI.MakeTween(CrimsonScope.UIScale,0.16,Enum.EasingStyle.Quad,{
            Scale = s*0.94,
        })

        CrimsonScope.FadeChrome(0.16)
        task.wait(0.18)
    else

        CrimsonScope.UI.MakeTween(CrimsonScope.Surface,0.26,Enum.EasingStyle.Quad,{
            GroupTransparency = 0.55,
        })

        CrimsonScope.UI.MakeTween(CrimsonScope.Main,0.28,Enum.EasingStyle.Quart,{
            Size = UDim2.fromOffset(CrimsonScope.BASE_W*0.58,CrimsonScope.BASE_H*0.94),
            Rotation = -5,
        })

        task.delay(0.1,function()
            CrimsonScope.Vortex.Play(center,"close")
        end)

        task.wait(0.28)

        CrimsonScope.UI.MakeTween(CrimsonScope.Surface,0.18,Enum.EasingStyle.Quad,{
            GroupTransparency = 1,
        })

        CrimsonScope.UI.MakeTween(CrimsonScope.Main,0.3,Enum.EasingStyle.Quint,{
            Size = UDim2.fromOffset(CrimsonScope.BASE_W*0.07,CrimsonScope.BASE_H*1.14),
            Rotation = -30,
        },Enum.EasingDirection.In)

        CrimsonScope.UI.MakeTween(CrimsonScope.UIScale,0.3,Enum.EasingStyle.Quad,{
            Scale = s*0.82,
        },Enum.EasingDirection.In)

        CrimsonScope.SetCorners(30,0.3,Enum.EasingStyle.Quad)

        task.wait(0.3)

        CrimsonScope.UI.MakeTween(CrimsonScope.Main,0.3,Enum.EasingStyle.Exponential,{
            Size = UDim2.fromOffset(4,4),
            Rotation = 400,
        },Enum.EasingDirection.In)

        CrimsonScope.UI.MakeTween(CrimsonScope.UIScale,0.3,Enum.EasingStyle.Quad,{
            Scale = s*0.5,
        },Enum.EasingDirection.In)

        CrimsonScope.FadeChrome(0.28)

        task.wait(0.3)
    end

    CrimsonScope.Main.Visible = false
    CrimsonScope.ResetMainVisuals()

    CrimsonScope.windowOpen = false
    CrimsonScope.busy = false

    CrimsonScope.RefreshViewport()
end

CrimsonScope.BlackHoleOpen = function()
    if CrimsonScope.busy or CrimsonScope.windowOpen then
        return
    end

    CrimsonScope.busy = true
    CrimsonScope.EndDrag()

    local s = CrimsonScope.FitScale()
    local halfW,halfH = CrimsonScope.WindowHalf(s)
    local x,y = CrimsonScope.ClampCenter(CrimsonScope.WinCenter.X,CrimsonScope.WinCenter.Y,halfW,halfH)

    CrimsonScope.WinCenter = Vector2.new(x,y)

    CrimsonScope.ResetMainVisuals()
    CrimsonScope.HideChromeInstantly()

    CrimsonScope.Main.Position = UDim2.fromOffset(x,y)
    CrimsonScope.Surface.GroupTransparency = 1
    CrimsonScope.windowOpen = true

    if CrimsonScope.State.Settings.ReducedMotion then
        CrimsonScope.UIScale.Scale = s*0.94
        CrimsonScope.Main.Visible = true

        CrimsonScope.UI.MakeTween(CrimsonScope.Surface,0.18,Enum.EasingStyle.Quad,{
            GroupTransparency = 0,
        })

        CrimsonScope.UI.MakeTween(CrimsonScope.UIScale,0.2,Enum.EasingStyle.Quart,{
            Scale = s,
        })

        CrimsonScope.ShowChrome(0.2)
        task.wait(0.22)
    else
        CrimsonScope.Main.Size = UDim2.fromOffset(4,4)
        CrimsonScope.Main.Rotation = -400
        CrimsonScope.UIScale.Scale = s*0.5
        CrimsonScope.SetCorners(30)
        CrimsonScope.Main.Visible = true

        CrimsonScope.Vortex.Play(CrimsonScope.WinCenter,"open")
        task.wait(0.2)

        CrimsonScope.UI.MakeTween(CrimsonScope.Main,0.22,Enum.EasingStyle.Quint,{
            Size = UDim2.fromOffset(CrimsonScope.BASE_W*0.07,CrimsonScope.BASE_H*1.14),
            Rotation = -150,
        })

        CrimsonScope.UI.MakeTween(CrimsonScope.UIScale,0.22,Enum.EasingStyle.Quart,{
            Scale = s*0.82,
        })

        CrimsonScope.ShowChrome(0.3)
        task.wait(0.22)

        CrimsonScope.UI.MakeTween(CrimsonScope.Main,0.52,Enum.EasingStyle.Quart,{
            Size = UDim2.fromOffset(CrimsonScope.BASE_W,CrimsonScope.BASE_H),
        })

        CrimsonScope.UI.MakeTween(CrimsonScope.Main,0.58,Enum.EasingStyle.Back,{
            Rotation = 0,
        })

        CrimsonScope.UI.MakeTween(CrimsonScope.UIScale,0.5,Enum.EasingStyle.Quart,{
            Scale = s,
        })

        CrimsonScope.SetCorners(CrimsonScope.CORNER,0.45,Enum.EasingStyle.Quart)

        task.delay(0.12,function()
            CrimsonScope.UI.MakeTween(CrimsonScope.Surface,0.36,Enum.EasingStyle.Quad,{
                GroupTransparency = 0,
            })
        end)

        task.wait(0.6)
    end

    CrimsonScope.ResetMainVisuals()

    CrimsonScope.busy = false
    CrimsonScope.RefreshViewport()
end

CrimsonScope.MinimizeWindow = function()
    if CrimsonScope.busy or not CrimsonScope.windowOpen or CrimsonScope.minimized then
        return
    end

    CrimsonScope.busy = true
    CrimsonScope.minimized = true

    CrimsonScope.EndDrag()
    CrimsonScope.UI.StopTweens(CrimsonScope.Main)

    local s = CrimsonScope.FitScale()
    local miniX,miniY = CrimsonScope.ClampMini(CrimsonScope.WinCenter.X,CrimsonScope.WinCenter.Y)
    local reduced = CrimsonScope.State.Settings.ReducedMotion

    CrimsonScope.UIScale.Scale = s

    CrimsonScope.UI.MakeTween(CrimsonScope.Surface,0.16,Enum.EasingStyle.Quad,{
        GroupTransparency = 1,
    })

    CrimsonScope.SetCorners(21/s,0.32,Enum.EasingStyle.Quart)

    CrimsonScope.UI.MakeTween(CrimsonScope.Main,0.34,Enum.EasingStyle.Quart,{
        Size = UDim2.fromOffset(CrimsonScope.MINI_SIZE/s,CrimsonScope.MINI_SIZE/s),
        Position = UDim2.fromOffset(miniX,miniY),
        Rotation = reduced and 0 or 90,
    })

    task.wait(0.36)

    CrimsonScope.Main.Visible = false
    CrimsonScope.ResetMainVisuals()

    CrimsonScope.MiniButton.Position = UDim2.fromOffset(miniX,miniY)
    CrimsonScope.MiniButton.Visible = true

    CrimsonScope.UI.StopTweens(CrimsonScope.MiniScale)
    CrimsonScope.MiniScale.Scale = 0.88

    CrimsonScope.UI.MakeTween(CrimsonScope.MiniScale,0.3,Enum.EasingStyle.Back,{
        Scale = 1,
    })

    CrimsonScope.busy = false
end

CrimsonScope.RestoreWindow = function()
    if CrimsonScope.busy or not CrimsonScope.minimized then
        return
    end

    CrimsonScope.busy = true
    CrimsonScope.minimized = false

    CrimsonScope.EndDrag()

    local s = CrimsonScope.FitScale()
    local reduced = CrimsonScope.State.Settings.ReducedMotion
    local fromX = CrimsonScope.MiniButton.Position.X.Offset
    local fromY = CrimsonScope.MiniButton.Position.Y.Offset

    local halfW,halfH = CrimsonScope.WindowHalf(s)
    local x,y = CrimsonScope.ClampCenter(fromX,fromY,halfW,halfH)

    CrimsonScope.WinCenter = Vector2.new(x,y)

    CrimsonScope.ResetMainVisuals()

    CrimsonScope.Main.Size = UDim2.fromOffset(CrimsonScope.MINI_SIZE/s,CrimsonScope.MINI_SIZE/s)
    CrimsonScope.Main.Position = UDim2.fromOffset(fromX,fromY)
    CrimsonScope.Main.Rotation = reduced and 0 or -90
    CrimsonScope.Surface.GroupTransparency = 1

    CrimsonScope.SetCorners(21/s)

    CrimsonScope.Main.Visible = true
    CrimsonScope.MiniButton.Visible = false

    CrimsonScope.UI.MakeTween(CrimsonScope.Main,0.5,Enum.EasingStyle.Quart,{
        Size = UDim2.fromOffset(CrimsonScope.BASE_W,CrimsonScope.BASE_H),
        Position = UDim2.fromOffset(x,y),
    })

    CrimsonScope.UI.MakeTween(CrimsonScope.Main,0.52,Enum.EasingStyle.Back,{
        Rotation = 0,
    })

    CrimsonScope.SetCorners(CrimsonScope.CORNER,0.45,Enum.EasingStyle.Quart)

    task.delay(0.14,function()
        CrimsonScope.UI.MakeTween(CrimsonScope.Surface,0.34,Enum.EasingStyle.Quad,{
            GroupTransparency = 0,
        })
    end)

    task.wait(0.54)

    CrimsonScope.ResetMainVisuals()

    CrimsonScope.busy = false
    CrimsonScope.RefreshViewport()
end

CrimsonScope.DragHandle.InputBegan:Connect(function(input)
    if not CrimsonScope.UI.IsPointerDown(input) then
        return
    end

    if CrimsonScope.busy or not CrimsonScope.windowOpen or CrimsonScope.minimized then
        return
    end

    CrimsonScope.UI.StopTweens(CrimsonScope.Main)
    CrimsonScope.BeginDrag("main",input,CrimsonScope.WinCenter)
end)

CrimsonScope.MiniButton.InputBegan:Connect(function(input)
    if not CrimsonScope.UI.IsPointerDown(input) then
        return
    end

    if CrimsonScope.busy or not CrimsonScope.minimized then
        return
    end

    CrimsonScope.BeginDrag(
        "mini",
        input,
        Vector2.new(
            CrimsonScope.MiniButton.Position.X.Offset,
            CrimsonScope.MiniButton.Position.Y.Offset
        )
    )

    CrimsonScope.UI.MakeTween(CrimsonScope.MiniScale,0.08,Enum.EasingStyle.Quad,{
        Scale = 0.94,
    })
end)

CrimsonScope.UI.Connect(CrimsonScope.UIS.InputChanged,function(input)
    if not CrimsonScope.Drag.Kind or not CrimsonScope.UI.IsPointerMove(input) then
        return
    end

    if input.UserInputType == Enum.UserInputType.Touch
        and input ~= CrimsonScope.Drag.Input then
        return
    end

    local pointer = Vector2.new(input.Position.X,input.Position.Y)

    if CrimsonScope.Drag.Kind == "slider" then
        if CrimsonScope.Drag.Slider then
            CrimsonScope.Drag.Slider.FromPointer(pointer.X)
        end

        return
    end

    local delta = pointer-CrimsonScope.Drag.Start

    if delta.Magnitude > 4 then
        CrimsonScope.Drag.Moved = true
    end

    if not CrimsonScope.Drag.Moved then
        return
    end

    if CrimsonScope.Drag.Kind == "main" then
        if CrimsonScope.windowOpen and not CrimsonScope.minimized and not CrimsonScope.busy then
            CrimsonScope.SetWindowCenter(
                CrimsonScope.Drag.Origin.X+delta.X,
                CrimsonScope.Drag.Origin.Y+delta.Y
            )
        end
    elseif CrimsonScope.Drag.Kind == "mini" then
        CrimsonScope.SetMiniPosition(
            CrimsonScope.Drag.Origin.X+delta.X,
            CrimsonScope.Drag.Origin.Y+delta.Y
        )
    end
end)

CrimsonScope.UI.Connect(CrimsonScope.UIS.InputEnded,function(input)
    if not CrimsonScope.Drag.Kind then
        return
    end

    local isMouse = input.UserInputType == Enum.UserInputType.MouseButton1

    local isTouch = input.UserInputType == Enum.UserInputType.Touch
        and input == CrimsonScope.Drag.Input

    if not (isMouse or isTouch) then
        return
    end

    local kind = CrimsonScope.Drag.Kind
    local moved = CrimsonScope.Drag.Moved

    CrimsonScope.EndDrag()

    if kind == "mini" then
        CrimsonScope.UI.MakeTween(CrimsonScope.MiniScale,0.18,Enum.EasingStyle.Back,{
            Scale = 1,
        })

        if not moved then
            CrimsonScope.RestoreWindow()
        end
    end
end)

CrimsonScope.Minimize.Activated:Connect(function()
    CrimsonScope.MinimizeWindow()
end)

CrimsonScope.Close.Activated:Connect(function()
    CrimsonScope.BlackHoleClose()
end)

CrimsonScope.ToggleVisibility = function()
    if CrimsonScope.minimized then
        CrimsonScope.RestoreWindow()
    elseif CrimsonScope.windowOpen then
        CrimsonScope.BlackHoleClose()
    else
        CrimsonScope.BlackHoleOpen()
    end
end

CrimsonScope.UI.Connect(CrimsonScope.UIS.InputBegan,function(input,processed)
    if processed then
        return
    end

    if input.KeyCode == Enum.KeyCode.F1 then
        CrimsonScope.ToggleVisibility()
    end
end)

CrimsonScope.cameraConnection = nil

CrimsonScope.BindCamera = function(camera)
    if CrimsonScope.cameraConnection then
        CrimsonScope.cameraConnection:Disconnect()
        for index = #CrimsonScope.Connections, 1, -1 do
            if CrimsonScope.Connections[index] == CrimsonScope.cameraConnection then
                table.remove(CrimsonScope.Connections, index)
                break
            end
        end
        CrimsonScope.cameraConnection = nil
    end

    if camera then
        CrimsonScope.cameraConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(
            CrimsonScope.RefreshViewport
        )

        CrimsonScope.Connections[#CrimsonScope.Connections+1] = CrimsonScope.cameraConnection
    end
end

CrimsonScope.UI.Connect(CrimsonScope.Workspace:GetPropertyChangedSignal("CurrentCamera"),function()
    CrimsonScope.BindCamera(CrimsonScope.Workspace.CurrentCamera)
    CrimsonScope.RefreshViewport()
end)

CrimsonScope.BindCamera(CrimsonScope.Workspace.CurrentCamera)

CrimsonScope.Interface.Toggle = CrimsonScope.ToggleVisibility

CrimsonScope.Interface.Open = function()
    if CrimsonScope.minimized then
        CrimsonScope.RestoreWindow()
    elseif not CrimsonScope.windowOpen then
        CrimsonScope.BlackHoleOpen()
    end
end

CrimsonScope.Interface.Close = function()
    if not CrimsonScope.minimized then
        CrimsonScope.BlackHoleClose()
    end
end

CrimsonScope.Interface.SetCategory = function(name,value)
    local setter = CrimsonScope.CategorySetters[name]

    if setter then
        setter(value)
    end
end

CrimsonScope.Interface.Destroy = function()
    for _,connection in ipairs(CrimsonScope.Connections) do
        connection:Disconnect()
    end

    table.clear(CrimsonScope.Connections)

    if CrimsonScope.GUI then
        CrimsonScope.GUI:Destroy()
    end

    if shared.UnfoundGUI == CrimsonScope.Interface then
        shared.UnfoundGUI = nil
    end
end

shared.UnfoundGUI = CrimsonScope.Interface

print("[UNFOUND GUI] Crimson v4.2.0 redesigned interface loaded.")
print("[UNFOUND GUI] F1 = Black-hole close / reopen")
print("[UNFOUND GUI] Minimize = Squircle")
print("[UNFOUND GUI] Window and squircle dragging are screen-bounded.")
print("[UNFOUND GUI] v4.2.0 interface ready; scanner + threat tools attach below.")

CrimsonScope.AttachScannerEngine = function()
    local EngineScope = {}
    EngineScope.CollectionService =  game:GetService("CollectionService")
    EngineScope.Engine =  {
        Stopped = false,
        Entries = {},
        EntryList = {},
        EntryIndex = setmetatable({}, {__mode = "k"}),
        BillboardEntries = setmetatable({}, {__mode = "k"}),
        LabelCandidateEntries = {},
        LabelCandidateIndex = setmetatable({}, {__mode = "k"}),
        HighlightEntries = {},
        HighlightIndex = setmetatable({}, {__mode = "k"}),
        VisualPriorityQueue = {},
        VisualPriorityHead = 1,
        VisualPriorityTail = 0,
        VisualPriorityQueued = setmetatable({}, {__mode = "k"}),
        CreatureEntryList = {},
        CreatureEntryIndex = setmetatable({}, {__mode = "k"}),
        ItemEntryList = {},
        ItemEntryIndex = setmetatable({}, {__mode = "k"}),
        ItemIndicatorCursor = 1,
        VisualCursor = 1,
        EntityCounts = {},
        Queue = {},
        Head = 1,
        Tail = 0,
        PriorityQueue = {},
        PriorityHead = 1,
        PriorityTail = 0,
        PriorityBurstCount = 0,
        ExpansionQueue = {},
        ExpansionHead = 1,
        ExpansionTail = 0,
        Queued = setmetatable({}, {__mode = "k"}),
        Scanned = setmetatable({}, {__mode = "k"}),
        CandidatePrefilter = setmetatable({}, {__mode = "k"}),
        Expanded = setmetatable({}, {__mode = "k"}),
        Watched = setmetatable({}, {__mode = "k"}),
        WatchConnections = setmetatable({}, {__mode = "k"}),
        ObjectValueTargets = setmetatable({}, {__mode = "k"}),
        DescendantEntries = setmetatable({}, {__mode = "k"}),
        RigCache = setmetatable({}, {__mode = "k"}),
        NameCandidateCache = setmetatable({}, {__mode = "k"}),
        NameCacheDependents = setmetatable({}, {__mode = "k"}),
        PlayerCharacters = setmetatable({}, {__mode = "k"}),
        Connections = {},
        QueueOverflowed = false,
        ScanRunning = false,
        OverflowRecoveryCount = 0,
        StartScheduled = false,
        ScannedCount = 0,
        Highlights = 0,
        HighlightPool = {},
        HighlightReuseCount = 0,
        HighlightRecycleCount = 0,
        ExternalHighlights = 0,
        ExternalHighlightSeen = setmetatable({}, {__mode = "k"}),
        -- Existing game highlights are counted during the regular scan and by streaming events.
        Labels = 0,
        Boxes = 0,
        ThreatVisualCursor = 1,
        EntityDetectorCursor = 1,
        LastThreatVisualUpdate = 0,
        ScanRate = 0,
        LastUpdateWorkMs = 0,
        EffectiveScanBatch = 0,
        EffectiveScanBudgetMs = 0,
        EffectiveScanDelayMs = 0,
        EffectiveUpdateBatch = 0,
        QueueHighWatermark = 0,
        PriorityQueueHighWatermark = 0,
        ExpansionQueueHighWatermark = 0,
        QueueOverflowCount = 0,
        CandidateFilteredCount = 0,
        CandidateAcceptedCount = 0,
        NameCacheHits = 0,
        NameCacheMisses = 0,
        NameCacheInvalidations = 0,
        HighlightCreateCount = 0,
        HighlightDestroyCount = 0,
        HighlightRepairCount = 0,
        LabelCreateCount = 0,
        LabelDestroyCount = 0,
        LabelRepairCount = 0,
        LastScanBurstMs = 0,
        LastRebalanceWorkMs = 0,
        LastRebalanceCandidates = 0,
        LastCrowdedLabelsSuppressed = 0,
        LastLabelScopeSuppressed = 0,
        LastLabelOverlapSuppressed = 0,
        LastLabelBudgetSuppressed = 0,
        LastLabelViewportSuppressed = 0,
        LastThreatVisualWorkMs = 0,

        UnknownReview = {},
        UnknownReviewSeen = setmetatable({}, {__mode = "k"}),
        UnknownReviewTotal = 0,
        UnknownReviewTrimmed = 0,
        ClassificationMethodCounts = {},
        DuplicateMergeCount = 0,
        MemoryMatchCount = 0,
        EntityDetectorLastAlerts = setmetatable({}, {__mode = "k"}),
        EntityDetectorPulseCount = 0,
        EntityDetectorAlertCount = 0,
        EntityDetectorLastPulse = 0,
        EntityDetectorLastTarget = nil,
        AimAssistLastTarget = nil,
        AimAssistNextAcquire = 0,
        AimAssistCachedEntry = nil,
        AimAssistCachedHead = nil,
        AimAssistCursor = 1,
        AimCandidateChecks = 0,
        AimRaycastChecks = 0,
        LastAimSearchMs = 0,
        EntityDetectorCandidatesChecked = 0,
        LastEntityDetectorWorkMs = 0,
        ThreatCandidatesChecked = 0,
        AdaptiveScale = 1,
        WorkloadEwmaMs = 0,
        ClassificationErrorCount = 0,
        ExpansionErrorCount = 0,
        LastClassificationError = nil,
        LastExpansionError = nil,
        LastAimStatusMessage = nil,
    }

    EngineScope.RuntimeProfileTuning =  {
        Light = {
            AimAcquireInterval = 0.18,
            AimCandidateLimit = 80,
            AimRaycastLimit = 6,
            DetectorInterval = 0.85,
            DetectorCandidateLimit = 72,
            ThreatVisualInterval = 0.34,
            ThreatCandidateLimit = 72,
        },
        Medium = {
            AimAcquireInterval = 0.12,
            AimCandidateLimit = 144,
            AimRaycastLimit = 10,
            DetectorInterval = 0.55,
            DetectorCandidateLimit = 128,
            ThreatVisualInterval = 0.25,
            ThreatCandidateLimit = 128,
        },
        High = {
            AimAcquireInterval = 0.075,
            AimCandidateLimit = 240,
            AimRaycastLimit = 18,
            DetectorInterval = 0.32,
            DetectorCandidateLimit = 208,
            ThreatVisualInterval = 0.16,
            ThreatCandidateLimit = 208,
        },
        Extreme = {
            AimAcquireInterval = 0.05,
            AimCandidateLimit = 320,
            AimRaycastLimit = 28,
            DetectorInterval = 0.20,
            DetectorCandidateLimit = 320,
            ThreatVisualInterval = 0.10,
            ThreatCandidateLimit = 320,
        },
    }

    EngineScope.GetRuntimeProfileTuning = function()
        local profile = CrimsonScope.State.Settings.PerformanceProfile
        local preset = EngineScope.RuntimeProfileTuning[profile]
        local base
        if preset then
            base = preset
        else
            -- Custom follows all live workload controls rather than silently
            -- behaving like Medium after the user tunes a slider.
            local visualBatch = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.UpdateBatchSize) or 32), 10, 80)
            local scanBatch = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.ScanBatchSize) or 24), 10, 100)
            local refresh = math.clamp(tonumber(CrimsonScope.State.Settings.RefreshRate) or 8, 1, 30)
            local strength = math.clamp((visualBatch - 10) / 70, 0, 1)
            local scanStrength = math.clamp((scanBatch - 10) / 90, 0, 1)
            base = {
                AimAcquireInterval = 0.18 - (0.12 * strength),
                AimCandidateLimit = math.clamp(math.floor(visualBatch * 2.8 + scanStrength * 100), 64, 320),
                AimRaycastLimit = math.clamp(math.floor(6 + visualBatch * 0.28), 6, 28),
                DetectorInterval = 0.85 - (0.60 * strength),
                DetectorCandidateLimit = math.clamp(math.floor(visualBatch * 2.7 + scanStrength * 90), 64, 320),
                ThreatVisualInterval = math.clamp(1 / math.max(3, refresh), 0.10, 0.36),
                ThreatCandidateLimit = math.clamp(math.floor(visualBatch * 2.7 + scanStrength * 90), 64, 320),
            }
        end

        local scale = CrimsonScope.State.Settings.AdaptiveThrottle
            and math.clamp(tonumber(EngineScope.Engine.AdaptiveScale) or 1, 0.62, 1.08)
            or 1
        local candidateScale = math.clamp(0.72 + scale * 0.28, 0.88, 1.02)
        return {
            AimAcquireInterval = base.AimAcquireInterval / scale,
            AimCandidateLimit = math.max(48, math.floor(base.AimCandidateLimit * candidateScale)),
            AimRaycastLimit = math.max(4, math.floor(base.AimRaycastLimit * candidateScale)),
            DetectorInterval = base.DetectorInterval / scale,
            DetectorCandidateLimit = math.max(48, math.floor(base.DetectorCandidateLimit * candidateScale)),
            ThreatVisualInterval = base.ThreatVisualInterval / scale,
            ThreatCandidateLimit = math.max(48, math.floor(base.ThreatCandidateLimit * candidateScale)),
        }
    end

    EngineScope.MAX_QUEUE =  20000
    EngineScope.MAX_PRIORITY_QUEUE =  4000
    EngineScope.MAX_EXPANSION_JOBS =  6000
    -- Roblox's client Highlight rendering ceiling is approximately 255; keep a little headroom for external Highlights.
    EngineScope.MAX_TOTAL_HIGHLIGHTS =  255
    EngineScope.HARD_MAX_LABELS =  160
    EngineScope.HARD_MAX_HIGHLIGHTS =  300
    EngineScope.LABEL_INTERVAL =  0.55
    EngineScope.DISTANCE_HYSTERESIS_MIN =  15
    EngineScope.DISTANCE_HYSTERESIS_MAX =  150
    -- Keep disabled visuals warm briefly while streaming/range boundaries settle.
    -- Instances removed from Workspace are still cleaned immediately by DescendantRemoving.
    -- Keep disabled Highlight instances warm while an item is merely outside the draw range.
    -- This avoids destroy/recreate churn when the player crosses the distance boundary.
    EngineScope.OUT_OF_RANGE_VISUAL_GRACE =  15.0
    EngineScope.MISSING_PART_VISUAL_GRACE =  2.5

    EngineScope.GetCategoryMaxDistance = function(category)
        if category == "Locations" then
            return math.clamp(tonumber(CrimsonScope.State.Settings.LocationMaxDistance) or 6000, 250, 10000)
        end
        return math.clamp(tonumber(CrimsonScope.State.Settings.MaxDistance) or 2000, 50, 5000)
    end

    EngineScope.GetMaxLabels = function()
        return math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.MaxLabels) or 42), 8, EngineScope.HARD_MAX_LABELS)
    end

    EngineScope.GetMaxHighlights = function()
        return math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.MaxHighlights) or 180), 12, EngineScope.HARD_MAX_HIGHLIGHTS)
    end

    EngineScope.GetFillTransparency = function()
        if CrimsonScope.State.Settings.OutlineOnly then
            return 1
        end
        local opacity = math.clamp(tonumber(CrimsonScope.State.Settings.FillOpacity) or 16, 5, 35) / 100
        return 1 - opacity
    end

    EngineScope.EntityAliases =  {
        "Infected", "Husk", "Watcher", "Bacteria", "Skinwalker", "Worker",
        "Mourner", "Small Spider", "Spider", "Big Spider",
        "The Eye", "The Ceiling", "The Guest", "The Statue", "The Swarm",
        "E-01", "E-02", "E-03", "E-04", "E-05", "E-06", "E-07", "E-08", "E-09", "E-10",
        "Arachia", "Broodmother", "Swarmling", "Ceiling Crawler",
        "Impersonator", "Jumper", "Sick Ones", "Smiling Figure", "Webbing Creatures",
        "Dumb Zombies", "4-armed creature", "Big Eye Monster", "Roof Crawler",
        "Imposter", "Mimic", "The Webber", "The Broodmother",
    }

    EngineScope.EntityCanonicalByAlias =  {
        ["e 01"] = "Infected", ["e 02"] = "Husk", ["e 03"] = "Watcher",
        ["e 04"] = "Bacteria", ["e 05"] = "Skinwalker", ["e 06"] = "Worker",
        ["e 07"] = "Mourner", ["e 08"] = "Small Spider", ["e 09"] = "Spider", ["e 10"] = "Big Spider",
        ["the eye"] = "Watcher", ["the ceiling"] = "Bacteria", ["the guest"] = "Skinwalker",
        ["the statue"] = "Mourner", ["the swarm"] = "Small Spider",
        ["dumb zombies"] = "Infected", ["4 armed creature"] = "Husk",
        ["big eye monster"] = "Watcher", ["roof crawler"] = "Bacteria",
        ["imposter"] = "Skinwalker", ["mimic"] = "Skinwalker",
        ["the webber"] = "Arachia", ["the broodmother"] = "Broodmother",
    }
    EngineScope.CanonicalizeCreatureAlias = function(alias)
        if type(alias) ~= "string" or alias == "" then return alias end
        local key = string.lower(alias):gsub("[^%w]+", " "):gsub("%s+", " ")
        key = key:match("^%s*(.-)%s*$") or key
        return EngineScope.EntityCanonicalByAlias[key] or alias
    end

    EngineScope.KnownEntityNames =  {}
    for _, name in ipairs(EngineScope.EntityAliases) do
        EngineScope.KnownEntityNames[name] = true
        EngineScope.Engine.EntityCounts[name] = 0
    end
    for _, name in ipairs({"Infected", "Husk", "Watcher", "Bacteria", "Skinwalker", "Worker", "Mourner", "Small Spider", "Spider", "Big Spider", "Arachia", "Broodmother", "Swarmling", "Ceiling Crawler", "Impersonator", "Jumper", "Sick Ones", "Smiling Figure", "Webbing Creatures", "Unidentified Creature"}) do
        EngineScope.KnownEntityNames[name] = true
        EngineScope.Engine.EntityCounts[name] = EngineScope.Engine.EntityCounts[name] or 0
    end

    EngineScope.NPCHints =  {
        "NPC", "Enemy", "Monster", "Creature", "Hostile", "Mutant",
        "Zombie", "Infected", "Worker", "Guard", "Soldier", "Entity",
    }
    EngineScope.NonHostileEntityHints =  {
        "Merchant", "Trader", "Vendor", "Shopkeeper", "Barterer",
        "Friendly", "Civilian", "Safe NPC", "Quest Giver",
    }
    EngineScope.NonHostileEntityAttributes =  {
        IsMerchant = true, IsVendor = true, IsTrader = true, IsShopkeeper = true,
        IsFriendly = true, IsNeutral = true, IsNonHostile = true,
        IsQuestGiver = true, SafeNPC = true, NoCombat = true, AimAssistExcluded = true,
        ismerchant = true, isvendor = true, istrader = true, isshopkeeper = true,
        isfriendly = true, isneutral = true, isnonhostile = true,
        isquestgiver = true, safenpc = true, nocombat = true, aimassistexcluded = true,
    }
    EngineScope.NonHostileEntityTags =  {
        merchant = true, trader = true, vendor = true, shopkeeper = true,
        friendly = true, friendlynpc = true, safenpc = true,
        nonhostile = true, nocombat = true, questgiver = true,
    }

    EngineScope.ItemAliases =  {
        Weapons = {
            "Baseball Bat", "Crowbar", "Glock 19", "GP X-Calibur", "Hatchet",
            "Hunting Knife", "Karambit", "Katana", "Knife", "M249",
            "M4 Carbine", "Mac-10", "Machete", "MP5", "Para Ordnance 1911",
            "Remington 870", "Velshot Y4K", "SIG SG 553", "Mer & Ker",
            "Flamethrower", "Molotov", "Noise Grenade", "Nail Bat", "Spike Grenade",
            "Pipe Bomb", "Flashbang", "EMP Grenade", "Gas Grenade",
            "Weapon", "Weapons", "Gun", "Guns", "Pistol", "Rifle", "Shotgun",
            "Revolver", "SMG", "Sniper", "Firearm", "Crossbow",
            "Melee", "Melee Weapon", "Melee Weapons", "Bat", "Baton",
            "Pipe", "Pipe Wrench", "Sledgehammer", "Hammer", "Axe",
            "Fire Axe", "Wood Axe", "Combat Knife", "Tactical Knife",
            "Combat Dagger", "Dagger", "Cleaver", "Shovel", "Spear",
        },
        Ammo = {
            "Heavy Ammo", "Light Ammo", "Medium Ammo", "Shotgun Ammo", "Ammo",
            "Ammunition", "Bullet", "Bullets", "Cartridge", "Shell", "Magazine", "Mag",
        },
        Armor = {
            "Assault Helmet", "Combat Helmet", "Heavy Vest", "Helmet",
            "Plate Carrier", "Tactical Vest", "Armor", "Armour", "Vest",
            "Kevlar", "Chestplate",
        },
        Hazmat = {
            "Level A Hazmat Suit", "Level B Hazmat Suit", "Level C Hazmat Suit",
            "Full Chemical Protective Suit", "Chemical Protection Suit",
            "Chemical Protective Suit", "Biohazard Protective Suit",
            "Radiation Protection Suit", "Decontamination Suit",
            "Hazmat Protective Suit", "Hazmat Suit", "Hazmat Coverall",
            "Biohazard Suit", "Radiation Suit", "NBC Suit", "CBRN Suit",
            "Gas Protection Suit", "Gas Suit", "Protective Coverall",
            "Chemical Suit", "Containment Suit", "Hazmat Gear", "Hazmat",
        },
        Shields = {

            "Police Riot Shield", "SWAT Riot Shield", "Heavy Riot Shield",
            "Riot Shield", "Riot Shields", "RiotShield", "Riot_Shield",
            "Ballistic Riot Shield", "Ballistic Shield", "Ballistic Shields",
            "Portable Ballistic Shield", "Tactical Ballistic Shield",
            "Tactical Shield", "Tactical Shields", "Combat Shield",
            "Heavy Shield", "Police Shield", "SWAT Shield", "Security Shield",
            "Portable Shield", "Tower Shield", "Bulletproof Shield",
            "Protective Shield", "Defensive Shield", "Guard Shield",
            "Shield Tool", "Shield Item", "Shields", "Shield",
        },

        Backpacks = {
            "Large Military Backpack", "Large Tactical Backpack", "Large Backpack",
            "Backpack Large", "Backpack - Large", "Large Pack", "Large Rucksack",
            "Large Hiking Backpack", "Large Expedition Backpack", "Large Capacity Backpack",
            "Medium Military Backpack", "Medium Tactical Backpack", "Medium Backpack",
            "Backpack Medium", "Backpack - Medium", "Medium Pack", "Medium Rucksack",
            "Medium Hiking Backpack", "Standard Backpack", "Regular Backpack",
            "Small Military Backpack", "Small Tactical Backpack", "Small Backpack",
            "Backpack Small", "Backpack - Small", "Small Pack", "Small Rucksack",
            "Mini Backpack", "Compact Backpack", "Daypack",
            "Backpack", "Backpacks", "Rucksack", "Knapsack", "Pack",
        },
        Terminals = {
            "Private Server Admin Terminal", "Admin Terminal", "Administrative Terminal",
            "Control Terminal", "Security Terminal", "Computer Terminal",
            "Command Terminal", "Operations Terminal", "Maintenance Terminal",
            "Network Terminal", "Data Terminal", "Access Terminal",
            "Terminal Console", "Terminal Station",
        },
        ["Old PCs"] = {
            "Old Desktop Computer", "Old Desktop PC", "Old Computer",
            "Old PC Workstation", "Old PC", "OldPC", "Legacy Computer",
            "Legacy PC", "Vintage Computer", "CRT Computer", "CRT PC",
            "Old Workstation", "Desktop Computer (Old)",
        },
        Food = {
            "Apple", "Bread", "Cake", "Energy Bar", "Mysterious Nugget",
            "Orange", "Potato", "Food", "Ration", "Meal", "Meat",
            "Canned Food", "Beans", "Snack", "Sandwich", "Hot Dog",
            "Canned Beans", "Jerky", "MRE", "Rations", "Chocolate", "Cookie",
            "Cracker", "Fruit", "Vegetable", "Cooked Meat",
        },
        Drinks = {
            "Bottomless Canteen", "Coffee", "Milk", "Soda", "Water", "Drink",
            "Juice", "Cola", "Energy Drink", "Beverage", "Canteen", "Water Bottle",
            "Bottle of Water", "Water Canteen", "Sports Drink", "Soft Drink",
            "Energy Beverage", "Tea", "Coffee Cup", "Drink Bottle", "Flask",
        },
        QuestItems = {
            "Light Switch", "Light Switches", "LightSwitch", "LightSwitches",
            "Switch Panel", "Wall Switch", "Power Switch",
            "Breacher", "Breachers", "Breach Tool", "Breach Charge", "Breacher Charge",
            "Door Breacher", "Breach Device", "Breach Tool Kit",
            "StoryClue", "StoryClues", "Story Clue", "Story Clues", "Story Item",
            "Confidential File", "Confidential Files", "Confidential Document",
            "Classified File", "Classified Document",
            "Note", "Notes", "Story Note", "Handwritten Note", "Research Note",
            "Document", "Documents", "Paper Clue", "Letter",
            "Cassette", "Cassettes", "Audio Cassette", "Audio Cassettes",
            "Cassette Tape", "Cassette Tapes", "Audio Tape", "Recording Tape",
            "Tape Recording", "Voice Recording", "Evidence Tape",
        },
        Adrenaline = {
            "Adrenaline Injector", "Adrenaline", "Adrenaline Shot", "Adrenaline Syringe",
        },
        Medical = {
            "Bandage", "Medkit", "Syringe", "Medical", "Medicine",
            "First Aid", "Gauze", "Painkiller", "Antibiotic",
        },

        MycoStim = {
            "MycoStim", "Myco Stim", "Myco-Stim", "MycoStim Vial",
            "MycoStim Capsule", "MycoStim Canister", "MycoStim Injector",
            "MycoStim Dose", "MycoStim Sample", "Myco Stimulator",
        },

        Crafting = {
            "Scrap Metal", "Metal Scrap", "Scrapmetal", "Scrap",
            "Nails", "Nail Bundle", "Box of Nails", "Nail",
            "Gunpowder", "Gun Powder",
            "Wood Planks", "Wood Plank", "Plank Bundle", "Planks", "Plank",
            "Electronic Wire", "Electrical Wire", "Electronics Wire", "Wiring",
            "Circuit Boards", "Circuit Board", "Battery Pack", "Batteries", "Battery",
            "Light Bulbs", "Light Bulb", "Bulb",
            "Glass Bottles", "Glass Bottle",
            "Fuel Cans", "Fuel Can", "Jerry Can", "Fuel Canister",
            "Bandages", "Bandage", "Syringes", "Syringe",
        },
        Resources = {
            "Barbed Wire", "Battery", "Batteries", "Cart Axle", "Cart Handle", "Cart Wheel",
            "Circuit Board", "Circuit Boards", "Fungal Sample", "Glowstick", "Spray Can", "Stick",
            "Supplies Caller", "Supply Box", "Wood Plank", "Wood Planks", "Scrap Metal", "Metal Scrap",
            "Scrap", "Nails", "Nail", "Gunpowder", "Gun Powder", "Electronic Wire",
            "Electrical Wire", "Electronics Wire", "Light Bulb", "Light Bulbs", "Glass Bottle",
            "Glass Bottles", "Fuel Can", "Fuel Cans", "Repair Kit", "Component", "Fuel", "Wire", "Wood", "Metal", "Cloth",
        },
        Upgrades = {
            "Entity Detector", "Field Camera", "Handheld Radio", "Holo Sight",
            "Laser Sight", "Laser Sight Attachment", "Laser Pointer", "Weapon Laser",
            "Laser Module", "Gun Attachment", "Weapon Attachment", "Firearm Attachment",
            "Silencer", "Whistle", "Attachment", "Suppressor",
            "Scope", "Grip", "Modification", "Mini Turret", "Auto Turret",
            "Motion Sensor", "Floodlight", "Crafting Bench", "Workbench", "Crafting Station",
        },
        Flames = {"Flame", "Fire", "Flames", "Burning", "Blaze", "Inferno"},

        Furniture = {
            "Wooden Wardrobe", "Metal Wardrobe", "Clothing Wardrobe",
            "Wardrobe", "Wardrobes", "Double Wardrobe", "Open Wardrobe",
            "Closet", "Closets", "Storage Closet", "Utility Closet", "Clothes Closet",
            "Linen Closet", "Locker", "Lockers", "Storage Locker", "Supply Locker",
            "School Locker", "Metal Locker", "Dresser", "Chest of Drawers",
            "Drawer Unit", "Drawer", "Drawers", "Filing Drawer", "Desk Drawer",
            "Bookshelf", "Bookshelves", "Bookcase", "Bookcases", "Shelf", "Shelves",
            "Shelving Unit", "Storage Rack", "Wooden Rack", "Metal Rack",
            "Shoe Rack", "Garment Rack", "Coat Rack", "Hutch", "Armoire",
            "Cupboard", "Storage Unit", "Storage Chest", "Storage Trunk", "Trunk",
            "Footlocker", "Nightstand", "Bedside Table", "Vanity", "Side Table",
            "Wooden Side Table", "End Table", "Coffee Table", "Dining Table",
            "Table", "Desk", "Office Desk", "Display Shelf", "Wall Shelf", "Pantry Shelf",
            "Chair", "Wooden Chair", "Office Chair", "Lounge Chair",
            "Black Lounge Chair", "Blue Lounge Chair", "Armchair", "Stool", "Bench",
            "Couch", "Blue Couch", "Dark Blue Couch", "Sofa", "Lamp",
            "Crate", "Storage Crate", "Wooden Crate",
            "Bed", "Single Bed", "Double Bed", "Bunk Bed", "Mattress",
        },
        Beartraps = {
            "Beartrap", "Bear Trap", "Beartraps", "Bear Traps", "Trap",
            "Ground Trap", "Snap Trap", "Steel Trap", "Animal Trap", "Jaw Trap",
            "Snare", "Trip Trap", "Tripwire Trap",
        },
        Barricades = {
            "Barricade", "Barricades", "Blockade", "Barrier", "Wooden Barricade",
            "Metal Barricade", "Portable Barricade", "Deployable Barrier",
            "Road Barrier", "Defense Barrier", "Defensive Barricade",
            "Base Wall", "Wood Wall", "Short Wall", "Spiked Barricade", "Metal Wall",
        },
        Pallets = {
            "Pallet", "Pallets", "Wooden Pallet", "Pallet Stack",
            "Stacked Pallets", "Cargo Pallet", "Supply Pallet", "Wooden Cargo Pallet",
        },

        Vents = {
            "Ventilation Shaft", "Ventilation Duct", "Ventilation Grille",
            "Air Conditioning Vent", "HVAC Vent", "Exhaust Vent", "Return Vent",
            "Ceiling Vent", "Floor Vent", "Wall Vent", "Air Intake Vent",
            "Air Outlet Vent", "Air Vent", "Air Vents", "Vent Grille",
            "Vent Cover", "Vent Hatch", "Vent Shaft", "Vent Duct",
            "Vent", "Vents", "Ductwork", "Air Duct", "Duct", "Ducts",
            "Ventilation",
        },
        Unknown = {},
    }

    EngineScope.ItemOrder =  {
        "Weapons", "Ammo", "Armor", "Hazmat", "Shields", "Backpacks",
        "Terminals", "Old PCs", "QuestItems", "Food", "Drinks",
        "Adrenaline", "Crafting", "Medical", "MycoStim", "Resources",
        "Upgrades", "Flames", "Furniture", "Beartraps", "Barricades",
        "Pallets", "Vents", "Unknown",
    }
    EngineScope.ItemCategoryLookup =  {}
    EngineScope.ItemCategoryEnabledCount =  0
    for _, categoryName in ipairs(EngineScope.ItemOrder) do
        EngineScope.ItemCategoryLookup[categoryName] = true
        if CrimsonScope.State.Categories[categoryName] then
            EngineScope.ItemCategoryEnabledCount += 1
        end
    end

    EngineScope.ItemAliasIndex =  {}
    for categoryRank, categoryName in ipairs(EngineScope.ItemOrder) do
        for aliasRank, alias in ipairs(EngineScope.ItemAliases[categoryName]) do
            local normalized = string.lower(alias)
        normalized = normalized:gsub("(%a)(%d)", "%1 %2")
        normalized = normalized:gsub("(%d)(%a)", "%1 %2")
        normalized = normalized:gsub("[^%w]+", " ")
            local firstToken = normalized:match("^%s*([%w]+)")
            if firstToken then
                EngineScope.ItemAliasIndex[firstToken] = EngineScope.ItemAliasIndex[firstToken] or {}
                table.insert(EngineScope.ItemAliasIndex[firstToken], {
                    Category = categoryName,
                    Alias = alias,
                    CategoryRank = categoryRank,
                    AliasRank = aliasRank,
                })
            end
        end
    end

    EngineScope.TagMap =  {
        ESP_Creature = "Creatures",
        DevESP_Creature = "Creatures",
        Creature = "Creatures",
        Monster = "Creatures",
        Enemy = "Creatures",
        ESP_Entity = "Creatures",
        ESP_Monster = "Creatures",
        ESP_NPC = "Creatures",
        DevESP_Enemy = "Creatures",
        ESP_Weapon = "Weapons",
        DevESP_Weapon = "Weapons",
        ESP_Gun = "Weapons",
        ESP_Firearm = "Weapons",
        ESP_Melee = "Weapons",
        DevESP_Melee = "Weapons",
        ESP_MeleeWeapon = "Weapons",
        ESP_Ammo = "Ammo",
        ESP_Ammunition = "Ammo",
        ESP_Armor = "Armor",
        ESP_Hazmat = "Hazmat",
        ESP_HazmatSuit = "Hazmat",
        ESP_ChemicalSuit = "Hazmat",
        ESP_BiohazardSuit = "Hazmat",
        ESP_RadiationSuit = "Hazmat",
        ESP_NBCSuit = "Hazmat",
        ESP_CBRNSuit = "Hazmat",
        DevESP_Hazmat = "Hazmat",
        DevESP_HazmatSuit = "Hazmat",
        DevESP_ChemicalSuit = "Hazmat",
        HazmatSuit = "Hazmat",
        ChemicalSuit = "Hazmat",
        ESP_Shield = "Shields",
        ESP_Shields = "Shields",
        ESP_Backpack = "Backpacks",
        ESP_Backpacks = "Backpacks",
        ESP_SmallBackpack = "Backpacks",
        ESP_MediumBackpack = "Backpacks",
        ESP_LargeBackpack = "Backpacks",
        ESP_Backpack_Small = "Backpacks",
        ESP_Backpack_Medium = "Backpacks",
        ESP_Backpack_Large = "Backpacks",
        DevESP_Backpack = "Backpacks",
        DevESP_SmallBackpack = "Backpacks",
        DevESP_MediumBackpack = "Backpacks",
        DevESP_LargeBackpack = "Backpacks",
        Backpack = "Backpacks",
        Backpacks = "Backpacks",
        ESP_Terminal = "Terminals",
        ESP_Terminals = "Terminals",
        ESP_AdminTerminal = "Terminals",
        ESP_ControlTerminal = "Terminals",
        ESP_SecurityTerminal = "Terminals",
        DevESP_Terminal = "Terminals",
        Terminal = "Terminals",
        Terminals = "Terminals",
        ESP_OldPC = "Old PCs",
        ESP_OldPCs = "Old PCs",
        ESP_OldComputer = "Old PCs",
        ESP_LegacyPC = "Old PCs",
        DevESP_OldPC = "Old PCs",
        OldPC = "Old PCs",
        OldPCs = "Old PCs",
        OldComputer = "Old PCs",
        LegacyComputer = "Old PCs",
        SmallBackpack = "Backpacks",
        MediumBackpack = "Backpacks",
        LargeBackpack = "Backpacks",
        ESP_RiotShield = "Shields",
        ESP_PoliceRiotShield = "Shields",
        ESP_SWATRiotShield = "Shields",
        ESP_BallisticShield = "Shields",
        ESP_TacticalShield = "Shields",
        ESP_PoliceShield = "Shields",
        ESP_SWATShield = "Shields",
        ESP_ProtectiveShield = "Shields",
        ESP_DefensiveShield = "Shields",
        ESP_PortableShield = "Shields",
        ESP_TowerShield = "Shields",
        DevESP_Shield = "Shields",
        DevESP_RiotShield = "Shields",
        DevESP_BallisticShield = "Shields",
        DevESP_TacticalShield = "Shields",
        DevESP_PoliceShield = "Shields",
        DevESP_SWATShield = "Shields",
        Shield = "Shields",
        RiotShield = "Shields",
        Riot_Shield = "Shields",
        BallisticShield = "Shields",
        TacticalShield = "Shields",
        ESP_Wardrobe = "Furniture",
        ESP_Closet = "Furniture",
        ESP_Locker = "Furniture",
        ESP_Dresser = "Furniture",
        ESP_Drawer = "Furniture",
        ESP_Bookshelf = "Furniture",
        ESP_Bookcase = "Furniture",
        ESP_StorageRack = "Furniture",
        ESP_StorageCloset = "Furniture",
        ESP_StorageLocker = "Furniture",
        ESP_GarmentRack = "Furniture",
        ESP_ShoeRack = "Furniture",
        ESP_Armoire = "Furniture",
        ESP_Cupboard = "Furniture",
        DevESP_Wardrobe = "Furniture",
        DevESP_Closet = "Furniture",
        DevESP_Locker = "Furniture",
        DevESP_Dresser = "Furniture",
        DevESP_Bookshelf = "Furniture",
        ESP_Drink = "Drinks",
        DevESP_Drink = "Drinks",
        Drink = "Drinks",
        ESP_Water = "Drinks",
        DevESP_Water = "Drinks",
        ESP_Beverage = "Drinks",
        ESP_Food = "Food",
        DevESP_Food = "Food",
        ESP_QuestItem = "QuestItems",
        ESP_QuestItems = "QuestItems",
        DevESP_QuestItem = "QuestItems",
        ESP_QuestObjective = "QuestItems",
        DevESP_QuestObjective = "QuestItems",
        ESP_Objective = "QuestItems",
        ESP_LightSwitch = "QuestItems",
        ESP_LightSwitches = "QuestItems",
        ESP_Light_Switch = "QuestItems",
        DevESP_LightSwitch = "QuestItems",
        ESP_Breacher = "QuestItems",
        ESP_Breachers = "QuestItems",
        ESP_BreachTool = "QuestItems",
        DevESP_Breacher = "QuestItems",
        ESP_StoryClue = "QuestItems",
        ESP_StoryClues = "QuestItems",
        ESP_Story_Clue = "QuestItems",
        DevESP_StoryClue = "QuestItems",
        ESP_ConfidentialFile = "QuestItems",
        ESP_ConfidentialFiles = "QuestItems",
        ESP_Confidential_File = "QuestItems",
        DevESP_ConfidentialFile = "QuestItems",
        ESP_Note = "QuestItems",
        ESP_Notes = "QuestItems",
        DevESP_Note = "QuestItems",
        ESP_Cassette = "QuestItems",
        ESP_Cassettes = "QuestItems",
        ESP_CassetteTape = "QuestItems",
        ESP_AudioCassette = "QuestItems",
        DevESP_Cassette = "QuestItems",
        QuestItem = "QuestItems",
        QuestObjective = "QuestItems",
        LightSwitch = "QuestItems",
        Breacher = "QuestItems",
        StoryClue = "QuestItems",
        ConfidentialFile = "QuestItems",
        Cassette = "QuestItems",
        ESP_Attachment = "Upgrades",
        ESP_GunAttachment = "Upgrades",
        ESP_WeaponAttachment = "Upgrades",
        ESP_FirearmAttachment = "Upgrades",
        ESP_UpgradeAttachment = "Upgrades",
        ESP_LaserSight = "Upgrades",
        ESP_LaserSightAttachment = "Upgrades",
        DevESP_LaserSight = "Upgrades",
        ESP_Adrenaline = "Adrenaline",
        ESP_AdrenalineInjector = "Adrenaline",
        DevESP_Adrenaline = "Adrenaline",
        Adrenaline = "Adrenaline",
        ESP_Medical = "Medical",
        ESP_MycoStim = "MycoStim",
        ESP_MycoStimItem = "MycoStim",
        DevESP_MycoStim = "MycoStim",
        MycoStim = "MycoStim",
        MycoStimItem = "MycoStim",
        ESP_Crafting = "Crafting",
        ESP_CraftingMaterial = "Crafting",
        ESP_RecipeMaterial = "Crafting",
        DevESP_Crafting = "Crafting",
        DevESP_CraftingMaterial = "Crafting",
        CraftingMaterial = "Crafting",
        RecipeMaterial = "Crafting",
        ESP_Resource = "Resources",
        ESP_Upgrade = "Upgrades",
        ESP_Flame = "Flames",
        ESP_Beartrap = "Beartraps",
        ESP_BearTrap = "Beartraps",
        ESP_Beartraps = "Beartraps",
        ESP_Bear_Trap = "Beartraps",
        ESP_Trap = "Beartraps",
        ESP_GroundTrap = "Beartraps",
        ESP_SnapTrap = "Beartraps",
        ESP_TripwireTrap = "Beartraps",
        ESP_Snare = "Beartraps",
        DevESP_Beartrap = "Beartraps",
        DevESP_BearTrap = "Beartraps",
        DevESP_Beartraps = "Beartraps",
        DevESP_Trap = "Beartraps",
        Beartrap = "Beartraps",
        BearTrap = "Beartraps",
        Trap = "Beartraps",
        ESP_Barricade = "Barricades",
        ESP_Barricades = "Barricades",
        ESP_WoodenBarricade = "Barricades",
        ESP_MetalBarricade = "Barricades",
        ESP_Barrier = "Barricades",
        ESP_Blockade = "Barricades",
        ESP_DeployableBarrier = "Barricades",
        DevESP_Barricade = "Barricades",
        DevESP_Barricades = "Barricades",
        DevESP_Barrier = "Barricades",
        Barricade = "Barricades",
        Barrier = "Barricades",
        Blockade = "Barricades",
        ESP_Pallet = "Pallets",
        ESP_Pallets = "Pallets",
        ESP_WoodenPallet = "Pallets",
        ESP_CargoPallet = "Pallets",
        ESP_PalletStack = "Pallets",
        DevESP_Pallet = "Pallets",
        DevESP_Pallets = "Pallets",
        Pallet = "Pallets",
        Pallets = "Pallets",
        ESP_Vent = "Vents",
        ESP_Vents = "Vents",
        ESP_AirVent = "Vents",
        ESP_Ventilation = "Vents",
        ESP_VentShaft = "Vents",
        ESP_VentDuct = "Vents",
        DevESP_Vent = "Vents",
        DevESP_Vents = "Vents",
        Vent = "Vents",
        Vents = "Vents",
        AirVent = "Vents",
        Ventilation = "Vents",
        ESP_Furniture = "Furniture",
        DevESP_Furniture = "Furniture",
        Furniture = "Furniture",
        Wardrobe = "Furniture",
        Closet = "Furniture",
        Locker = "Furniture",
        ESP_Unknown = "Unknown",
        ESP_UnknownObject = "Unknown",
        DevESP_Unknown = "Unknown",

        ESP_Location = "Locations",
        DevESP_Location = "Locations",
        ESP_Area = "Locations",
        DevESP_Area = "Locations",
        ESP_Zone = "Locations",
        DevESP_Zone = "Locations",
        LocationAnchor = "Locations",
        AreaMarker = "Locations",
        ZoneMarker = "Locations",
    }

    EngineScope.CategoryAttributes =  {
        ScannerType = true, ESPType = true, Category = true, ItemType = true,
        ObjectType = true, EntityType = true, CreatureType = true, NPCType = true,
        ShieldType = true, DefenseType = true, HazmatType = true, SuitType = true,
        ProtectionType = true, ProtectiveEquipmentType = true,
        FurnitureType = true, StorageType = true, TrapType = true,
        BarricadeType = true, PalletType = true, PropType = true,
        VentType = true, VentilationType = true, AirVentType = true, DuctType = true,
        WeaponType = true, FirearmType = true, GunType = true, MeleeType = true,
        AmmoType = true, AmmunitionType = true,
        FoodType = true, DrinkType = true, EdibleType = true,
        MycoStimType = true, StimType = true,
        FoodWaterType = true, BeverageType = true, ConsumableType = true,
        QuestItemType = true, ObjectiveType = true, QuestObjectiveType = true, QuestType = true,
        DocumentType = true, ClueType = true, StoryItemType = true,
        LightSwitchType = true, BreacherType = true, ConfidentialFileType = true, CassetteType = true,
        WeaponAttachmentType = true, GunAttachmentType = true, FirearmAttachmentType = true,
        LaserSightType = true, WeaponModType = true, AttachmentType = true,
        AdrenalineType = true,
        CraftingType = true, CraftingMaterialType = true, MaterialType = true, RecipeMaterialType = true,
        BackpackType = true, TerminalType = true, ComputerType = true, DeviceType = true,
        OldPCType = true,
    }
    EngineScope.CategoryAttributeOrder =  {
        "ScannerType", "ESPType", "Category", "ItemType",
        "ObjectType", "EntityType", "CreatureType", "NPCType",
        "ShieldType", "DefenseType", "HazmatType", "SuitType", "ProtectionType",
        "ProtectiveEquipmentType", "FurnitureType", "StorageType", "TrapType", "BarricadeType", "PalletType", "PropType",
        "VentType", "VentilationType", "AirVentType", "DuctType",
        "WeaponType", "FirearmType", "GunType", "MeleeType", "AmmoType", "AmmunitionType",
        "FoodType", "DrinkType", "EdibleType", "MycoStimType", "StimType",
        "FoodWaterType", "BeverageType", "ConsumableType",
        "QuestItemType", "ObjectiveType", "QuestObjectiveType", "QuestType", "DocumentType", "ClueType", "StoryItemType",
        "LightSwitchType", "BreacherType", "ConfidentialFileType", "CassetteType",
        "WeaponAttachmentType", "GunAttachmentType", "FirearmAttachmentType", "LaserSightType", "WeaponModType", "AttachmentType",
        "AdrenalineType",
        "CraftingType", "CraftingMaterialType", "MaterialType", "RecipeMaterialType", "BackpackType",
        "TerminalType", "ComputerType", "DeviceType", "OldPCType",
    }

    EngineScope.AttributeCategoryMap =  {
        creature = "Creatures", creatures = "Creatures", monster = "Creatures",
        enemy = "Creatures", npc = "Creatures",
        weapon = "Weapons", weapons = "Weapons", gun = "Weapons", firearm = "Weapons",
        melee = "Weapons", meleeweapon = "Weapons", meleeweapons = "Weapons",
        pistol = "Weapons", rifle = "Weapons", shotgun = "Weapons", revolver = "Weapons",
        smg = "Weapons", sniper = "Weapons", crossbow = "Weapons",
        ammo = "Ammo", ammunition = "Ammo", bullet = "Ammo", bullets = "Ammo", cartridge = "Ammo",
        armor = "Armor", armour = "Armor",
        hazmat = "Hazmat", hazmatsuit = "Hazmat", hazmatgear = "Hazmat",
        hazmatprotectivesuit = "Hazmat", chemicalprotectionsuit = "Hazmat",
        chemicalsuit = "Hazmat", chemicalprotectivesuit = "Hazmat",
        biohazardsuit = "Hazmat", biohazardprotectivesuit = "Hazmat",
        radiationsuit = "Hazmat", radiationprotectionsuit = "Hazmat",
        nbcsuit = "Hazmat", cbrnsuit = "Hazmat", gassuit = "Hazmat",
        gasprotectionsuit = "Hazmat", decontaminationsuit = "Hazmat",
        protectivesuit = "Hazmat", protectivecoverall = "Hazmat",
        levelahazmatsuit = "Hazmat", levelbhazmatsuit = "Hazmat",
        levelchazmatsuit = "Hazmat", containmentsuit = "Hazmat",
        shield = "Shields", shields = "Shields", riotshield = "Shields",
        backpack = "Backpacks", backpacks = "Backpacks",
        terminal = "Terminals", terminals = "Terminals",
        adminterminal = "Terminals", admterminal = "Terminals",
        computerterminal = "Terminals", controlterminal = "Terminals",
        securityterminal = "Terminals", dataterminal = "Terminals",
        oldpc = "Old PCs", oldpcs = "Old PCs", oldpctype = "Old PCs", oldcomputer = "Old PCs",
        legacycomputer = "Old PCs", legacypc = "Old PCs", oldworkstation = "Old PCs",
        smallbackpack = "Backpacks", mediumbackpack = "Backpacks",
        largebackpack = "Backpacks", smallpack = "Backpacks",
        mediumpack = "Backpacks", largepack = "Backpacks",
        rucksack = "Backpacks", knapsack = "Backpacks",
        ballisticshield = "Shields", tacticalshield = "Shields",
        policeshield = "Shields", combatshield = "Shields",
        swatshield = "Shields", swatriotshield = "Shields",
        policeriotshield = "Shields", heavyriotshield = "Shields",
        securityshield = "Shields", protectiveshield = "Shields",
        defensiveshield = "Shields", guardshield = "Shields",
        towershield = "Shields", portableshield = "Shields",
        bulletproofshield = "Shields", heavyshield = "Shields",
        drink = "Drinks", drinks = "Drinks", beverage = "Drinks", beverages = "Drinks",
        water = "Drinks", energybeverage = "Drinks", softdrink = "Drinks", sportsdrink = "Drinks",
        food = "Food", fooditem = "Food", edible = "Food", cookedfood = "Food", meal = "Food",
        questitem = "QuestItems", questitems = "QuestItems", objective = "QuestItems",
        questobjective = "QuestItems", questobjectivetype = "QuestItems",
        storyclue = "QuestItems", clue = "QuestItems", lightswitch = "QuestItems",
        lightswitches = "QuestItems", switchpanel = "QuestItems", powerswitch = "QuestItems",
        breacher = "QuestItems", breachertool = "QuestItems", breachcharge = "QuestItems",
        document = "QuestItems", documents = "QuestItems", confidentialfile = "QuestItems",
        confidentialfiles = "QuestItems", confidentialdocument = "QuestItems", classifiedfile = "QuestItems",
        note = "QuestItems", notes = "QuestItems", storynote = "QuestItems",
        cassette = "QuestItems", cassettes = "QuestItems", audiocassette = "QuestItems", audiotape = "QuestItems",
        weaponattachment = "Upgrades", gunattachment = "Upgrades",
        firearmattachment = "Upgrades", attachment = "Upgrades",
        lasersight = "Upgrades", lasersightattachment = "Upgrades", laser = "Upgrades", weaponmod = "Upgrades",
        adrenaline = "Adrenaline", adrenalineinjector = "Adrenaline",
        adrenalineshot = "Adrenaline", adrenalinesyringe = "Adrenaline",
        medical = "Medical", medicine = "Medical",
        mycostim = "MycoStim", mycostimitem = "MycoStim", mycostimtype = "MycoStim",
        mystim = "MycoStim", mycostimvial = "MycoStim", mycostimcapsule = "MycoStim",
        symbiosisstim = "MycoStim", fungalstimulant = "MycoStim",
        crafting = "Crafting", craftingmaterial = "Crafting", recipematerial = "Crafting",
        scrapmetal = "Crafting", metalscrap = "Crafting", scrap = "Crafting",
        nail = "Crafting", nails = "Crafting", gunpowder = "Crafting", gunpowdermaterial = "Crafting",
        woodplank = "Crafting", woodplanks = "Crafting", plank = "Crafting", planks = "Crafting",
        electronicwire = "Crafting", electricalwire = "Crafting", electronicswire = "Crafting", wiring = "Crafting",
        battery = "Crafting", batteries = "Crafting", circuitboard = "Crafting", circuitboards = "Crafting",
        lightbulb = "Crafting", lightbulbs = "Crafting", glassbottle = "Crafting", glassbottles = "Crafting",
        fuelcan = "Crafting", fuelcans = "Crafting", jerrycan = "Crafting",
        bandage = "Crafting", bandages = "Crafting", syringe = "Crafting", syringes = "Crafting",
        resource = "Resources", resources = "Resources",
        upgrade = "Upgrades", upgrades = "Upgrades",
        flame = "Flames", flames = "Flames", fire = "Flames",
        beartrap = "Beartraps", beartraps = "Beartraps", beartrapsitem = "Beartraps",
        trap = "Beartraps", groundtrap = "Beartraps", snare = "Beartraps",
        snaptrap = "Beartraps", steeltrap = "Beartraps", animaltrap = "Beartraps",
        triptrap = "Beartraps", tripwiretrap = "Beartraps",
        barricade = "Barricades", barricades = "Barricades", blockade = "Barricades",
        barrier = "Barricades", woodenbarricade = "Barricades", metalbarricade = "Barricades",
        portablebarricade = "Barricades", deployablebarrier = "Barricades", roadbarrier = "Barricades",
        furniture = "Furniture", wardrobe = "Furniture", closet = "Furniture",
        locker = "Furniture", storagefurniture = "Furniture", dresser = "Furniture",
        drawer = "Furniture", bookshelf = "Furniture", bookcase = "Furniture",
        cupboard = "Furniture", storagerack = "Furniture", storageunit = "Furniture",
        armoire = "Furniture", hutch = "Furniture", coatrack = "Furniture",
        shoerack = "Furniture", garmentrack = "Furniture", nightstand = "Furniture",
        bedsidetable = "Furniture", vanity = "Furniture", storagetrunk = "Furniture",
        footlocker = "Furniture", wardrobes = "Furniture", closets = "Furniture",
        lockers = "Furniture", drawers = "Furniture", bookshelves = "Furniture",
        bookcases = "Furniture", shelves = "Furniture", shelvingunit = "Furniture",
        metalrack = "Furniture", woodenrack = "Furniture", endtable = "Furniture",
        sidetable = "Furniture",
        unknown = "Unknown", unknownobject = "Unknown", unidentified = "Unknown",
        pallet = "Pallets", pallets = "Pallets",
        woodenpallet = "Pallets", cargopallet = "Pallets", palletstack = "Pallets",
        stackedpallets = "Pallets", supplypallet = "Pallets", woodencargopallet = "Pallets",
        vent = "Vents", vents = "Vents", airvent = "Vents", airvents = "Vents",
        ventgrille = "Vents", ventcover = "Vents", venthatch = "Vents",
        ventshaft = "Vents", ventduct = "Vents", ventilation = "Vents",
        ventilationshaft = "Vents", ventilationduct = "Vents", ventilationgrille = "Vents",
        hvacvent = "Vents", airconditioningvent = "Vents", exhaustvent = "Vents",
        returnvent = "Vents", airintakevent = "Vents", airoutletvent = "Vents",
        duct = "Vents", ducts = "Vents", airduct = "Vents", ductwork = "Vents",
        location = "Locations", locations = "Locations",
    }

    EngineScope.DisplayAttributes =  {
        "DisplayName", "EntityName", "CreatureName", "EntityType", "ItemName",
        "LocationName", "AreaName", "ZoneName", "RegionName", "NPCType", "CreatureType", "EnemyType",
        "ScannerType", "ESPType", "Category", "ItemType", "ObjectType",
        "ShieldType", "DefenseType", "HazmatType", "SuitType", "ProtectionType",
        "ProtectiveEquipmentType", "FurnitureType", "StorageType", "TrapType", "BarricadeType", "PalletType", "PropType",
        "TerminalType", "ComputerType", "DeviceType", "OldPCType", "ComputerName", "TerminalName",
        "ShieldName", "HazmatName", "SuitName", "FurnitureName", "StorageName",
        "TrapName", "BarricadeName", "PalletName", "PropName",
        "VentType", "VentilationType", "AirVentType", "DuctType",
        "VentName", "VentilationName", "DuctName",
        "QuestItemName", "ObjectiveName", "QuestName", "DocumentName", "ClueName",
        "StoryItemName", "LightSwitchName", "BreacherName", "ConfidentialFileName", "CassetteName",
        "WeaponAttachmentName", "GunAttachmentName", "LaserSightName", "AttachmentName",
        "MycoStimName", "StimName",
        "CraftingType", "CraftingMaterialType", "MaterialType", "RecipeMaterialType",
        "CraftingMaterialName", "MaterialName", "RecipeItemName",
        "BackpackType", "BackpackName", "BackpackSize", "PackSize",
        "CapacityTier", "SizeClass",
        "MonsterType", "MobType", "NPCName", "EnemyName", "MonsterName",
        "MobName", "CharacterName", "UnitName", "Archetype", "Variant",
        "ObjectName", "TypeName", "Entity", "Type",
    }

    EngineScope.BooleanCreatureAttributes =  {
        "IsNPC", "NPC", "IsEnemy", "IsHostile", "Hostile",
        "IsCreature", "IsMonster", "IsEntity", "IsMob",
        "IsEnemyNPC", "IsHostileNPC",
    }
    EngineScope.BooleanCreatureAttributeLookup =  {}
    for _, name in ipairs(EngineScope.BooleanCreatureAttributes) do
        EngineScope.BooleanCreatureAttributeLookup[name] = true
    end
    EngineScope.BooleanHazmatAttributes =  {
        "IsHazmatSuit", "IsHazmat", "HasHazmatSuit",
        "IsChemicalSuit", "IsBiohazardSuit", "IsRadiationSuit",
    }
    EngineScope.BooleanHazmatAttributeLookup =  {}
    for _, name in ipairs(EngineScope.BooleanHazmatAttributes) do
        EngineScope.BooleanHazmatAttributeLookup[name] = true
    end
    EngineScope.BooleanMycoStimAttributes =  {
        "IsMycoStim", "IsMycoStimItem", "HasMycoStim",
        "IsSymbiosisStim", "IsFungalStimulant",
    }
    EngineScope.BooleanMycoStimAttributeLookup =  {}
    for _, name in ipairs(EngineScope.BooleanMycoStimAttributes) do
        EngineScope.BooleanMycoStimAttributeLookup[name] = true
    end
    EngineScope.BooleanCraftingAttributes =  {
        "IsCraftingMaterial", "IsRecipeMaterial", "CanCraftWith",
        "IsCraftingItem", "IsMaterial", "IsRecipeIngredient",
    }
    EngineScope.BooleanCraftingAttributeLookup =  {}
    for _, name in ipairs(EngineScope.BooleanCraftingAttributes) do
        EngineScope.BooleanCraftingAttributeLookup[name] = true
    end
    EngineScope.BooleanItemCategoryMap =  {
        IsQuestItem = "QuestItems",
        IsQuestObjective = "QuestItems",
        IsObjective = "QuestItems",
        IsStoryClue = "QuestItems",
        IsLightSwitch = "QuestItems",
        IsBreacher = "QuestItems",
        IsConfidentialFile = "QuestItems",
        IsCassette = "QuestItems",
        IsDocumentClue = "QuestItems",
        IsWeapon = "Weapons",
        IsFirearm = "Weapons",
        IsGun = "Weapons",
        IsMelee = "Weapons",
        IsMeleeWeapon = "Weapons",
        IsFood = "Food",
        IsEdible = "Food",
        IsDrink = "Drinks",
        IsBeverage = "Drinks",
        IsWater = "Drinks",
        IsWeaponAttachment = "Upgrades",
        IsGunAttachment = "Upgrades",
        IsFirearmAttachment = "Upgrades",
        IsLaserSight = "Upgrades",
        IsWeaponMod = "Upgrades",
    }
    EngineScope.BooleanWorldPropAttributeMap =  {
        IsBeartrap = "Beartraps",
        IsBearTrap = "Beartraps",
        IsTrap = "Beartraps",
        IsSnare = "Beartraps",
        IsBarricade = "Barricades",
        IsBarrier = "Barricades",
        IsBlockade = "Barricades",
        IsPallet = "Pallets",
        IsPalletStack = "Pallets",
        IsVent = "Vents",
        IsVentObject = "Vents",
        IsAirVent = "Vents",
        IsVentilation = "Vents",
        IsVentShaft = "Vents",
        IsDuct = "Vents",
    }
    EngineScope.DisplayAttributeLookup =  {}
    for _, name in ipairs(EngineScope.DisplayAttributes) do
        EngineScope.DisplayAttributeLookup[name] = true
    end

    EngineScope.RelevantAttributeLookup =  {}
    for _, name in ipairs(EngineScope.DisplayAttributes) do
        EngineScope.RelevantAttributeLookup[name] = true
    end
    for _, name in ipairs(EngineScope.CategoryAttributeOrder) do
        EngineScope.RelevantAttributeLookup[name] = true
    end
    for _, name in ipairs(EngineScope.BooleanCreatureAttributes) do
        EngineScope.RelevantAttributeLookup[name] = true
    end
    for _, name in ipairs(EngineScope.BooleanHazmatAttributes) do
        EngineScope.RelevantAttributeLookup[name] = true
    end
    for _, name in ipairs(EngineScope.BooleanMycoStimAttributes) do
        EngineScope.RelevantAttributeLookup[name] = true
    end
    for _, name in ipairs(EngineScope.BooleanCraftingAttributes) do
        EngineScope.RelevantAttributeLookup[name] = true
    end
    for name in pairs(EngineScope.BooleanItemCategoryMap) do
        EngineScope.RelevantAttributeLookup[name] = true
    end
    for name in pairs(EngineScope.BooleanWorldPropAttributeMap) do
        EngineScope.RelevantAttributeLookup[name] = true
    end
    EngineScope.RelevantAttributeLookup.IsLocation = true
    EngineScope.RelevantAttributeLookup.IsArea = true
    EngineScope.RelevantAttributeLookup.IsZone = true
    EngineScope.RelevantAttributeLookup.LocationAnchor = true
    EngineScope.RelevantAttributeLookup.IsPickup = true
    EngineScope.RelevantAttributeLookup.IsCollectible = true
    EngineScope.RelevantAttributeLookup.IsInteractable = true
    EngineScope.RelevantAttributeLookup.UnknownObject = true
    EngineScope.RelevantAttributeLookup.ScannerUnknown = true
    EngineScope.RelevantAttributeLookup.ESPExclude = true
    EngineScope.RelevantAttributeLookup.DevESP_Exclude = true
    EngineScope.RelevantAttributeLookup.IgnoreESP = true

    EngineScope.FilteredWorldPropLookup =  {}
    EngineScope.RecognizedWorldPropCategoryLookup =  {}

    EngineScope.NormalizeWorldPropKey = function(value)
        local key = string.lower(tostring(value or "")):gsub("[^%w]+", " "):gsub("%s+", " ")
        return key:gsub("^%s+", ""):gsub("%s+$", "")
    end

    for _, name in ipairs({
        "Metal Door", "White Wooden Door", "Dark Blue Couch", "Blue Couch",
        "Table", "Wooden Pallet", "Hutch", "Black Lounge Chair", "Crate",
        "Wooden Wardrobe", "Wooden Side Table", "Metal Wardrobe", "Blue Lounge Chair",
        "Wooden Rack", "Lockers", "Vault", "Lamp", "Corrugated Roof", "H-Beam",
        "Floodlight", "Wardrobe", "Closet", "Storage Closet", "Utility Closet",
        "Locker", "Storage Locker", "Supply Locker", "Dresser", "Drawer",
        "Bookshelf", "Bookcase", "Shelf", "Shelving Unit", "Storage Rack",
        "Armoire", "Cupboard", "Coat Rack", "Storage Unit", "Storage Chest",
        "Shoe Rack", "Garment Rack", "Nightstand", "Bedside Table", "Vanity",
        "Storage Trunk", "Footlocker", "Trunk", "Side Table", "End Table",
        "Beartrap", "Bear Trap", "Barricade", "Wooden Barricade", "Metal Barricade",
        "Pallet", "Pallet Stack", "Wooden Pallet",
    }) do
        EngineScope.FilteredWorldPropLookup[EngineScope.NormalizeWorldPropKey(name)] = true
    end

    for _, categoryName in ipairs({"Furniture", "Beartraps", "Barricades", "Pallets", "Vents", "Upgrades"}) do
        for _, alias in ipairs(EngineScope.ItemAliases[categoryName] or {}) do
            local key = EngineScope.NormalizeWorldPropKey(alias)
            if key ~= "" then
                EngineScope.FilteredWorldPropLookup[key] = true
                EngineScope.RecognizedWorldPropCategoryLookup[key] = categoryName
            end
        end
    end

    EngineScope.GeometryLookup =  {
        wall = true, walls = true, floor = true, floors = true,
        ceiling = true, ceilings = true, door = true, doors = true,
        window = true, windows = true,
        stair = true, stairs = true, staircase = true,
    }

    EngineScope.DummyLookup =  {
        ["dummy"] = true, ["mannequin"] = true, ["test rig"] = true,
        ["testrig"] = true, ["r6 rig"] = true, ["r15 rig"] = true,
        ["display rig"] = true, ["animation rig"] = true,
        ["player dummy"] = true, ["starter character"] = true,
        ["startercharacter"] = true,
    }

    EngineScope.Connect = function(signal, callback)
        if EngineScope.Engine.Stopped then
            return nil
        end
        local connection = signal:Connect(callback)
        table.insert(EngineScope.Engine.Connections, connection)
        return connection
    end

    EngineScope.ConnectWatched = function(instance, signal, callback)
        if EngineScope.Engine.Stopped or not instance then
            return nil
        end
        local connection = signal:Connect(callback)
        local list = EngineScope.Engine.WatchConnections[instance]
        if not list then
            list = {}
            EngineScope.Engine.WatchConnections[instance] = list
        end
        table.insert(list, connection)
        return connection
    end

    EngineScope.DisconnectWatched = function(instance)
        local list = EngineScope.Engine.WatchConnections[instance]
        if list then
            for _, connection in ipairs(list) do
                pcall(function()
                    connection:Disconnect()
                end)
            end
            EngineScope.Engine.WatchConnections[instance] = nil
        end
        EngineScope.Engine.Watched[instance] = nil
    end

    EngineScope.Normalize = function(value)
        local text = tostring(value or "")
        text = text:gsub("(%l)(%u)", "%1 %2")
        text = text:gsub("(%a)(%d)", "%1 %2")
        text = text:gsub("(%d)(%a)", "%1 %2")
        text = string.lower(text)
        text = text:gsub("[^%w]+", " ")
        text = text:gsub("%s+", " ")
        text = text:gsub("^%s+", "")
        text = text:gsub("%s+$", "")
        return text
    end

    EngineScope.GenericScannerNames =  {
        part = true, meshpart = true, union = true, unionoperation = true,
        animationcontroller = true, humanoid = true, attachment = true,
        handle = true, weld = true, weldconstraint = true, motor6d = true,
        model = true, folder = true, workspace = true, script = true,
        localscript = true, modulescript = true,
    }

    EngineScope.IsGenericScannerName = function(value)
        local normalized = EngineScope.Normalize(value)
        local compact = normalized:gsub("%s+", "")
        if normalized == "" or EngineScope.GenericScannerNames[compact] then
            return true
        end
        if normalized:match("^part%s+[%w]+$")
            or normalized:match("^meshpart%s*%d*$")
            or normalized:match("^union%s*%d*$") then
            return true
        end
        return false
    end

    EngineScope.LocationLookup =  {}
    EngineScope.LocationCanonicalByKey =  {}
    for _, locationName in ipairs(CrimsonScope.Locations) do
        local key = EngineScope.Normalize(locationName)
        EngineScope.LocationLookup[key] = true
        EngineScope.LocationCanonicalByKey[key] = locationName
    end

    EngineScope.LocationAliases =  {
        ["industrial area"] = "Industrial Zone",
        ["industrial zone entrance"] = "Industrial Zone",
        ["concrete area"] = "Concrete Zone",
        ["concrete zone entrance"] = "Concrete Zone",
        ["crooked pillars room"] = "Crooked Pillar Room",
        ["inside house"] = "House Inside",
        ["house interior"] = "House Inside",
        ["small pillar room"] = "Small Pillars",
        ["sparta hole room"] = "Sparta Hole",
        ["stairwell"] = "Staircase",
        ["stop hole room"] = "Stop Hole",
        ["black pillars"] = "The Black Pillars",
        ["window room"] = "Windowed Room",
        ["parking"] = "Parking Lot",
        ["central area"] = "The Middle",
        ["middle room"] = "The Middle",
        ["ramp"] = "Ramps",
    }
    for alias, canonical in pairs(EngineScope.LocationAliases) do
        local key = EngineScope.Normalize(alias)
        EngineScope.LocationLookup[key] = true
        EngineScope.LocationCanonicalByKey[key] = canonical
    end

    EngineScope.LocationTags =  {
        DevESP_Location = true, ESP_Location = true,
        DevESP_Area = true, ESP_Area = true,
        DevESP_Zone = true, ESP_Zone = true,
        LocationAnchor = true, AreaMarker = true, ZoneMarker = true,
    }

    EngineScope.LocationNameAttributes =  {
        "LocationName", "AreaName", "ZoneName", "RegionName",
    }

    EngineScope.NameMatches = function(actual, alias)
        local name = EngineScope.Normalize(actual)
        local wanted = EngineScope.Normalize(alias)
        if name == "" or wanted == "" then
            return false
        end

        local paddedName = " " .. name .. " "
        local paddedWanted = " " .. wanted .. " "
        if string.find(paddedName, paddedWanted, 1, true) then
            return true
        end

        local compactName = name:gsub("%s+", "")
        local compactWanted = wanted:gsub("%s+", "")
        if compactName == compactWanted then
            return true
        end

        if compactName:sub(1, #compactWanted) == compactWanted then
            local suffix = compactName:sub(#compactWanted + 1)
            if suffix ~= "" and suffix:match("^%d+$") then
                return true
            end
        end

        return false
    end

    EngineScope.ClassificationMemory =  shared.UnfoundCrimsonClassificationMemory
    if type(EngineScope.ClassificationMemory) ~= "table" then
        EngineScope.ClassificationMemory = {}
        shared.UnfoundCrimsonClassificationMemory = EngineScope.ClassificationMemory
    end
    EngineScope.ClassificationMemoryLookup =  {}
    EngineScope.MAX_CLASSIFICATION_MEMORY =  200

    EngineScope.RefreshClassificationMemory = function()
        table.clear(EngineScope.ClassificationMemoryLookup)
        local count = 0
        for normalizedName, record in pairs(EngineScope.ClassificationMemory) do
            if type(normalizedName) == "string" and type(record) == "table"
                and type(record.Category) == "string"
                and (record.Category == "Creatures" or (EngineScope.ItemCategoryLookup[record.Category] and record.Category ~= "Unknown")) then
                local key = EngineScope.Normalize(normalizedName)
                if key ~= "" then
                    EngineScope.ClassificationMemoryLookup[key] = record
                    count += 1
                end
            end
        end
        return count
    end

    EngineScope.RefreshClassificationMemory()

    EngineScope.GetMemoryMatch = function(candidates, candidateOwners)
        for index, candidate in ipairs(candidates) do
            local key = EngineScope.Normalize(candidate)
            local record = EngineScope.ClassificationMemoryLookup[key]
            if record then
                return record, candidateOwners and candidateOwners[index] or nil, candidate
            end
        end
        return nil, nil, nil
    end

    EngineScope.GetAncestors = function(instance)
        local list = {}
        local cursor = instance
        local depth = 0
        while cursor and cursor ~= CrimsonScope.Workspace and depth < 15 do
            table.insert(list, cursor)
            cursor = cursor.Parent
            depth += 1
        end
        return list
    end

    EngineScope.FindNearestModel = function(instance)
        local cursor = instance
        while cursor and cursor ~= CrimsonScope.Workspace do
            if cursor:IsA("Model") then
                return cursor
            end
            cursor = cursor.Parent
        end
        return nil
    end

    EngineScope.FindNearestTool = function(instance)
        local cursor = instance
        while cursor and cursor ~= CrimsonScope.Workspace do
            if cursor:IsA("Tool") then
                return cursor
            end
            cursor = cursor.Parent
        end
        return nil
    end

    EngineScope.IsSupportedNameNode = function(node, source)
        return node == source
            or node:IsA("Model")
            or node:IsA("Tool")
    end

    EngineScope.ClearNameCandidateRecord = function(candidateInstance)
        local record = EngineScope.Engine.NameCandidateCache[candidateInstance]
        if not record then
            return
        end
        for _, dependency in ipairs(record.Dependencies) do
            local dependents = EngineScope.Engine.NameCacheDependents[dependency]
            if dependents then
                dependents[candidateInstance] = nil
                if next(dependents) == nil then
                    EngineScope.Engine.NameCacheDependents[dependency] = nil
                end
            end
        end
        EngineScope.Engine.NameCandidateCache[candidateInstance] = nil
        EngineScope.Engine.NameCacheInvalidations += 1
    end

    EngineScope.InvalidateNameCandidateCache = function(changedNode)
        if not changedNode then
            return
        end
        EngineScope.ClearNameCandidateRecord(changedNode)
        local dependents = EngineScope.Engine.NameCacheDependents[changedNode]
        if not dependents then
            return
        end
        local affected = {}
        for candidateInstance in pairs(dependents) do
            affected[#affected + 1] = candidateInstance
        end
        EngineScope.Engine.NameCacheDependents[changedNode] = nil
        for _, candidateInstance in ipairs(affected) do
            EngineScope.ClearNameCandidateRecord(candidateInstance)
        end
    end

    EngineScope.GetNameCandidates = function(instance)
        local cached = EngineScope.Engine.NameCandidateCache[instance]
        if cached then
            EngineScope.Engine.NameCacheHits += 1
            return cached.Results, cached.Owners
        end
        EngineScope.Engine.NameCacheMisses += 1

        local results = {}
        local owners = {}
        local dependencies = EngineScope.GetAncestors(instance)

        local function add(value, owner)
            if typeof(value) == "string" and value ~= "" then
                table.insert(results, value)
                table.insert(owners, owner)
            end
        end

        for _, node in ipairs(dependencies) do
            if EngineScope.IsSupportedNameNode(node, instance) then
                if not EngineScope.IsGenericScannerName(node.Name) then
                    add(node.Name, node)
                end
            elseif node:IsA("Folder") then

                local isEntityFolder = false
                for _, alias in ipairs(EngineScope.EntityAliases) do
                    if EngineScope.NameMatches(node.Name, alias) then
                        isEntityFolder = true
                        break
                    end
                end
                if not isEntityFolder then
                    for _, hint in ipairs(EngineScope.NPCHints) do
                        if EngineScope.NameMatches(node.Name, hint) then
                            isEntityFolder = true
                            break
                        end
                    end
                end
                if isEntityFolder then
                    add(node.Name, node)
                end
            end

            local metadataNode = node == instance
                or node:IsA("Model")
                or node:IsA("Tool")
                or node:IsA("Folder")
                or node:IsA("Humanoid")
                or node:IsA("AnimationController")

            if metadataNode then
                for _, attributeName in ipairs(EngineScope.DisplayAttributes) do
                    local value = node:GetAttribute(attributeName)
                    if not EngineScope.IsGenericScannerName(value) then
                        add(value, node)
                    end
                end
            end

            if node:IsA("Humanoid") then
                if not EngineScope.IsGenericScannerName(node.DisplayName) then
                    add(node.DisplayName, node)
                end
            end
        end

        if instance:IsA("StringValue") then
            add(instance.Value, instance)
        elseif instance:IsA("ObjectValue") and instance.Value then
            local referenced = instance.Value
            if not EngineScope.IsGenericScannerName(referenced.Name) then
                add(referenced.Name, referenced)
            end
            if referenced:IsA("Model") or referenced:IsA("Tool") or referenced:IsA("Folder") then
                for _, attributeName in ipairs(EngineScope.DisplayAttributes) do
                    local value = referenced:GetAttribute(attributeName)
                    if not EngineScope.IsGenericScannerName(value) then
                        add(value, referenced)
                    end
                end
            end
        end

        for _, dependency in ipairs(dependencies) do
            local dependents = EngineScope.Engine.NameCacheDependents[dependency]
            if not dependents then
                dependents = setmetatable({}, {__mode = "k"})
                EngineScope.Engine.NameCacheDependents[dependency] = dependents
            end
            dependents[instance] = true
        end
        EngineScope.Engine.NameCandidateCache[instance] = {
            Results = results,
            Owners = owners,
            Dependencies = dependencies,
        }
        return results, owners
    end

    EngineScope.GenericCreatureLabelLookup =  {
        npc = true, npcs = true, enemy = true, enemies = true,
        monster = true, monsters = true, creature = true, creatures = true,
        hostile = true, hostiles = true, mutant = true, mutants = true,
        entity = true, entities = true, unknown = true, unknownentity = true,
        unidentifiedentity = true, unidentifiedcreature = true,
    }
    EngineScope.IsUsefulCreatureName = function(value)
        if type(value) ~= "string" or EngineScope.IsGenericScannerName(value) then
            return false
        end
        local compact = EngineScope.Normalize(value):gsub("%s+", ""):gsub("%d+$", "")
        return compact ~= "" and not EngineScope.GenericCreatureLabelLookup[compact]
    end
    EngineScope.FindCreatureDisplayAlias = function(candidates, owners)
        for index, candidate in ipairs(candidates or {}) do
            local owner = owners and owners[index]
            if owner and EngineScope.IsUsefulCreatureName(candidate)
                and (owner:IsA("Model") or owner:IsA("Humanoid")
                    or owner:IsA("AnimationController") or owner:IsA("Folder")) then
                return EngineScope.CanonicalizeCreatureAlias(candidate) or candidate, owner
            end
        end
        return nil, nil
    end

    EngineScope.FindAliasInCandidates = function(candidates, aliases, owners)
        for candidateIndex, candidate in ipairs(candidates) do
            for _, alias in ipairs(aliases) do
                if EngineScope.NameMatches(candidate, alias) then
                    return alias, owners and owners[candidateIndex] or nil
                end
            end
        end
        return nil, nil
    end

    EngineScope.FindAlias = function(instance, aliases)
        local candidates, owners = EngineScope.GetNameCandidates(instance)
        return EngineScope.FindAliasInCandidates(candidates, aliases, owners)
    end

    EngineScope.FindItemCategoryInCandidates = function(candidates, candidateOwners, enabledOnly)
        local bestCategory, bestAlias, bestOwner, bestScore = nil, nil, nil, -math.huge
        for candidateIndex, candidate in ipairs(candidates) do
            local normalized = EngineScope.Normalize(candidate)

            if (not enabledOnly or CrimsonScope.State.Categories.Terminals == true)
                and (normalized == "terminal" or normalized:match("^terminal %d+$")) then
                local score = normalized == "terminal" and 12000 or 11000
                if score > bestScore then
                    bestCategory, bestAlias = "Terminals", "Terminal"
                    bestOwner, bestScore = candidateOwners and candidateOwners[candidateIndex] or nil, score
                end
            end

            local checked = {}
            for token in string.gmatch(normalized, "%S+") do
                local records = EngineScope.ItemAliasIndex[token]
                if records then
                    for _, record in ipairs(records) do
                        local key = record.Category .. ":" .. record.Alias
                        if not checked[key] then
                            checked[key] = true
                            if (not enabledOnly or CrimsonScope.State.Categories[record.Category] == true)
                                and EngineScope.NameMatches(candidate, record.Alias) then
                                local aliasNormalized = EngineScope.Normalize(record.Alias)
                                local exact = normalized == aliasNormalized
                                local aliasWords = 0
                                for _ in string.gmatch(aliasNormalized, "%S+") do
                                    aliasWords += 1
                                end

                                local score = (exact and 10000 or 5000)
                                    + aliasWords * 100
                                    + #aliasNormalized
                                    - record.CategoryRank * 0.001
                                    - record.AliasRank * 0.00001
                                if score > bestScore then
                                    bestCategory = record.Category
                                    bestAlias = record.Alias
                                    bestOwner = candidateOwners and candidateOwners[candidateIndex] or nil
                                    bestScore = score
                                end
                            end
                        end
                    end
                end
            end
        end
        return bestCategory, bestAlias, bestOwner, bestScore
    end

    EngineScope.BackpackSizeFields =  {"BackpackSize", "PackSize", "CapacityTier", "SizeClass"}
    EngineScope.BackpackSubtypeAliases =  {
        "Large Military Backpack", "Large Tactical Backpack", "Large Backpack",
        "Backpack Large", "Backpack - Large", "Large Pack", "Large Rucksack",
        "Large Hiking Backpack", "Large Expedition Backpack", "Large Capacity Backpack",
        "Medium Military Backpack", "Medium Tactical Backpack", "Medium Backpack",
        "Backpack Medium", "Backpack - Medium", "Medium Pack", "Medium Rucksack",
        "Medium Hiking Backpack", "Standard Backpack", "Regular Backpack",
        "Small Military Backpack", "Small Tactical Backpack", "Small Backpack",
        "Backpack Small", "Backpack - Small", "Small Pack", "Small Rucksack",
        "Mini Backpack", "Compact Backpack", "Daypack",
    }

    EngineScope.GetBackpackDisplayAlias = function(instance, candidates, matchedAlias)
        local nameAlias = EngineScope.FindAliasInCandidates(candidates, EngineScope.BackpackSubtypeAliases)
        if nameAlias then
            return nameAlias
        end

        for _, node in ipairs(EngineScope.GetAncestors(instance)) do
            for _, tagName in ipairs(EngineScope.CollectionService:GetTags(node)) do
                local tag = EngineScope.Normalize(tagName)
                local hasPackWord = string.find(tag, "backpack", 1, true)
                    or string.find(tag, "rucksack", 1, true)
                    or string.find(tag, "knapsack", 1, true)
                    or string.find(tag, " pack", 1, true)
                if hasPackWord then
                    if string.find(tag, "small", 1, true) then
                        return "Small Backpack"
                    elseif string.find(tag, "medium", 1, true) then
                        return "Medium Backpack"
                    elseif string.find(tag, "large", 1, true) then
                        return "Large Backpack"
                    end
                end
            end
        end

        for _, node in ipairs(EngineScope.GetAncestors(instance)) do
            for _, field in ipairs(EngineScope.BackpackSizeFields) do
                local value = node:GetAttribute(field)
                if value ~= nil then
                    local size = EngineScope.Normalize(value):gsub("%s+", "")
                    if size == "s" or size == "small" then
                        return "Small Backpack"
                    elseif size == "m" or size == "med" or size == "medium" then
                        return "Medium Backpack"
                    elseif size == "l" or size == "large" then
                        return "Large Backpack"
                    end
                end
            end
        end

        for _, node in ipairs(EngineScope.GetAncestors(instance)) do
            local value = node:GetAttribute("BackpackType")
            if value ~= nil then
                local size = EngineScope.Normalize(value):gsub("%s+", "")
                if size == "s" or size == "small" then
                    return "Small Backpack"
                elseif size == "m" or size == "med" or size == "medium" then
                    return "Medium Backpack"
                elseif size == "l" or size == "large" then
                    return "Large Backpack"
                end
            end
        end

        return matchedAlias or "Backpack"
    end

    EngineScope.IsPlayerRelated = function(instance)
        if not instance then
            return false
        end

        for _, node in ipairs(EngineScope.GetAncestors(instance)) do
            if node == CrimsonScope.Player.Character or EngineScope.Engine.PlayerCharacters[node] then
                return true
            end
            if node:IsA("Model") and CrimsonScope.Players:GetPlayerFromCharacter(node) then
                return true
            end
        end

        return false
    end

    EngineScope.IsLocalCharacterRelated = function(instance)
        local localCharacter = CrimsonScope.Player.Character
        if not instance or not localCharacter then
            return false
        end
        for _, node in ipairs(EngineScope.GetAncestors(instance)) do
            if node == localCharacter then
                return true
            end
        end
        return false
    end

    EngineScope.GetPlayerCharacterOwner = function(instance)
        if not instance then
            return nil, nil
        end
        for _, node in ipairs(EngineScope.GetAncestors(instance)) do
            if node:IsA("Model") then
                local owner = CrimsonScope.Players:GetPlayerFromCharacter(node)
                if not owner then
                    for _, candidate in ipairs(CrimsonScope.Players:GetPlayers()) do
                        if candidate.Character == node then
                            owner = candidate
                            break
                        end
                    end
                end
                if owner then
                    return node, owner
                end
            end
        end
        return nil, nil
    end

    EngineScope.IsVisualBlocked = function(instance, category)
        if not instance then
            return false
        end
        if EngineScope.IsLocalCharacterRelated(instance) then
            return true
        end
        if category == "Players" then
            local _, owner = EngineScope.GetPlayerCharacterOwner(instance)
            return owner == nil or owner == CrimsonScope.Player
        end
        return EngineScope.IsPlayerRelated(instance)
    end

    EngineScope.RemoveTarget = nil
    EngineScope.EnqueueWithAncestors = nil

    EngineScope.RemoveCharacterTargets = function(character)
        if not character then
            return
        end

        EngineScope.Engine.PlayerCharacters[character] = true

        local removal = {}
        for target in pairs(EngineScope.Engine.Entries) do
            if target == character or target:IsDescendantOf(character) then
                table.insert(removal, target)
            end
        end

        for _, target in ipairs(removal) do
            EngineScope.RemoveTarget(target)
        end
    end

    EngineScope.WatchPlayer = function(player)
        if player.Character then
            EngineScope.Engine.PlayerCharacters[player.Character] = true
        end

        EngineScope.Connect(player.CharacterAdded, function(character)
            EngineScope.RemoveCharacterTargets(character)
            EngineScope.InvalidateNameCandidateCache(character)
            if player ~= CrimsonScope.Player then
                task.defer(function()
                    if not EngineScope.Engine.Stopped and CrimsonScope.State.Categories.Players
                        and character.Parent and EngineScope.EnqueueWithAncestors then
                        EngineScope.EnqueueWithAncestors(character, true, true)
                    end
                end)
            end
        end)

        EngineScope.Connect(player.CharacterRemoving, function(character)
            EngineScope.RemoveCharacterTargets(character)
            EngineScope.InvalidateNameCandidateCache(character)
        end)
    end

    for _, player in ipairs(CrimsonScope.Players:GetPlayers()) do
        EngineScope.WatchPlayer(player)
    end
    EngineScope.Connect(CrimsonScope.Players.PlayerAdded, EngineScope.WatchPlayer)
    EngineScope.Connect(CrimsonScope.Players.PlayerRemoving, function(player)
        if player.Character then
            EngineScope.RemoveCharacterTargets(player.Character)
        end
    end)

    EngineScope.IsDummyModel = function(model)
        if not model then
            return false
        end
        local normalized = EngineScope.Normalize(model.Name)
        if EngineScope.DummyLookup[normalized] then
            return true
        end
        for dummyName in pairs(EngineScope.DummyLookup) do
            if EngineScope.NameMatches(normalized, dummyName) then
                return true
            end
        end
        return false
    end

    EngineScope.IsExcluded = function(instance)
        for _, node in ipairs(EngineScope.GetAncestors(instance)) do
            if EngineScope.CollectionService:HasTag(node, "DevESP_Excluded") then
                return true
            end

            for attributeName, value in pairs(node:GetAttributes()) do
                if (attributeName == "ESPExclude"
                    or attributeName == "DevESP_Exclude"
                    or attributeName == "IgnoreESP")
                    and (value == true or (typeof(value) == "string" and string.lower(value) == "true")) then
                    return true
                end
            end
        end

        if CrimsonScope.State.Settings.IgnoreFurniture then
            local ownName = EngineScope.Normalize(instance.Name)
            local model = EngineScope.FindNearestModel(instance)
            local modelName = model and EngineScope.Normalize(model.Name) or ""
            local isFilteredWorldProp = EngineScope.FilteredWorldPropLookup[ownName] or EngineScope.GeometryLookup[ownName]
                or EngineScope.FilteredWorldPropLookup[modelName] or EngineScope.GeometryLookup[modelName]

            if isFilteredWorldProp then

                local ownCategory = EngineScope.RecognizedWorldPropCategoryLookup[ownName]
                local modelCategory = EngineScope.RecognizedWorldPropCategoryLookup[modelName]
                local recognizedCategory = ownCategory or modelCategory
                local categoryEnabled = recognizedCategory ~= nil
                    and CrimsonScope.State.Categories[recognizedCategory] == true
                if not categoryEnabled then
                    return true
                end
            end
        end

        return false
    end

    EngineScope.InvalidateRigCache = function(instance)
        for _, node in ipairs(EngineScope.GetAncestors(instance)) do
            if node:IsA("Model") then
                EngineScope.Engine.RigCache[node] = nil
            end
        end
    end

    EngineScope.GetRigInfo = function(model)
        if not model or not model:IsA("Model") then
            return nil
        end

        local cached = EngineScope.Engine.RigCache[model]
        if cached then
            return cached
        end

        local humanoid = model:FindFirstChildOfClass("Humanoid")
        local animationController = model:FindFirstChildOfClass("AnimationController")

        if not humanoid or not animationController then
            local stack = {}
            for _, child in ipairs(model:GetChildren()) do
                stack[#stack + 1] = child
            end
            local inspected = 0
            while #stack > 0 and (not humanoid or not animationController) and inspected < 256 do
                local node = stack[#stack]
                stack[#stack] = nil
                inspected += 1
                if node:IsA("Humanoid") then
                    humanoid = humanoid or node
                elseif node:IsA("AnimationController") then
                    animationController = animationController or node
                elseif not node:IsA("Model") and (node:IsA("Folder")
                    or node:IsA("Configuration") or node:IsA("Accessory") or node:IsA("Tool")) then
                    local ok, children = pcall(function()
                        return node:GetChildren()
                    end)
                    if ok then
                        for _, child in ipairs(children) do
                            stack[#stack + 1] = child
                        end
                    end
                end
            end
        end

        cached = {
            Humanoid = humanoid,
            AnimationController = animationController,
        }
        EngineScope.Engine.RigCache[model] = cached
        return cached
    end

    EngineScope.FindRigModel = function(instance)
        local fallback = EngineScope.FindNearestModel(instance)
        for _, node in ipairs(EngineScope.GetAncestors(instance)) do
            if node:IsA("Model") then
                local info = EngineScope.GetRigInfo(node)
                if info and (info.Humanoid or info.AnimationController) then
                    return node
                end
            end
        end
        return fallback
    end

    EngineScope.GetExplicitCategory = function(instance)
        for _, node in ipairs(EngineScope.GetAncestors(instance)) do

            for _, tagName in ipairs(EngineScope.CollectionService:GetTags(node)) do
                local category = EngineScope.TagMap[tagName]
                if category and (category ~= "Locations" or node == instance) then
                    return category, node
                elseif tagName == "DevESP_Target" then
                    return "Creatures", node
                end
            end

            for attributeName, value in pairs(node:GetAttributes()) do
                if EngineScope.BooleanHazmatAttributeLookup[attributeName]
                    and (value == true or (typeof(value) == "string" and string.lower(value) == "true")) then
                    return "Hazmat", node
                end
                if EngineScope.BooleanMycoStimAttributeLookup[attributeName]
                    and (value == true or (typeof(value) == "string" and string.lower(value) == "true")) then
                    return "MycoStim", node
                end
                if EngineScope.BooleanCraftingAttributeLookup[attributeName]
                    and (value == true or (typeof(value) == "string" and string.lower(value) == "true")) then
                    return "Crafting", node
                end
                local booleanItemCategory = EngineScope.BooleanItemCategoryMap[attributeName]
                if booleanItemCategory
                    and (value == true or (typeof(value) == "string" and string.lower(value) == "true")) then
                    return booleanItemCategory, node
                end
                local propCategory = EngineScope.BooleanWorldPropAttributeMap[attributeName]
                if propCategory
                    and (value == true or (typeof(value) == "string" and string.lower(value) == "true")) then
                    return propCategory, node
                end
                if EngineScope.CategoryAttributes[attributeName] and value ~= nil then
                    local key = EngineScope.Normalize(value):gsub("%s+", "")
                    local category = EngineScope.AttributeCategoryMap[key]
                    if attributeName == "BackpackType"
                        and (key == "small" or key == "s" or key == "medium"
                            or key == "med" or key == "m" or key == "large" or key == "l") then
                        return "Backpacks", node
                    end
                    if category and (category ~= "Locations" or node == instance) then
                        return category, node
                    end
                end
            end
        end
        return nil, nil
    end

    EngineScope.HasCreatureMarker = function(instance)

        for _, node in ipairs(EngineScope.GetAncestors(instance)) do
            for attributeName, value in pairs(node:GetAttributes()) do
                if EngineScope.BooleanCreatureAttributeLookup[attributeName]
                    and (value == true or (typeof(value) == "string" and string.lower(value) == "true")) then
                    return true
                end
            end
        end
        return false
    end

    EngineScope.HasNPCHintCandidates = function(candidates)
        for _, candidate in ipairs(candidates) do
            for _, hint in ipairs(EngineScope.NPCHints) do
                if EngineScope.NameMatches(candidate, hint) then
                    return true
                end
            end
        end
        return false
    end

    EngineScope.HasUnknownObjectMarker = function(instance)

        for _, node in ipairs(EngineScope.GetAncestors(instance)) do
            for _, tagName in ipairs(EngineScope.CollectionService:GetTags(node)) do
                if tagName == "Pickup" or tagName == "Collectible"
                    or tagName == "Interactable" or tagName == "DevESP_Unknown"
                    or tagName == "ESP_Unknown" or tagName == "ESP_UnknownObject" then
                    return true
                end
            end

            for attributeName, value in pairs(node:GetAttributes()) do
                if (attributeName == "IsPickup" or attributeName == "IsCollectible"
                    or attributeName == "IsInteractable" or attributeName == "UnknownObject"
                    or attributeName == "ScannerUnknown")
                    and (value == true or (typeof(value) == "string"
                        and string.lower(value) == "true")) then
                    return true
                end
            end
        end

        return EngineScope.FindNearestTool(instance) ~= nil
    end

    EngineScope.CategoryEnabled = function(category)
        if category == "Locations" then
            return CrimsonScope.State.Settings.LocationText == true or CrimsonScope.State.Settings.LocationMarkers == true
        end
        return CrimsonScope.State.Categories[category] == true
    end

    EngineScope.TrackCategoryEnabled = function(category)
        if category == "Creatures" then
            return CrimsonScope.State.Categories.Creatures == true
                or CrimsonScope.State.Settings.EntityDetectorEnabled == true
                or CrimsonScope.State.Settings.AimAssistEnabled == true
                or CrimsonScope.State.Settings.ThreatRadarEnabled == true
                or CrimsonScope.State.Settings.OffscreenCreatureIndicators == true
        end
        return EngineScope.CategoryEnabled(category)
    end

    EngineScope.IsLocationAnchorClass = function(node)
        return node:IsA("Model") or node:IsA("Folder") or node:IsA("BasePart")
    end

    EngineScope.FindLocationNode = function(instance)
        for _, node in ipairs(EngineScope.GetAncestors(instance)) do
            if not EngineScope.IsLocationAnchorClass(node) then
                continue
            end

            local tagged = false
            for tagName in pairs(EngineScope.LocationTags) do
                if EngineScope.CollectionService:HasTag(node, tagName) then
                    tagged = true
                    break
                end
            end

            local marked = node:GetAttribute("IsLocation") == true
                or node:GetAttribute("IsArea") == true
                or node:GetAttribute("IsZone") == true
                or node:GetAttribute("LocationAnchor") == true

            local namedByAttribute = false
            for _, attributeName in ipairs(EngineScope.LocationNameAttributes) do
                local value = node:GetAttribute(attributeName)
                if typeof(value) == "string" and EngineScope.LocationLookup[EngineScope.Normalize(value)] then
                    namedByAttribute = true
                    break
                end
            end

            local namedSelf = node == instance
                and EngineScope.LocationLookup[EngineScope.Normalize(node.Name)] == true

            if tagged or marked or namedByAttribute or namedSelf then
                return node
            end
        end
        return nil
    end

    EngineScope.ResolvePart = function(target)
        if not target or not target.Parent then
            return nil
        end

        if target:IsA("BasePart") then
            return target
        end

        if target:IsA("Tool") then
            local handle = target:FindFirstChild("Handle", true)
            if handle and handle:IsA("BasePart") then
                return handle
            end
            return target:FindFirstChildWhichIsA("BasePart", true)
        end

        if target:IsA("Model") then
            if target.PrimaryPart and target.PrimaryPart:IsA("BasePart") then
                return target.PrimaryPart
            end

            for _, partName in ipairs({
                "HumanoidRootPart", "RootPart", "Torso", "UpperTorso", "LowerTorso", "Head",
            }) do
                local part = target:FindFirstChild(partName, true)
                if part and part:IsA("BasePart") then
                    return part
                end
            end

            return target:FindFirstChildWhichIsA("BasePart", true)
        end

        return nil
    end

    EngineScope.ResolveTarget = function(instance, category, ownerNode, aliasEvidence, alias)
        if category == "Players" then
            local character, owner = EngineScope.GetPlayerCharacterOwner(instance)
            if character and owner and owner ~= CrimsonScope.Player then
                return character
            end
            return nil
        end

        if instance:IsA("ObjectValue") and instance.Value
            and instance.Value:IsDescendantOf(CrimsonScope.Workspace)
            and (instance.Value:IsA("Model") or instance.Value:IsA("BasePart") or instance.Value:IsA("Tool")) then
            return instance.Value
        end

        if category == "Locations" then
            if ownerNode and (ownerNode:IsA("Model") or ownerNode:IsA("BasePart")) then
                return ownerNode
            end

            local model = EngineScope.FindNearestModel(instance)
            if model then
                return model
            end

            if instance:IsA("BasePart") then
                return instance
            end

            if ownerNode then
                local ownerPart = ownerNode:FindFirstChildWhichIsA("BasePart", true)
                if ownerPart then
                    return ownerPart
                end
            end

            return instance:FindFirstChildWhichIsA("BasePart", true)
        end

        if category == "Creatures" then

            if aliasEvidence and alias then
                local exactModel = nil
                local partialModel = nil
                local normalizedAlias = EngineScope.Normalize(alias)
                local compactAlias = normalizedAlias:gsub("%s+", "")

                for _, node in ipairs(EngineScope.GetAncestors(aliasEvidence)) do
                    if node:IsA("Model") then
                        local exact = EngineScope.Normalize(node.Name) == normalizedAlias
                            or EngineScope.Normalize(node.Name):gsub("%s+", "") == compactAlias
                        local matches = exact or EngineScope.NameMatches(node.Name, alias)

                        if not matches then
                            for _, attributeName in ipairs(EngineScope.DisplayAttributes) do
                                local value = node:GetAttribute(attributeName)
                                if typeof(value) == "string" and EngineScope.NameMatches(value, alias) then
                                    matches = true
                                    exact = EngineScope.Normalize(value) == normalizedAlias
                                        or EngineScope.Normalize(value):gsub("%s+", "") == compactAlias
                                    break
                                end
                            end
                        end

                        if matches then
                            partialModel = partialModel or node
                            if exact then
                                exactModel = node
                            end
                        end
                    end
                end

                local namedModel = exactModel or partialModel
                if namedModel then
                    return namedModel
                end
            end

            local rig = EngineScope.FindRigModel(instance)
            if rig then
                return rig
            end

            local model = EngineScope.FindNearestModel(instance)
            if model then
                return model
            end

            if instance:IsA("BasePart") then
                return instance
            end

            return instance:FindFirstChildWhichIsA("BasePart", true)
        end

        local tool = EngineScope.FindNearestTool(instance)
        if tool then
            return tool
        end
        if instance:IsA("Tool") then
            return instance
        end

        local model = EngineScope.FindNearestModel(instance)
        if model then
            return model
        end
        if instance:IsA("BasePart") then
            return instance
        end

        return instance:FindFirstChildWhichIsA("BasePart", true)
    end

    EngineScope.GetAttributeDisplayName = function(node)
        if not node then
            return nil
        end
        for _, attributeName in ipairs(EngineScope.DisplayAttributes) do
            local value = node:GetAttribute(attributeName)
            if typeof(value) == "string" and value ~= "" and not EngineScope.IsGenericScannerName(value) then
                return value
            end
        end
        return nil
    end

    EngineScope.GetDisplayName = function(target, source, alias, category)
        if category == "Players" then
            local owner = target and CrimsonScope.Players:GetPlayerFromCharacter(target)
            if owner then
                local displayName = owner.DisplayName
                if displayName and displayName ~= "" and displayName ~= owner.Name then
                    return displayName .. "  (@" .. owner.Name .. ")"
                end
                return owner.Name
            end
            return (alias and alias ~= "") and alias or (target and target.Name or "Player")
        end
        if category == "Creatures" and alias and alias ~= "Unknown" and alias ~= "Unidentified Creature" then
            return alias
        end

        if category == "Locations" then
            for _, node in ipairs(EngineScope.GetAncestors(target)) do
                for _, attributeName in ipairs(EngineScope.LocationNameAttributes) do
                    local value = node:GetAttribute(attributeName)
                    if typeof(value) == "string" and value ~= "" then
                        return value
                    end
                end
            end
            local key = EngineScope.Normalize(target.Name)
            if EngineScope.LocationCanonicalByKey[key] then
                return EngineScope.LocationCanonicalByKey[key]
            end
        end

        if category == "Backpacks" and alias then
            local normalizedAlias = EngineScope.Normalize(alias)
            if string.find(normalizedAlias, "small", 1, true)
                or string.find(normalizedAlias, "medium", 1, true)
                or string.find(normalizedAlias, "large", 1, true)
                or string.find(normalizedAlias, "mini", 1, true)
                or string.find(normalizedAlias, "compact", 1, true) then
                return alias
            end
        end

        for _, node in ipairs(EngineScope.GetAncestors(target)) do
            local value = EngineScope.GetAttributeDisplayName(node)
            if value then
                return value
            end
        end

        if source then
            for _, node in ipairs(EngineScope.GetAncestors(source)) do
                if node:IsA("Humanoid") and node.DisplayName ~= "" then
                    return node.DisplayName
                end
                local value = EngineScope.GetAttributeDisplayName(node)
                if value then
                    return value
                end
            end
        end

        local rig = source and EngineScope.FindRigModel(source) or EngineScope.FindRigModel(target)
        local rigInfo = rig and EngineScope.GetRigInfo(rig) or nil
        if rigInfo and rigInfo.Humanoid and rigInfo.Humanoid.DisplayName ~= "" then
            return rigInfo.Humanoid.DisplayName
        end

        if alias and alias ~= "Unknown" and alias ~= "Unidentified Creature" then
            return alias
        end

        if target and target.Name and not EngineScope.IsGenericScannerName(target.Name) then
            return target.Name
        end

        if source and source.Name and not EngineScope.IsGenericScannerName(source.Name) then
            return source.Name
        end

        if category == "Creatures" then
            return "Unidentified Creature"
        elseif category == "Unknown" then
            return "Unclassified Object"
        end
        return tostring(category or "Detected") .. " Object"
    end

    EngineScope.Classify = function(instance)
        if not instance or not instance.Parent then
            return nil
        end
        if EngineScope.IsLocalCharacterRelated(instance) then
            return nil
        end

        local playerCharacter, playerOwner = EngineScope.GetPlayerCharacterOwner(instance)
        if playerCharacter then
            if instance ~= playerCharacter then
                return nil
            end
            if playerOwner and playerOwner ~= CrimsonScope.Player and CrimsonScope.State.Categories.Players then
                return "Players", playerCharacter, playerOwner.DisplayName .. " (@" .. playerOwner.Name .. ")", instance
            end
            return nil
        end

        if EngineScope.IsPlayerRelated(instance) or EngineScope.IsExcluded(instance) then
            return nil
        end

        if instance:IsA("ObjectValue") and instance.Value
            and (EngineScope.IsPlayerRelated(instance.Value) or EngineScope.IsExcluded(instance.Value)) then
            return nil
        end

        if instance:IsA("Humanoid") or instance:IsA("AnimationController")
            or instance:IsA("Attachment") or instance:IsA("Weld")
            or instance:IsA("WeldConstraint") or instance:IsA("Motor6D") then
            return nil
        end

        local locationNode = EngineScope.FindLocationNode(instance)

        if locationNode == instance and EngineScope.CategoryEnabled("Locations") then
            return "Locations", EngineScope.ResolveTarget(instance, "Locations", locationNode), nil, instance
        end

        local explicit, ownerNode = EngineScope.GetExplicitCategory(instance)
        if explicit then

            if explicit == "Unknown" then
                -- A generic Unknown tag must never hide an item with a known category.
                -- This also promotes quest clues and Laser Sight out of Unknown ESP.
                local candidates, owners = EngineScope.GetNameCandidates(instance)
                local knownCategory, knownAlias, knownOwner =
                    EngineScope.FindItemCategoryInCandidates(candidates, owners, false)
                if knownCategory then
                    if not EngineScope.TrackCategoryEnabled(knownCategory) then
                        return nil
                    end
                    if knownCategory == "Backpacks" then
                        knownAlias = EngineScope.GetBackpackDisplayAlias(instance, candidates, knownAlias)
                    end
                    return knownCategory,
                        EngineScope.ResolveTarget(instance, knownCategory, knownOwner, nil, knownAlias),
                        knownAlias, instance, knownOwner
                end
            end
            if not EngineScope.TrackCategoryEnabled(explicit) then
                return nil
            end
            local alias, aliasEvidence
            if explicit == "Creatures" then
                alias, aliasEvidence = EngineScope.FindAlias(instance, EngineScope.EntityAliases)
                if not alias then
                    local candidates, owners = EngineScope.GetNameCandidates(instance)
                    alias, aliasEvidence = EngineScope.FindCreatureDisplayAlias(candidates, owners)
                end
                alias = EngineScope.CanonicalizeCreatureAlias(alias) or "Unidentified Creature"
            elseif explicit == "Backpacks" then

                local backpackCandidates = EngineScope.GetNameCandidates(instance)
                alias = EngineScope.GetBackpackDisplayAlias(instance, backpackCandidates, nil)
            end
            return explicit, EngineScope.ResolveTarget(instance, explicit, ownerNode, aliasEvidence, alias), alias, instance, aliasEvidence
        end

        local wantCreatures = EngineScope.TrackCategoryEnabled("Creatures")
        local wantItems = EngineScope.ItemCategoryEnabledCount > 0
        if not wantCreatures and not wantItems then
            return nil
        end

        local candidates, candidateOwners = EngineScope.GetNameCandidates(instance)

        local memoryRecord, memoryOwner, memoryName = EngineScope.GetMemoryMatch(candidates, candidateOwners)
        if memoryRecord then
            local rememberedCategory = memoryRecord.Category
            if EngineScope.TrackCategoryEnabled(rememberedCategory) then
                local rememberedAlias = memoryRecord.DisplayName or memoryName
                return rememberedCategory,
                    EngineScope.ResolveTarget(instance, rememberedCategory, memoryOwner, nil, rememberedAlias),
                    rememberedAlias, instance, memoryOwner
            else
                return nil
            end
        end

        if EngineScope.IsGenericScannerName(instance.Name) then
            local hasUsefulCandidate = false
            for _, candidate in ipairs(candidates) do
                if not EngineScope.IsGenericScannerName(candidate) then
                    hasUsefulCandidate = true
                    break
                end
            end
            if not hasUsefulCandidate then
                return nil
            end
        end

        if wantCreatures then

            local entityAlias, aliasEvidence = EngineScope.FindAliasInCandidates(
                candidates,
                EngineScope.EntityAliases,
                candidateOwners
            )
            if entityAlias then
                entityAlias = EngineScope.CanonicalizeCreatureAlias(entityAlias)
                return "Creatures", EngineScope.ResolveTarget(instance, "Creatures", nil, aliasEvidence, entityAlias), entityAlias, instance, aliasEvidence
            end

            if EngineScope.HasCreatureMarker(instance) then
                local displayAlias, displayEvidence = EngineScope.FindCreatureDisplayAlias(candidates, candidateOwners)
                return "Creatures",
                    EngineScope.ResolveTarget(instance, "Creatures", nil, displayEvidence, displayAlias),
                    displayAlias or "Unidentified Creature", instance, displayEvidence
            end

            if CrimsonScope.State.Settings.HumanoidValidation then
                local rig = EngineScope.FindRigModel(instance)
                if rig and not EngineScope.IsDummyModel(rig) then
                    local info = EngineScope.GetRigInfo(rig)
                    if info and info.Humanoid then
                        local rigCandidates, rigOwners = EngineScope.GetNameCandidates(rig)
                        local displayAlias, displayEvidence = EngineScope.FindCreatureDisplayAlias(rigCandidates, rigOwners)
                        return "Creatures", rig, displayAlias or "Unidentified Creature", instance, displayEvidence
                    end
                end
            end

            local animatedRig = EngineScope.FindRigModel(instance)
            if animatedRig and not EngineScope.IsDummyModel(animatedRig) then
                local info = EngineScope.GetRigInfo(animatedRig)
                if info and info.AnimationController and EngineScope.HasNPCHintCandidates(candidates) then
                    local rigCandidates, rigOwners = EngineScope.GetNameCandidates(animatedRig)
                    local displayAlias, displayEvidence = EngineScope.FindCreatureDisplayAlias(rigCandidates, rigOwners)
                    return "Creatures", animatedRig, displayAlias or "Unidentified Creature", instance, displayEvidence
                end
            end
        end

        if wantItems then

            local itemCategory, itemAlias, itemEvidence = EngineScope.FindItemCategoryInCandidates(
                candidates, candidateOwners, true
            )
            if itemCategory then
                if itemCategory == "Backpacks" then
                    itemAlias = EngineScope.GetBackpackDisplayAlias(instance, candidates, itemAlias)
                end
                return itemCategory, EngineScope.ResolveTarget(instance, itemCategory, itemEvidence), itemAlias, instance, itemEvidence
            end

            local knownCategory = EngineScope.FindItemCategoryInCandidates(candidates, candidateOwners, false)
            if knownCategory then
                return nil
            end
        end

        if CrimsonScope.State.Categories.Unknown and EngineScope.HasUnknownObjectMarker(instance) then
            local tool = EngineScope.FindNearestTool(instance)
            local displayName = tool and tool.Name or instance.Name
            return "Unknown", EngineScope.ResolveTarget(instance, "Unknown"), displayName, instance
        end

        if CrimsonScope.State.Categories.Resources then
            local tool = EngineScope.FindNearestTool(instance)
            if tool then
                return "Resources", tool, tool.Name, instance
            end
        end

        return nil
    end

    EngineScope.RecordUnknownCandidate = function(instance, reason)
        if not instance or not instance.Parent then
            return
        end
        local reviewTarget = EngineScope.FindNearestTool(instance) or EngineScope.FindNearestModel(instance) or instance
        local existing = EngineScope.Engine.UnknownReviewSeen[reviewTarget]
        if existing then
            existing.LastSeen = os.clock()
            if reason and existing.Reason == "Marked object; awaiting review" then
                existing.Reason = reason
            end
            return
        end

        local okPath, fullName = pcall(function()
            return reviewTarget:GetFullName()
        end)
        local record = {
            Instance = reviewTarget,
            Source = instance,
            Name = reviewTarget.Name,
            Class = reviewTarget.ClassName,
            Path = okPath and fullName or reviewTarget.Name,
            Reason = reason or "Marked object; awaiting review",
            FirstSeen = os.clock(),
            LastSeen = os.clock(),
        }
        EngineScope.Engine.UnknownReviewSeen[reviewTarget] = record
        EngineScope.Engine.UnknownReview[#EngineScope.Engine.UnknownReview + 1] = record
        EngineScope.Engine.UnknownReviewTotal += 1

        while #EngineScope.Engine.UnknownReview > 80 do
            local removed = table.remove(EngineScope.Engine.UnknownReview, 1)
            if removed and removed.Instance then
                EngineScope.Engine.UnknownReviewSeen[removed.Instance] = nil
            end
            EngineScope.Engine.UnknownReviewTrimmed += 1
        end
    end

    EngineScope.BuildClassificationInfo = function(instance, category, alias, source, aliasEvidence)
        local info = {
            Category = category,
            Confidence = 0.70,
            Method = "Fallback",
            Evidence = "Candidate accepted by a general scanner rule",
            MatchedName = alias,
        }

        if category == "Players" then
            info.Confidence = 1.0
            info.Method = "PlayerService"
            info.Evidence = "Character belongs to a non-local Player"
            return info
        end

        for _, node in ipairs(EngineScope.GetAncestors(instance)) do
            for _, tagName in ipairs(EngineScope.CollectionService:GetTags(node)) do
                if EngineScope.TagMap[tagName] == category or (tagName == "DevESP_Target" and category == "Creatures") then
                    info.Confidence = 1.0
                    info.Method = "DeveloperTag"
                    info.Evidence = "Tag: " .. tagName
                    info.MatchedName = node.Name
                    return info
                end
            end
        end

        for _, node in ipairs(EngineScope.GetAncestors(instance)) do
            for attributeName, value in pairs(node:GetAttributes()) do
                local normalizedValue = EngineScope.Normalize(value):gsub("%s+", "")
                local mappedCategory = EngineScope.AttributeCategoryMap[normalizedValue]
                local typedBackpack = attributeName == "BackpackType"
                    and (normalizedValue == "small" or normalizedValue == "s"
                        or normalizedValue == "medium" or normalizedValue == "med"
                        or normalizedValue == "m" or normalizedValue == "large" or normalizedValue == "l")
                if (EngineScope.CategoryAttributes[attributeName] and (mappedCategory == category or (typedBackpack and category == "Backpacks")))
                    or (category == "Hazmat" and EngineScope.BooleanHazmatAttributeLookup[attributeName]
                        and (value == true or (typeof(value) == "string" and string.lower(value) == "true")) )
                    or (category == "MycoStim" and EngineScope.BooleanMycoStimAttributeLookup[attributeName]
                        and (value == true or (typeof(value) == "string" and string.lower(value) == "true")) )
                    or (category == "Crafting" and EngineScope.BooleanCraftingAttributeLookup[attributeName]
                        and (value == true or (typeof(value) == "string" and string.lower(value) == "true")) )
                    or (EngineScope.BooleanItemCategoryMap[attributeName] == category
                        and (value == true or (typeof(value) == "string" and string.lower(value) == "true")) ) then
                    info.Confidence = 0.99
                    info.Method = "DeveloperAttribute"
                    info.Evidence = attributeName .. " = " .. tostring(value)
                    info.MatchedName = typeof(value) == "string" and value or alias
                    return info
                end
            end
        end

        if category == "Locations" then
            info.Confidence = 0.94
            info.Method = "LocationAnchor"
            info.Evidence = "Recognized location name, marker, or location metadata"
            return info
        end

        local candidates, owners = EngineScope.GetNameCandidates(instance)
        local memory, memoryOwner, memoryName = EngineScope.GetMemoryMatch(candidates, owners)
        if memory and memory.Category == category then
            info.Confidence = 0.96
            info.Method = "ApprovedMemory"
            info.Evidence = "Previously approved exact-name classification"
            info.MatchedName = memory.DisplayName or memoryName
            info.EvidenceNode = memoryOwner
            return info
        end

        if category == "Creatures" and aliasEvidence then
            info.Confidence = 0.97
            info.Method = "KnownCreatureAlias"
            info.Evidence = "Known creature alias matched on " .. aliasEvidence.Name
            info.MatchedName = alias
            return info
        end

        local candidates, owners = EngineScope.GetNameCandidates(instance)
        if alias and alias ~= "Unknown" then
            for index, candidate in ipairs(candidates) do
                if EngineScope.NameMatches(candidate, alias) then
                    local exact = EngineScope.Normalize(candidate) == EngineScope.Normalize(alias)
                    info.Confidence = exact and 0.97 or 0.92
                    info.Method = category == "Creatures" and "CreatureNameAlias" or "ItemNameAlias"
                    info.Evidence = string.format("Matched alias '%s' in name '%s'", alias, candidate)
                    info.MatchedName = candidate
                    info.EvidenceNode = owners and owners[index] or nil
                    return info
                end
            end
        end

        if category == "Creatures" then
            if EngineScope.HasCreatureMarker(instance) then
                info.Confidence = 0.91
                info.Method = "CreatureMarker"
                info.Evidence = "Creature marker attribute present"
                return info
            end
            local rig = EngineScope.FindRigModel(instance)
            local rigInfo = rig and EngineScope.GetRigInfo(rig) or nil
            if rigInfo and rigInfo.Humanoid then
                info.Confidence = 0.78
                info.Method = "HumanoidRig"
                info.Evidence = "Non-player rig contains a Humanoid"
                return info
            elseif rigInfo and rigInfo.AnimationController and EngineScope.HasNPCHintCandidates(candidates) then
                info.Confidence = 0.84
                info.Method = "AnimatedNPCRig"
                info.Evidence = "AnimationController plus NPC naming hint"
                return info
            end
        end

        if category == "Unknown" then
            info.Confidence = 0.35
            info.Method = "UnknownMarker"
            info.Evidence = "Pickup / collectible / interactable marker; manual review recommended"
            return info
        end

        return info
    end

    EngineScope.ClassifyCore =  EngineScope.Classify
    EngineScope.Classify = function(instance)
        local category, target, alias, source, aliasEvidence = EngineScope.ClassifyCore(instance)
        local shouldReviewUnknown = category == "Unknown" or category == nil
        local knownCategoryDisabled = false
        if category == nil and instance and instance.Parent then
            local explicitCategory = EngineScope.GetExplicitCategory(instance)
            if explicitCategory and explicitCategory ~= "Unknown"
                and not EngineScope.CategoryEnabled(explicitCategory) then
                knownCategoryDisabled = true
            else
                local candidates, owners = EngineScope.GetNameCandidates(instance)
                local knownEntity = EngineScope.FindAliasInCandidates(candidates, EngineScope.EntityAliases, owners)
                local knownItemCategory = EngineScope.FindItemCategoryInCandidates(candidates)
                local memoryRecord = EngineScope.GetMemoryMatch(candidates, owners)
                if (knownEntity and not CrimsonScope.State.Categories.Creatures)
                    or (knownItemCategory and not CrimsonScope.State.Categories[knownItemCategory])
                    or (memoryRecord and not EngineScope.CategoryEnabled(memoryRecord.Category)) then
                    knownCategoryDisabled = true
                end
            end
        end
        if category == "Resources" and source then
            local tool = EngineScope.FindNearestTool(source)
            if tool then
                local candidates = EngineScope.GetNameCandidates(source)
                local knownCategory = EngineScope.FindItemCategoryInCandidates(candidates)
                if not knownCategory then
                    shouldReviewUnknown = true
                end
            end
        end
        if shouldReviewUnknown and not knownCategoryDisabled and instance and instance.Parent
            and not EngineScope.IsLocalCharacterRelated(instance) and not EngineScope.IsExcluded(instance)
            and (category == "Unknown" or EngineScope.HasUnknownObjectMarker(instance)) then
            EngineScope.RecordUnknownCandidate(instance, category == "Unknown"
                and "Explicitly marked unknown object" or "Marked object has no recognized category")
        end

        if not category then
            return nil
        end
        local classificationInfo = EngineScope.BuildClassificationInfo(instance, category, alias, source, aliasEvidence)
        local method = classificationInfo.Method
        EngineScope.Engine.ClassificationMethodCounts[method] = (EngineScope.Engine.ClassificationMethodCounts[method] or 0) + 1
        if method == "ApprovedMemory" then
            EngineScope.Engine.MemoryMatchCount += 1
        end
        return category, target, alias, source, aliasEvidence, classificationInfo
    end

    EngineScope.GetDistance = function(part)
        local camera = CrimsonScope.Workspace.CurrentCamera
        if not camera or not part or not part.Parent then
            return nil
        end
        return (camera.CFrame.Position - part.Position).Magnitude
    end

    EngineScope.UpdateEntityStatus = function(name, delta)
        if not EngineScope.KnownEntityNames[name] then
            return
        end

        EngineScope.Engine.EntityCounts[name] = math.max(0, (EngineScope.Engine.EntityCounts[name] or 0) + delta)
        local count = EngineScope.Engine.EntityCounts[name]

        local status = count > 0
            and (count == 1 and "DETECTED" or ("DETECTED x" .. tostring(count)))
            or "SEARCHING"

        pcall(function()
            CrimsonScope.Interface.SetEntityStatus(name, status, count > 0 and CrimsonScope.T.Green or CrimsonScope.T.Muted)
        end)
    end

    EngineScope.Engine.RemoveBoxAdornment = function(entry)
        if entry and entry.BoxAdornment then
            pcall(function() entry.BoxAdornment:Destroy() end)
            entry.BoxAdornment = nil
            EngineScope.Engine.Boxes = math.max(0,EngineScope.Engine.Boxes-1)
        end
    end

    EngineScope.SetLabelCandidate = function(entry, enabled)
        if not entry then return end
        local index = EngineScope.Engine.LabelCandidateIndex[entry]
        if enabled then
            if index then return end
            local nextIndex = #EngineScope.Engine.LabelCandidateEntries + 1
            EngineScope.Engine.LabelCandidateEntries[nextIndex] = entry
            EngineScope.Engine.LabelCandidateIndex[entry] = nextIndex
            return
        end
        if not index then return end
        local lastIndex = #EngineScope.Engine.LabelCandidateEntries
        local lastEntry = EngineScope.Engine.LabelCandidateEntries[lastIndex]
        EngineScope.Engine.LabelCandidateEntries[index] = lastEntry
        EngineScope.Engine.LabelCandidateEntries[lastIndex] = nil
        EngineScope.Engine.LabelCandidateIndex[entry] = nil
        if lastEntry and lastEntry ~= entry then
            EngineScope.Engine.LabelCandidateIndex[lastEntry] = index
        end
    end

    EngineScope.AddHighlightIndex = function(entry)
        if not entry or not entry.Highlight or EngineScope.Engine.HighlightIndex[entry] then return end
        local nextIndex = #EngineScope.Engine.HighlightEntries + 1
        EngineScope.Engine.HighlightEntries[nextIndex] = entry
        EngineScope.Engine.HighlightIndex[entry] = nextIndex
    end

    EngineScope.RemoveHighlightIndex = function(entry)
        if not entry then return end
        local index = EngineScope.Engine.HighlightIndex[entry]
        if not index then return end
        local lastIndex = #EngineScope.Engine.HighlightEntries
        local lastEntry = EngineScope.Engine.HighlightEntries[lastIndex]
        EngineScope.Engine.HighlightEntries[index] = lastEntry
        EngineScope.Engine.HighlightEntries[lastIndex] = nil
        EngineScope.Engine.HighlightIndex[entry] = nil
        if lastEntry and lastEntry ~= entry then
            EngineScope.Engine.HighlightIndex[lastEntry] = index
        end
    end

    EngineScope.MAX_HIGHLIGHT_POOL =  128
    EngineScope.RecycleHighlight = function(highlight)
        if not highlight then
            return false
        end
        local resetOK = pcall(function()
            highlight.Enabled = false
            highlight.Parent = nil
            highlight.Adornee = nil
        end)
        if resetOK and #EngineScope.Engine.HighlightPool < EngineScope.MAX_HIGHLIGHT_POOL then
            EngineScope.Engine.HighlightPool[#EngineScope.Engine.HighlightPool + 1] = highlight
            EngineScope.Engine.HighlightRecycleCount += 1
            return true
        end
        pcall(function()
            highlight:Destroy()
        end)
        EngineScope.Engine.HighlightDestroyCount += 1
        return false
    end

    EngineScope.AcquireHighlight = function()
        while #EngineScope.Engine.HighlightPool > 0 do
            local highlight = table.remove(EngineScope.Engine.HighlightPool)
            local reuseOK = pcall(function()
                highlight.Enabled = true
                highlight.Parent = nil
            end)
            if reuseOK then
                EngineScope.Engine.HighlightReuseCount += 1
                return highlight
            end
            pcall(function()
                highlight:Destroy()
            end)
            EngineScope.Engine.HighlightDestroyCount += 1
        end
        EngineScope.Engine.HighlightCreateCount += 1
        return Instance.new("Highlight")
    end

    EngineScope.DestroyBillboard = function(entry)
        if not entry or not entry.Billboard then
            return
        end
        local billboard = entry.Billboard
        entry.Billboard = nil
        EngineScope.Engine.BillboardEntries[entry] = nil
        pcall(function() billboard:Destroy() end)
        EngineScope.Engine.Labels = math.max(0, EngineScope.Engine.Labels - 1)
        EngineScope.Engine.LabelDestroyCount += 1
    end

    EngineScope.RemoveVisuals = function(entry)
        if not entry then
            return
        end
        EngineScope.SetLabelCandidate(entry, false)
        if EngineScope.Engine.RemoveBoxAdornment then EngineScope.Engine.RemoveBoxAdornment(entry) end

        if entry.Highlight then
            local highlight = entry.Highlight
            EngineScope.RemoveHighlightIndex(entry)
            entry.Highlight = nil
            EngineScope.Engine.Highlights = math.max(0, EngineScope.Engine.Highlights - 1)
            EngineScope.RecycleHighlight(highlight)
        end

        EngineScope.DestroyBillboard(entry)
    end

    EngineScope.RebuildEntryIndex = function(target, entry)
        for _, node in ipairs(entry.IndexedNodes or {}) do
            local targets = EngineScope.Engine.DescendantEntries[node]
            if targets then
                targets[target] = nil
                if next(targets) == nil then
                    EngineScope.Engine.DescendantEntries[node] = nil
                end
            end
        end

        local indexedNodes = {}
        local seenNodes = {}
        local function indexBranch(node)
            local depth = 0
            while node and node ~= CrimsonScope.Workspace and depth < 32 do
                if seenNodes[node] then
                    break
                end
                seenNodes[node] = true
                local targets = EngineScope.Engine.DescendantEntries[node]
                if not targets then
                    targets = setmetatable({}, {__mode = "k"})
                    EngineScope.Engine.DescendantEntries[node] = targets
                end
                targets[target] = true
                indexedNodes[#indexedNodes + 1] = node
                node = node.Parent
                depth += 1
            end
        end

        indexBranch(target)
        indexBranch(entry.Source)
        indexBranch(entry.AliasEvidence)
        indexBranch(entry.Part)
        entry.IndexedNodes = indexedNodes
    end

    EngineScope.RemoveEntryIndex = function(target, entry)
        for _, node in ipairs(entry.IndexedNodes or {}) do
            local targets = EngineScope.Engine.DescendantEntries[node]
            if targets then
                targets[target] = nil
                if next(targets) == nil then
                    EngineScope.Engine.DescendantEntries[node] = nil
                end
            end
        end
        entry.IndexedNodes = nil
    end

    EngineScope.RemoveCreatureIndex = function(target)
        local index = EngineScope.Engine.CreatureEntryIndex[target]
        if not index then
            return
        end
        local lastIndex = #EngineScope.Engine.CreatureEntryList
        local lastTarget = EngineScope.Engine.CreatureEntryList[lastIndex]
        EngineScope.Engine.CreatureEntryList[index] = lastTarget
        EngineScope.Engine.CreatureEntryList[lastIndex] = nil
        EngineScope.Engine.CreatureEntryIndex[target] = nil
        if lastTarget and lastTarget ~= target then
            EngineScope.Engine.CreatureEntryIndex[lastTarget] = index
        end
        if EngineScope.Engine.EntityDetectorCursor > #EngineScope.Engine.CreatureEntryList then
            EngineScope.Engine.EntityDetectorCursor = 1
        end
        if EngineScope.Engine.AimAssistCursor > #EngineScope.Engine.CreatureEntryList then
            EngineScope.Engine.AimAssistCursor = 1
        end
        if EngineScope.Engine.ThreatVisualCursor > #EngineScope.Engine.CreatureEntryList then
            EngineScope.Engine.ThreatVisualCursor = 1
        end
    end

    EngineScope.AddCreatureIndex = function(target)
        local entry = EngineScope.Engine.Entries[target]
        if not entry or entry.Category ~= "Creatures" or EngineScope.Engine.CreatureEntryIndex[target] then
            return
        end
        EngineScope.Engine.CreatureEntryList[#EngineScope.Engine.CreatureEntryList + 1] = target
        EngineScope.Engine.CreatureEntryIndex[target] = #EngineScope.Engine.CreatureEntryList
    end

    EngineScope.RemoveItemIndex = function(target)
        local index = EngineScope.Engine.ItemEntryIndex[target]
        if not index then return end
        local lastIndex = #EngineScope.Engine.ItemEntryList
        local lastTarget = EngineScope.Engine.ItemEntryList[lastIndex]
        EngineScope.Engine.ItemEntryList[index] = lastTarget
        EngineScope.Engine.ItemEntryList[lastIndex] = nil
        EngineScope.Engine.ItemEntryIndex[target] = nil
        if lastTarget and lastTarget ~= target then
            EngineScope.Engine.ItemEntryIndex[lastTarget] = index
        end
        if EngineScope.Engine.ItemIndicatorCursor > #EngineScope.Engine.ItemEntryList then
            EngineScope.Engine.ItemIndicatorCursor = 1
        end
    end

    EngineScope.AddItemIndex = function(target)
        local entry = EngineScope.Engine.Entries[target]
        if not entry or not EngineScope.ItemCategoryLookup[entry.Category] or EngineScope.Engine.ItemEntryIndex[target] then
            return
        end
        EngineScope.Engine.ItemEntryList[#EngineScope.Engine.ItemEntryList + 1] = target
        EngineScope.Engine.ItemEntryIndex[target] = #EngineScope.Engine.ItemEntryList
    end

    EngineScope.RemoveTarget = function(target)
        local entry = EngineScope.Engine.Entries[target]
        if not entry then
            return
        end

        if entry.Category == "Creatures" then
            EngineScope.RemoveCreatureIndex(target)
        end
        if EngineScope.ItemCategoryLookup[entry.Category] then
            EngineScope.RemoveItemIndex(target)
        end
        EngineScope.RemoveVisuals(entry)
        EngineScope.RemoveEntryIndex(target, entry)

        if entry.Category == "Creatures" and entry.EntityAlias then
            EngineScope.UpdateEntityStatus(entry.EntityAlias, -1)
        end

        EngineScope.Engine.Entries[target] = nil
        local index = EngineScope.Engine.EntryIndex[target]
        if index then
            local lastIndex = #EngineScope.Engine.EntryList
            local lastTarget = EngineScope.Engine.EntryList[lastIndex]
            EngineScope.Engine.EntryList[index] = lastTarget
            EngineScope.Engine.EntryList[lastIndex] = nil
            EngineScope.Engine.EntryIndex[target] = nil
            if lastTarget and lastTarget ~= target then
                EngineScope.Engine.EntryIndex[lastTarget] = index
            end
            if EngineScope.Engine.VisualCursor > #EngineScope.Engine.EntryList then
                EngineScope.Engine.VisualCursor = 1
            end
        end
    end

    EngineScope.CategoryRemovalGeneration =  {}
    EngineScope.RemoveCategoryTargets = function(categoryName)
        EngineScope.CategoryRemovalGeneration[categoryName] = (EngineScope.CategoryRemovalGeneration[categoryName] or 0) + 1
        local generation = EngineScope.CategoryRemovalGeneration[categoryName]
        local removal = {}
        for target, entry in pairs(EngineScope.Engine.Entries) do
            if entry.Category == categoryName then
                removal[#removal + 1] = target
            end
        end

        task.spawn(function()
            local processed = 0
            for _, target in ipairs(removal) do
                if EngineScope.Engine.Stopped or generation ~= EngineScope.CategoryRemovalGeneration[categoryName] then
                    return
                end
                local enabled = categoryName == "Locations"
                    and (CrimsonScope.State.Settings.LocationText == true or CrimsonScope.State.Settings.LocationMarkers == true)
                    or CrimsonScope.State.Categories[categoryName] == true
                local entry = EngineScope.Engine.Entries[target]
                if not enabled and entry and entry.Category == categoryName then
                    EngineScope.RemoveTarget(target)
                end
                processed += 1
                if processed % 100 == 0 then
                    task.wait()
                end
            end
        end)
    end

    EngineScope.GetCategoryColor = function(category)
        if category == "Locations" then
            return Color3.fromRGB(48, 190, 255)
        end
        return CrimsonScope.CategoryColor[category] or CrimsonScope.T.White
    end

    CrimsonScope.Interface.SetCategoryColor = function(categoryName, color)
        CrimsonScope.CategoryColor[categoryName] = color
        for _, entry in pairs(EngineScope.Engine.Entries) do
            if entry.Category == categoryName then
                if entry.Highlight then
                    entry.Highlight.FillColor = color
                    entry.Highlight.OutlineColor = color
                end
                if entry.BoxAdornment then entry.BoxAdornment.Color3 = color end
                entry.LastLabelUpdate = 0
            end
        end
    end

    EngineScope.LOCATION_HIGHLIGHT_RESERVE =  6
    EngineScope.LOCATION_LABEL_RESERVE =  6

    EngineScope.VisualCategoryPriority =  {
        Creatures = 1,
        Players = 2, Locations = 2, QuestItems = 2, Terminals = 2, ["Old PCs"] = 2,
        Weapons = 3, Medical = 3, Armor = 3, Hazmat = 3, Shields = 3, Backpacks = 3,
        Ammo = 4, Food = 4, Drinks = 4, Adrenaline = 4, MycoStim = 4,
        Crafting = 4, Resources = 4, Upgrades = 4, Beartraps = 4,
        Barricades = 4, Furniture = 4, Pallets = 4, Vents = 4, Flames = 4,
        Unknown = 5,
    }

    EngineScope.GetHighlightPriority = function(category)
        return EngineScope.VisualCategoryPriority[category] or 8
    end

    EngineScope.MakeHighlightRoom = function(target, entry, highlightLimit)
        if EngineScope.Engine.Highlights < highlightLimit then
            return true
        end
        local incomingPriority = EngineScope.GetHighlightPriority(entry.Category)
        local worstEntry, worstPriority = nil, -math.huge
        local worstDistance = -math.huge
        local index = 1
        while index <= #EngineScope.Engine.HighlightEntries do
            local existingEntry = EngineScope.Engine.HighlightEntries[index]
            local liveHighlight = existingEntry and existingEntry.Highlight
            if not liveHighlight or not liveHighlight.Parent then
                if existingEntry then
                    EngineScope.RemoveHighlightIndex(existingEntry)
                    if liveHighlight then
                        existingEntry.Highlight = nil
                        EngineScope.Engine.Highlights = math.max(0, EngineScope.Engine.Highlights - 1)
                        EngineScope.RecycleHighlight(liveHighlight)
                    end
                else
                    table.remove(EngineScope.Engine.HighlightEntries, index)
                end
            else
                if existingEntry.Target ~= target then
                    local priority = EngineScope.GetHighlightPriority(existingEntry.Category)
                    local distance = tonumber(existingEntry.DistanceSquared) or math.huge
                    if priority > worstPriority or (priority == worstPriority and distance > worstDistance) then
                        worstEntry = existingEntry
                        worstPriority, worstDistance = priority, distance
                    end
                end
                index += 1
            end
        end
        if not worstEntry then
            return false
        end
        local incomingDistance = tonumber(entry.DistanceSquared) or math.huge
        local shouldReplace = incomingPriority < worstPriority
            or (incomingPriority == worstPriority and incomingDistance + 1 < worstDistance)
        if not shouldReplace then
            return false
        end
        local recycledHighlight = worstEntry.Highlight
        EngineScope.RemoveHighlightIndex(worstEntry)
        worstEntry.Highlight = nil
        EngineScope.Engine.Highlights = math.max(0, EngineScope.Engine.Highlights - 1)
        EngineScope.RecycleHighlight(recycledHighlight)
        return true
    end

    EngineScope.CreateHighlight = function(target, entry)
        if EngineScope.IsVisualBlocked(target, entry.Category)
            or EngineScope.IsVisualBlocked(entry.Source, entry.Category)
            or EngineScope.IsVisualBlocked(entry.Part, entry.Category) then
            return nil
        end
        local highlightLimit = EngineScope.GetMaxHighlights()
        if entry.Category ~= "Locations" then
            highlightLimit = math.max(8, highlightLimit - EngineScope.LOCATION_HIGHLIGHT_RESERVE)
        end
        if EngineScope.Engine.Highlights >= highlightLimit and not EngineScope.MakeHighlightRoom(target, entry, highlightLimit) then
            return nil
        end
        if EngineScope.Engine.Highlights + EngineScope.Engine.ExternalHighlights >= EngineScope.MAX_TOTAL_HIGHLIGHTS then
            return nil
        end
        if entry.Category == "Locations" and not CrimsonScope.State.Settings.LocationMarkers then
            return nil
        end

        local adornee = (target:IsA("Model") or target:IsA("BasePart")) and target or entry.Part
        if not adornee then
            return nil
        end

        local color = EngineScope.GetCategoryColor(entry.Category)
        local highlight = EngineScope.AcquireHighlight()
        highlight.Name = "UnfoundESPHighlight"
        highlight.Adornee = adornee
        local throughWalls = entry.Category == "Locations"
            and CrimsonScope.State.Settings.LocationXray
            or entry.Category ~= "Locations" and CrimsonScope.State.Settings.AlwaysOnTop
        highlight.DepthMode = throughWalls
            and Enum.HighlightDepthMode.AlwaysOnTop
            or Enum.HighlightDepthMode.Occluded
        highlight.FillColor = color
        highlight.OutlineColor = color
        highlight.FillTransparency = (entry.Category == "Creatures" or entry.Category == "Players") and 1
            or entry.Category == "Locations" and 0.94
            or EngineScope.GetFillTransparency()
        highlight.OutlineTransparency = 0
        highlight.Parent = CrimsonScope.Workspace

        EngineScope.Engine.Highlights += 1
        return highlight
    end

    EngineScope.CreateBillboard = function(entry)
        if EngineScope.IsVisualBlocked(entry.Target, entry.Category)
            or EngineScope.IsVisualBlocked(entry.Source, entry.Category)
            or EngineScope.IsVisualBlocked(entry.Part, entry.Category) then
            return nil
        end
        local labelLimit = EngineScope.GetMaxLabels()
        if entry.Category ~= "Locations" then
            labelLimit = math.max(8, labelLimit - EngineScope.LOCATION_LABEL_RESERVE)
        end
        if EngineScope.Engine.Labels >= labelLimit or not entry.Part then
            return nil
        end

        local color = EngineScope.GetCategoryColor(entry.Category)
        local isLocation = entry.Category == "Locations"
        local labelSize = isLocation
            and math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.LocationLabelSize) or 17), 12, 22)
            or math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.LabelSize) or 13), 10, 18)
        local labelWidth = isLocation
            and math.clamp(labelSize * 15, 190, 280)
            or math.clamp(labelSize * 13, 140, 230)
        local billboard = Instance.new("BillboardGui")
        billboard.Name = "UnfoundESPLabel"
        billboard.Adornee = entry.Part
        billboard.Size = UDim2.fromOffset(labelWidth, isLocation and 36 or 30)
        billboard.StudsOffset = Vector3.new(0, math.clamp(tonumber(CrimsonScope.State.Settings.LabelOffset) or 27, 10, 50) / 10, 0)
        billboard.AlwaysOnTop = entry.Category ~= "Locations" or CrimsonScope.State.Settings.LocationXray == true
        billboard.LightInfluence = 0
        billboard.MaxDistance = EngineScope.GetCategoryMaxDistance(entry.Category)

        local label = Instance.new("TextLabel")
        label.Name = "Text"
        label.Position = UDim2.fromOffset(4, 0)
        label.Size = UDim2.new(1, -8, 1, 0)
        label.BackgroundTransparency = isLocation and 0.12 or 1
        label.BackgroundColor3 = Color3.fromRGB(5, 24, 43)
        label.TextColor3 = color
        label.TextStrokeColor3 = Color3.new(0, 0, 0)
        label.TextStrokeTransparency = 0.12
        label.Font = Enum.Font.GothamBold
        if isLocation then
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(0, 7)
            corner.Parent = label
            local outline = Instance.new("UIStroke")
            outline.Color = Color3.fromRGB(35, 165, 245)
            outline.Thickness = 1
            outline.Transparency = 0.18
            outline.Parent = label
        end
        label.TextSize = labelSize
        label.TextWrapped = false
        label.TextTruncate = Enum.TextTruncate.AtEnd
        label.TextXAlignment = Enum.TextXAlignment.Center
        label.RichText = false
        label.TextYAlignment = Enum.TextYAlignment.Center
        label.Text = entry.DisplayName
        label.Parent = billboard

        billboard.Parent = CrimsonScope.PlayerGui
        EngineScope.Engine.Labels += 1
        EngineScope.Engine.LabelCreateCount += 1
        return billboard
    end

    EngineScope.EnsureHealthTrack = function(billboard)
        local existing = billboard:FindFirstChild("HealthTrack")
        if existing then
            return existing
        end

        local track = Instance.new("Frame")
        track.Name = "HealthTrack"
        track.Position = UDim2.new(0, 8, 1, -7)
        track.Size = UDim2.new(1, -16, 0, 4)
        track.BackgroundColor3 = Color3.fromRGB(20, 22, 27)
        track.BackgroundTransparency = 0.08
        track.BorderSizePixel = 0
        track.Parent = billboard

        local trackCorner = Instance.new("UICorner")
        trackCorner.CornerRadius = UDim.new(1, 0)
        trackCorner.Parent = track

        local fill = Instance.new("Frame")
        fill.Name = "Fill"
        fill.Size = UDim2.fromScale(1, 1)
        fill.BackgroundColor3 = CrimsonScope.T.Green
        fill.BorderSizePixel = 0
        fill.Parent = track

        local fillCorner = Instance.new("UICorner")
        fillCorner.CornerRadius = UDim.new(1, 0)
        fillCorner.Parent = fill
        return track
    end

    EngineScope.GetLocalRootPart = function()
        local character = CrimsonScope.Player.Character
        if not character then
            return nil
        end
        local root = character:FindFirstChild("HumanoidRootPart")
            or character.PrimaryPart
            or character:FindFirstChild("UpperTorso")
            or character:FindFirstChild("Torso")
        return root and root:IsA("BasePart") and root or nil
    end

    EngineScope.GetRelativeDirectionInfo = function(targetPart)
        local root = EngineScope.GetLocalRootPart()
        if not root or not targetPart or not targetPart.Parent then
            return nil, nil
        end
        local offset = targetPart.Position - root.Position
        if offset.Magnitude < 0.05 then
            return nil, nil
        end
        local unit = offset.Unit
        local forwardDot = root.CFrame.LookVector:Dot(unit)
        local rightDot = root.CFrame.RightVector:Dot(unit)
        local angle = (math.deg(math.atan2(rightDot, forwardDot)) + 360) % 360
        local sectors = {
            "FRONT", "FRONT-RIGHT", "RIGHT", "REAR-RIGHT",
            "BEHIND", "REAR-LEFT", "LEFT", "FRONT-LEFT",
        }
        local sectorIndex = (math.floor((angle + 22.5) / 45) % 8) + 1
        return sectors[sectorIndex], forwardDot, rightDot
    end

    EngineScope.GetCreatureDirectionLabel = function(targetPart)
        local mode = CrimsonScope.State.Settings.CreatureDirectionMode or "Behind Only"
        if mode == "Off" then
            return nil
        end
        local sector, forwardDot, rightDot = EngineScope.GetRelativeDirectionInfo(targetPart)
        if not sector then
            return nil
        end
        if mode == "Behind Only" then
            return forwardDot <= -0.35 and "BEHIND" or nil
        elseif mode == "4-Way" then
            if math.abs(forwardDot) >= math.abs(rightDot) then
                return forwardDot >= 0 and "FRONT" or "BEHIND"
            end
            return rightDot >= 0 and "RIGHT" or "LEFT"
        elseif mode == "8-Way" then
            return sector
        end
        return nil
    end

    EngineScope.UpdateBillboard = function(entry, distance)
        local billboard = entry.Billboard
        if not billboard or not billboard.Parent then
            return
        end

        local label = billboard:FindFirstChild("Text")
        if not label then
            return
        end

        local text = entry.DisplayName
        if entry.Category == "Locations" then
            text = "LOCATION  •  " .. text
        elseif CrimsonScope.State.Settings.ShowCategory then
            text = string.upper(CrimsonScope.CategoryDisplayNames[entry.Category] or entry.Category) .. "  •  " .. text
        end

        local wantsDistance = entry.Category == "Locations"
            and CrimsonScope.State.Settings.LocationDistance
            or entry.Category ~= "Locations" and CrimsonScope.State.Settings.Distance
        if wantsDistance and distance then
            text ..= "  •  " .. tostring(math.floor(distance + 0.5)) .. " studs"
        end
        if CrimsonScope.State.Settings.ShowConfidence and entry.ClassificationInfo
            and entry.Category ~= "Players" and entry.Category ~= "Locations" then
            local confidence = math.floor((tonumber(entry.ClassificationInfo.Confidence) or 0) * 100 + 0.5)
            text ..= string.format("  •  %d%%", math.clamp(confidence, 0, 100))
        end

        local isLocation = entry.Category == "Locations"
        local labelSize = isLocation
            and math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.LocationLabelSize) or 17), 12, 22)
            or math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.LabelSize) or 13), 10, 18)
        local isCreature = entry.Category == "Creatures"
        local isPlayer = entry.Category == "Players"
        local healthTrack = billboard:FindFirstChild("HealthTrack")
        if isCreature then
            healthTrack = healthTrack or EngineScope.EnsureHealthTrack(billboard)
        elseif healthTrack then

            healthTrack:Destroy()
            healthTrack = nil
        end

        if isCreature then
            local directionLabel = EngineScope.GetCreatureDirectionLabel(entry.Part)
            if directionLabel then
                text ..= "  •  [" .. directionLabel .. "]"
            end
        elseif isPlayer and CrimsonScope.State.Settings.PlayerHealthText then
            local humanoid = entry.Target and entry.Target:FindFirstChildOfClass("Humanoid")
            if humanoid and humanoid.Parent then
                local maxHealth = math.max(tonumber(humanoid.MaxHealth) or 100, 1)
                local currentHealth = math.clamp(tonumber(humanoid.Health) or 0, 0, maxHealth)
                text ..= string.format("  •  HP %d/%d", math.floor(currentHealth + 0.5), math.floor(maxHealth + 0.5))
            else
                local currentHealth, maxHealth
                for _, node in ipairs(EngineScope.GetAncestors(entry.Target or entry.Source or entry.Part)) do
                    currentHealth = currentHealth or tonumber(node:GetAttribute("CurrentHealth")) or tonumber(node:GetAttribute("Health")) or tonumber(node:GetAttribute("HP"))
                    maxHealth = maxHealth or tonumber(node:GetAttribute("MaxHealth")) or tonumber(node:GetAttribute("MaxHP"))
                end
                if currentHealth ~= nil then
                    text ..= string.format("  •  HP %d/%d", math.floor(currentHealth + 0.5), math.floor(math.max(maxHealth or 100, 1) + 0.5))
                else
                    text ..= "  •  HP --"
                end
            end
        end

        local hasHealth = false
        local healthFraction = nil
        if isCreature then
            local rig = EngineScope.FindRigModel(entry.Source or entry.Target or entry.Part)
            local rigInfo = rig and EngineScope.GetRigInfo(rig) or nil
            local humanoid = rigInfo and rigInfo.Humanoid or nil
            local currentHealth, maximumHealth

            if humanoid and humanoid.Parent then
                currentHealth = tonumber(humanoid.Health)
                maximumHealth = tonumber(humanoid.MaxHealth)
            else
                for _, node in ipairs(EngineScope.GetAncestors(entry.Source or entry.Target or entry.Part)) do
                    currentHealth = currentHealth
                        or tonumber(node:GetAttribute("CurrentHealth"))
                        or tonumber(node:GetAttribute("Health"))
                        or tonumber(node:GetAttribute("HP"))
                    maximumHealth = maximumHealth
                        or tonumber(node:GetAttribute("MaxHealth"))
                        or tonumber(node:GetAttribute("MaxHP"))
                end
            end

            if currentHealth ~= nil then
                maximumHealth = math.max(maximumHealth or 100, 1)
                currentHealth = math.clamp(currentHealth, 0, maximumHealth)
                healthFraction = currentHealth / maximumHealth
                hasHealth = true
            end

            if healthTrack then
                healthTrack.Visible = hasHealth
                if hasHealth then
                    local fill = healthTrack:FindFirstChild("Fill")
                    if fill then
                        fill.Size = UDim2.fromScale(healthFraction, 1)
                        fill.BackgroundColor3 = Color3.fromRGB(235, 70, 78):Lerp(CrimsonScope.T.Green, healthFraction)
                    end
                end
            end

            if healthFraction then
                text ..= string.format("  •  %d%% HP", math.floor(healthFraction * 100 + 0.5))
            else
                text ..= "  •  HP --"
            end
        end

        label.TextSize = labelSize
        label.Text = text
        label.TextColor3 = EngineScope.GetCategoryColor(entry.Category)
        label.Size = (isCreature and hasHealth)
            and UDim2.new(1, -8, 0, 23)
            or UDim2.new(1, -8, 1, 0)
        local labelWidth = isLocation
            and math.clamp(labelSize * 18, 250, 360)
            or math.clamp(labelSize * ((entry.Category == "Creatures" or isPlayer) and 24 or 17), isPlayer and 250 or 190, isPlayer and 420 or 360)
        billboard.Size = UDim2.fromOffset(
            labelWidth,
            isLocation and 36 or (isCreature and hasHealth) and 38 or 30
        )
    end

    EngineScope.VISUAL_PRIORITY_QUEUE_LIMIT =  2048
    EngineScope.QueueVisualUpdate = function(target)
        if not target or EngineScope.Engine.VisualPriorityQueued[target] then return end
        local pending = EngineScope.Engine.VisualPriorityTail - EngineScope.Engine.VisualPriorityHead + 1
        if pending >= EngineScope.VISUAL_PRIORITY_QUEUE_LIMIT then return end
        EngineScope.Engine.VisualPriorityTail += 1
        EngineScope.Engine.VisualPriorityQueue[EngineScope.Engine.VisualPriorityTail] = target
        EngineScope.Engine.VisualPriorityQueued[target] = true
    end

    EngineScope.RegisterTarget = function(target, category, alias, source, aliasEvidence, classificationInfo)
        if EngineScope.Engine.Stopped or not CrimsonScope.State.Master or not target or not target.Parent then
            return
        end
        if EngineScope.IsVisualBlocked(target, category) or EngineScope.IsVisualBlocked(source, category) then
            return
        end
        if not EngineScope.TrackCategoryEnabled(category) then
            return
        end

        local part = EngineScope.ResolvePart(target)

        if category == "Creatures" then
            alias = EngineScope.CanonicalizeCreatureAlias(alias) or "Unidentified Creature"
        end
        if category == "Creatures" and not EngineScope.KnownEntityNames[alias]
            and classificationInfo and classificationInfo.Method == "ApprovedMemory"
            and type(alias) == "string" and alias ~= "" then
            EngineScope.KnownEntityNames[alias] = true
            EngineScope.Engine.EntityCounts[alias] = EngineScope.Engine.EntityCounts[alias] or 0
        end

        local entry = EngineScope.Engine.Entries[target]

        if entry then
            EngineScope.Engine.DuplicateMergeCount += 1
            local oldCategory = entry.Category
            local oldPart = entry.Part
            local oldSource = entry.Source
            local oldAliasEvidence = entry.AliasEvidence

            if entry.Category ~= category then
                EngineScope.RemoveVisuals(entry)
                if EngineScope.ItemCategoryLookup[entry.Category] then
                    EngineScope.RemoveItemIndex(target)
                end
                if entry.Category == "Creatures" then
                    EngineScope.RemoveCreatureIndex(target)
                    if entry.EntityAlias then
                        EngineScope.UpdateEntityStatus(entry.EntityAlias, -1)
                    end
                end
                entry.Category = category
                entry.EntityAlias = nil
                entry.AliasEvidence = nil
                entry.AliasEvidenceInvalidated = false
            end

            if category == "Creatures" then
                local oldAlias = entry.EntityAlias
                local nextAlias = EngineScope.CanonicalizeCreatureAlias(alias) or "Unidentified Creature"
                local nextEvidence = aliasEvidence

                if oldAlias and oldAlias ~= "Unknown"
                    and (nextAlias == "Unidentified Creature" or nextAlias == "Unknown")
                    and entry.AliasEvidence ~= source
                    and not entry.AliasEvidenceInvalidated then
                    nextAlias = oldAlias
                    nextEvidence = entry.AliasEvidence
                end

                if nextAlias ~= oldAlias then
                    if oldAlias then
                        EngineScope.UpdateEntityStatus(oldAlias, -1)
                    end
                    EngineScope.UpdateEntityStatus(nextAlias, 1)
                end

                entry.EntityAlias = nextAlias
                entry.AliasEvidence = nextEvidence
                entry.AliasEvidenceInvalidated = false
            end

            entry.Part = part
            entry.Source = source or entry.Source
            entry.DisplayName = EngineScope.GetDisplayName(
                target,
                source or entry.Source,
                entry.EntityAlias or alias,
                category
            )
            entry.MatchedAlias = alias or entry.MatchedAlias
            entry.ClassificationInfo = classificationInfo or entry.ClassificationInfo
            entry.LastClassified = os.clock()
            entry.MonsterEligibilityUntil = 0
            entry.CachedCreatureHead = nil
            entry.CachedCreatureHeadOwner = nil
            entry.CachedCreatureHeadUntil = 0
            if category == "Creatures" then
                EngineScope.AddCreatureIndex(target)
            else
                EngineScope.RemoveCreatureIndex(target)
            end
            if EngineScope.ItemCategoryLookup[category] then
                EngineScope.AddItemIndex(target)
            else
                EngineScope.RemoveItemIndex(target)
            end
            if oldCategory ~= entry.Category
                or oldPart ~= entry.Part
                or oldSource ~= entry.Source
                or oldAliasEvidence ~= entry.AliasEvidence then
                EngineScope.RebuildEntryIndex(target, entry)
            end
            if EngineScope.ItemCategoryLookup[category] then
                pcall(function()
                    local notified = CrimsonScope.Interface.NotifyWantedItem(
                        entry.DisplayName, category, EngineScope.GetDistance(part), target, "World"
                    )
                    if not notified and type(entry.MatchedAlias) == "string" then
                        CrimsonScope.Interface.NotifyWantedItem(
                            entry.MatchedAlias, category, EngineScope.GetDistance(part), target, "World"
                        )
                    end
                end)
            end
            return
        end

        local displayName = EngineScope.GetDisplayName(target, source, alias, category)

        entry = {
            Target = target,
            Category = category,
            EntityAlias = category == "Creatures" and alias or nil,
            AliasEvidence = category == "Creatures" and aliasEvidence or nil,
            AliasEvidenceInvalidated = false,
            ClassificationInfo = classificationInfo,
            DisplayName = displayName,
            MatchedAlias = alias,
            Source = source,
            Part = part,
            Highlight = nil,
            Billboard = nil,
            LastLabelUpdate = 0,
            NextHighlightAttempt = 0,
            HighlightRetryDelay = 1,
            LastClassified = os.clock(),
            InRange = nil,
            DistanceSquared = nil,
            NextPartResolve = 0,
        }

        EngineScope.Engine.Entries[target] = entry
        EngineScope.Engine.EntryList[#EngineScope.Engine.EntryList + 1] = target
        EngineScope.Engine.EntryIndex[target] = #EngineScope.Engine.EntryList
        EngineScope.RebuildEntryIndex(target, entry)
        EngineScope.QueueVisualUpdate(target)

        if category == "Creatures" then
            EngineScope.AddCreatureIndex(target)
            EngineScope.UpdateEntityStatus(alias, 1)
        end
        if EngineScope.ItemCategoryLookup[category] then
            EngineScope.AddItemIndex(target)
        end

        if category ~= "Locations" then
            pcall(function()
                CrimsonScope.Interface.AddDetection(displayName, category, EngineScope.GetDistance(part))
            end)
        end
        if EngineScope.ItemCategoryLookup[category] then
            pcall(function()
                local notified = CrimsonScope.Interface.NotifyWantedItem(
                    displayName, category, EngineScope.GetDistance(part), target, "World"
                )

                if not notified and type(alias) == "string" and alias ~= displayName then
                    CrimsonScope.Interface.NotifyWantedItem(alias, category, EngineScope.GetDistance(part), target, "World")
                end
            end)
        end
    end

    CrimsonScope.Interface.OnWantedItemAdded = function()
        for target, entry in pairs(EngineScope.Engine.Entries) do
            if EngineScope.ItemCategoryLookup[entry.Category] and target and target.Parent then
                local notified = CrimsonScope.Interface.NotifyWantedItem(
                    entry.DisplayName,
                    entry.Category,
                    EngineScope.GetDistance(entry.Part),
                    target,
                    "World"
                )
                if not notified and type(entry.MatchedAlias) == "string" then
                    CrimsonScope.Interface.NotifyWantedItem(
                        entry.MatchedAlias,
                        entry.Category,
                        EngineScope.GetDistance(entry.Part),
                        target,
                        "World"
                    )
                end
            end
        end

        local backpack = CrimsonScope.Player:FindFirstChildOfClass("Backpack")
        if backpack then
            for _, child in ipairs(backpack:GetChildren()) do
                if child:IsA("Tool") then
                    CrimsonScope.Interface.NotifyWantedItem(child.Name, "Inventory", nil, child, "Inventory")
                end
            end
        end
        local character = CrimsonScope.Player.Character
        if character then
            for _, child in ipairs(character:GetChildren()) do
                if child:IsA("Tool") then
                    CrimsonScope.Interface.NotifyWantedItem(child.Name, "Equipped", nil, child, "Equipped")
                end
            end
        end
    end

    EngineScope.LocalInventoryWatchers =  {}
    EngineScope.DisconnectInventoryWatcher = function(slotName)
        local previous = EngineScope.LocalInventoryWatchers[slotName]
        if not previous then
            return
        end
        pcall(function()
            previous:Disconnect()
        end)
        for index = #CrimsonScope.Connections, 1, -1 do
            if CrimsonScope.Connections[index] == previous then
                table.remove(CrimsonScope.Connections, index)
                break
            end
        end
        EngineScope.LocalInventoryWatchers[slotName] = nil
    end

    EngineScope.WatchLocalInventory = function(container, eventType, slotName)
        if not container then
            return
        end
        slotName = slotName or eventType
        EngineScope.DisconnectInventoryWatcher(slotName)
        for _, child in ipairs(container:GetChildren()) do
            if child:IsA("Tool") then
                CrimsonScope.Interface.NotifyWantedItem(child.Name, eventType, nil, child, eventType)
            end
        end
        local connection = EngineScope.Connect(container.ChildAdded, function(child)
            if child:IsA("Tool") then
                CrimsonScope.Interface.NotifyWantedItem(child.Name, eventType, nil, child, eventType)
            end
        end)
        EngineScope.LocalInventoryWatchers[slotName] = connection
    end

    EngineScope.currentBackpack =  CrimsonScope.Player:FindFirstChildOfClass("Backpack")
    if EngineScope.currentBackpack then
        EngineScope.WatchLocalInventory(EngineScope.currentBackpack, "Inventory", "Backpack")
    end
    EngineScope.WatchLocalCharacter = function(character)
        EngineScope.WatchLocalInventory(character, "Equipped", "Character")
    end
    if CrimsonScope.Player.Character then
        EngineScope.WatchLocalCharacter(CrimsonScope.Player.Character)
    end
    EngineScope.Connect(CrimsonScope.Player.CharacterAdded, EngineScope.WatchLocalCharacter)
    EngineScope.Connect(CrimsonScope.Player.CharacterRemoving, function()
        EngineScope.DisconnectInventoryWatcher("Character")
    end)
    EngineScope.Connect(CrimsonScope.Player.ChildAdded, function(child)
        if child:IsA("Backpack") then
            EngineScope.WatchLocalInventory(child, "Inventory", "Backpack")
        end
    end)

    EngineScope.ReevaluateAncestors = nil

    EngineScope.IsInterestingFolder = function(instance)
        if not instance:IsA("Folder") then
            return false
        end

        for _, alias in ipairs(EngineScope.EntityAliases) do
            if EngineScope.NameMatches(instance.Name, alias) then
                return true
            end
        end
        for _, hint in ipairs(EngineScope.NPCHints) do
            if EngineScope.NameMatches(instance.Name, hint) then
                return true
            end
        end
        if EngineScope.LocationLookup[EngineScope.Normalize(instance.Name)] then
            return true
        end

        for _, tagName in ipairs(EngineScope.CollectionService:GetTags(instance)) do
            if EngineScope.TagMap[tagName] or EngineScope.LocationTags[tagName] or tagName == "DevESP_Target"
                or tagName == "DevESP_Excluded" or tagName == "Pickup"
                or tagName == "Collectible" or tagName == "Interactable" then
                return true
            end
        end

        for attributeName in pairs(instance:GetAttributes()) do
            if EngineScope.RelevantAttributeLookup[attributeName] then
                return true
            end
        end

        return false
    end

    EngineScope.IsInterestingNestedMetadata = function(instance)
        local isSupported = instance:IsA("ObjectValue")
            or instance:IsA("Attachment")
            or instance:IsA("Bone")
            or instance:IsA("Accessory")
            or instance:IsA("Configuration")

        if not isSupported then
            return false
        end

        for _, alias in ipairs(EngineScope.EntityAliases) do
            if EngineScope.NameMatches(instance.Name, alias) then
                return true
            end
        end
        for _, hint in ipairs(EngineScope.NPCHints) do
            if EngineScope.NameMatches(instance.Name, hint) then
                return true
            end
        end

        local attributes = instance:GetAttributes()
        for attributeName, value in pairs(attributes) do
            if EngineScope.RelevantAttributeLookup[attributeName] then
                return true
            end
            if EngineScope.DisplayAttributeLookup[attributeName] and typeof(value) == "string" then
                for _, alias in ipairs(EngineScope.EntityAliases) do
                    if EngineScope.NameMatches(value, alias) then
                        return true
                    end
                end
            end
        end

        for _, tagName in ipairs(EngineScope.CollectionService:GetTags(instance)) do
            if EngineScope.TagMap[tagName] or tagName == "DevESP_Target"
                or tagName == "DevESP_Excluded" or tagName == "Pickup"
                or tagName == "Collectible" or tagName == "Interactable" then
                return true
            end
        end

        if instance:IsA("ObjectValue") and instance.Value then
            if instance.Value:IsA("Model") or instance.Value:IsA("BasePart")
                or instance.Value:IsA("Tool") then
                return true
            end
        end

        return false
    end

    EngineScope.HasAliasOrItemCandidate = function(value)
        if typeof(value) ~= "string" or value == "" then
            return false
        end
        for _, alias in ipairs(EngineScope.EntityAliases) do
            if EngineScope.NameMatches(value, alias) then
                return true
            end
        end
        local normalized = EngineScope.Normalize(value)
        if EngineScope.ClassificationMemoryLookup[normalized] then
            return true
        end
        for token in string.gmatch(normalized, "%S+") do
            local records = EngineScope.ItemAliasIndex[token]
            if records then
                for _, record in ipairs(records) do
                    if EngineScope.NameMatches(value, record.Alias) then
                        return true
                    end
                end
            end
        end
        return false
    end

    EngineScope.HasExplicitScannerEvidence = function(instance)
        for _, tagName in ipairs(EngineScope.CollectionService:GetTags(instance)) do
            if EngineScope.TagMap[tagName] or tagName == "DevESP_Target"
                or tagName == "DevESP_Excluded" or tagName == "Pickup"
                or tagName == "Collectible" or tagName == "Interactable" then
                return true
            end
        end
        for attributeName in pairs(instance:GetAttributes()) do
            if EngineScope.RelevantAttributeLookup[attributeName] then
                return true
            end
        end
        return false
    end

    EngineScope.IsCandidate = function(instance)
        if instance:IsA("Model") and CrimsonScope.State.Categories.Players then
            local playerOwner = CrimsonScope.Players:GetPlayerFromCharacter(instance)
            if not playerOwner then
                for _, candidate in ipairs(CrimsonScope.Players:GetPlayers()) do
                    if candidate.Character == instance then
                        playerOwner = candidate
                        break
                    end
                end
            end
            if playerOwner and playerOwner ~= CrimsonScope.Player then
                return true
            end
        end
        if instance:IsA("Model") or instance:IsA("Tool") then

            if EngineScope.HasExplicitScannerEvidence(instance) then
                return true
            end
            if EngineScope.LocationLookup[EngineScope.Normalize(instance.Name)] then
                return true
            end
            if CrimsonScope.State.Categories.Creatures and EngineScope.HasAliasOrItemCandidate(instance.Name) then
                return true
            end
            if EngineScope.ItemCategoryEnabledCount > 0 and EngineScope.HasAliasOrItemCandidate(instance.Name) then
                return true
            end
            if instance:IsA("Model") then
                if CrimsonScope.State.Categories.Creatures then
                    local directHumanoid = instance:FindFirstChildOfClass("Humanoid")
                    local directAnimator = instance:FindFirstChildOfClass("AnimationController")
                    if directHumanoid or directAnimator then
                        return true
                    end
                end

                return false
            end

            return CrimsonScope.State.Categories.Resources == true or CrimsonScope.State.Categories.Unknown == true
        end

        if instance:IsA("Humanoid") then
            return CrimsonScope.State.Categories.Creatures == true
        end
        if instance:IsA("AnimationController") then
            return EngineScope.HasExplicitScannerEvidence(instance)
        end
        if instance:IsA("StringValue") or instance:IsA("ObjectValue") then
            return true
        end
        if instance:IsA("Folder") then
            return EngineScope.IsInterestingFolder(instance)
        end
        if instance:IsA("BasePart") then

            if EngineScope.LocationLookup[EngineScope.Normalize(instance.Name)] then
                return true
            end

            if EngineScope.HasExplicitScannerEvidence(instance) then
                return true
            end
            if EngineScope.HasAliasOrItemCandidate(instance.Name) then
                return true
            end
            for _, attributeName in ipairs(EngineScope.DisplayAttributes) do
                if EngineScope.HasAliasOrItemCandidate(instance:GetAttribute(attributeName)) then
                    return true
                end
            end
            return false
        end
        return EngineScope.IsInterestingNestedMetadata(instance)
    end

    EngineScope.ConsiderInstance = function(instance, candidateKnown)
        if EngineScope.Engine.Stopped or not CrimsonScope.State.Master or not instance or not instance.Parent then
            return
        end

        if not candidateKnown and not EngineScope.IsCandidate(instance) then
            return
        end

        local category, target, alias, _, aliasEvidence, classificationInfo = EngineScope.Classify(instance)
        local isObjectValue = instance:IsA("ObjectValue")
        local previousReferenceTarget = isObjectValue and EngineScope.Engine.ObjectValueTargets[instance] or nil

        if isObjectValue and previousReferenceTarget and previousReferenceTarget ~= target then
            local oldEntry = EngineScope.Engine.Entries[previousReferenceTarget]
            if oldEntry and oldEntry.Source == instance then
                local oldCategory, oldTarget, oldAlias, _, oldEvidence, oldClassificationInfo = EngineScope.Classify(previousReferenceTarget)
                if oldCategory and oldTarget and EngineScope.TrackCategoryEnabled(oldCategory) then
                    if oldTarget ~= previousReferenceTarget then
                        EngineScope.RemoveTarget(previousReferenceTarget)
                    end
                    EngineScope.RegisterTarget(oldTarget, oldCategory, oldAlias, previousReferenceTarget, oldEvidence, oldClassificationInfo)
                else
                    EngineScope.RemoveTarget(previousReferenceTarget)
                end
            end
        end

        if isObjectValue then
            EngineScope.Engine.ObjectValueTargets[instance] = target
        end

        if category and target then
            if EngineScope.TrackCategoryEnabled(category) then
                EngineScope.RegisterTarget(target, category, alias, instance, aliasEvidence, classificationInfo)
            elseif EngineScope.Engine.Entries[target] then
                EngineScope.RemoveTarget(target)
            end
        else
            EngineScope.ReevaluateAncestors(instance)
        end
    end

    EngineScope.ReevaluateEntry = function(target)
        local entry = EngineScope.Engine.Entries[target]
        if not entry then
            return
        end

        local source = entry.Source
        if not source or not source.Parent then
            source = target
        end

        local category, newTarget, alias, _, aliasEvidence, classificationInfo = EngineScope.Classify(source)
        if not category or not newTarget then
            if target.Parent and target:IsDescendantOf(CrimsonScope.Workspace) and EngineScope.TrackCategoryEnabled(entry.Category) then
                entry.Source = target
                entry.Part = EngineScope.ResolvePart(target)
                entry.NextPartResolve = os.clock() + 0.25
                EngineScope.RebuildEntryIndex(target, entry)
                if not entry.Part then
                    entry.WantsLabel = false
                    EngineScope.RemoveVisuals(entry)
                end
                return
            end
            EngineScope.RemoveTarget(target)
            return
        end
        if not EngineScope.TrackCategoryEnabled(category) then
            EngineScope.RemoveTarget(target)
            return
        end

        if newTarget ~= target then
            EngineScope.RemoveTarget(target)
            EngineScope.RegisterTarget(newTarget, category, alias, source, aliasEvidence, classificationInfo)
        else
            EngineScope.RegisterTarget(target, category, alias, source, aliasEvidence, classificationInfo)
        end
    end

    EngineScope.ReevaluateAncestors = function(instance)
        for _, node in ipairs(EngineScope.GetAncestors(instance)) do
            if EngineScope.Engine.Entries[node] then
                EngineScope.ReevaluateEntry(node)
            end
        end
    end

    EngineScope.ReevaluateGeneration =  0
    EngineScope.ReevaluateAll = function()
        EngineScope.ReevaluateGeneration += 1
        local generation = EngineScope.ReevaluateGeneration
        local targets = {}
        for target in pairs(EngineScope.Engine.Entries) do
            targets[#targets + 1] = target
        end

        task.spawn(function()
            local processed = 0
            for _, target in ipairs(targets) do
                if EngineScope.Engine.Stopped or generation ~= EngineScope.ReevaluateGeneration then
                    return
                end
                if EngineScope.Engine.Entries[target] then
                    EngineScope.ReevaluateEntry(target)
                end
                processed += 1

                if processed % 100 == 0 then
                    task.wait()
                end
            end
        end)
    end

    EngineScope.HasRelevantAttributes = function(instance)
        for attributeName in pairs(instance:GetAttributes()) do
            if EngineScope.RelevantAttributeLookup[attributeName] then
                return true
            end
        end
        return false
    end

    EngineScope.IsRecognizedName = function(instance)

        local candidates = {instance.Name}
        if instance:IsA("Humanoid") and instance.DisplayName ~= "" then
            table.insert(candidates, instance.DisplayName)
        end
        for _, attributeName in ipairs(EngineScope.DisplayAttributes) do
            local value = instance:GetAttribute(attributeName)
            if typeof(value) == "string" and value ~= "" then
                table.insert(candidates, value)
            end
        end

        if EngineScope.FindAliasInCandidates(candidates, EngineScope.EntityAliases) then
            return true
        end
        local category = EngineScope.FindItemCategoryInCandidates(candidates)
        return category ~= nil
    end

    EngineScope.WatchAttributes = function(instance)
        if EngineScope.Engine.Watched[instance] then
            return
        end

        local isModelOrTool = instance:IsA("Model") or instance:IsA("Tool")
        local isPart = instance:IsA("BasePart")
        local isStringValue = instance:IsA("StringValue")
        local isObjectValue = instance:IsA("ObjectValue")
        local isHumanoid = instance:IsA("Humanoid")
        local isAnimationController = instance:IsA("AnimationController")
        local isFolder = instance:IsA("Folder")
        local isInterestingFolder = EngineScope.IsInterestingFolder(instance)
        local isNestedMetadata = instance:IsA("Attachment")
            or instance:IsA("Bone")
            or instance:IsA("Accessory")
            or instance:IsA("Configuration")

        if not (isModelOrTool or isPart or isStringValue or isObjectValue
            or isHumanoid or isAnimationController or isFolder or isInterestingFolder or isNestedMetadata) then
            return
        end

        local hasRelevantAttributes = EngineScope.HasRelevantAttributes(instance)
        local watchAttributes = isModelOrTool or isHumanoid
            or isAnimationController or isFolder or isStringValue or isObjectValue
            or isInterestingFolder or hasRelevantAttributes
        local watchName = isModelOrTool
            or isFolder
            or isStringValue
            or isObjectValue
            or isInterestingFolder
            or (isPart and (hasRelevantAttributes or EngineScope.IsRecognizedName(instance)))
            or (isNestedMetadata and (hasRelevantAttributes or EngineScope.IsRecognizedName(instance)))
            or (isHumanoid and true)
            or (isAnimationController and true)

        if not watchAttributes and not watchName and not isStringValue and not isObjectValue then
            return
        end

        EngineScope.Engine.Watched[instance] = true

        if watchAttributes then
            EngineScope.ConnectWatched(instance, instance.AttributeChanged, function()
                if not EngineScope.Engine.Stopped and CrimsonScope.State.Master then
                    EngineScope.InvalidateRigCache(instance)
                    EngineScope.InvalidateNameCandidateCache(instance)
                    EngineScope.ConsiderInstance(instance)
                    EngineScope.ReevaluateAncestors(instance)
                end
            end)
        end

        if watchName then
            EngineScope.ConnectWatched(instance, instance:GetPropertyChangedSignal("Name"), function()
                if not EngineScope.Engine.Stopped and CrimsonScope.State.Master then
                    EngineScope.InvalidateRigCache(instance)
                    EngineScope.InvalidateNameCandidateCache(instance)
                    EngineScope.ConsiderInstance(instance)
                    EngineScope.ReevaluateAncestors(instance)
                end
            end)
        end

        if isHumanoid then
            EngineScope.ConnectWatched(instance, instance:GetPropertyChangedSignal("DisplayName"), function()
                if not EngineScope.Engine.Stopped and CrimsonScope.State.Master then
                    EngineScope.InvalidateNameCandidateCache(instance)
                    EngineScope.ConsiderInstance(instance)
                    EngineScope.ReevaluateAncestors(instance)
                end
            end)
        end

        if isStringValue or isObjectValue then
            EngineScope.ConnectWatched(instance, instance:GetPropertyChangedSignal("Value"), function()
                if not EngineScope.Engine.Stopped and CrimsonScope.State.Master then
                    EngineScope.InvalidateNameCandidateCache(instance)
                    EngineScope.ConsiderInstance(instance)
                    EngineScope.ReevaluateAncestors(instance)
                end
            end)
        end
    end

    EngineScope.StartWorker = nil
    EngineScope.Enqueue = nil

    EngineScope.CanExpandForScan = function(instance)
        return instance == CrimsonScope.Workspace
            or instance:IsA("Model")
            or instance:IsA("Folder")
            or instance:IsA("Tool")
            or instance:IsA("Accessory")
            or instance:IsA("Configuration")
    end

    EngineScope.QueueExpansion = function(instance)

        if not EngineScope.CanExpandForScan(instance) or EngineScope.Engine.Expanded[instance] then
            return
        end

        local pendingJobs = math.max(0, EngineScope.Engine.ExpansionTail - EngineScope.Engine.ExpansionHead + 1)
        if pendingJobs >= EngineScope.MAX_EXPANSION_JOBS then
            if not EngineScope.Engine.QueueOverflowed then
                EngineScope.Engine.QueueOverflowCount += 1
            end
            EngineScope.Engine.QueueOverflowed = true
            return
        end

        local ok, children = pcall(function()
            return instance:GetChildren()
        end)
        if not ok or type(children) ~= "table" then
            return
        end

        EngineScope.Engine.Expanded[instance] = true
        if #children == 0 then
            return
        end

        EngineScope.Engine.ExpansionTail += 1
        EngineScope.Engine.ExpansionQueue[EngineScope.Engine.ExpansionTail] = {
            Children = children,
            Index = 1,
        }
        EngineScope.Engine.ExpansionQueueHighWatermark = math.max(
            EngineScope.Engine.ExpansionQueueHighWatermark,
            EngineScope.Engine.ExpansionTail - EngineScope.Engine.ExpansionHead + 1
        )
    end

    EngineScope.ProcessOneExpansion = function()
        while EngineScope.Engine.ExpansionHead <= EngineScope.Engine.ExpansionTail do
            local job = EngineScope.Engine.ExpansionQueue[EngineScope.Engine.ExpansionHead]
            if not job then
                EngineScope.Engine.ExpansionHead += 1
            else
                local child = job.Children[job.Index]
                if child then
                    job.Index += 1
                    EngineScope.Enqueue(child, false)
                    if job.Index > #job.Children then
                        EngineScope.Engine.ExpansionQueue[EngineScope.Engine.ExpansionHead] = nil
                        EngineScope.Engine.ExpansionHead += 1
                        if EngineScope.Engine.ExpansionHead > EngineScope.Engine.ExpansionTail then
                            table.clear(EngineScope.Engine.ExpansionQueue)
                            EngineScope.Engine.ExpansionHead = 1
                            EngineScope.Engine.ExpansionTail = 0
                        end
                    end
                    return true
                end
                EngineScope.Engine.ExpansionQueue[EngineScope.Engine.ExpansionHead] = nil
                EngineScope.Engine.ExpansionHead += 1
                if EngineScope.Engine.ExpansionHead > EngineScope.Engine.ExpansionTail then
                    table.clear(EngineScope.Engine.ExpansionQueue)
                    EngineScope.Engine.ExpansionHead = 1
                    EngineScope.Engine.ExpansionTail = 0
                end
            end
        end
        return false
    end

    EngineScope.Enqueue = function(instance, force, priority)
        if EngineScope.Engine.Stopped or not CrimsonScope.State.Master or not instance or instance == CrimsonScope.Workspace then
            return
        end
        if not instance:IsDescendantOf(CrimsonScope.Workspace) then
            return
        end
        if EngineScope.Engine.Queued[instance] then
            return
        end
        if EngineScope.Engine.Scanned[instance] and not force then
            return
        end

        if priority then
            if EngineScope.Engine.PriorityTail - EngineScope.Engine.PriorityHead + 1 >= EngineScope.MAX_PRIORITY_QUEUE then
                if not EngineScope.Engine.QueueOverflowed then
                    EngineScope.Engine.QueueOverflowCount += 1
                end
                EngineScope.Engine.QueueOverflowed = true
                return
            end
            EngineScope.Engine.PriorityTail += 1
            EngineScope.Engine.PriorityQueue[EngineScope.Engine.PriorityTail] = instance
            EngineScope.Engine.PriorityQueueHighWatermark = math.max(
                EngineScope.Engine.PriorityQueueHighWatermark,
                EngineScope.Engine.PriorityTail - EngineScope.Engine.PriorityHead + 1
            )
        else
            if EngineScope.Engine.Tail - EngineScope.Engine.Head + 1 >= EngineScope.MAX_QUEUE then
                if not EngineScope.Engine.QueueOverflowed then
                    EngineScope.Engine.QueueOverflowCount += 1
                end
                EngineScope.Engine.QueueOverflowed = true
                return
            end
            EngineScope.Engine.Tail += 1
            EngineScope.Engine.Queue[EngineScope.Engine.Tail] = instance
            EngineScope.Engine.QueueHighWatermark = math.max(
                EngineScope.Engine.QueueHighWatermark,
                EngineScope.Engine.Tail - EngineScope.Engine.Head + 1
            )
        end
        EngineScope.Engine.Queued[instance] = true

        if not EngineScope.Engine.ScanRunning and EngineScope.StartWorker then
            if CrimsonScope.State.Settings.StreamBurstGuard then
                if not EngineScope.Engine.StartScheduled then
                    EngineScope.Engine.StartScheduled = true
                    task.defer(function()
                        EngineScope.Engine.StartScheduled = false
                        if not EngineScope.Engine.ScanRunning and not EngineScope.Engine.Stopped then
                            EngineScope.StartWorker()
                        end
                    end)
                end
            else
                EngineScope.StartWorker()
            end
        end
    end

    EngineScope.EnqueueWithAncestors = function(instance, force, priority)
        if not instance then
            return
        end
        EngineScope.Enqueue(instance, force == true, priority == true)

        local cursor = instance.Parent
        local depth = 0
        while cursor and cursor ~= CrimsonScope.Workspace and depth < 10 do
            if cursor:IsA("Model") or cursor:IsA("Tool") then
                EngineScope.Enqueue(cursor, false, false)
            end
            cursor = cursor.Parent
            depth += 1
        end
    end

    EngineScope.StartWorker = function()
        if EngineScope.Engine.ScanRunning or EngineScope.Engine.Stopped then
            return
        end

        EngineScope.Engine.ScanRunning = true

        task.spawn(function()
            local rateWindowStart = os.clock()
            local rateWindowCount = 0

            while not EngineScope.Engine.Stopped do
                local processed = 0
                local scannedInBurst = 0
                local batchStarted = os.clock()

                local scanBatch = math.clamp(
                    math.floor(tonumber(CrimsonScope.State.Settings.ScanBatchSize) or 24),
                    10,
                    100
                )
                local scanBudgetSeconds = math.clamp(
                    (tonumber(CrimsonScope.State.Settings.ScanBudgetMs) or 2.5) / 1000,
                    0.001,
                    0.008
                )
                local scanDelay = math.clamp(
                    (tonumber(CrimsonScope.State.Settings.ScanDelayMs) or 20) / 1000,
                    0.01,
                    0.15
                )
                local pendingWork = math.max(0, EngineScope.Engine.PriorityTail - EngineScope.Engine.PriorityHead + 1)
                    + math.max(0, EngineScope.Engine.Tail - EngineScope.Engine.Head + 1)
                    + math.max(0, EngineScope.Engine.ExpansionTail - EngineScope.Engine.ExpansionHead + 1)

                if CrimsonScope.State.Settings.AdaptiveThrottle then
                    local visualCost = (EngineScope.Engine.LastUpdateWorkMs or 0)
                        + (EngineScope.Engine.LastRebalanceWorkMs or 0) * 0.35
                        + (CrimsonScope.State.Settings.AimAssistEnabled and (EngineScope.Engine.LastAimSearchMs or 0) * 0.55 or 0)
                        + (CrimsonScope.State.Settings.EntityDetectorEnabled and (EngineScope.Engine.LastEntityDetectorWorkMs or 0) * 0.55 or 0)
                        + ((CrimsonScope.State.Settings.ThreatRadarEnabled or CrimsonScope.State.Settings.OffscreenCreatureIndicators or CrimsonScope.State.Settings.OffscreenItemIndicators)
                            and (EngineScope.Engine.LastThreatVisualWorkMs or 0) * 0.35 or 0)
                    if visualCost >= 4.5 then
                        scanBatch = math.max(10, math.floor(scanBatch * 0.65))
                        scanBudgetSeconds = math.max(0.001, scanBudgetSeconds * 0.65)
                        scanDelay = math.min(0.15, scanDelay * 1.45)
                    elseif visualCost >= 2.8 then
                        scanBatch = math.max(10, math.floor(scanBatch * 0.82))
                        scanBudgetSeconds = math.max(0.001, scanBudgetSeconds * 0.82)
                        scanDelay = math.min(0.15, scanDelay * 1.18)
                    elseif visualCost <= 1.2 and pendingWork > scanBatch * 4 then
                        scanBatch = math.min(100, math.floor(scanBatch * 1.12))
                        scanBudgetSeconds = math.min(0.008, scanBudgetSeconds * 1.10)
                        scanDelay = math.max(0.01, scanDelay * 0.88)
                    end
                end

                EngineScope.Engine.EffectiveScanBatch = scanBatch
                EngineScope.Engine.EffectiveScanBudgetMs = scanBudgetSeconds * 1000
                EngineScope.Engine.EffectiveScanDelayMs = scanDelay * 1000

                while (EngineScope.Engine.PriorityHead <= EngineScope.Engine.PriorityTail or EngineScope.Engine.Head <= EngineScope.Engine.Tail
                    or EngineScope.Engine.ExpansionHead <= EngineScope.Engine.ExpansionTail)
                    and processed < scanBatch
                    and (processed == 0 or os.clock() - batchStarted < scanBudgetSeconds) do
                    processed += 1

                    local instance = nil
                    local hasPriority = EngineScope.Engine.PriorityHead <= EngineScope.Engine.PriorityTail
                    local hasRegularWork = EngineScope.Engine.Head <= EngineScope.Engine.Tail
                        or EngineScope.Engine.ExpansionHead <= EngineScope.Engine.ExpansionTail

                    if hasPriority and (EngineScope.Engine.PriorityBurstCount < 8 or not hasRegularWork) then
                        instance = EngineScope.Engine.PriorityQueue[EngineScope.Engine.PriorityHead]
                        EngineScope.Engine.PriorityQueue[EngineScope.Engine.PriorityHead] = nil
                        EngineScope.Engine.PriorityHead += 1
                        EngineScope.Engine.PriorityBurstCount += 1
                    else
                        local didExpand = false
                        if EngineScope.Engine.ExpansionHead <= EngineScope.Engine.ExpansionTail
                            and (EngineScope.Engine.Head > EngineScope.Engine.Tail or processed % 2 == 0) then
                            local expansionOK, expansionResult = pcall(EngineScope.ProcessOneExpansion)
                            didExpand = expansionOK and expansionResult == true
                            if not expansionOK then
                                EngineScope.Engine.ExpansionErrorCount += 1
                                EngineScope.Engine.LastExpansionError = tostring(expansionResult)
                                EngineScope.Engine.ExpansionHead += 1
                            end
                        end

                        if didExpand then
                            EngineScope.Engine.PriorityBurstCount = 0
                        elseif EngineScope.Engine.Head <= EngineScope.Engine.Tail then
                            instance = EngineScope.Engine.Queue[EngineScope.Engine.Head]
                            EngineScope.Engine.Queue[EngineScope.Engine.Head] = nil
                            EngineScope.Engine.Head += 1
                            EngineScope.Engine.PriorityBurstCount = 0
                        elseif EngineScope.Engine.ExpansionHead <= EngineScope.Engine.ExpansionTail then
                            local expansionOK, expansionResult = pcall(EngineScope.ProcessOneExpansion)
                            if expansionOK and expansionResult == true then
                                EngineScope.Engine.PriorityBurstCount = 0
                            elseif not expansionOK then
                                EngineScope.Engine.ExpansionErrorCount += 1
                                EngineScope.Engine.LastExpansionError = tostring(expansionResult)
                                EngineScope.Engine.ExpansionHead += 1
                            end
                        end
                    end

                    if instance then
                        EngineScope.Engine.Queued[instance] = nil
                        if instance.Parent and instance:IsDescendantOf(CrimsonScope.Workspace) then
                            EngineScope.Engine.Scanned[instance] = true
                            EngineScope.Engine.ScannedCount += 1
                            scannedInBurst += 1
                            if instance:IsA("Highlight") and instance.Name ~= "UnfoundESPHighlight"
                                and not EngineScope.Engine.ExternalHighlightSeen[instance] then
                                EngineScope.Engine.ExternalHighlightSeen[instance] = true
                                EngineScope.Engine.ExternalHighlights += 1
                            end
                            local prefiltered = EngineScope.Engine.CandidatePrefilter[instance]
                            EngineScope.Engine.CandidatePrefilter[instance] = nil
                            local candidateOK, isCandidate = pcall(function()
                                return prefiltered or EngineScope.IsCandidate(instance)
                            end)
                            if candidateOK and isCandidate then
                                EngineScope.Engine.CandidateAcceptedCount += 1
                                local classifyOK, classifyError = pcall(function()
                                    EngineScope.WatchAttributes(instance)
                                    EngineScope.ConsiderInstance(instance, true)
                                end)
                                if not classifyOK then
                                    EngineScope.Engine.ClassificationErrorCount += 1
                                    EngineScope.Engine.LastClassificationError = tostring(classifyError)
                                end
                            elseif candidateOK then
                                EngineScope.Engine.CandidateFilteredCount += 1
                            else
                                EngineScope.Engine.ClassificationErrorCount += 1
                                EngineScope.Engine.LastClassificationError = tostring(isCandidate)
                            end
                            EngineScope.QueueExpansion(instance)
                        end
                    end
                end

                rateWindowCount += scannedInBurst
                local rateElapsed = os.clock() - rateWindowStart
                if rateElapsed >= 1 then
                    EngineScope.Engine.ScanRate = rateWindowCount / rateElapsed
                    rateWindowCount = 0
                    rateWindowStart = os.clock()
                end

                EngineScope.Engine.LastScanBurstMs = (os.clock() - batchStarted) * 1000
                if EngineScope.Engine.PriorityHead > EngineScope.Engine.PriorityTail and EngineScope.Engine.Head > EngineScope.Engine.Tail
                    and EngineScope.Engine.ExpansionHead > EngineScope.Engine.ExpansionTail then
                    if rateWindowCount > 0 then
                        EngineScope.Engine.ScanRate = rateWindowCount / math.max(os.clock() - rateWindowStart, 0.01)
                    end
                    EngineScope.Engine.Head = 1
                    EngineScope.Engine.Tail = 0
                    EngineScope.Engine.PriorityHead = 1
                    EngineScope.Engine.PriorityTail = 0
                    EngineScope.Engine.PriorityBurstCount = 0
                    table.clear(EngineScope.Engine.ExpansionQueue)
                    EngineScope.Engine.ExpansionHead = 1
                    EngineScope.Engine.ExpansionTail = 0
                    EngineScope.Engine.ScanRunning = false
                    return
                end

                task.wait(scanDelay)
            end

            EngineScope.Engine.ScanRunning = false
        end)
    end

    EngineScope.LastRescanAt = 0
    EngineScope.RescanWorkspace = function()
        if EngineScope.Engine.Stopped or not CrimsonScope.State.Master then
            return
        end

        -- A rescan is an incremental refresh, not a destructive reset.
        -- Keep live entry/visual maps intact so ESP does not blink out and rebuild
        -- every Highlight when the user requests a refresh.
        local now = os.clock()
        if now - (EngineScope.LastRescanAt or 0) < 8.0 then
            return
        end
        EngineScope.LastRescanAt = now
        EngineScope.Engine.QueueOverflowed = false
        EngineScope.Engine.ScanRate = 0

        if EngineScope.RescanKnownInstances then
            EngineScope.RescanKnownInstances()
        else
            for _, child in ipairs(CrimsonScope.Workspace:GetChildren()) do
                EngineScope.Enqueue(child, false)
            end
            if not EngineScope.Engine.ScanRunning then
                EngineScope.StartWorker()
            end
        end
    end

    EngineScope.overflowWindowStarted =  os.clock()
    EngineScope.overflowRecoveryCount =  0
    EngineScope.lastOverflowRecovery =  0

    task.spawn(function()
        while not EngineScope.Engine.Stopped do
            task.wait(2)
            if EngineScope.Engine.QueueOverflowed and not EngineScope.Engine.ScanRunning and CrimsonScope.State.Master then
                local now = os.clock()
                if now - EngineScope.overflowWindowStarted >= 60 then
                    EngineScope.overflowWindowStarted = now
                    EngineScope.overflowRecoveryCount = 0
                end

                local backoff = math.min(24, 3 * (2 ^ EngineScope.overflowRecoveryCount))
                if EngineScope.overflowRecoveryCount < 3 and now - EngineScope.lastOverflowRecovery >= backoff then
                    EngineScope.overflowRecoveryCount += 1
                    EngineScope.lastOverflowRecovery = now
                    EngineScope.Engine.OverflowRecoveryCount = EngineScope.overflowRecoveryCount
                    EngineScope.RescanWorkspace()
                end
            end
        end
    end)

    EngineScope.KnownRescanRunning =  false
    EngineScope.RescanKnownInstances = function()
        if EngineScope.Engine.Stopped or not CrimsonScope.State.Master or EngineScope.KnownRescanRunning then
            return
        end
        EngineScope.KnownRescanRunning = true
        task.spawn(function()
            local visited = 0
            for instance in pairs(EngineScope.Engine.Scanned) do
                if EngineScope.Engine.Stopped then break end
                if instance and instance.Parent and instance:IsDescendantOf(CrimsonScope.Workspace) then
                    EngineScope.Enqueue(instance, true)
                end
                visited += 1
                if visited >= 32 then
                    visited = 0
                    task.wait(0.02)
                end
            end
            EngineScope.KnownRescanRunning = false
        end)
    end

    CrimsonScope.Interface.ClearClassificationMemory = function()
        table.clear(EngineScope.ClassificationMemory)
        table.clear(EngineScope.ClassificationMemoryLookup)
        EngineScope.ReevaluateAll()
        EngineScope.RescanKnownInstances()
    end

    EngineScope.Engine.UpdateBoxAdornment = function(target,entry,part,now)
        if not CrimsonScope.State.Settings.Show3DBoxes or not entry.InRange or entry.Category=="Players"
            or entry.Category=="Locations" or not EngineScope.CategoryEnabled(entry.Category) then
            EngineScope.Engine.RemoveBoxAdornment(entry)
            return
        end
        local maximum = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.Max3DBoxes) or 60),10,120)
        if not entry.BoxAdornment and EngineScope.Engine.Boxes >= maximum then return end
        if now < (entry.NextBoxUpdate or 0) and entry.BoxAdornment and entry.BoxAdornment.Parent then return end
        entry.NextBoxUpdate = now + 0.35
        local boundsFrame = part.CFrame
        local boundsSize = part.Size
        local model = target:IsA("Model") and target or EngineScope.FindRigModel(target)
        if model and model:IsA("Model") then
            local ok,frame,size = pcall(function() return model:GetBoundingBox() end)
            if ok and typeof(frame)=="CFrame" and typeof(size)=="Vector3" then
                boundsFrame = frame
                boundsSize = size
            end
        end
        local box = entry.BoxAdornment
        if box and not box.Parent then
            entry.BoxAdornment = nil
            EngineScope.Engine.Boxes = math.max(0,EngineScope.Engine.Boxes-1)
            box = nil
        end
        if not box then
            box = Instance.new("BoxHandleAdornment")
            box.Name = "UnfoundCrimson3DBox"
            box.Adornee = part
            box.Color3 = EngineScope.GetCategoryColor(entry.Category)
            box.Transparency = 0.18
            box.AlwaysOnTop = CrimsonScope.State.Settings.AlwaysOnTop == true
            box.ZIndex = 3
            box.Parent = CrimsonScope.Workspace.CurrentCamera or CrimsonScope.Workspace
            entry.BoxAdornment = box
            EngineScope.Engine.Boxes += 1
        end
        box.Adornee = part
        box.Size = Vector3.new(math.max(0.1,boundsSize.X),math.max(0.1,boundsSize.Y),math.max(0.1,boundsSize.Z))
        box.CFrame = part.CFrame:ToObjectSpace(boundsFrame)
        box.Color3 = EngineScope.GetCategoryColor(entry.Category)
        box.AlwaysOnTop = CrimsonScope.State.Settings.AlwaysOnTop == true
        box.Transparency = 0.18
        local parent = CrimsonScope.Workspace.CurrentCamera or CrimsonScope.Workspace
        if box.Parent ~= parent then box.Parent = parent end
    end

    EngineScope.CompactLabelCategories =  {
        Creatures = true, Players = true, Locations = true, Terminals = true, ["Old PCs"] = true,
        Weapons = true, Medical = true, Armor = true, Shields = true, Hazmat = true,
    }
    EngineScope.BalancedLabelCategories =  {
        Creatures = true, Players = true, Locations = true, Terminals = true, ["Old PCs"] = true,
        Weapons = true, Ammo = true, Armor = true, Hazmat = true, Shields = true, Backpacks = true,
        QuestItems = true, Food = true, Drinks = true, Adrenaline = true, Medical = true,
        MycoStim = true, Crafting = true, Resources = true, Upgrades = true,
    }

    EngineScope.IsWantedLabelEntry = function(entry, now)
        if not entry then return false end
        now = now or os.clock()
        if entry.WantedLabelCacheUntil and now < entry.WantedLabelCacheUntil then
            return entry.WantedLabelCache == true
        end
        local found = CrimsonScope.FindWantedMatch(entry.DisplayName or "")
        if not found and entry.EntityAlias then
            found = CrimsonScope.FindWantedMatch(entry.EntityAlias)
        end
        entry.WantedLabelCache = found ~= nil
        entry.WantedLabelCacheUntil = now + 0.75
        return entry.WantedLabelCache
    end

    EngineScope.IsLabelAllowedByScope = function(entry, now)
        if not entry then return false end
        if entry.Category == "Locations" then
            return CrimsonScope.State.Settings.LocationText == true
        end
        if entry.Category == "Players" then
            return CrimsonScope.State.Settings.Names == true or CrimsonScope.State.Settings.PlayerHealthText == true
        end
        if entry.Category == "Creatures" then
            return CrimsonScope.State.Settings.Names == true
        end
        if EngineScope.IsWantedLabelEntry(entry, now) then
            return true
        end
        if not CrimsonScope.State.Settings.Names then
            return false
        end
        if EngineScope.ItemCategoryLookup[entry.Category] then
            return true
        end
        local scope = CrimsonScope.State.Settings.LabelScope or "Balanced"
        if scope == "Full" then
            return true
        elseif scope == "Compact" then
            return EngineScope.CompactLabelCategories[entry.Category] == true
        end
        return EngineScope.BalancedLabelCategories[entry.Category] == true
    end

    EngineScope.UpdateEntry = function(target, entry, cameraPosition, now)
        if not target or not target.Parent then
            EngineScope.RemoveTarget(target)
            return
        end

        if not CrimsonScope.State.Master then
            EngineScope.RemoveVisuals(entry)
            return
        end

        local part = entry.Part
        -- Workspace.DescendantRemoving clears stale parts and removes targets, so
        -- the hot path only needs parent checks instead of repeated ancestry walks.
        local needsPartRefresh = not part or not part.Parent
        if not needsPartRefresh and target:IsA("BasePart") then
            needsPartRefresh = part ~= target
        end

        if needsPartRefresh and now >= (entry.NextPartResolve or 0) then
            part = EngineScope.ResolvePart(target)
            entry.Part = part
            entry.NextPartResolve = now + 0.25
            EngineScope.RebuildEntryIndex(target, entry)
        end

        if not part or not part.Parent then
            entry.Part = nil
            entry.WantsLabel = false
            EngineScope.SetLabelCandidate(entry, false)
            entry.MissingPartSince = entry.MissingPartSince or now
            if entry.Highlight then entry.Highlight.Enabled = false end
            if entry.Billboard then entry.Billboard.Enabled = false end
            if entry.BoxAdornment then entry.BoxAdornment.Visible = false end
            if not entry.MissingPartVisualsReleased
                and now - entry.MissingPartSince >= EngineScope.MISSING_PART_VISUAL_GRACE then
                EngineScope.RemoveVisuals(entry)
                entry.MissingPartVisualsReleased = true
            end
            return
        end

        entry.MissingPartSince = nil
        entry.MissingPartVisualsReleased = false

        if entry.Highlight and not entry.Highlight.Parent then
            local staleHighlight = entry.Highlight
            EngineScope.RemoveHighlightIndex(entry)
            entry.Highlight = nil
            EngineScope.Engine.Highlights = math.max(0, EngineScope.Engine.Highlights - 1)
            EngineScope.RecycleHighlight(staleHighlight)
        end
        if entry.Billboard and not entry.Billboard.Parent then
            entry.Billboard = nil
            EngineScope.Engine.BillboardEntries[entry] = nil
            EngineScope.Engine.Labels = math.max(0, EngineScope.Engine.Labels - 1)
            EngineScope.Engine.LabelDestroyCount += 1
        end

        if not EngineScope.CategoryEnabled(entry.Category) then
            entry.WantsLabel = false
            EngineScope.RemoveVisuals(entry)
            return
        end

        local offset = cameraPosition - part.Position
        local distanceSquared = offset:Dot(offset)
        local maximum = EngineScope.GetCategoryMaxDistance(entry.Category)
        local hysteresis = math.clamp(maximum * 0.04, EngineScope.DISTANCE_HYSTERESIS_MIN, EngineScope.DISTANCE_HYSTERESIS_MAX)
        local outerDistance = maximum + hysteresis
        local innerDistance = math.max(10, maximum - hysteresis)
        entry.DistanceSquared = distanceSquared

        if entry.InRange == nil then
            entry.InRange = distanceSquared <= maximum * maximum
        elseif entry.InRange then
            entry.InRange = distanceSquared <= outerDistance * outerDistance
        else
            entry.InRange = distanceSquared <= innerDistance * innerDistance
        end

        if not entry.InRange then
            entry.WantsLabel = false
            EngineScope.SetLabelCandidate(entry, false)
            entry.OutOfRangeSince = entry.OutOfRangeSince or now
            if entry.Highlight then entry.Highlight.Enabled = false end
            if entry.Billboard then entry.Billboard.Enabled = false end
            if entry.BoxAdornment then entry.BoxAdornment.Visible = false end
            if not entry.OutOfRangeVisualsReleased
                and now - entry.OutOfRangeSince >= EngineScope.OUT_OF_RANGE_VISUAL_GRACE then
                EngineScope.RemoveVisuals(entry)
                entry.OutOfRangeVisualsReleased = true
            end
            return
        end

        entry.OutOfRangeSince = nil
        entry.OutOfRangeVisualsReleased = false
        if entry.Highlight then entry.Highlight.Enabled = true end
        if entry.Billboard then entry.Billboard.Enabled = true end
        if entry.BoxAdornment then entry.BoxAdornment.Visible = true end

        -- These properties are set at creation and updated by their setting hooks.
        -- Repair only the adornee here, which can change when a model's part is replaced.
        local desiredAdornee = (target:IsA("Model") or target:IsA("BasePart")) and target or part
        if entry.Highlight and entry.Highlight.Adornee ~= desiredAdornee then
            entry.Highlight.Adornee = desiredAdornee
            EngineScope.Engine.HighlightRepairCount += 1
        end
        if entry.Billboard and entry.Billboard.Adornee ~= part then
            entry.Billboard.Adornee = part
            EngineScope.Engine.LabelRepairCount += 1
        end

        if EngineScope.Engine.UpdateBoxAdornment then
            EngineScope.Engine.UpdateBoxAdornment(target,entry,part,now)
        end

        entry.NextHighlightAttempt = entry.NextHighlightAttempt or 0

        local wantsHighlight = entry.Category ~= "Locations" or CrimsonScope.State.Settings.LocationMarkers == true

        if entry.Category ~= "Locations" and CrimsonScope.State.Settings.PairHighlightsWithLabels == true then
            wantsHighlight = wantsHighlight and entry.Billboard ~= nil
        end
        if not wantsHighlight and entry.Highlight then
            local recycledHighlight = entry.Highlight
            EngineScope.RemoveHighlightIndex(entry)
            entry.Highlight = nil
            EngineScope.Engine.Highlights = math.max(0, EngineScope.Engine.Highlights - 1)
            EngineScope.RecycleHighlight(recycledHighlight)
        elseif wantsHighlight and not entry.Highlight and now >= entry.NextHighlightAttempt then
            local createOK, highlightOrError = pcall(EngineScope.CreateHighlight, target, entry)
            if createOK then
                entry.Highlight = highlightOrError
                if entry.Highlight then
                    EngineScope.AddHighlightIndex(entry)
                    entry.HighlightRetryDelay = 1
                end
            else
                EngineScope.Engine.LastHighlightError = tostring(highlightOrError)
                EngineScope.Engine.HighlightCreateErrorCount = (EngineScope.Engine.HighlightCreateErrorCount or 0) + 1
            end
            if not entry.Highlight then
                entry.NextHighlightAttempt = now + math.clamp(
                    tonumber(entry.HighlightRetryDelay) or 1,
                    0.5,
                    4
                )
            end
        end

        local wantsLabel = (entry.Category == "Locations" and CrimsonScope.State.Settings.LocationText)
            or (entry.Category == "Players" and (CrimsonScope.State.Settings.Names or CrimsonScope.State.Settings.PlayerHealthText))
            or (entry.Category ~= "Locations" and entry.Category ~= "Players" and CrimsonScope.State.Settings.Names)
        entry.WantsLabel = wantsLabel
        EngineScope.SetLabelCandidate(entry, wantsLabel == true)

        if not wantsLabel and entry.Billboard then
            EngineScope.DestroyBillboard(entry)
        end

        if entry.Billboard then
            if entry.Billboard.Adornee ~= part then
                entry.Billboard.Adornee = part
            end
            local labelRefreshInterval = entry.Category == "Players" and 0.25 or EngineScope.LABEL_INTERVAL
            if now - entry.LastLabelUpdate >= labelRefreshInterval then
                entry.LastLabelUpdate = now
                EngineScope.UpdateBillboard(entry, math.sqrt(distanceSquared))
            end
        end
    end

    EngineScope.LABEL_REBALANCE_INTERVAL =  0.55
    EngineScope.lastLabelRebalance =  -math.huge

    EngineScope.RebalanceLabels = function(now)
        local rebalanceInterval = EngineScope.LABEL_REBALANCE_INTERVAL
        local trackedCount = #EngineScope.Engine.LabelCandidateEntries
        if trackedCount >= 2500 then
            rebalanceInterval = 2.0
        elseif trackedCount >= 1400 then
            rebalanceInterval = 1.5
        elseif trackedCount >= 700 then
            rebalanceInterval = 1.0
        end
        if CrimsonScope.State.Settings.AdaptiveThrottle and (EngineScope.Engine.LastUpdateWorkMs or 0) >= 5.0 then
            rebalanceInterval = math.max(rebalanceInterval, 2.25)
        elseif CrimsonScope.State.Settings.AdaptiveThrottle and (EngineScope.Engine.LastUpdateWorkMs or 0) >= 3.5 then
            rebalanceInterval = math.max(rebalanceInterval, 1.65)
        elseif CrimsonScope.State.Settings.AdaptiveThrottle and (EngineScope.Engine.LastUpdateWorkMs or 0) >= 2.5 then
            rebalanceInterval = math.max(rebalanceInterval, 1.20)
        end
        if CrimsonScope.State.Settings.AdaptiveThrottle and (EngineScope.Engine.LastRebalanceWorkMs or 0) >= 6.0 then
            rebalanceInterval = math.max(rebalanceInterval, 3.0)
        elseif CrimsonScope.State.Settings.AdaptiveThrottle and (EngineScope.Engine.LastRebalanceWorkMs or 0) >= 4.0 then
            rebalanceInterval = math.max(rebalanceInterval, 2.4)
        elseif CrimsonScope.State.Settings.AdaptiveThrottle and (EngineScope.Engine.LastRebalanceWorkMs or 0) >= 2.5 then
            rebalanceInterval = math.max(rebalanceInterval, 1.8)
        end
        if now - EngineScope.lastLabelRebalance < rebalanceInterval then
            return
        end
        EngineScope.lastLabelRebalance = now
        local rebalanceStarted = os.clock()

        local candidates = {}
        local eligibleLabelCount = 0
        local scopeSuppressedCount = 0
        local labelLimit = EngineScope.GetMaxLabels()

        local visualPriority = {
            Creatures = 1,
            Players = 2,
            Terminals = 3,
            ["Old PCs"] = 2,
            Locations = 3,
            Shields = 4,
            Backpacks = 4,
            Weapons = 4,
            QuestItems = 3,
            Food = 4,
            Drinks = 4,
            Adrenaline = 3,
            Medical = 4,
            Armor = 5,
            Ammo = 5,
            Beartraps = 4,
            Barricades = 5,
            Furniture = 6,
            Pallets = 7,
            Vents = 6,
            Unknown = 8,
        }

        local function IsBetter(a, b)
            local aCreature = a.Entry.Category == "Creatures"
            local bCreature = b.Entry.Category == "Creatures"
            if aCreature ~= bCreature then
                return aCreature
            end
            if a.Wanted ~= b.Wanted then
                return a.Wanted == true
            end
            local aPriority = visualPriority[a.Entry.Category] or 8
            local bPriority = visualPriority[b.Entry.Category] or 8
            if aPriority ~= bPriority then
                return aPriority < bPriority
            end
            if a.DistanceSquared == b.DistanceSquared then
                return tostring(a.Entry.DisplayName) < tostring(b.Entry.DisplayName)
            end
            return a.DistanceSquared < b.DistanceSquared
        end

        local function SiftDown(index)
            local count = #candidates
            while true do
                local left = index * 2
                local right = left + 1
                if left > count then
                    break
                end
                local worseChild = left
                if right <= count and IsBetter(candidates[left], candidates[right]) then
                    worseChild = right
                end

                if IsBetter(candidates[index], candidates[worseChild]) then
                    candidates[index], candidates[worseChild] = candidates[worseChild], candidates[index]
                    index = worseChild
                else
                    break
                end
            end
        end

        local function ConsiderLabel(entry, now)
            local candidate = {
                Entry = entry,
                DistanceSquared = entry.DistanceSquared,
                Wanted = EngineScope.IsWantedLabelEntry(entry, now),
            }

            if #candidates < labelLimit then
                candidates[#candidates + 1] = candidate
                local index = #candidates
                while index > 1 do
                    local parent = math.floor(index / 2)
                    if IsBetter(candidates[parent], candidates[index]) then
                        candidates[parent], candidates[index] = candidates[index], candidates[parent]
                        index = parent
                    else
                        break
                    end
                end
            elseif IsBetter(candidate, candidates[1]) then
                candidates[1] = candidate
                SiftDown(1)
            end
        end

        if CrimsonScope.State.Master then
            for index = 1, #EngineScope.Engine.LabelCandidateEntries do
                local entry = EngineScope.Engine.LabelCandidateEntries[index]
                local target = entry and entry.Target
                local part = entry and entry.Part
                if entry and target and EngineScope.Engine.Entries[target] == entry
                    and entry.WantsLabel and EngineScope.CategoryEnabled(entry.Category)
                    and target.Parent and part and part.Parent and entry.InRange == true
                    and entry.DistanceSquared then
                    if EngineScope.IsLabelAllowedByScope(entry, now) then
                        eligibleLabelCount += 1
                        ConsiderLabel(entry, now)
                    else
                        scopeSuppressedCount += 1
                    end
                end
            end
        end

        table.sort(candidates, IsBetter)
        EngineScope.Engine.LastRebalanceCandidates = #candidates

        local displayCandidates = {}
        local overlapSuppressedCount = 0
        local viewportSuppressedCount = 0
        local collisionGrid = {}
        local camera = CrimsonScope.Workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize or Vector2.new(1920, 1080)
        local cellWidth, cellHeight = 72, 48
        local overlapPadding = 8
        local function RectanglesOverlap(a, b)
            return a.Left < b.Right and a.Right > b.Left
                and a.Top < b.Bottom and a.Bottom > b.Top
        end
        local function CellKey(x, y)
            return x * 1000 + y
        end
        local function ReserveCandidate(candidate, checkOverlap)
            local entry = candidate.Entry
            local part = entry and entry.Part
            if not camera or not part or not part.Parent then
                return false, "viewport"
            end
            local offset = math.clamp(tonumber(CrimsonScope.State.Settings.LabelOffset) or 27, 10, 50) / 10
            local worldPoint = part.Position + Vector3.new(0, offset, 0)
            local screenPoint, onScreen = camera:WorldToViewportPoint(worldPoint)
            if not onScreen or screenPoint.Z <= 0 then
                return true, "offscreen"
            end

            local isLocation = entry.Category == "Locations"
            local labelSize = isLocation
                and math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.LocationLabelSize) or 17), 12, 22)
                or math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.LabelSize) or 13), 10, 18)
            local width = isLocation
                and math.clamp(labelSize * 15, 190, 280)
                or math.clamp(labelSize * 13, 140, 230)
            local height = isLocation and 34 or 26
            local rect = {
                Left = screenPoint.X - width * 0.5 - overlapPadding,
                Right = screenPoint.X + width * 0.5 + overlapPadding,
                Top = screenPoint.Y - height * 0.5 - overlapPadding,
                Bottom = screenPoint.Y + height * 0.5 + overlapPadding,
            }
            if rect.Right < 0 or rect.Bottom < 0
                or rect.Left > viewport.X or rect.Top > viewport.Y then
                return true, "offscreen"
            end
            if not checkOverlap then
                return true
            end

            local minCellX = math.floor(math.max(0, rect.Left) / cellWidth)
            local maxCellX = math.floor(math.min(viewport.X, rect.Right) / cellWidth)
            local minCellY = math.floor(math.max(0, rect.Top) / cellHeight)
            local maxCellY = math.floor(math.min(viewport.Y, rect.Bottom) / cellHeight)
            for cellX = minCellX, maxCellX do
                for cellY = minCellY, maxCellY do
                    local bucket = collisionGrid[CellKey(cellX, cellY)]
                    if bucket then
                        for _, existingRect in ipairs(bucket) do
                            if RectanglesOverlap(rect, existingRect) then
                                return false, "overlap"
                            end
                        end
                    end
                end
            end

            for cellX = minCellX, maxCellX do
                for cellY = minCellY, maxCellY do
                    local key = CellKey(cellX, cellY)
                    local bucket = collisionGrid[key]
                    if not bucket then
                        bucket = {}
                        collisionGrid[key] = bucket
                    end
                    bucket[#bucket + 1] = rect
                end
            end
            return true
        end

        for index = 1, #candidates do
            local candidate = candidates[index]
            local entry = candidate.Entry
            local reserved, reason = ReserveCandidate(candidate, CrimsonScope.State.Settings.CrowdedLabelManagement ~= false)
            if not reserved then
                if reason == "overlap" then
                    overlapSuppressedCount += 1
                else
                    viewportSuppressedCount += 1
                end
            else
                displayCandidates[#displayCandidates + 1] = candidate
            end
        end

        local selected = {}
        for index = 1, #displayCandidates do
            selected[displayCandidates[index].Entry] = true
        end

        local budgetSuppressedCount = math.max(
            0,
            eligibleLabelCount - #displayCandidates - overlapSuppressedCount - viewportSuppressedCount
        )
        local suppressedCount = scopeSuppressedCount + overlapSuppressedCount
            + budgetSuppressedCount + viewportSuppressedCount

        -- Only live billboards need cleanup. Avoid a second full pass over every
        -- scanned object on each label rebalance.
        for entry in pairs(EngineScope.Engine.BillboardEntries) do
            if not selected[entry] or not entry.Billboard or not entry.Billboard.Parent then
                if entry.Billboard then
                    EngineScope.DestroyBillboard(entry)
                    if CrimsonScope.State.Settings.PairHighlightsWithLabels and entry.Highlight then
                        local recycledHighlight = entry.Highlight
                        EngineScope.RemoveHighlightIndex(entry)
                        entry.Highlight = nil
                        EngineScope.Engine.Highlights = math.max(0, EngineScope.Engine.Highlights - 1)
                        EngineScope.RecycleHighlight(recycledHighlight)
                    end
                else
                    EngineScope.Engine.BillboardEntries[entry] = nil
                end
            end
        end

        EngineScope.Engine.LastCrowdedLabelsSuppressed = suppressedCount
        EngineScope.Engine.LastLabelScopeSuppressed = scopeSuppressedCount
        EngineScope.Engine.LastLabelOverlapSuppressed = overlapSuppressedCount
        EngineScope.Engine.LastLabelBudgetSuppressed = budgetSuppressedCount
        EngineScope.Engine.LastLabelViewportSuppressed = viewportSuppressedCount

        for index = 1, #displayCandidates do
            local candidate = displayCandidates[index]
            local entry = candidate.Entry
            local part = entry.Part
            if not entry.Billboard then
                entry.Billboard = EngineScope.CreateBillboard(entry)
                if entry.Billboard then
                    EngineScope.Engine.BillboardEntries[entry] = true
                end
            end

            if entry.Billboard then
                if entry.Billboard.Adornee ~= part then
                    entry.Billboard.Adornee = part
                end
                local maximum = EngineScope.GetCategoryMaxDistance(entry.Category)
                local labelRange = maximum
                    + math.clamp(maximum * 0.04, EngineScope.DISTANCE_HYSTERESIS_MIN, EngineScope.DISTANCE_HYSTERESIS_MAX)
                if entry.Billboard.MaxDistance ~= labelRange then
                    entry.Billboard.MaxDistance = labelRange
                end
                EngineScope.UpdateBillboard(entry, math.sqrt(candidate.DistanceSquared))
                entry.LastLabelUpdate = now
            end
        end
        EngineScope.Engine.LastRebalanceWorkMs = (os.clock() - rebalanceStarted) * 1000
    end

    EngineScope.lastCreatureHUDUpdate =  0
    EngineScope.UpdateCreatureAwarenessHUD = function(now)
        if not CrimsonScope.State.Master or not CrimsonScope.State.Settings.CreatureBehindAlert then
            CrimsonScope.CreatureAlertHUD.Visible = false
            return
        end
        if now - EngineScope.lastCreatureHUDUpdate < 0.45 then
            return
        end
        EngineScope.lastCreatureHUDUpdate = now

        local root = EngineScope.GetLocalRootPart()
        if not root then
            CrimsonScope.CreatureAlertHUD.Visible = false
            return
        end

        local count = 0
        local lookVector = root.CFrame.LookVector
        for index = 1, #EngineScope.Engine.CreatureEntryList do
            local target = EngineScope.Engine.CreatureEntryList[index]
            local entry = target and EngineScope.Engine.Entries[target]
            local part = entry and entry.Part
            if entry and entry.Category == "Creatures" and entry.InRange == true
                and part and part.Parent then
                local offset = part.Position - root.Position
                local distanceSquared = offset:Dot(offset)
                if distanceSquared > 0.0025 then
                    local facingDot = lookVector:Dot(offset)
                    if facingDot < 0 and facingDot * facingDot >= distanceSquared * 0.1225 then
                        count += 1
                    end
                end
            end
        end

        if count > 0 then
            CrimsonScope.CreatureAlertText.Text = count == 1
                and "⚠  CREATURE BEHIND YOU"
                or string.format("⚠  %d CREATURES BEHIND YOU", count)
            CrimsonScope.CreatureAlertHUD.Visible = true
        else
            CrimsonScope.CreatureAlertHUD.Visible = false
        end
    end

    EngineScope.StartVisualUpdater = function()
        task.spawn(function()
            while not EngineScope.Engine.Stopped do
                if CrimsonScope.State.Master then
                    local camera = CrimsonScope.Workspace.CurrentCamera
                    if camera then
                        local cameraPosition = camera.CFrame.Position
                        local now = os.clock()
                        local updateWorkStarted = os.clock()
                        local updateBatch = math.clamp(
                            math.floor(tonumber(CrimsonScope.State.Settings.UpdateBatchSize) or 40),
                            10,
                            80
                        )
                        if CrimsonScope.State.Settings.AdaptiveThrottle then
                            local priorCost = (EngineScope.Engine.LastUpdateWorkMs or 0)
                                + (EngineScope.Engine.LastRebalanceWorkMs or 0) * 0.45
                                + (CrimsonScope.State.Settings.AimAssistEnabled and (EngineScope.Engine.LastAimSearchMs or 0) * 0.55 or 0)
                                + (CrimsonScope.State.Settings.EntityDetectorEnabled and (EngineScope.Engine.LastEntityDetectorWorkMs or 0) * 0.55 or 0)
                                + ((CrimsonScope.State.Settings.ThreatRadarEnabled or CrimsonScope.State.Settings.OffscreenCreatureIndicators or CrimsonScope.State.Settings.OffscreenItemIndicators)
                                    and (EngineScope.Engine.LastThreatVisualWorkMs or 0) * 0.35 or 0)
                            if priorCost >= 4.5 then
                                updateBatch = math.max(8, math.floor(updateBatch * 0.65))
                            elseif priorCost >= 2.8 then
                                updateBatch = math.max(8, math.floor(updateBatch * 0.82))
                            elseif priorCost <= 1.2 and #EngineScope.Engine.EntryList > updateBatch then
                                updateBatch = math.min(80, math.floor(updateBatch * 1.10))
                            end
                        end
                        EngineScope.Engine.EffectiveUpdateBatch = updateBatch
                        local total = #EngineScope.Engine.EntryList
                        local processed = 0
                        local updatedThisCycle = {}
                        local pendingPriority = math.max(0, EngineScope.Engine.VisualPriorityTail - EngineScope.Engine.VisualPriorityHead + 1)
                        local priorityBudget = math.min(pendingPriority, math.max(1, math.floor(updateBatch * 0.5)))

                        for _ = 1, priorityBudget do
                            if EngineScope.Engine.Stopped or not CrimsonScope.State.Master
                                or EngineScope.Engine.VisualPriorityHead > EngineScope.Engine.VisualPriorityTail then
                                break
                            end
                            local target = EngineScope.Engine.VisualPriorityQueue[EngineScope.Engine.VisualPriorityHead]
                            EngineScope.Engine.VisualPriorityQueue[EngineScope.Engine.VisualPriorityHead] = nil
                            EngineScope.Engine.VisualPriorityHead += 1
                            if target then
                                EngineScope.Engine.VisualPriorityQueued[target] = nil
                                local entry = EngineScope.Engine.Entries[target]
                                if entry then
                                    local updateOK, updateError = pcall(EngineScope.UpdateEntry, target, entry, cameraPosition, now)
                                    if not updateOK then
                                        EngineScope.Engine.LastVisualEntryError = tostring(updateError)
                                    end
                                    updatedThisCycle[target] = true
                                end
                            end
                            processed += 1
                        end
                        if EngineScope.Engine.VisualPriorityHead > EngineScope.Engine.VisualPriorityTail then
                            table.clear(EngineScope.Engine.VisualPriorityQueue)
                            EngineScope.Engine.VisualPriorityHead = 1
                            EngineScope.Engine.VisualPriorityTail = 0
                        end

                        local regularBudget = math.min(math.max(0, updateBatch - processed), total)
                        for _ = 1, regularBudget do
                            if EngineScope.Engine.Stopped or not CrimsonScope.State.Master or #EngineScope.Engine.EntryList == 0 then
                                break
                            end
                            if EngineScope.Engine.VisualCursor > #EngineScope.Engine.EntryList then
                                EngineScope.Engine.VisualCursor = 1
                            end
                            local target = EngineScope.Engine.EntryList[EngineScope.Engine.VisualCursor]
                            EngineScope.Engine.VisualCursor += 1
                            local entry = target and EngineScope.Engine.Entries[target]
                            if entry and not updatedThisCycle[target] then
                                local updateOK, updateError = pcall(EngineScope.UpdateEntry, target, entry, cameraPosition, now)
                                if not updateOK then
                                    EngineScope.Engine.LastVisualEntryError = tostring(updateError)
                                end
                            end
                            processed += 1
                        end

                        if not EngineScope.Engine.Stopped and CrimsonScope.State.Master then
                            local rebalanceOK, rebalanceError = pcall(EngineScope.RebalanceLabels, now)
                            if not rebalanceOK then
                                EngineScope.Engine.LastRebalanceError = tostring(rebalanceError)
                            end
                            local awarenessOK, awarenessError = pcall(EngineScope.UpdateCreatureAwarenessHUD, now)
                            if not awarenessOK then
                                EngineScope.Engine.LastAwarenessError = tostring(awarenessError)
                            end
                        else
                            CrimsonScope.CreatureAlertHUD.Visible = false
                        end
                        EngineScope.Engine.LastUpdateWorkMs = (os.clock() - updateWorkStarted) * 1000
                        if CrimsonScope.State.Settings.AdaptiveThrottle then
                            local combinedCost = EngineScope.Engine.LastUpdateWorkMs
                                + (CrimsonScope.State.Settings.AimAssistEnabled and (EngineScope.Engine.LastAimSearchMs or 0) * 0.45 or 0)
                                + (CrimsonScope.State.Settings.EntityDetectorEnabled and (EngineScope.Engine.LastEntityDetectorWorkMs or 0) * 0.30 or 0)
                                + ((CrimsonScope.State.Settings.ThreatRadarEnabled or CrimsonScope.State.Settings.OffscreenCreatureIndicators or CrimsonScope.State.Settings.OffscreenItemIndicators)
                                    and (EngineScope.Engine.LastThreatVisualWorkMs or 0) * 0.25 or 0)
                                + (EngineScope.Engine.LastRebalanceWorkMs or 0) * 0.45
                            EngineScope.Engine.WorkloadEwmaMs = (EngineScope.Engine.WorkloadEwmaMs or combinedCost) * 0.72 + combinedCost * 0.28
                            local targetScale = 1
                            if EngineScope.Engine.WorkloadEwmaMs >= 7 then
                                targetScale = 0.62
                            elseif EngineScope.Engine.WorkloadEwmaMs >= 5 then
                                targetScale = 0.72
                            elseif EngineScope.Engine.WorkloadEwmaMs >= 3.6 then
                                targetScale = 0.84
                            elseif EngineScope.Engine.WorkloadEwmaMs <= 1.2 then
                                targetScale = 1.08
                            end
                            EngineScope.Engine.AdaptiveScale = (EngineScope.Engine.AdaptiveScale or 1) * 0.78 + targetScale * 0.22
                        else
                            EngineScope.Engine.AdaptiveScale = 1
                            EngineScope.Engine.WorkloadEwmaMs = EngineScope.Engine.LastUpdateWorkMs
                        end
                    end
                end
                local rate = math.clamp(tonumber(CrimsonScope.State.Settings.RefreshRate) or 8, 1, 30)
                task.wait(1 / rate)
            end
        end)
    end

    CrimsonScope.Hooks.Master = function(enabled)
        if CrimsonScope.ApplyingPreset then
            return
        end

        if not enabled then
            CrimsonScope.Interface.EntityDetectorHUD.Visible = false
            CrimsonScope.Interface.EntityDetectorHUD.GroupTransparency = 1
            CrimsonScope.Interface.AimOverlay.Visible = false
            if CrimsonScope.Interface.ThreatRadarHUD then CrimsonScope.Interface.ThreatRadarHUD.Visible = false end
            if CrimsonScope.Interface.OffscreenOverlay then CrimsonScope.Interface.OffscreenOverlay.Visible = false end
            if CrimsonScope.Interface.OffscreenItemOverlay then CrimsonScope.Interface.OffscreenItemOverlay.Visible = false end
            for _,indicator in ipairs(CrimsonScope.Interface.OffscreenItemArrows or {}) do
                indicator.Marker.Visible = false
                indicator.Label.Visible = false
            end
            if CrimsonScope.Interface.HideWantedPointer then CrimsonScope.Interface.HideWantedPointer() end
            EngineScope.Engine.AimAssistLastTarget = nil
            EngineScope.Engine.AimAssistCachedEntry = nil
            EngineScope.Engine.AimAssistCachedHead = nil
            table.clear(EngineScope.Engine.Queue)
            EngineScope.Engine.Head = 1
            EngineScope.Engine.Tail = 0
            table.clear(EngineScope.Engine.PriorityQueue)
            EngineScope.Engine.PriorityHead = 1
            EngineScope.Engine.PriorityTail = 0
            EngineScope.Engine.PriorityBurstCount = 0
            table.clear(EngineScope.Engine.ExpansionQueue)
            EngineScope.Engine.ExpansionHead = 1
            EngineScope.Engine.ExpansionTail = 0
            table.clear(EngineScope.Engine.Queued)
            table.clear(EngineScope.Engine.VisualPriorityQueue)
            EngineScope.Engine.VisualPriorityHead = 1
            EngineScope.Engine.VisualPriorityTail = 0
            table.clear(EngineScope.Engine.VisualPriorityQueued)
            EngineScope.Engine.QueueOverflowed = false

            local targets = {}
            for target in pairs(EngineScope.Engine.Entries) do
                table.insert(targets, target)
            end
            for _, target in ipairs(targets) do
                EngineScope.RemoveTarget(target)
            end
        else
            EngineScope.RescanWorkspace()
        end
    end

    CrimsonScope.Interface.SetCategoriesBatch = function(names, enabled)
        if type(names) ~= "table" or type(enabled) ~= "boolean" then
            return false, "Invalid category batch."
        end
        CrimsonScope.ApplyingCategoryBatch = true
        local ok, batchError = pcall(function()
            for _, name in ipairs(names) do
                local setter = CrimsonScope.CategorySetters[name]
                if setter then setter(enabled) end
            end
        end)
        CrimsonScope.ApplyingCategoryBatch = false
        if not ok then
            return false, tostring(batchError)
        end
        EngineScope.ReevaluateAll()
        EngineScope.RescanKnownInstances()
        CrimsonScope.RefreshOverview(false)
        if CrimsonScope.RefreshQuickCategoryGroups then CrimsonScope.RefreshQuickCategoryGroups() end
        return true
    end

    CrimsonScope.Hooks.Category = function(name, enabled)

        if CrimsonScope.State.Categories[name] ~= enabled then
            return
        end

        if EngineScope.ItemCategoryLookup[name] then
            EngineScope.ItemCategoryEnabledCount = math.max(
                0,
                EngineScope.ItemCategoryEnabledCount + (enabled and 1 or -1)
            )
        end
        if CrimsonScope.ApplyingCategoryBatch then
            return
        end

        if not enabled then
            if name == "Creatures" and (CrimsonScope.State.Settings.EntityDetectorEnabled or CrimsonScope.State.Settings.AimAssistEnabled or CrimsonScope.State.Settings.ThreatRadarEnabled or CrimsonScope.State.Settings.OffscreenCreatureIndicators) then
                for _, entry in pairs(EngineScope.Engine.Entries) do
                    if entry.Category == "Creatures" then
                        EngineScope.RemoveVisuals(entry)
                    end
                end
            else
                EngineScope.RemoveCategoryTargets(name)
            end
        elseif not CrimsonScope.ApplyingPreset then
            if name == "Players" then
                for _, player in ipairs(CrimsonScope.Players:GetPlayers()) do
                    if player ~= CrimsonScope.Player and player.Character and EngineScope.EnqueueWithAncestors then
                        EngineScope.EnqueueWithAncestors(player.Character, true, true)
                    end
                end
            end
            EngineScope.RescanKnownInstances()
        end
    end

    CrimsonScope.Hooks.Setting = function(name, value)
        if name == "InterfaceScale" then
            CrimsonScope.UIScale.Scale = CrimsonScope.FitScale()
            CrimsonScope.SetWindowCenter(CrimsonScope.WinCenter.X,CrimsonScope.WinCenter.Y)
            return
        elseif name == "ESPColorOverrides" then
            for _, category in ipairs(CrimsonScope.Categories) do
                local categoryName = category[1]
                local override = CrimsonScope.State.Settings.ESPColorOverrides[categoryName]
                local customColor = CrimsonScope.ReadESPColorOverride(override) or CrimsonScope.CategoryDefaultColors[categoryName]
                if customColor then
                    CrimsonScope.SetCategoryCardColor(categoryName,customColor)
                    if CrimsonScope.Interface.SetCategoryColor then
                        CrimsonScope.Interface.SetCategoryColor(categoryName,customColor)
                    end
                end
            end
            return
        elseif name == "EntityDetectorStyle" then
            if CrimsonScope.Interface.SetEntityDetectorStyle then
                CrimsonScope.Interface.SetEntityDetectorStyle(value)
            end
            return
        elseif name == "EntityDetectorPosition" then
            if CrimsonScope.Interface.SetEntityDetectorPosition then
                CrimsonScope.Interface.SetEntityDetectorPosition(value, false)
            end
            return
        elseif name == "EntityDetectorWidth" or name == "EntityDetectorHeight"
            or name == "EntityDetectorOpacity" or name == "EntityDetectorCornerRadius"
            or name == "EntityDetectorAccentHex" then
            if CrimsonScope.Interface.SetEntityDetectorStyle then
                CrimsonScope.Interface.SetEntityDetectorStyle(CrimsonScope.State.Settings.EntityDetectorStyle)
            end
            if name == "EntityDetectorAccentHex" and CrimsonScope.detectorAccentInput then
                CrimsonScope.detectorAccentInput.Text = tostring(value or "")
            end
            return
        elseif name == "UITheme" then
            if CrimsonScope.ApplyUITheme then CrimsonScope.ApplyUITheme(value) end
            return
        elseif name == "UIAccentHex" then
            if CrimsonScope.ApplyUITheme then CrimsonScope.ApplyUITheme(CrimsonScope.State.Settings.UITheme) end
            if CrimsonScope.accentInput then CrimsonScope.accentInput.Text = tostring(value or "") end
            return
        elseif name == "UIDensity" then
            if CrimsonScope.ApplyUIDensity then CrimsonScope.ApplyUIDensity(value) end
            return
        elseif name == "UICornerRadius" then
            if CrimsonScope.ApplyUICorners then CrimsonScope.ApplyUICorners(value) end
            return
        elseif name == "UIAnimationSpeed" then
            return
        elseif name == "UISidebarWidth" then
            if CrimsonScope.ApplySidebarWidth then CrimsonScope.ApplySidebarWidth(value) end
            return
        elseif name == "ForceFOV" or name == "CameraFOV" then
            if CrimsonScope.SetForcedFOVEnabled then
                CrimsonScope.SetForcedFOVEnabled(CrimsonScope.State.Settings.ForceFOV)
            end
            return
        elseif name == "ThirdPersonEnabled" then
            -- Third person is an optional camera mode; aim assist does not depend on it.
            CrimsonScope.ThirdPersonController.SetEnabled(value)
            if CrimsonScope.thirdPersonSwitchSetter then
                CrimsonScope.thirdPersonSwitchSetter(value == true, false)
            end
            return
        elseif name == "ThirdPersonMinZoom" or name == "ThirdPersonMaxZoom" then
            if CrimsonScope.ThirdPersonController.Enabled then
                CrimsonScope.ThirdPersonController.Apply(true)
            end
            return
        elseif name == "ExcludePlayers" then
            CrimsonScope.State.Settings.ExcludePlayers = true
            return
        elseif name == "HealthBars" then
            CrimsonScope.State.Settings.HealthBars = true
            return
        elseif name == "HealthPercentage" then
            CrimsonScope.State.Settings.HealthPercentage = true
            return
        elseif name == "PairHighlightsWithLabels" then
            CrimsonScope.State.Settings.PairHighlightsWithLabels = value == true
            EngineScope.lastLabelRebalance = -math.huge
            return
        elseif name == "LabelScope" then
            if value ~= "Compact" and value ~= "Balanced" and value ~= "Full" then
                CrimsonScope.State.Settings.LabelScope = "Balanced"
            end
            EngineScope.lastLabelRebalance = -math.huge
            if CrimsonScope.Interface.RefreshLabelScopeChoices then
                CrimsonScope.Interface.RefreshLabelScopeChoices()
            end
            return
        elseif name == "CrowdedLabelManagement" then
            EngineScope.lastLabelRebalance = -math.huge
            return
        elseif name == "CreatureDirectionMode" or name == "PlayerHealthText" then
            if name == "CreatureDirectionMode" then
                local valid = value == "Off" or value == "Behind Only" or value == "4-Way" or value == "8-Way"
                if not valid then
                    CrimsonScope.State.Settings.CreatureDirectionMode = "Behind Only"
                end
            end
            for _, entry in pairs(EngineScope.Engine.Entries) do
                if entry.Category == "Creatures" or entry.Category == "Players" then
                    entry.LastLabelUpdate = 0
                end
            end
            if name == "CreatureDirectionMode" and CrimsonScope.Interface.RefreshCreatureDirectionChoices then
                CrimsonScope.Interface.RefreshCreatureDirectionChoices()
            end
            EngineScope.lastLabelRebalance = 0
            return
        elseif name == "CreatureBehindAlert" then
            if not value then
                CrimsonScope.CreatureAlertHUD.Visible = false
            end
            return
        elseif name == "EntityDetectorEnabled" or name == "AimAssistEnabled" then
            if CrimsonScope.ApplyingPreset then return end
            if name == "AimAssistEnabled" and value ~= true then
                -- Stop only the assist's look vector; leave the active game camera mode alone.
                CrimsonScope.ThirdPersonController.AimLookVector = nil
            end
            if name == "EntityDetectorEnabled" and not value then
                CrimsonScope.Interface.EntityDetectorHUD.Visible = false
                CrimsonScope.Interface.EntityDetectorHUD.GroupTransparency = 1
            end
            if name == "AimAssistEnabled" and not value then
                CrimsonScope.Interface.AimOverlay.Visible = CrimsonScope.State.Master and CrimsonScope.State.Settings.AimAssistShowFOV == true
                CrimsonScope.Interface.AimFOVRing.Visible = CrimsonScope.State.Master and CrimsonScope.State.Settings.AimAssistShowFOV == true
                EngineScope.Engine.LastAimStatusMessage = nil
                EngineScope.Engine.AimAssistLastTarget = nil
                EngineScope.Engine.AimAssistCachedEntry = nil
                EngineScope.Engine.AimAssistCachedHead = nil
            end
            if CrimsonScope.State.Settings.EntityDetectorEnabled or CrimsonScope.State.Settings.AimAssistEnabled or CrimsonScope.State.Settings.ThreatRadarEnabled or CrimsonScope.State.Settings.OffscreenCreatureIndicators or CrimsonScope.State.Categories.Creatures then
                EngineScope.RescanKnownInstances()
            else
                EngineScope.RemoveCategoryTargets("Creatures")
            end
            return
        elseif name == "OffscreenItemIndicators" then
            CrimsonScope.State.Settings.OffscreenItemIndicators = false
            if CrimsonScope.Interface.OffscreenItemOverlay then
                CrimsonScope.Interface.OffscreenItemOverlay.Visible = false
            end
            for _, indicator in ipairs(CrimsonScope.Interface.OffscreenItemArrows or {}) do
                indicator.Marker.Visible = false
                indicator.Label.Visible = false
            end
            return
        elseif name == "ThreatRadarEnabled" or name == "OffscreenCreatureIndicators" then
            if not value then
                if name == "ThreatRadarEnabled" and CrimsonScope.Interface.ThreatRadarHUD then
                    CrimsonScope.Interface.ThreatRadarHUD.Visible = false
                    for _,dot in ipairs(CrimsonScope.Interface.RadarDots or {}) do dot.Visible = false end
                elseif name == "OffscreenCreatureIndicators" and CrimsonScope.Interface.OffscreenOverlay then
                    CrimsonScope.Interface.OffscreenOverlay.Visible = false
                    for _,arrow in ipairs(CrimsonScope.Interface.OffscreenArrows or {}) do arrow.Visible = false end
                end
            else
                EngineScope.RescanKnownInstances()
            end
            if not CrimsonScope.State.Settings.ThreatRadarEnabled and not CrimsonScope.State.Settings.OffscreenCreatureIndicators
                and not CrimsonScope.State.Settings.OffscreenItemIndicators
                and not CrimsonScope.State.Settings.EntityDetectorEnabled and not CrimsonScope.State.Settings.AimAssistEnabled
                and not CrimsonScope.State.Categories.Creatures then
                EngineScope.RemoveCategoryTargets("Creatures")
            end
            return
        elseif name == "Show3DBoxes" then
            if not value then
                for _,entry in pairs(EngineScope.Engine.Entries) do
                    if EngineScope.Engine.RemoveBoxAdornment then EngineScope.Engine.RemoveBoxAdornment(entry) end
                end
            end
            return
        elseif name == "ThreatRadarRange" or name == "Max3DBoxes" then
            return
        elseif name == "EntityDetectorRange" or name == "EntityDetectorOccludedOnly" or name == "EntityDetectorRequireAggro" then
            return
        elseif name == "AimAssistShowFOV" or name == "AimAssistFOV" or name == "AimAssistRange"
            or name == "AimAssistSmoothing" or name == "AimAssistRequireLOS" or name == "AimAssistHeadOnly" then
            if name == "AimAssistHeadOnly" then
                for _, entry in pairs(EngineScope.Engine.Entries) do
                    entry.CachedCreatureHead = nil
                    entry.CachedCreatureHeadOwner = nil
                    entry.CachedCreatureHeadUntil = 0
                end
                EngineScope.Engine.AimAssistCachedEntry = nil
                EngineScope.Engine.AimAssistCachedHead = nil
            end
            return
        end
        if CrimsonScope.ApplyingPreset then
            return
        end
        if name == "Names" then
            EngineScope.lastLabelRebalance = -math.huge
            if not value then
                for _, entry in pairs(EngineScope.Engine.Entries) do
                    if entry.Billboard and entry.Category ~= "Locations"
                        and not (entry.Category == "Players" and CrimsonScope.State.Settings.PlayerHealthText) then
                        EngineScope.DestroyBillboard(entry)
                    end
                end
            else
                EngineScope.lastLabelRebalance = 0
            end

        elseif name == "Distance" then

            for _, entry in pairs(EngineScope.Engine.Entries) do
                entry.LastLabelUpdate = 0
            end

        elseif name == "LocationText" then
            local hasLocationEntry = false
            for _, entry in pairs(EngineScope.Engine.Entries) do
                if entry.Category == "Locations" then
                    hasLocationEntry = true
                    entry.LastLabelUpdate = 0
                    if not value and entry.Billboard then
                        EngineScope.DestroyBillboard(entry)
                    end
                end
            end
            if not value and not CrimsonScope.State.Settings.LocationMarkers then
                EngineScope.RemoveCategoryTargets("Locations")
            elseif value then
                EngineScope.lastLabelRebalance = 0
                if not hasLocationEntry then
                    EngineScope.RescanKnownInstances()
                end
            end

        elseif name == "LocationMarkers" then
            local hasLocationEntry = false
            for _, entry in pairs(EngineScope.Engine.Entries) do
                if entry.Category == "Locations" then
                    hasLocationEntry = true
                    if not value and entry.Highlight then
                        local recycledHighlight = entry.Highlight
                        EngineScope.RemoveHighlightIndex(entry)
                        entry.Highlight = nil
                        EngineScope.Engine.Highlights = math.max(0, EngineScope.Engine.Highlights - 1)
                        EngineScope.RecycleHighlight(recycledHighlight)
                    end
                    entry.NextHighlightAttempt = 0
                end
            end
            if not value and not CrimsonScope.State.Settings.LocationText then
                EngineScope.RemoveCategoryTargets("Locations")
            elseif value and not hasLocationEntry then
                EngineScope.RescanKnownInstances()
            end

        elseif name == "LocationXray" then
            for _, entry in pairs(EngineScope.Engine.Entries) do
                if entry.Category == "Locations" then
                    if entry.Highlight then
                        entry.Highlight.DepthMode = value
                            and Enum.HighlightDepthMode.AlwaysOnTop
                            or Enum.HighlightDepthMode.Occluded
                    end
                    if entry.Billboard then
                        entry.Billboard.AlwaysOnTop = value == true
                    end
                end
            end

        elseif name == "LocationDistance" then
            for _, entry in pairs(EngineScope.Engine.Entries) do
                if entry.Category == "Locations" then
                    entry.LastLabelUpdate = 0
                end
            end

        elseif name == "LocationLabelSize" then
            for _, entry in pairs(EngineScope.Engine.Entries) do
                if entry.Category == "Locations" and entry.Billboard then
                    EngineScope.UpdateBillboard(entry, entry.DistanceSquared and math.sqrt(entry.DistanceSquared) or nil)
                end
            end

        elseif name == "LocationMaxDistance" then
            for _, entry in pairs(EngineScope.Engine.Entries) do
                if entry.Category == "Locations" and entry.Billboard then
                    entry.Billboard.MaxDistance = value + math.clamp(value * 0.04, EngineScope.DISTANCE_HYSTERESIS_MIN, EngineScope.DISTANCE_HYSTERESIS_MAX)
                end
            end

        elseif name == "AlwaysOnTop" then
            for _, entry in pairs(EngineScope.Engine.Entries) do
                if entry.Highlight and entry.Category ~= "Locations" then
                    entry.Highlight.DepthMode = value
                        and Enum.HighlightDepthMode.AlwaysOnTop
                        or Enum.HighlightDepthMode.Occluded
                end
            end

        elseif name == "OutlineOnly" or name == "FillOpacity" then
            for _, entry in pairs(EngineScope.Engine.Entries) do
                if entry.Highlight and entry.Category ~= "Locations" then
                    entry.Highlight.FillTransparency = (entry.Category == "Creatures") and 1 or EngineScope.GetFillTransparency()
                end
            end

        elseif name == "LabelOffset" then
            local offset = Vector3.new(0, math.clamp(tonumber(value) or 27, 10, 50) / 10, 0)
            for _, entry in pairs(EngineScope.Engine.Entries) do
                if entry.Billboard then
                    entry.Billboard.StudsOffset = offset
                end
            end

        elseif name == "ShowCategory" or name == "ShowConfidence" or name == "HealthBars" or name == "HealthPercentage" or name == "LabelSize" then
            for _, entry in pairs(EngineScope.Engine.Entries) do
                entry.LastLabelUpdate = 0
            end

        elseif name == "MaxLabels" then
            EngineScope.lastLabelRebalance = 0

        elseif name == "MaxHighlights" then

            local highlighted = {}
            for _, entry in pairs(EngineScope.Engine.Entries) do
                if entry.Highlight then
                    highlighted[#highlighted + 1] = {
                        Entry = entry,
                        DistanceSquared = entry.DistanceSquared or math.huge,
                    }
                end
            end
            table.sort(highlighted, function(a, b)
                return a.DistanceSquared < b.DistanceSquared
            end)
            for index = EngineScope.GetMaxHighlights() + 1, #highlighted do
                local entry = highlighted[index].Entry
                if entry.Highlight then
                    local recycledHighlight = entry.Highlight
                    EngineScope.RemoveHighlightIndex(entry)
                    entry.Highlight = nil
                    EngineScope.Engine.Highlights = math.max(0, EngineScope.Engine.Highlights - 1)
                    EngineScope.RecycleHighlight(recycledHighlight)
                    entry.NextHighlightAttempt = os.clock() + 0.25
                end
            end

        elseif name == "ScanBatchSize" or name == "ScanDelayMs" or name == "ScanBudgetMs"
            or name == "UpdateBatchSize" or name == "AdaptiveThrottle"
            or name == "StreamBurstGuard" then

        elseif name == "HumanoidValidation" or name == "ExcludePlayers" or name == "IgnoreFurniture" then
            EngineScope.ReevaluateAll()
            EngineScope.RescanKnownInstances()

        elseif name == "MaxDistance" then
            for _, entry in pairs(EngineScope.Engine.Entries) do
                if entry.Billboard and entry.Category ~= "Locations" then
                    entry.Billboard.MaxDistance = value + math.clamp(value * 0.04, EngineScope.DISTANCE_HYSTERESIS_MIN, EngineScope.DISTANCE_HYSTERESIS_MAX)
                end
            end

        elseif name == "RefreshRate" then

        end
    end

    EngineScope.RegisterExternalHighlight = function(instance)
        if instance:IsA("Highlight") and instance.Name ~= "UnfoundESPHighlight"
            and not EngineScope.Engine.ExternalHighlightSeen[instance] then
            EngineScope.Engine.ExternalHighlightSeen[instance] = true
            EngineScope.Engine.ExternalHighlights += 1
        end
    end

    EngineScope.UnregisterExternalHighlight = function(instance)
        if EngineScope.Engine.ExternalHighlightSeen[instance] then
            EngineScope.Engine.ExternalHighlightSeen[instance] = nil
            EngineScope.Engine.ExternalHighlights = math.max(0, EngineScope.Engine.ExternalHighlights - 1)
        end
    end

    EngineScope.Connect(CrimsonScope.Workspace.DescendantAdded, function(instance)
        if instance:IsA("Highlight") then
            EngineScope.RegisterExternalHighlight(instance)
            return
        end
        EngineScope.InvalidateRigCache(instance)
        local parent = instance.Parent
        if parent == CrimsonScope.Workspace or (parent and EngineScope.Engine.Expanded[parent])
            or (parent and parent:IsA("BasePart")) then
            local candidate = EngineScope.IsCandidate(instance)
            if candidate then
                EngineScope.Engine.CandidatePrefilter[instance] = true
            end

            if candidate or instance:IsA("Model") or instance:IsA("Folder")
                or instance:IsA("Tool") or instance:IsA("Accessory")
                or instance:IsA("Configuration") then
                EngineScope.EnqueueWithAncestors(instance, false, candidate)
            elseif instance:IsA("BasePart") then
                for _, node in ipairs(EngineScope.GetAncestors(instance)) do
                    local pending = EngineScope.Engine.Entries[node]
                    if pending and not pending.Part then
                        pending.NextPartResolve = 0
                    end
                end
            else
                EngineScope.ReevaluateAncestors(instance)
            end
        end
    end)

    EngineScope.Connect(CrimsonScope.Workspace.DescendantRemoving, function(instance)
        if instance:IsA("Highlight") then
            EngineScope.UnregisterExternalHighlight(instance)
            return
        end
        EngineScope.DisconnectWatched(instance)
        EngineScope.InvalidateNameCandidateCache(instance)
        EngineScope.Engine.Scanned[instance] = nil
        EngineScope.Engine.CandidatePrefilter[instance] = nil
        EngineScope.Engine.Expanded[instance] = nil
        EngineScope.Engine.RigCache[instance] = nil
        EngineScope.Engine.PlayerCharacters[instance] = nil
        EngineScope.Engine.ObjectValueTargets[instance] = nil
        EngineScope.InvalidateRigCache(instance)

        local removal = {}
        local reevaluate = {}
        local affected = {}
        local impactedTargets = EngineScope.Engine.DescendantEntries[instance]

        if impactedTargets then
            for target in pairs(impactedTargets) do
                affected[target] = true
            end
        end

        if instance:IsA("Humanoid") or instance:IsA("AnimationController") then
            for _, node in ipairs(EngineScope.GetAncestors(instance)) do
                local ancestorTargets = EngineScope.Engine.DescendantEntries[node]
                if ancestorTargets then
                    for target in pairs(ancestorTargets) do
                        affected[target] = true
                    end
                end
            end
        end

        for target in pairs(affected) do
            local entry = EngineScope.Engine.Entries[target]
            if entry then
                if target == instance or target:IsDescendantOf(instance) then
                    table.insert(removal, target)
                else
                    if entry.Part == instance or (entry.Part and entry.Part:IsDescendantOf(instance)) then
                        entry.Part = nil
                    end

                    if entry.Source == instance or (entry.Source and entry.Source:IsDescendantOf(instance)) then
                        entry.Source = target
                        entry.NextPartResolve = 0
                    end

                    if entry.AliasEvidence == instance
                        or (entry.AliasEvidence and entry.AliasEvidence:IsDescendantOf(instance)) then
                        entry.AliasEvidence = nil
                        entry.AliasEvidenceInvalidated = true
                        entry.NextPartResolve = 0
                    end

                    if instance:IsA("Humanoid") or instance:IsA("AnimationController") then
                        table.insert(reevaluate, target)
                    end
                end
            end
        end

        for _, target in ipairs(removal) do
            EngineScope.RemoveTarget(target)
        end

        task.defer(function()
            if EngineScope.Engine.Stopped then
                return
            end
            local seen = {}
            for _, target in ipairs(reevaluate) do
                if not seen[target] and EngineScope.Engine.Entries[target] then
                    seen[target] = true
                    EngineScope.ReevaluateEntry(target)
                end
            end
        end)

        local parent = instance.Parent
        if parent then
            task.defer(function()
                if not EngineScope.Engine.Stopped and parent.Parent then
                    EngineScope.EnqueueWithAncestors(parent)
                end
            end)
        end
    end)

    for tagName in pairs(EngineScope.TagMap) do
        EngineScope.Connect(EngineScope.CollectionService:GetInstanceAddedSignal(tagName), function(instance)
            EngineScope.InvalidateNameCandidateCache(instance)
            EngineScope.EnqueueWithAncestors(instance, true, true)
            EngineScope.ReevaluateAncestors(instance)
        end)
        EngineScope.Connect(EngineScope.CollectionService:GetInstanceRemovedSignal(tagName), function(instance)
            EngineScope.InvalidateNameCandidateCache(instance)
            EngineScope.EnqueueWithAncestors(instance, true, true)
            EngineScope.ReevaluateAncestors(instance)
        end)
    end

    for _, tagName in ipairs({"DevESP_Target", "DevESP_Excluded"}) do
        EngineScope.Connect(EngineScope.CollectionService:GetInstanceAddedSignal(tagName), function(instance)
            EngineScope.InvalidateNameCandidateCache(instance)
            EngineScope.EnqueueWithAncestors(instance, true, true)
            EngineScope.ReevaluateAncestors(instance)
        end)
        EngineScope.Connect(EngineScope.CollectionService:GetInstanceRemovedSignal(tagName), function(instance)
            EngineScope.InvalidateNameCandidateCache(instance)
            EngineScope.EnqueueWithAncestors(instance, true, true)
            EngineScope.ReevaluateAncestors(instance)
        end)
    end

    for _, name in ipairs(EngineScope.EntityAliases) do
        pcall(function()
            CrimsonScope.Interface.SetEntityStatus(name, "SEARCHING", CrimsonScope.T.Muted)
        end)
    end

    EngineScope.CountTracked = function()
        return #EngineScope.Engine.EntryList
    end

    EngineScope.scanSection, EngineScope.scanActions =  CrimsonScope.Section(
        CrimsonScope.Pages.Scanner.Scroll,
        "LIVE SCAN STATUS",
        "Workspace discovery and active ESP resource counts."
    )

    EngineScope.scanStatusInfo =  CrimsonScope.Info(
        EngineScope.scanSection,
        "Initializing Workspace scan...",
        128
    )

    CrimsonScope.ActionButton(EngineScope.scanActions, "Rescan", 74, 24, true, function()
        EngineScope.RescanWorkspace()
    end)

    task.spawn(function()
        while not EngineScope.Engine.Stopped do
            local tracked = EngineScope.CountTracked()
            EngineScope.scanStatusInfo.Text = string.format(
                "Scanned: %d    Tracked: %d (%d creatures)\nQueues: %d main / %d priority / %d expansion%s\nHighlights: %d / %d own + %d observed game    Labels: %d / %d\nHighlight reuse: %d reused / %d recycled / %d cached\nScan rate: %.0f objects/s    Burst: %.2f ms    Visual: %.2f ms\nAim: %.2f ms / %d checks / %d rays    Detector: %.2f ms / %d targets\nProfile: %s    Adaptive: %s    Effective batches: %d scan / %d visual",
                EngineScope.Engine.ScannedCount,
                tracked,
                #EngineScope.Engine.CreatureEntryList,
                math.max(0, EngineScope.Engine.Tail - EngineScope.Engine.Head + 1),
                math.max(0, EngineScope.Engine.PriorityTail - EngineScope.Engine.PriorityHead + 1),
                math.max(0, EngineScope.Engine.ExpansionTail - EngineScope.Engine.ExpansionHead + 1),
                EngineScope.Engine.QueueOverflowed and "  (CAP HIT - RESCAN)" or "",
                EngineScope.Engine.Highlights,
                EngineScope.GetMaxHighlights(),
                EngineScope.Engine.ExternalHighlights,
                EngineScope.Engine.Labels,
                EngineScope.GetMaxLabels(),
                EngineScope.Engine.HighlightReuseCount,
                EngineScope.Engine.HighlightRecycleCount,
                #EngineScope.Engine.HighlightPool,
                EngineScope.Engine.ScanRate,
                EngineScope.Engine.LastScanBurstMs,
                EngineScope.Engine.LastUpdateWorkMs,
                EngineScope.Engine.LastAimSearchMs,
                EngineScope.Engine.AimCandidateChecks,
                EngineScope.Engine.AimRaycastChecks,
                EngineScope.Engine.LastEntityDetectorWorkMs,
                EngineScope.Engine.EntityDetectorCandidatesChecked,
                tostring(CrimsonScope.State.Settings.PerformanceProfile),
                CrimsonScope.State.Settings.AdaptiveThrottle and "ON" or "OFF",
                EngineScope.Engine.EffectiveScanBatch,
                EngineScope.Engine.EffectiveUpdateBatch
            )
            task.wait(1)
        end
    end)

    EngineScope.intelligenceSection, EngineScope.intelligenceActions =  CrimsonScope.Section(
        CrimsonScope.Pages.Scanner.Scroll,
        "PHASE 2  /  CLASSIFICATION INTELLIGENCE",
        "Evidence-based confidence, unknown-object review and approved exact-name memory."
    )
    EngineScope.intelligenceInfo =  CrimsonScope.Info(
        EngineScope.intelligenceSection,
        "Waiting for classification metrics...",
        66
    )
    EngineScope.unknownReviewInfo =  CrimsonScope.Info(
        EngineScope.intelligenceSection,
        "Unknown review is empty. Enable the Unknown category or mark custom pickups/interactables for review.",
        112
    )
    CrimsonScope.Info(
        EngineScope.intelligenceSection,
        "Developer review API: local rows = shared.UnfoundGUI.GetUnknownReview(); then approve a selected row with shared.UnfoundGUI.ApproveUnknown(rows[1].Instance, 'Furniture'). Approved exact names are remembered for this live client session only.",
        64
    )
    CrimsonScope.ActionButton(EngineScope.intelligenceActions, "Clear review", 92, 24, false, function()
        for _, record in ipairs(EngineScope.Engine.UnknownReview) do
            if record and record.Instance then
                EngineScope.Engine.UnknownReviewSeen[record.Instance] = nil
            end
        end
        table.clear(EngineScope.Engine.UnknownReview)
        EngineScope.unknownReviewInfo.Text = "Unknown review cleared. New marked objects will appear here."
    end)
    CrimsonScope.ActionButton(EngineScope.intelligenceActions, "Rescan", 72, 24, true, function()
        EngineScope.RescanWorkspace()
        EngineScope.unknownReviewInfo.Text = "Rescan queued. Review results will refresh as candidates are processed."
    end)

    task.spawn(function()
        while not EngineScope.Engine.Stopped do
            local high, medium, low = 0, 0, 0
            for _, entry in pairs(EngineScope.Engine.Entries) do
                local info = entry.ClassificationInfo
                if info then
                    if (tonumber(info.Confidence) or 0) >= 0.90 then
                        high += 1
                    elseif (tonumber(info.Confidence) or 0) >= 0.65 then
                        medium += 1
                    else
                        low += 1
                    end
                end
            end
            local memoryCount = 0
            for _ in pairs(EngineScope.ClassificationMemoryLookup) do memoryCount += 1 end
            EngineScope.intelligenceInfo.Text = string.format(
                "Tracked confidence: %d high / %d medium / %d low\nApproved exact-name memory: %d   Memory matches: %d\nUnknown candidates: %d retained / %d total   Trimmed: %d\nDuplicate target merges: %d",
                high, medium, low, memoryCount, EngineScope.Engine.MemoryMatchCount,
                #EngineScope.Engine.UnknownReview, EngineScope.Engine.UnknownReviewTotal,
                EngineScope.Engine.UnknownReviewTrimmed, EngineScope.Engine.DuplicateMergeCount
            )

            local lines = {}
            local added = 0
            for index = #EngineScope.Engine.UnknownReview, 1, -1 do
                local record = EngineScope.Engine.UnknownReview[index]
                if record and record.Instance and record.Instance.Parent then
                    lines[#lines + 1] = string.format(
                        "• %s  [%s]  — %s",
                        tostring(record.Name), tostring(record.Class), tostring(record.Reason)
                    )
                    added += 1
                    if added >= 6 then break end
                end
            end
            EngineScope.unknownReviewInfo.Text = added > 0
                and ("LATEST UNKNOWN CANDIDATES\n" .. table.concat(lines, "\n"))
                or "Unknown review is empty. Mark pickups/interactables or enable Unknown to review unclassified Tools."
            task.wait(1.5)
        end
    end)

    CrimsonScope.Interface.Rescan = EngineScope.RescanWorkspace

    CrimsonScope.Interface.GetScannerStats = function()
        local entities = {}
        for name, count in pairs(EngineScope.Engine.EntityCounts) do
            entities[name] = count
        end
        local categoryCounts = {}
        local confidenceBuckets = {High = 0, Medium = 0, Low = 0}
        for _, entry in pairs(EngineScope.Engine.Entries) do
            categoryCounts[entry.Category] = (categoryCounts[entry.Category] or 0) + 1
            local info = entry.ClassificationInfo
            local confidence = info and tonumber(info.Confidence) or nil
            if confidence then
                if confidence >= 0.90 then
                    confidenceBuckets.High += 1
                elseif confidence >= 0.65 then
                    confidenceBuckets.Medium += 1
                else
                    confidenceBuckets.Low += 1
                end
            end
        end

        return {
            Scanned = EngineScope.Engine.ScannedCount,
            ScanRate = EngineScope.Engine.ScanRate,
            EntryCount = #EngineScope.Engine.EntryList,
            CreatureTargets = #EngineScope.Engine.CreatureEntryList,
            ItemTargetsTracked = #EngineScope.Engine.ItemEntryList,
            OffscreenItemIndicators = CrimsonScope.State.Settings.OffscreenItemIndicators == true,
            AimCandidateChecks = EngineScope.Engine.AimCandidateChecks,
            AimRaycastChecks = EngineScope.Engine.AimRaycastChecks,
            LastAimSearchMs = EngineScope.Engine.LastAimSearchMs,
            EntityDetectorCandidatesChecked = EngineScope.Engine.EntityDetectorCandidatesChecked,
            LastEntityDetectorWorkMs = EngineScope.Engine.LastEntityDetectorWorkMs,
            ThreatCandidatesChecked = EngineScope.Engine.ThreatCandidatesChecked,
            ScanBudgetMs = math.clamp(tonumber(CrimsonScope.State.Settings.ScanBudgetMs) or 2.5, 1, 8),
            LastUpdateWorkMs = EngineScope.Engine.LastUpdateWorkMs,
            Tracked = EngineScope.CountTracked(),
            Highlights = EngineScope.Engine.Highlights,
            ExternalHighlights = EngineScope.Engine.ExternalHighlights,
            Labels = EngineScope.Engine.Labels,
            Boxes = EngineScope.Engine.Boxes,
            Max3DBoxes = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.Max3DBoxes) or 60),10,120),
            ThreatRadarEnabled = CrimsonScope.State.Settings.ThreatRadarEnabled,
            OffscreenCreatureIndicators = CrimsonScope.State.Settings.OffscreenCreatureIndicators,
            MaxLabels = EngineScope.GetMaxLabels(),
            MaxHighlights = EngineScope.GetMaxHighlights(),
            ScanBatchSize = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.ScanBatchSize) or 24), 10, 100),
            ScanDelayMs = math.clamp(tonumber(CrimsonScope.State.Settings.ScanDelayMs) or 20, 10, 150),
            UpdateBatchSize = math.clamp(math.floor(tonumber(CrimsonScope.State.Settings.UpdateBatchSize) or 40), 10, 80),
            EffectiveScanBatch = EngineScope.Engine.EffectiveScanBatch,
            EffectiveScanBudgetMs = EngineScope.Engine.EffectiveScanBudgetMs,
            EffectiveScanDelayMs = EngineScope.Engine.EffectiveScanDelayMs,
            EffectiveUpdateBatch = EngineScope.Engine.EffectiveUpdateBatch,
            PerformanceProfile = CrimsonScope.State.Settings.PerformanceProfile,
            LabelScope = CrimsonScope.State.Settings.LabelScope,
            AdaptiveThrottle = CrimsonScope.State.Settings.AdaptiveThrottle,
            AdaptiveScale = EngineScope.Engine.AdaptiveScale,
            WorkloadEwmaMs = EngineScope.Engine.WorkloadEwmaMs,
            ClassificationErrorCount = EngineScope.Engine.ClassificationErrorCount,
            ExpansionErrorCount = EngineScope.Engine.ExpansionErrorCount,
            LastClassificationError = EngineScope.Engine.LastClassificationError,
            LastExpansionError = EngineScope.Engine.LastExpansionError,
            StreamBurstGuard = CrimsonScope.State.Settings.StreamBurstGuard,
            Queue = math.max(0, EngineScope.Engine.Tail - EngineScope.Engine.Head + 1),
            PriorityQueue = math.max(0, EngineScope.Engine.PriorityTail - EngineScope.Engine.PriorityHead + 1),
            PriorityBurstCount = EngineScope.Engine.PriorityBurstCount,
            ExpansionQueue = math.max(0, EngineScope.Engine.ExpansionTail - EngineScope.Engine.ExpansionHead + 1),
            QueueCapacity = EngineScope.MAX_QUEUE,
            ExpansionQueueCapacity = EngineScope.MAX_EXPANSION_JOBS,
            QueueOverflowed = EngineScope.Engine.QueueOverflowed,
            OverflowRecoveryCount = EngineScope.Engine.OverflowRecoveryCount,
            QueueHighWatermark = EngineScope.Engine.QueueHighWatermark,
            PriorityQueueHighWatermark = EngineScope.Engine.PriorityQueueHighWatermark,
            ExpansionQueueHighWatermark = EngineScope.Engine.ExpansionQueueHighWatermark,
            QueueOverflowCount = EngineScope.Engine.QueueOverflowCount,
            CandidateFilteredCount = EngineScope.Engine.CandidateFilteredCount,
            CandidateAcceptedCount = EngineScope.Engine.CandidateAcceptedCount,
            NameCacheHits = EngineScope.Engine.NameCacheHits,
            NameCacheMisses = EngineScope.Engine.NameCacheMisses,
            NameCacheInvalidations = EngineScope.Engine.NameCacheInvalidations,
            HighlightCreateCount = EngineScope.Engine.HighlightCreateCount,
            HighlightDestroyCount = EngineScope.Engine.HighlightDestroyCount,
            HighlightReuseCount = EngineScope.Engine.HighlightReuseCount,
            HighlightRecycleCount = EngineScope.Engine.HighlightRecycleCount,
            HighlightPoolCount = #EngineScope.Engine.HighlightPool,
            HighlightRepairCount = EngineScope.Engine.HighlightRepairCount,
            LabelCreateCount = EngineScope.Engine.LabelCreateCount,
            LabelDestroyCount = EngineScope.Engine.LabelDestroyCount,
            LabelRepairCount = EngineScope.Engine.LabelRepairCount,
            LastScanBurstMs = EngineScope.Engine.LastScanBurstMs,
            LastRebalanceWorkMs = EngineScope.Engine.LastRebalanceWorkMs,
            LastRebalanceCandidates = EngineScope.Engine.LastRebalanceCandidates,
            CrowdedLabelsSuppressed = EngineScope.Engine.LastCrowdedLabelsSuppressed,
            LabelScopeSuppressed = EngineScope.Engine.LastLabelScopeSuppressed,
            LabelOverlapSuppressed = EngineScope.Engine.LastLabelOverlapSuppressed,
            LabelBudgetSuppressed = EngineScope.Engine.LastLabelBudgetSuppressed,
            LabelViewportSuppressed = EngineScope.Engine.LastLabelViewportSuppressed,
            LastThreatVisualWorkMs = EngineScope.Engine.LastThreatVisualWorkMs,
            UnknownReviewCount = #EngineScope.Engine.UnknownReview,
            UnknownReviewTotal = EngineScope.Engine.UnknownReviewTotal,
            UnknownReviewTrimmed = EngineScope.Engine.UnknownReviewTrimmed,
            ClassificationMethodCounts = EngineScope.Engine.ClassificationMethodCounts,
            ConfidenceBuckets = confidenceBuckets,
            DuplicateMergeCount = EngineScope.Engine.DuplicateMergeCount,
            ClassificationMemoryCount = (function()
                local count = 0
                for _ in pairs(EngineScope.ClassificationMemoryLookup) do count += 1 end
                return count
            end)(),
            MemoryMatchCount = EngineScope.Engine.MemoryMatchCount,
            CategoryCounts = categoryCounts,
            Entities = entities,
        }
    end

    CrimsonScope.Interface.DebugClassify = function(instance)
        if typeof(instance) ~= "Instance" then
            return nil, "Expected an Instance"
        end
        local category, target, alias, _, aliasEvidence, classificationInfo = EngineScope.Classify(instance)
        return category, target, alias, aliasEvidence, classificationInfo
    end

    CrimsonScope.Interface.GetUnknownReview = function(limit)
        local output = {}
        local maximum = math.clamp(math.floor(tonumber(limit) or 20), 1, 80)
        for index = #EngineScope.Engine.UnknownReview, math.max(1, #EngineScope.Engine.UnknownReview - maximum + 1), -1 do
            local record = EngineScope.Engine.UnknownReview[index]
            local instance = record and record.Instance
            if instance and instance.Parent then
                output[#output + 1] = {
                    Name = record.Name,
                    Class = record.Class,
                    Path = record.Path,
                    Reason = record.Reason,
                    FirstSeen = record.FirstSeen,
                    LastSeen = record.LastSeen,
                    Instance = instance,
                }
            end
        end
        return output
    end

    CrimsonScope.Interface.ClearUnknownReview = function()
        for _, record in ipairs(EngineScope.Engine.UnknownReview) do
            if record and record.Instance then
                EngineScope.Engine.UnknownReviewSeen[record.Instance] = nil
            end
        end
        table.clear(EngineScope.Engine.UnknownReview)
        return true
    end

    CrimsonScope.Interface.RememberClassification = function(instance, category, displayName)
        if typeof(instance) ~= "Instance" or not instance.Parent then
            return false, "Select a live Workspace Instance first."
        end
        if type(category) ~= "string"
            or (category ~= "Creatures" and (not EngineScope.ItemCategoryLookup[category] or category == "Unknown")) then
            return false, "Unsupported classification category."
        end
        local candidates = EngineScope.GetNameCandidates(instance)
        local saved = 0
        local preferredName = (typeof(displayName) == "string" and displayName ~= "") and displayName or nil
        for _, candidate in ipairs(candidates) do
            if not EngineScope.IsGenericScannerName(candidate) then
                local key = EngineScope.Normalize(candidate)
                if key ~= "" then
                    EngineScope.ClassificationMemory[key] = {
                        Category = category,
                        DisplayName = preferredName or candidate,
                        ApprovedFrom = instance:GetFullName(),
                        ApprovedAt = os.time(),
                    }
                    saved += 1
                end
            end
        end
        local total = EngineScope.RefreshClassificationMemory()
        while total > EngineScope.MAX_CLASSIFICATION_MEMORY do
            local removedKey = next(EngineScope.ClassificationMemory)
            if not removedKey then break end
            EngineScope.ClassificationMemory[removedKey] = nil
            total = EngineScope.RefreshClassificationMemory()
        end
        if saved == 0 then
            return false, "No usable non-generic names were found on this object or its Model."
        end
        EngineScope.RescanWorkspace()
        return true, string.format("Approved %d exact name(s) as %s for this client session.", saved, category)
    end

    CrimsonScope.Interface.ApproveUnknown = function(instance, category, displayName)
        local ok, message = CrimsonScope.Interface.RememberClassification(instance, category, displayName)
        if not ok then
            return false, message
        end
        local reviewTarget = EngineScope.FindNearestTool(instance) or EngineScope.FindNearestModel(instance) or instance
        local record = EngineScope.Engine.UnknownReviewSeen[reviewTarget]
        if record then
            EngineScope.Engine.UnknownReviewSeen[reviewTarget] = nil
            for index = #EngineScope.Engine.UnknownReview, 1, -1 do
                if EngineScope.Engine.UnknownReview[index] == record then
                    table.remove(EngineScope.Engine.UnknownReview, index)
                    break
                end
            end
        end
        return true, message
    end

    CrimsonScope.Interface.ForgetClassification = function(name)
        if type(name) ~= "string" or EngineScope.Normalize(name) == "" then
            return false
        end
        local key = EngineScope.Normalize(name)
        EngineScope.ClassificationMemory[key] = nil
        EngineScope.RefreshClassificationMemory()
        EngineScope.RescanWorkspace()
        return true
    end

    CrimsonScope.Interface.GetClassificationMemory = function()
        local output = {}
        for name, record in pairs(EngineScope.ClassificationMemoryLookup) do
            output[#output + 1] = {
                Name = name,
                Category = record.Category,
                DisplayName = record.DisplayName,
            }
        end
        table.sort(output, function(a, b) return a.Name < b.Name end)
        return output
    end

    CrimsonScope.Interface.DebugEntity = function(instance)
        if typeof(instance) ~= "Instance" then
            return {Error = "Expected an Instance"}
        end

        local category, target, alias, source, aliasEvidence, classificationInfo = EngineScope.Classify(instance)
        local rig = EngineScope.FindRigModel(instance)
        local rigInfo = rig and EngineScope.GetRigInfo(rig) or nil

        return {
            Instance = instance:GetFullName(),
            Class = instance.ClassName,
            Category = category,
            Alias = alias,
            Target = target and target:GetFullName() or nil,
            Source = source and source:GetFullName() or nil,
            AliasEvidence = aliasEvidence and aliasEvidence:GetFullName() or nil,
            Confidence = classificationInfo and classificationInfo.Confidence or nil,
            ClassificationMethod = classificationInfo and classificationInfo.Method or nil,
            ClassificationEvidence = classificationInfo and classificationInfo.Evidence or nil,
            MatchedName = classificationInfo and classificationInfo.MatchedName or nil,
            Rig = rig and rig:GetFullName() or nil,
            HasHumanoid = rigInfo ~= nil and rigInfo.Humanoid ~= nil,
            HasAnimationController = rigInfo ~= nil and rigInfo.AnimationController ~= nil,
            PlayerCharacter = EngineScope.IsPlayerRelated(instance),
            LocalPlayerCharacter = EngineScope.IsLocalCharacterRelated(instance),
            PlayerOwner = (function()
                local _, owner = EngineScope.GetPlayerCharacterOwner(instance)
                return owner and owner.Name or nil
            end)(),
            Excluded = EngineScope.IsExcluded(instance),
        }
    end

    EngineScope.AimRenderBound =  false
    EngineScope.LastDetectorPulse =  0
    EngineScope.DetectorRayParams =  RaycastParams.new()
    EngineScope.DetectorRayParams.FilterType = Enum.RaycastFilterType.Exclude
    EngineScope.DetectorRayParams.IgnoreWater = true
    EngineScope.AimRayParams =  RaycastParams.new()
    EngineScope.AimRayParams.FilterType = Enum.RaycastFilterType.Exclude
    EngineScope.AimRayParams.IgnoreWater = true

    EngineScope.IsPlayerCharacterTarget = function(target)
        if not target then return true end
        if target == CrimsonScope.Player.Character or (CrimsonScope.Player.Character and target:IsDescendantOf(CrimsonScope.Player.Character)) then
            return true
        end
        for _, node in ipairs(EngineScope.GetAncestors(target)) do
            if EngineScope.Engine.PlayerCharacters[node] then
                return true
            end
        end
        local ownerModel = target:IsA("Model") and target or EngineScope.FindRigModel(target)
        if ownerModel and CrimsonScope.Players:GetPlayerFromCharacter(ownerModel) then
            EngineScope.Engine.PlayerCharacters[ownerModel] = true
            return true
        end
        return false
    end

    EngineScope.GetCreatureHead = function(target, entry)
        if not target or not target.Parent then return nil end
        local preferHead = CrimsonScope.State.Settings.AimAssistHeadOnly ~= false
        if target:IsA("BasePart") and (string.lower(target.Name) == "head"
            or string.lower(target.Name) == "headpart" or string.lower(target.Name) == "skull") then
            return target
        end
        local rig = EngineScope.FindRigModel(target) or (target:IsA("Model") and target or nil)
        if rig then
            local head = nil
            for _, descendant in ipairs(rig:GetDescendants()) do
                if descendant:IsA("BasePart") then
                    local partName = string.lower(descendant.Name)
                    if partName == "head" or partName == "headpart" or partName == "skull" then
                        head = descendant
                        break
                    end
                end
            end
            if head and preferHead then return head end
            for _, partName in ipairs({"HumanoidRootPart", "RootPart", "UpperTorso", "Torso", "Root", "PrimaryPart"}) do
                local part = rig:FindFirstChild(partName, true)
                if part and part:IsA("BasePart") then return part end
            end
            if rig.PrimaryPart and rig.PrimaryPart:IsA("BasePart") then return rig.PrimaryPart end
            if head then return head end
        end
        if entry and entry.Part and entry.Part:IsA("BasePart") then
            return entry.Part
        end
        return nil
    end

    EngineScope.HasAggroEvidence = function(target)
        local userId = CrimsonScope.Player.UserId
        for _, node in ipairs(EngineScope.GetAncestors(target)) do
            for _, attributeName in ipairs({"AggroTargetUserId", "TargetUserId", "TargetPlayerUserId", "AttackingUserId"}) do
                local value = tonumber(node:GetAttribute(attributeName))
                if value and value == userId then return true end
            end
            for _, attributeName in ipairs({"IsAggro", "IsChasing", "IsAttacking", "TargetingPlayer", "HostileToPlayer"}) do
                local value = node:GetAttribute(attributeName)
                if value == true or (typeof(value) == "string" and string.lower(value) == "true") then
                    return true
                end
            end
            for _, attributeName in ipairs({"TargetPlayer", "CurrentTarget", "AggroTarget"}) do
                local value = node:GetAttribute(attributeName)
                if typeof(value) == "Instance" and CrimsonScope.Player.Character
                    and (value == CrimsonScope.Player.Character or value:IsDescendantOf(CrimsonScope.Player.Character)) then
                    return true
                end
                if typeof(value) == "string" and (value == CrimsonScope.Player.Name or value == tostring(userId)) then
                    return true
                end
            end
        end
        return false
    end

    EngineScope.IsLineBlocked = function(origin, destination, target, params)
        local exclusions = {}
        if CrimsonScope.Player.Character then
            exclusions[#exclusions + 1] = CrimsonScope.Player.Character
        end
        if target then
            local rig = EngineScope.FindRigModel(target)
            if rig then
                exclusions[#exclusions + 1] = rig
            end
            if target ~= rig then
                exclusions[#exclusions + 1] = target
            end
        end
        params.FilterDescendantsInstances = exclusions
        local result = CrimsonScope.Workspace:Raycast(origin, destination - origin, params)
        return result ~= nil
    end

    EngineScope.IsNonHostileCreatureTarget = function(target)
        if not target then return true end
        local ancestors = EngineScope.GetAncestors(target)
        for _, node in ipairs(ancestors) do
            for _, hint in ipairs(EngineScope.NonHostileEntityHints) do
                if EngineScope.NameMatches(node.Name, hint) then
                    return true
                end
            end
            for _, tagName in ipairs(EngineScope.CollectionService:GetTags(node)) do
                if EngineScope.NonHostileEntityTags[EngineScope.Normalize(tagName)] then
                    return true
                end
                for _, hint in ipairs(EngineScope.NonHostileEntityHints) do
                    if EngineScope.NameMatches(tagName, hint) then
                        return true
                    end
                end
            end
            for attributeName, value in pairs(node:GetAttributes()) do
                local lowerAttributeName = string.lower(attributeName)
                if (EngineScope.NonHostileEntityAttributes[attributeName] or EngineScope.NonHostileEntityAttributes[lowerAttributeName])
                    and (value == true or (typeof(value) == "string" and string.lower(value) == "true")) then
                    return true
                end
                if attributeName == "NPCType" or attributeName == "EntityType"
                    or attributeName == "Faction" or attributeName == "Disposition"
                    or attributeName == "Role" or attributeName == "ShopType" then
                    for _, hint in ipairs(EngineScope.NonHostileEntityHints) do
                        if EngineScope.NameMatches(value, hint) then
                            return true
                        end
                    end
                end
            end
        end
        local rig = EngineScope.FindRigModel(target) or (target:IsA("Model") and target or nil)
        local rigInfo = rig and EngineScope.GetRigInfo(rig) or nil
        local displayName = rigInfo and rigInfo.Humanoid and rigInfo.Humanoid.DisplayName or nil
        if type(displayName) == "string" and displayName ~= "" then
            for _, hint in ipairs(EngineScope.NonHostileEntityHints) do
                if EngineScope.NameMatches(displayName, hint) then
                    return true
                end
            end
        end
        return false
    end

    EngineScope.IsRecognizedMonsterTargetUncached = function(target, entry)
        if not target or not target.Parent or EngineScope.IsPlayerCharacterTarget(target)
            or EngineScope.IsLocalCharacterRelated(target) or EngineScope.IsExcluded(target)
            or EngineScope.IsNonHostileCreatureTarget(target) then
            return false
        end
        local candidates = EngineScope.GetNameCandidates(target)
        local rig = EngineScope.FindRigModel(target)
        local rigInfo = rig and EngineScope.GetRigInfo(rig) or nil
        local identityNames = {target.Name}
        if rig and rig.Name ~= target.Name then
            identityNames[#identityNames + 1] = rig.Name
        end
        if rigInfo and rigInfo.Humanoid and rigInfo.Humanoid.DisplayName ~= "" then
            identityNames[#identityNames + 1] = rigInfo.Humanoid.DisplayName
        end
        for _, hint in ipairs(EngineScope.NonHostileEntityHints) do
            for _, identityName in ipairs(identityNames) do
                if EngineScope.NameMatches(identityName, hint) then
                    return false
                end
            end
        end
        local identityNodes = {target}
        if rig and rig ~= target then
            identityNodes[#identityNodes + 1] = rig
        end
        if rigInfo and rigInfo.Humanoid then
            identityNodes[#identityNodes + 1] = rigInfo.Humanoid
        end
        for _, node in ipairs(identityNodes) do
            for attributeName, value in pairs(node:GetAttributes()) do
                if EngineScope.NonHostileEntityAttributes[attributeName]
                    and (value == true or (typeof(value) == "string" and string.lower(value) == "true")) then
                    return false
                end
                if attributeName == "NPCType" or attributeName == "EntityType"
                    or attributeName == "Faction" or attributeName == "Disposition" then
                    for _, hint in ipairs(EngineScope.NonHostileEntityHints) do
                        if EngineScope.NameMatches(value, hint) then
                            return false
                        end
                    end
                end
            end
        end
        local alias = entry and entry.EntityAlias
        if type(alias) == "string" and alias ~= "Unidentified Creature"
            and alias ~= "Unknown" and (EngineScope.KnownEntityNames[alias] == true or EngineScope.IsUsefulCreatureName(alias)) then
            return true
        end
        if EngineScope.HasCreatureMarker(target) then return true end
        for _, node in ipairs(EngineScope.GetAncestors(target)) do
            for _, tagName in ipairs(EngineScope.CollectionService:GetTags(node)) do
                if EngineScope.TagMap[tagName] == "Creatures" or tagName == "DevESP_Target" then
                    return true
                end
            end
        end
        if EngineScope.HasNPCHintCandidates(candidates) then
            if rig and not EngineScope.IsDummyModel(rig) and rigInfo
                and (rigInfo.Humanoid or rigInfo.AnimationController) then
                return true
            end
        end
        return false
    end

    EngineScope.IsRecognizedMonsterTarget = function(target, entry)
        if not target or not entry or EngineScope.IsNonHostileCreatureTarget(target) then
            return false
        end
        local now = os.clock()
        if entry.MonsterEligibilityUntil and now < entry.MonsterEligibilityUntil then
            return entry.MonsterEligible == true
        end
        local eligible = EngineScope.IsRecognizedMonsterTargetUncached(target, entry)
        entry.MonsterEligible = eligible
        entry.MonsterEligibilityUntil = now + 0.40
        return eligible
    end

    EngineScope.GetCachedCreatureHead = function(target, entry)
        if not target or not entry then
            return nil
        end
        local now = os.clock()
        local cached = entry.CachedCreatureHead
        local cachedOwner = entry.CachedCreatureHeadOwner
        if cached and cached.Parent and cached:IsDescendantOf(CrimsonScope.Workspace)
            and cachedOwner and cachedOwner.Parent and (cached == cachedOwner or cached:IsDescendantOf(cachedOwner)) then
            return cached
        end
        if entry.CachedCreatureHeadUntil and now < entry.CachedCreatureHeadUntil then
            return nil
        end
        entry.CachedCreatureHeadUntil = now + 0.65
        local owner = EngineScope.FindRigModel(target) or (target:IsA("Model") and target or target)
        local head = EngineScope.GetCreatureHead(target, entry)
        if head and head.Parent and head:IsDescendantOf(CrimsonScope.Workspace)
            and (head == owner or head:IsDescendantOf(owner)) then
            entry.CachedCreatureHead = head
            entry.CachedCreatureHeadOwner = owner
            return head
        end
        entry.CachedCreatureHead = nil
        entry.CachedCreatureHeadOwner = owner
        return nil
    end

    EngineScope.Engine.UpdateThreatVisuals = function(now)
        local threatWorkStarted = os.clock()
        now = now or os.clock()
        local radarOn = CrimsonScope.State.Master and CrimsonScope.State.Settings.ThreatRadarEnabled == true
        local arrowsOn = CrimsonScope.State.Master and CrimsonScope.State.Settings.OffscreenCreatureIndicators == true
        local itemIndicatorsOn = CrimsonScope.State.Master and CrimsonScope.State.Settings.OffscreenItemIndicators == true
        local radar = CrimsonScope.Interface.ThreatRadarHUD
        local arrowRoot = CrimsonScope.Interface.OffscreenOverlay
        local itemArrowRoot = CrimsonScope.Interface.OffscreenItemOverlay
        if radar then radar.Visible = radarOn end
        if arrowRoot then arrowRoot.Visible = arrowsOn end
        if itemArrowRoot then itemArrowRoot.Visible = itemIndicatorsOn end
        if not radarOn and not arrowsOn and not itemIndicatorsOn then
            for _,dot in ipairs(CrimsonScope.Interface.RadarDots or {}) do dot.Visible = false end
            for _,arrow in ipairs(CrimsonScope.Interface.OffscreenArrows or {}) do arrow.Visible = false end
            for _,indicator in ipairs(CrimsonScope.Interface.OffscreenItemArrows or {}) do
                indicator.Marker.Visible = false
                indicator.Label.Visible = false
            end
            EngineScope.Engine.LastThreatVisualWorkMs = (os.clock() - threatWorkStarted) * 1000
            return
        end
        local root = EngineScope.GetLocalRootPart()
        local camera = CrimsonScope.Workspace.CurrentCamera
        if not root or not camera then
            for _,dot in ipairs(CrimsonScope.Interface.RadarDots or {}) do dot.Visible = false end
            for _,arrow in ipairs(CrimsonScope.Interface.OffscreenArrows or {}) do arrow.Visible = false end
            for _,indicator in ipairs(CrimsonScope.Interface.OffscreenItemArrows or {}) do
                indicator.Marker.Visible = false
                indicator.Label.Visible = false
            end
            EngineScope.Engine.LastThreatVisualWorkMs = (os.clock() - threatWorkStarted) * 1000
            return
        end

        local tuning = EngineScope.GetRuntimeProfileTuning()
        if now - (EngineScope.Engine.LastThreatVisualUpdate or 0) < tuning.ThreatVisualInterval then return end
        EngineScope.Engine.LastThreatVisualUpdate = now
        local total = (radarOn or arrowsOn) and #EngineScope.Engine.CreatureEntryList or 0
        local start = math.clamp(EngineScope.Engine.ThreatVisualCursor or 1,1,math.max(1,total))
        local scanCount = math.min(total,tuning.ThreatCandidateLimit)
        EngineScope.Engine.ThreatCandidatesChecked = scanCount
        local candidates = {}
        local maxWorldRange = math.clamp(tonumber(CrimsonScope.State.Settings.MaxDistance) or 2000,50,5000)
        local radarRange = math.clamp(tonumber(CrimsonScope.State.Settings.ThreatRadarRange) or 450,100,1500)
        local maxCandidateRange = math.max(maxWorldRange,radarRange)
        local function insertCandidate(candidate)
            local limit = math.max(#(CrimsonScope.Interface.RadarDots or {}),#(CrimsonScope.Interface.OffscreenArrows or {}))
            if #candidates < limit then
                candidates[#candidates+1] = candidate
                return
            end
            local farIndex,farDistance = 1,-1
            for candidateIndex,current in ipairs(candidates) do
                if current.Distance > farDistance then
                    farDistance = current.Distance
                    farIndex = candidateIndex
                end
            end
            if candidate.Distance < farDistance then candidates[farIndex] = candidate end
        end
        for offset=0,scanCount-1 do
            local index = ((start+offset-1)%math.max(1,total))+1
            local target = EngineScope.Engine.CreatureEntryList[index]
            local entry = target and EngineScope.Engine.Entries[target]
            local part = entry and entry.Part
            if entry and entry.Category=="Creatures" and target and target.Parent
                and target:IsDescendantOf(CrimsonScope.Workspace) and part and part.Parent
                and not EngineScope.IsPlayerCharacterTarget(target) and not EngineScope.IsExcluded(target)
                and EngineScope.IsRecognizedMonsterTarget(target,entry) then
                local head = EngineScope.GetCachedCreatureHead(target,entry) or part
                if head and head.Parent then
                    local distance = (head.Position-root.Position).Magnitude
                    if distance <= maxCandidateRange then
                        insertCandidate({Target=target,Entry=entry,Part=head,Distance=distance,Position=head.Position})
                    end
                end
            end
        end
        if total > 0 then
            EngineScope.Engine.ThreatVisualCursor = ((start+scanCount-1)%total)+1
        end
        table.sort(candidates,function(a,b) return a.Distance < b.Distance end)

        if radar then
            if radarOn then
                local disk = CrimsonScope.Interface.RadarDisk
                local diskSize = disk and disk.AbsoluteSize or Vector2.new(132,132)
                local radius = math.max(8,math.min(diskSize.X,diskSize.Y)*0.42)
                for dotIndex,dot in ipairs(CrimsonScope.Interface.RadarDots or {}) do
                    local candidate = candidates[dotIndex]
                    if radarOn and candidate and candidate.Distance <= radarRange then
                        local localOffset = root.CFrame:VectorToObjectSpace(candidate.Position-root.Position)
                        local px = math.clamp(localOffset.X/radarRange,-1,1)*radius
                        local py = math.clamp(-localOffset.Z/radarRange,-1,1)*radius
                        dot.Position = UDim2.fromOffset(diskSize.X*0.5+px,diskSize.Y*0.5+py)
                        dot.BackgroundColor3 = EngineScope.GetCategoryColor("Creatures")
                        dot.Visible = true
                    else
                        dot.Visible = false
                    end
                end
            else
                radar.Visible = false
                for _,dot in ipairs(CrimsonScope.Interface.RadarDots or {}) do dot.Visible = false end
            end
        end

        local arrows = CrimsonScope.Interface.OffscreenArrows or {}
        if arrowsOn then
            local view = camera.ViewportSize
            local center = Vector2.new(view.X*0.5,view.Y*0.5)
            local safeX = math.max(28,center.X-28)
            local safeY = math.max(28,center.Y-28)
            local used = 0
            for _,candidate in ipairs(candidates) do
                if used >= #arrows then break end
                local point,onScreen = camera:WorldToViewportPoint(candidate.Position)
                if not onScreen or point.Z <= 0 then
                    local direction = Vector2.new(point.X-center.X,point.Y-center.Y)
                    if point.Z <= 0 then direction = -direction end
                    if direction.Magnitude < 1 then direction = Vector2.new(0,-1) end
                    local unit = direction.Unit
                    local factor = math.min(safeX/math.max(0.001,math.abs(unit.X)),safeY/math.max(0.001,math.abs(unit.Y)))
                    local destination = center + unit*factor
                    used += 1
                    local arrow = arrows[used]
                    arrow.Position = UDim2.fromOffset(destination.X,destination.Y)
                    arrow.Rotation = math.deg(math.atan2(unit.Y,unit.X))+90
                    arrow.TextColor3 = EngineScope.GetCategoryColor("Creatures")
                    arrow.Visible = true
                end
            end
            for index=used+1,#arrows do arrows[index].Visible=false end
        else
            for _,arrow in ipairs(arrows) do arrow.Visible=false end
        end

        -- Separate round-robin item index: item direction markers remain independent
        -- from creature threat indicators and from the world-label viewport filter.
        local itemIndicators = CrimsonScope.Interface.OffscreenItemArrows or {}
        if itemIndicatorsOn then
            local itemTotal = #EngineScope.Engine.ItemEntryList
            local itemStart = math.clamp(EngineScope.Engine.ItemIndicatorCursor or 1, 1, math.max(1, itemTotal))
            local itemScanBudget = math.max(48, math.min(128, tonumber(tuning.ThreatCandidateLimit) or 72))
            local itemScanCount = math.min(itemTotal, math.max(itemScanBudget, #itemIndicators * 8))
            local itemCandidates = {}
            local itemMaxRange = math.clamp(tonumber(CrimsonScope.State.Settings.MaxDistance) or 2000, 50, 5000)
            local function insertItemCandidate(candidate)
                local limit = #itemIndicators
                if #itemCandidates < limit then
                    itemCandidates[#itemCandidates + 1] = candidate
                    return
                end
                local farIndex, farDistance = 1, -1
                for candidateIndex, current in ipairs(itemCandidates) do
                    if current.Distance > farDistance then
                        farDistance = current.Distance
                        farIndex = candidateIndex
                    end
                end
                if candidate.Distance < farDistance then
                    itemCandidates[farIndex] = candidate
                end
            end
            for offset = 0, itemScanCount - 1 do
                local index = ((itemStart + offset - 1) % math.max(1, itemTotal)) + 1
                local target = EngineScope.Engine.ItemEntryList[index]
                local entry = target and EngineScope.Engine.Entries[target]
                local part = entry and entry.Part
                if entry and EngineScope.ItemCategoryLookup[entry.Category] and target and target.Parent
                    and target:IsDescendantOf(CrimsonScope.Workspace) and part and part.Parent
                    and part:IsDescendantOf(CrimsonScope.Workspace) then
                    local distance = (part.Position - camera.CFrame.Position).Magnitude
                    if distance <= itemMaxRange then
                        insertItemCandidate({Target = target, Entry = entry, Part = part, Distance = distance})
                    end
                end
            end
            if itemTotal > 0 then
                EngineScope.Engine.ItemIndicatorCursor = ((itemStart + itemScanCount - 1) % itemTotal) + 1
            end
            table.sort(itemCandidates, function(a,b) return a.Distance < b.Distance end)

            local view = camera.ViewportSize
            local center = Vector2.new(view.X * 0.5, view.Y * 0.5)
            local margin = 34
            local edgeX = math.max(28, center.X - margin)
            local edgeY = math.max(28, center.Y - margin)
            local used = 0
            for _, candidate in ipairs(itemCandidates) do
                if used >= #itemIndicators then break end
                local screenPoint, onScreen = camera:WorldToViewportPoint(candidate.Part.Position)
                if not onScreen or screenPoint.Z <= 0 then
                    local direction = Vector2.new(screenPoint.X - center.X, screenPoint.Y - center.Y)
                    if screenPoint.Z <= 0 then direction = -direction end
                    if direction.Magnitude < 1 then direction = Vector2.new(0, -1) end
                    local unit = direction.Unit
                    local factor = math.min(
                        edgeX / math.max(0.001, math.abs(unit.X)),
                        edgeY / math.max(0.001, math.abs(unit.Y))
                    )
                    local destination = center + unit * factor
                    used += 1
                    local indicator = itemIndicators[used]
                    local color = EngineScope.GetCategoryColor(candidate.Entry.Category)
                    indicator.Marker.Position = UDim2.fromOffset(destination.X, destination.Y)
                    indicator.Marker.Rotation = math.deg(math.atan2(unit.Y, unit.X)) + 90
                    indicator.Marker.TextColor3 = color
                    local labelX = destination.X < center.X and 18 or -146
                    indicator.Label.Position = UDim2.fromOffset(
                        math.clamp(destination.X + labelX, 4, math.max(4, view.X - 136)),
                        math.clamp(destination.Y, 14, math.max(14, view.Y - 14))
                    )
                    indicator.Label.TextColor3 = color
                    indicator.Label.Text = string.format("%s  •  %.0f", string.sub(tostring(candidate.Entry.DisplayName or candidate.Entry.Category), 1, 16), candidate.Distance)
                    indicator.Marker.Visible = true
                    indicator.Label.Visible = true
                end
            end
            for index = used + 1, #itemIndicators do
                itemIndicators[index].Marker.Visible = false
                itemIndicators[index].Label.Visible = false
            end
        else
            for _, indicator in ipairs(itemIndicators) do
                indicator.Marker.Visible = false
                indicator.Label.Visible = false
            end
        end
        EngineScope.Engine.LastThreatVisualWorkMs = (os.clock() - threatWorkStarted) * 1000
    end

    EngineScope.PulseEntityDetector = function(manual)
        if EngineScope.Engine.Stopped or not CrimsonScope.State.Master then
            return nil
        end
        if not CrimsonScope.State.Settings.EntityDetectorEnabled and not manual then
            return nil
        end
        local root = EngineScope.GetLocalRootPart()
        if not root then
            if CrimsonScope.Interface.SetEntityDetectorStatus then
                CrimsonScope.Interface.SetEntityDetectorStatus("Waiting for your character root to load.")
            end
            return nil
        end

        if manual then
            EngineScope.LastDetectorPulse = os.clock()
        end
        local range = math.clamp(tonumber(CrimsonScope.State.Settings.EntityDetectorRange) or 1600, 200, 5000)
        local requireAggro = CrimsonScope.State.Settings.EntityDetectorRequireAggro == true
        local onlyOccluded = CrimsonScope.State.Settings.EntityDetectorOccludedOnly == true
        local nearest = nil
        local nearestDistance = math.huge
        local processed = 0
        local detectorStarted = os.clock()
        local total = #EngineScope.Engine.CreatureEntryList
        local startCursor = EngineScope.Engine.EntityDetectorCursor or 1
        local tuning = EngineScope.GetRuntimeProfileTuning()
        local candidateLimit = manual and math.min(total, 1200) or tuning.DetectorCandidateLimit
        local limit = math.min(total, candidateLimit)
        for offset = 0, limit - 1 do
            local index = ((startCursor + offset - 1) % math.max(total, 1)) + 1
            local target = EngineScope.Engine.CreatureEntryList[index]
            local entry = target and EngineScope.Engine.Entries[target]
            if entry and entry.Category == "Creatures" and target and EngineScope.IsRecognizedMonsterTarget(target, entry)
                and target.Parent and target:IsDescendantOf(CrimsonScope.Workspace)
                and not EngineScope.IsPlayerCharacterTarget(target) and not EngineScope.IsExcluded(target)
                and not EngineScope.IsLocalCharacterRelated(target) then
                local part = entry.Part
                if not part or not part.Parent
                    or (target ~= part and not part:IsDescendantOf(target)) then
                    part = EngineScope.ResolvePart(target)
                    entry.Part = part
                end
                if part and part.Parent then
                    local distance = (part.Position - root.Position).Magnitude
                    if distance <= range and distance < nearestDistance
                        and (not requireAggro or EngineScope.HasAggroEvidence(target)) then
                        local blocked = false
                        if onlyOccluded then
                            blocked = EngineScope.IsLineBlocked(root.Position, part.Position, target, EngineScope.DetectorRayParams)
                        end
                        if (onlyOccluded and blocked) or not onlyOccluded then
                            nearest = {Target = target, Name = (entry.EntityAlias == "Unidentified Creature" and entry.DisplayName) or entry.EntityAlias or entry.DisplayName or "Unidentified Creature", Distance = distance, Blocked = blocked}
                            nearestDistance = distance
                        end
                    end
                end
            end
            processed += 1
        end
        if nearest and not onlyOccluded then
            local nearestEntry = EngineScope.Engine.Entries[nearest.Target]
            local nearestPart = nearestEntry and (nearestEntry.Part or EngineScope.ResolvePart(nearest.Target))
            if nearestPart and nearestPart.Parent then
                nearest.Blocked = EngineScope.IsLineBlocked(root.Position, nearestPart.Position, nearest.Target, EngineScope.DetectorRayParams)
            end
        end
        if total > 0 then
            EngineScope.Engine.EntityDetectorCursor = ((startCursor + processed - 1) % total) + 1
        end
        EngineScope.Engine.EntityDetectorCandidatesChecked = processed
        EngineScope.Engine.LastEntityDetectorWorkMs = (os.clock() - detectorStarted) * 1000
        EngineScope.Engine.EntityDetectorPulseCount += 1
        EngineScope.Engine.EntityDetectorLastPulse = os.clock()
        EngineScope.Engine.EntityDetectorLastTarget = nearest and nearest.Target or nil

        if nearest then
            local now = os.clock()
            local previous = EngineScope.Engine.EntityDetectorLastAlerts[nearest.Target] or -math.huge
            if now - previous >= 3.0 then
                EngineScope.Engine.EntityDetectorLastAlerts[nearest.Target] = now
                EngineScope.Engine.EntityDetectorAlertCount += 1
            end
            CrimsonScope.Interface.EntityDetectorMain.Text = tostring(nearest.Name)
            CrimsonScope.Interface.EntityDetectorMeta.Text = string.format("%.0f STUDS  •  %s", nearest.Distance, nearest.Blocked and "OBSCURED" or "IN VIEW")
            CrimsonScope.Interface.EntityDetectorAccent.BackgroundColor3 = Color3.fromRGB(76, 205, 190)
            CrimsonScope.Interface.EntityDetectorHUD.Visible = true
            CrimsonScope.Interface.EntityDetectorHUD.GroupTransparency = 0
            if CrimsonScope.Interface.SetEntityDetectorStatus then
                CrimsonScope.Interface.SetEntityDetectorStatus(string.format("Nearest creature: %s at %.0f studs.", nearest.Name, nearest.Distance))
            end
        else
            CrimsonScope.Interface.EntityDetectorHUD.Visible = false
            CrimsonScope.Interface.EntityDetectorHUD.GroupTransparency = 1
            if CrimsonScope.Interface.SetEntityDetectorStatus then
                CrimsonScope.Interface.SetEntityDetectorStatus(manual and "No matching tracked creatures inside the configured range." or "Monitoring nearby creatures.")
            end
        end
        return nearest and {Name = nearest.Name, Distance = nearest.Distance, Target = nearest.Target} or nil
    end

    CrimsonScope.Interface.PulseEntityDetector = EngineScope.PulseEntityDetector

    EngineScope.GetAimCandidate = function(camera)
        local searchStarted = os.clock()
        EngineScope.Engine.AimCandidateChecks = 0
        EngineScope.Engine.AimRaycastChecks = 0
        local center = camera.ViewportSize * 0.5
        local fov = math.clamp(tonumber(CrimsonScope.State.Settings.AimAssistFOV) or 150, 30, 500)
        local maxDistance = math.clamp(tonumber(CrimsonScope.State.Settings.AimAssistRange) or 1200, 100, 5000)
        local total = #EngineScope.Engine.CreatureEntryList
        if total <= 0 then
            EngineScope.Engine.AimAssistCursor = 1
            EngineScope.Engine.LastAimSearchMs = (os.clock() - searchStarted) * 1000
            return nil, nil, math.huge
        end

        local tuning = EngineScope.GetRuntimeProfileTuning()
        local batchSize = math.min(
            tuning.AimCandidateLimit,
            math.clamp(math.floor((tonumber(CrimsonScope.State.Settings.UpdateBatchSize) or 32) * 8), 64, 320)
        )
        local startCursor = math.clamp(EngineScope.Engine.AimAssistCursor or 1, 1, total)
        local scanCount = math.min(total, batchSize)
        local candidates = {}
        local seenTargets = {}

        local function collect(target, entry)
            if not entry or entry.Category ~= "Creatures" or not target
                or seenTargets[target] or not target.Parent or not target:IsDescendantOf(CrimsonScope.Workspace)
                or EngineScope.IsPlayerCharacterTarget(target) or EngineScope.IsExcluded(target)
                or EngineScope.IsLocalCharacterRelated(target) or not EngineScope.IsRecognizedMonsterTarget(target, entry) then
                return
            end
            seenTargets[target] = true
            EngineScope.Engine.AimCandidateChecks += 1
            local head = EngineScope.GetCachedCreatureHead(target, entry)
            if not head or not head.Parent then return end
            local worldDistance = (head.Position - camera.CFrame.Position).Magnitude
            if worldDistance > maxDistance then return end
            local screenPoint, onScreen = camera:WorldToViewportPoint(head.Position)
            if not onScreen or screenPoint.Z <= 0 then return end
            local screenDistance = (Vector2.new(screenPoint.X, screenPoint.Y) - center).Magnitude
            if screenDistance > fov then return end
            candidates[#candidates + 1] = {
                Target = target,
                Entry = entry,
                Head = head,
                ScreenDistance = screenDistance,
                WorldDistance = worldDistance,
            }
        end

        -- Keep the incumbent in the candidate set even when the round-robin slice moved on.
        local cached = EngineScope.Engine.AimAssistCachedEntry
        if cached and cached.Target then
            collect(cached.Target, cached)
        end

        for offset = 0, scanCount - 1 do
            local index = ((startCursor + offset - 1) % total) + 1
            local target = EngineScope.Engine.CreatureEntryList[index]
            if target then
                collect(target, EngineScope.Engine.Entries[target])
            end
        end
        EngineScope.Engine.AimAssistCursor = ((startCursor + scanCount - 1) % total) + 1

        table.sort(candidates, function(a, b)
            if a.ScreenDistance == b.ScreenDistance then
                return a.WorldDistance < b.WorldDistance
            end
            return a.ScreenDistance < b.ScreenDistance
        end)

        local best = nil
        local rayLimit = math.clamp(tonumber(tuning.AimRaycastLimit) or 12, 4, 32)
        for _, candidate in ipairs(candidates) do
            if CrimsonScope.State.Settings.AimAssistRequireLOS then
                if EngineScope.Engine.AimRaycastChecks >= rayLimit then
                    break
                end
                EngineScope.Engine.AimRaycastChecks += 1
                if EngineScope.IsLineBlocked(camera.CFrame.Position, candidate.Head.Position, candidate.Target, EngineScope.AimRayParams) then
                    continue
                end
            end
            best = candidate
            break
        end

        -- Mild lock hysteresis prevents target flicker when two monsters are almost
        -- exactly aligned, without keeping an obstructed or out-of-range target.
        if best and EngineScope.Engine.AimAssistLastTarget and best.Target ~= EngineScope.Engine.AimAssistLastTarget then
            for _, candidate in ipairs(candidates) do
                if candidate.Target == EngineScope.Engine.AimAssistLastTarget
                    and candidate.ScreenDistance <= best.ScreenDistance * 1.14 then
                    if not CrimsonScope.State.Settings.AimAssistRequireLOS then
                        best = candidate
                    else
                        EngineScope.Engine.AimRaycastChecks += 1
                        if EngineScope.Engine.AimRaycastChecks <= rayLimit
                            and not EngineScope.IsLineBlocked(camera.CFrame.Position, candidate.Head.Position, candidate.Target, EngineScope.AimRayParams) then
                            best = candidate
                        end
                    end
                    break
                end
            end
        end

        EngineScope.Engine.LastAimSearchMs = (os.clock() - searchStarted) * 1000
        if best then
            return best.Entry, best.Head, best.ScreenDistance
        end
        return nil, nil, math.huge
    end

    EngineScope.StartAimAssistRender = function()
        if EngineScope.AimRenderBound then return true end
        pcall(function() CrimsonScope.Interface.RunService:UnbindFromRenderStep("UnfoundCrimsonAimAssist") end)
        local bindOK, bindError = pcall(function()
            CrimsonScope.Interface.RunService:BindToRenderStep("UnfoundCrimsonAimAssist", CrimsonScope.ThirdPersonController.RenderPriority + 1, function(deltaTime)
            if EngineScope.Engine.Stopped then return end
            local enabled = CrimsonScope.State.Master and CrimsonScope.State.Settings.AimAssistEnabled == true
            local showFOV = CrimsonScope.State.Master and CrimsonScope.State.Settings.AimAssistShowFOV == true
            CrimsonScope.Interface.AimOverlay.Visible = enabled or showFOV
            CrimsonScope.Interface.AimFOVRing.Visible = showFOV

            local camera = CrimsonScope.Workspace.CurrentCamera
            if showFOV and camera then
                local diameter = math.clamp(tonumber(CrimsonScope.State.Settings.AimAssistFOV) or 150, 30, 500) * 2
                CrimsonScope.Interface.AimFOVRing.Size = UDim2.fromOffset(diameter, diameter)
                local viewport = camera.ViewportSize
                CrimsonScope.Interface.AimFOVRing.Position = UDim2.fromOffset(viewport.X * 0.5, viewport.Y * 0.5)
            end

            if enabled then
                if camera then
                    local entry = EngineScope.Engine.AimAssistCachedEntry
                    local head = EngineScope.Engine.AimAssistCachedHead
                    if entry and head and entry.Target and entry.Target.Parent and head.Parent
                        and head:IsDescendantOf(CrimsonScope.Workspace)
                        and not EngineScope.IsPlayerCharacterTarget(entry.Target)
                        and not EngineScope.IsExcluded(entry.Target)
                        and EngineScope.IsRecognizedMonsterTarget(entry.Target, entry) then
                        local distance = (head.Position - camera.CFrame.Position).Magnitude
                        local projected, onScreen = camera:WorldToViewportPoint(head.Position)
                        local center = camera.ViewportSize * 0.5
                        local screenDistance = (Vector2.new(projected.X, projected.Y) - center).Magnitude
                        local validLock = distance <= math.clamp(tonumber(CrimsonScope.State.Settings.AimAssistRange) or 1200, 100, 5000)
                            and onScreen and projected.Z > 0
                            and screenDistance <= math.clamp(tonumber(CrimsonScope.State.Settings.AimAssistFOV) or 150, 30, 500)
                        if validLock then
                            local targetOffset = head.Position - camera.CFrame.Position
                            local smoothing = math.clamp(tonumber(CrimsonScope.State.Settings.AimAssistSmoothing) or 18, 5, 40) / 100
                            local alpha = 1 - math.pow(1 - smoothing, math.clamp(deltaTime * 60, 0.25, 3))
                            if targetOffset.Magnitude > 0.0001 then
                                local desiredDirection = targetOffset.Unit
                                if CrimsonScope.ThirdPersonController.Enabled then
                                    local currentDirection = CrimsonScope.ThirdPersonController.AimLookVector or camera.CFrame.LookVector
                                    local blendedDirection = currentDirection:Lerp(desiredDirection, alpha)
                                    if blendedDirection.Magnitude > 0.0001 then
                                        CrimsonScope.ThirdPersonController.AimLookVector = blendedDirection.Unit
                                        camera.CFrame = CFrame.lookAt(
                                            camera.CFrame.Position,
                                            camera.CFrame.Position + CrimsonScope.ThirdPersonController.AimLookVector
                                        )
                                    end
                                else
                                    camera.CFrame = camera.CFrame:Lerp(
                                        CFrame.lookAt(camera.CFrame.Position, head.Position),
                                        alpha
                                    )
                                end
                            end
                            EngineScope.Engine.AimAssistLastTarget = entry.Target
                            if CrimsonScope.Interface.SetAimAssistStatus then
                                local partLabel = CrimsonScope.State.Settings.AimAssistHeadOnly and "HEAD" or string.upper(head.Name or "TARGET PART")
                                local message = string.format("LOCKED  •  %s  •  %s", entry.EntityAlias or entry.DisplayName or "Creature", partLabel)
                                if EngineScope.Engine.LastAimStatusMessage ~= message then
                                    EngineScope.Engine.LastAimStatusMessage = message
                                    CrimsonScope.Interface.SetAimAssistStatus(message)
                                end
                            end
                        else
                            EngineScope.Engine.AimAssistCachedEntry = nil
                            EngineScope.Engine.AimAssistCachedHead = nil
                            EngineScope.Engine.AimAssistLastTarget = nil
                            CrimsonScope.ThirdPersonController.AimLookVector = nil
                            if CrimsonScope.Interface.SetAimAssistStatus then
                                local message = "SEARCHING  •  Target moved outside FOV or range."
                                if EngineScope.Engine.LastAimStatusMessage ~= message then
                                    EngineScope.Engine.LastAimStatusMessage = message
                                    CrimsonScope.Interface.SetAimAssistStatus(message)
                                end
                            end
                        end
                    else
                        EngineScope.Engine.AimAssistLastTarget = nil
                        EngineScope.Engine.AimAssistCachedEntry = nil
                        EngineScope.Engine.AimAssistCachedHead = nil
                        CrimsonScope.ThirdPersonController.AimLookVector = nil
                        if CrimsonScope.Interface.SetAimAssistStatus then
                            local message = CrimsonScope.State.Settings.AimAssistHeadOnly
                                and "SEARCHING  •  No recognized monster Head inside FOV / range / visibility filters."
                                or "SEARCHING  •  No recognized monster target inside FOV / range / visibility filters."
                            if EngineScope.Engine.LastAimStatusMessage ~= message then
                                EngineScope.Engine.LastAimStatusMessage = message
                                CrimsonScope.Interface.SetAimAssistStatus(message)
                            end
                        end
                    end
                end
            else
                EngineScope.Engine.AimAssistLastTarget = nil
                EngineScope.Engine.AimAssistCachedEntry = nil
                EngineScope.Engine.AimAssistCachedHead = nil
                CrimsonScope.ThirdPersonController.AimLookVector = nil
            end

            end)
        end)
        EngineScope.AimRenderBound = bindOK == true
        if not bindOK then
            EngineScope.Engine.LastAimRenderError = tostring(bindError)
            if CrimsonScope.Interface.SetAimAssistStatus then
                CrimsonScope.Interface.SetAimAssistStatus("AIM ASSIST RENDER BIND FAILED  •  " .. tostring(bindError))
            end
            return false, tostring(bindError)
        end
        EngineScope.Engine.LastAimRenderError = nil
        return true
    end

    EngineScope.StopAimAssistRender = function()
        if EngineScope.AimRenderBound then
            pcall(function() CrimsonScope.Interface.RunService:UnbindFromRenderStep("UnfoundCrimsonAimAssist") end)
            EngineScope.AimRenderBound = false
        end
        CrimsonScope.Interface.AimOverlay.Visible = false
        CrimsonScope.Interface.EntityDetectorHUD.Visible = false
        if CrimsonScope.Interface.ThreatRadarHUD then CrimsonScope.Interface.ThreatRadarHUD.Visible = false end
        if CrimsonScope.Interface.OffscreenOverlay then CrimsonScope.Interface.OffscreenOverlay.Visible = false end
        if CrimsonScope.Interface.OffscreenItemOverlay then CrimsonScope.Interface.OffscreenItemOverlay.Visible = false end
        for _,indicator in ipairs(CrimsonScope.Interface.OffscreenItemArrows or {}) do
            indicator.Marker.Visible = false
            indicator.Label.Visible = false
        end
    end

    EngineScope.StartAimAssistRender()

    task.spawn(function()
        while not EngineScope.Engine.Stopped do
            local now = os.clock()
            if not CrimsonScope.State.Master then
                EngineScope.Engine.AimAssistCachedEntry = nil
                EngineScope.Engine.AimAssistCachedHead = nil
                EngineScope.Engine.AimAssistLastTarget = nil
                CrimsonScope.Interface.EntityDetectorHUD.Visible = false
                CrimsonScope.Interface.EntityDetectorHUD.GroupTransparency = 1
            else
                local tuning = EngineScope.GetRuntimeProfileTuning()

                if CrimsonScope.State.Settings.ThreatRadarEnabled or CrimsonScope.State.Settings.OffscreenCreatureIndicators
                    or CrimsonScope.State.Settings.OffscreenItemIndicators then
                    local threatOK, threatError = pcall(EngineScope.Engine.UpdateThreatVisuals, now)
                    if not threatOK then
                        EngineScope.Engine.LastThreatVisualError = tostring(threatError)
                    end
                end

                if CrimsonScope.State.Settings.EntityDetectorEnabled then
                    if now - EngineScope.LastDetectorPulse >= tuning.DetectorInterval then
                        EngineScope.LastDetectorPulse = now
                        local detectorOK, detectorError = pcall(EngineScope.PulseEntityDetector, false)
                        if not detectorOK then
                            EngineScope.Engine.LastEntityDetectorError = tostring(detectorError)
                        end
                    end
                else
                    CrimsonScope.Interface.EntityDetectorHUD.Visible = false
                    CrimsonScope.Interface.EntityDetectorHUD.GroupTransparency = 1
                end

                if CrimsonScope.State.Settings.AimAssistEnabled then
                    if now >= (EngineScope.Engine.AimAssistNextAcquire or 0) then
                        local camera = CrimsonScope.Workspace.CurrentCamera
                        if camera then
                            local aimOK, aimEntry, aimHead = pcall(EngineScope.GetAimCandidate, camera)
                            if aimOK then
                                EngineScope.Engine.AimAssistCachedEntry = aimEntry
                                EngineScope.Engine.AimAssistCachedHead = aimHead
                            else
                                EngineScope.Engine.AimAssistCachedEntry = nil
                                EngineScope.Engine.AimAssistCachedHead = nil
                                EngineScope.Engine.LastAimSearchError = tostring(aimEntry)
                            end
                            EngineScope.Engine.AimAssistNextAcquire = now + tuning.AimAcquireInterval
                        else
                            EngineScope.Engine.AimAssistCachedEntry = nil
                            EngineScope.Engine.AimAssistCachedHead = nil
                            EngineScope.Engine.AimAssistNextAcquire = now + 0.10
                        end
                    end
                else
                    EngineScope.Engine.AimAssistCachedEntry = nil
                    EngineScope.Engine.AimAssistCachedHead = nil
                    EngineScope.Engine.AimAssistLastTarget = nil
                    EngineScope.Engine.AimAssistNextAcquire = 0
                end
            end
            task.wait(0.05)
        end
    end)

    EngineScope.StopEngine = function()
        if EngineScope.Engine.Stopped then
            return
        end

        EngineScope.Engine.Stopped = true
        CrimsonScope.CreatureAlertHUD.Visible = false
        EngineScope.StopAimAssistRender()

        local targets = {}
        for target in pairs(EngineScope.Engine.Entries) do
            table.insert(targets, target)
        end
        for _, target in ipairs(targets) do
            EngineScope.RemoveTarget(target)
        end

        for _, pooledHighlight in ipairs(EngineScope.Engine.HighlightPool) do
            pcall(function()
                pooledHighlight:Destroy()
            end)
        end
        table.clear(EngineScope.Engine.HighlightPool)

        table.clear(EngineScope.Engine.Queue)
        table.clear(EngineScope.Engine.PriorityQueue)
        table.clear(EngineScope.Engine.ExpansionQueue)
        table.clear(EngineScope.Engine.VisualPriorityQueue)
        EngineScope.Engine.VisualPriorityHead = 1
        EngineScope.Engine.VisualPriorityTail = 0
        table.clear(EngineScope.Engine.VisualPriorityQueued)

        for _, connection in ipairs(EngineScope.Engine.Connections) do
            pcall(function()
                connection:Disconnect()
            end)
        end
        table.clear(EngineScope.Engine.Connections)

        for instance, connections in pairs(EngineScope.Engine.WatchConnections) do
            for _, connection in ipairs(connections) do
                pcall(function()
                    connection:Disconnect()
                end)
            end
            EngineScope.Engine.WatchConnections[instance] = nil
        end

        print("[UNFOUND ESP] Scanner engine stopped.")
    end

    EngineScope.originalDestroy =  CrimsonScope.Interface.Destroy
    CrimsonScope.Interface.Destroy = function()
        CrimsonScope.ThirdPersonController.Alive = false
        if CrimsonScope.ThirdPersonController.Enabled then
            CrimsonScope.ThirdPersonController.SetEnabled(false, true)
        end
        EngineScope.StopEngine()
        if EngineScope.originalDestroy then
            EngineScope.originalDestroy()
        end
    end

    EngineScope.Connect(CrimsonScope.GUI.Destroying, EngineScope.StopEngine)

    CrimsonScope.Interface.ClearDetections()
    CrimsonScope.Interface.SetConnectionStatus(true, "SCANNER ACTIVE")

    EngineScope.StartVisualUpdater()
    EngineScope.RescanWorkspace()

    print("[UNFOUND ESP] Crimson GUI scanner connected (v4.2.0).")
    print("[UNFOUND ESP] Players category excludes the local character; other player HP is text-only with no bar.")
    print("[UNFOUND ESP] Creature direction modes: Off / Behind Only / 4-Way / 8-Way, plus behind-you HUD alert.")
    print("[UNFOUND ESP] Creature recognition: aliases, names, attributes, tags, Humanoids, AnimationControllers.")
    print("[UNFOUND ESP] Hazmat, Shields, Backpacks, Terminals, Old PCs, Furniture, Beartraps, Barricades and Pallets are independent categories.")
    print("[UNFOUND ESP] Priority discovery, name-evidence caching and visual repair are active.")
    print("[UNFOUND ESP] Compact / Balanced / Full label scopes reduce text clutter without stopping category tracking or item outlines.")
    print("[UNFOUND ESP] Label budget retains eligible labels when targets move outside the camera view.")
    print("[UNFOUND ESP] Highlight slots are prioritized so newly streamed creatures and critical targets can displace lower-priority props.")
    print("[UNFOUND ESP] Crowded-label grid suppresses overlapping text without removing item outlines by default.")
    print("[UNFOUND ESP] Adaptive workload feedback scales aim, detector, threat visuals and scan bursts from measured client cost.")
    print("[UNFOUND ESP] Per-target visual, classification and expansion errors are isolated so one streamed object cannot strand the scan worker.")
    print("[UNFOUND ESP] Creature-only target index keeps aim, detector, radar and awareness scans clear of item entries.")
    print("[UNFOUND ESP] Monster eligibility and head-part lookups are cached and invalidated on target reclassification.")
    print("[UNFOUND ESP] Aim LOS checks are prioritized by screen alignment and capped per performance profile.")
    print("[UNFOUND ESP] Backpacks share one toggle and retain Small / Medium / Large subtype labels.")
    print("[UNFOUND ESP] Phase 2 classification evidence, confidence, Unknown review and exact-name memory are active.")
    print("[UNFOUND ESP] Cabinets is retired; Beartraps, Barricades, Pallets and Vents have independent name, tag and attribute recognition.")
    print("[UNFOUND ESP] MycoStim is a separate target category; wanted-item alerts cover world, inventory and equipped Tools.")
    print("[UNFOUND ESP] Category group controls preserve each individual category toggle.")
    print("[UNFOUND ESP] Lore Archive roster / verified aliases and legacy wiki entities are recognized separately.")
    print("[UNFOUND ESP] Entity Detector tracks nearby creatures independently from Creature ESP visibility.")
    print("[UNFOUND ESP] Creature aim assist is head-preferred with body/root fallback; player characters and merchant / trader / vendor / friendly NPCs are excluded.")
    print("[UNFOUND ESP] Threat radar, off-screen indicators and budgeted 3D bounding boxes are available from Entities.")
    print("[UNFOUND ESP] Dedicated Gamepasses reference and Performance Lab pages are active.")
    print("[UNFOUND ESP] Preset profile slider writes preserve exact profile values and report persistent save capability.")
    print("[UNFOUND ESP] Furniture/Shield recognition accepts names, subtype tags, and category metadata attributes.")
    print("[UNFOUND ESP] Quest Items recognize light switches, breachers, StoryClues, confidential files, notes and cassette recordings.")
    print("[UNFOUND ESP] Laser Sight and supported gun attachments classify under Upgrades; weapon and melee ESP share the red palette.")
    print("[UNFOUND ESP] Food and Drinks are independent categories with legacy FoodWater preset migration.")
    print("[UNFOUND ESP] Out-of-range visuals are briefly disabled and reused before teardown to prevent near/far recreation churn.")
    print("[UNFOUND ESP] Highlight allocation uses shared item tiers so Furniture, Pallets and other props are not starved by category rank.")
    print("[UNFOUND UI] Entity Tracker can be dragged, saved, resized and customized with style, opacity, roundness and accent controls.")
    print("[UNFOUND UI] Interface supports 5 themes, custom hex accent, 3 density modes, corner roundness and animation speed.")
    print("[UNFOUND CAMERA] Aim assist and its FOV guide do not force third person; Force Third Person is optional and independent.")
    print("[UNFOUND ESP] Worker / Infected and all listed entities are enabled through the Creatures category.")
    print("[UNFOUND ESP] Visual options: outline-only, category labels, health bars/percentage, label size/offset, fill opacity.")
    print("[UNFOUND ESP] Performance profiles: Light / Medium / High / Extreme, plus adaptive throttle and stream burst guard.")
    print("[UNFOUND CAMERA] Optional Scriptable orbit runs after the game's camera callbacks, rebinds on camera/character changes, and restores the original camera when disabled.")
end

print("[UNFOUND CRIMSON] BUILD ID: v4.2.0-GUI-CUSTOMIZATION-20261215")
CrimsonScope.AttachScannerEngine()
CrimsonScope.Interface.SetThirdPerson = function(enabled)
    local result, message = CrimsonScope.ThirdPersonController.SetEnabled(enabled)
    if CrimsonScope.thirdPersonSwitchSetter then
        CrimsonScope.thirdPersonSwitchSetter(enabled == true, false)
    end
    return result, message
end
if CrimsonScope.State.Settings.ThirdPersonEnabled then
    local cameraOK, cameraMessage = CrimsonScope.ThirdPersonController.SetEnabled(true)
    if not cameraOK then
        CrimsonScope.State.Settings.ThirdPersonEnabled = false
        if CrimsonScope.thirdPersonSwitchSetter then
            CrimsonScope.thirdPersonSwitchSetter(false, false)
        end
        warn("[UNFOUND CAMERA] Third-person startup failed: " .. tostring(cameraMessage))
    end
end
if CrimsonScope.SetForcedFOVEnabled then
    CrimsonScope.SetForcedFOVEnabled(CrimsonScope.State.Settings.ForceFOV)
end
CrimsonScope.GUI.Destroying:Connect(function()
    CrimsonScope.ThirdPersonController.Alive = false
    if CrimsonScope.ThirdPersonController.Enabled then
        CrimsonScope.ThirdPersonController.SetEnabled(false, true)
    end
    if CrimsonScope.ApplyForcedFieldOfView then
        CrimsonScope.State.Settings.ForceFOV = false
        if CrimsonScope.SetForcedFOVEnabled then
            CrimsonScope.SetForcedFOVEnabled(false)
        else
            CrimsonScope.ApplyForcedFieldOfView()
        end
    end
end)
if CrimsonScope.State.Settings.PerformanceProfile ~= "Custom" then
    if CrimsonScope.Interface.ApplyPerformanceProfile then
        CrimsonScope.Interface.ApplyPerformanceProfile(CrimsonScope.State.Settings.PerformanceProfile)
    end
end

end)

if not __crimsonRunOK then
    local message = "CRIMSON STARTUP ERROR\n\n" .. tostring(__crimsonRunError) .. "\n\nSend this message to the developer."
    warn("[UNFOUND CRIMSON] " .. message)
    pcall(function()
        local players = game:GetService("Players")
        local player = players.LocalPlayer
        if not player then return end
        local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 8)
        if not playerGui then return end
        local old = playerGui:FindFirstChild("UnfoundCrimsonStartupError")
        if old then old:Destroy() end

        local screen = Instance.new("ScreenGui")
        screen.Name = "UnfoundCrimsonStartupError"
        screen.ResetOnSpawn = false
        screen.IgnoreGuiInset = true
        screen.DisplayOrder = 10000
        screen.Parent = playerGui

        local panel = Instance.new("Frame")
        panel.AnchorPoint = Vector2.new(0.5, 0.5)
        panel.Position = UDim2.fromScale(0.5, 0.5)
        panel.Size = UDim2.new(0.88, 0, 0, 238)
        panel.BackgroundColor3 = Color3.fromRGB(18, 20, 27)
        panel.BorderSizePixel = 0
        panel.Parent = screen
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 12)
        corner.Parent = panel
        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(255, 65, 90)
        stroke.Thickness = 1.5
        stroke.Parent = panel

        local label = Instance.new("TextLabel")
        label.BackgroundTransparency = 1
        label.Position = UDim2.fromOffset(16, 14)
        label.Size = UDim2.new(1, -32, 1, -28)
        label.Font = Enum.Font.Gotham
        label.TextSize = 13
        label.TextColor3 = Color3.fromRGB(240, 238, 233)
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.TextYAlignment = Enum.TextYAlignment.Top
        label.TextWrapped = true
        label.Text = message
        label.Parent = panel
    end)
end
