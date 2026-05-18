--[[
    MUSIC CONFIG
    Place in ReplicatedStorage/MusicConfig
    
    Format:
    ["Playlist Name"] = {
        Songs = {
            { Title = "Song Name", AssetId = "rbxassetid://123456" },
        }
    }
]]

local MusicConfig = {}

MusicConfig.Playlists = {
	["Medieval Fantasy"] = {
		Songs = {
			{ Title = "medieval 1", AssetId = "rbxassetid://1836102222" },
		}
	},

	["Chill Vibes"] = {
		Songs = {
			{ Title = "Sunset Dreams", AssetId = "rbxassetid://1836102222" },
			{ Title = "Ocean Waves", AssetId = "rbxassetid://1836102222" },
			{ Title = "Morning Coffee", AssetId = "rbxassetid://1836102222" },
		}
	},
}

-- Settings
MusicConfig.Settings = {
	DefaultVolume = 0.5,
	AutoPlayNext = true,
}

return MusicConfig
