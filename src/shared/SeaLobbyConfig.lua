local SeaLobbyConfig = {}

SeaLobbyConfig.SYSTEM_VERSION = "0.1.20"

-- Fishing Village / Base place. Update this if the published base place ID differs.
SeaLobbyConfig.PLACE_1_ID = 130616497834875

-- Sea place used by the existing SeaGateClient.
SeaLobbyConfig.PLACE_2_ID = 80571000767320

SeaLobbyConfig.PLACE_1_MAX_PLAYERS = 10
SeaLobbyConfig.PLACE_2_MAX_PLAYERS = 50

SeaLobbyConfig.PRIVATE_PLACE_1_USE_PUBLIC_SEA_POOL = false

SeaLobbyConfig.CUSTOM_CODE_MIN_LENGTH = 3
SeaLobbyConfig.CUSTOM_CODE_MAX_LENGTH = 16

SeaLobbyConfig.MEMORY_STORE_EXPIRY = 3600
SeaLobbyConfig.PUBLIC_POOL_STALE_SECONDS = 120
SeaLobbyConfig.SERVER_REGISTRY_STALE_SECONDS = 45
SeaLobbyConfig.HEARTBEAT_INTERVAL = 10

SeaLobbyConfig.MEMORY_STORE_PUBLIC_POOL_MAP = "FishingSeaLobby_PublicPool_v1"
SeaLobbyConfig.MEMORY_STORE_PUBLIC_POOL_KEY = "PublicSea"
SeaLobbyConfig.MEMORY_STORE_SEA_REGISTRY_MAP = "FishingSeaLobby_SeaRegistry_v1"
SeaLobbyConfig.MEMORY_STORE_BASE_REGISTRY_MAP = "FishingSeaLobby_BaseRegistry_v1"
SeaLobbyConfig.MEMORY_STORE_CUSTOM_CODE_MAP = "FishingSeaLobby_CustomCodes_v1"
SeaLobbyConfig.MEMORY_STORE_PLAYER_TRACKER_MAP = "FishingSeaLobby_PlayerTracker_v1"
SeaLobbyConfig.MEMORY_STORE_PRIVATE_BASE_PLOT_ROSTER_MAP = "FishingSeaLobby_PrivateBasePlotRoster_v1"
SeaLobbyConfig.MEMORY_STORE_PRIVATE_BASE_REBIRTH_MAP = "FishingSeaLobby_PrivateBaseRebirth_v1"

SeaLobbyConfig.PRIVATE_BASE_PLOT_ROSTER_EXPIRY = 86400
SeaLobbyConfig.PRIVATE_BASE_REBIRTH_EXPIRY = 86400

SeaLobbyConfig.MESSAGING_CUSTOM_CODE_TOPIC_PREFIX = "FishingSeaLobby_CodeSync:"

SeaLobbyConfig.REMOTE_FOLDER = "SeaLobbyRemotes"
SeaLobbyConfig.REMOTE_REQUEST_SEA = "RequestSeaLobby"
SeaLobbyConfig.REMOTE_JOIN_CODE = "JoinSeaByCode"
SeaLobbyConfig.REMOTE_SET_SHARE_CODE = "SetSeaShareCode"
SeaLobbyConfig.REMOTE_RETURN_BASE = "ReturnToBase"
SeaLobbyConfig.REMOTE_GET_INFO = "GetSeaLobbyInfo"
SeaLobbyConfig.REMOTE_CLIENT_NOTIFICATION = "SeaLobbyNotification"
SeaLobbyConfig.TELEPORTING_TO_SEA_ATTRIBUTE = "SeaLobbyTeleportingToSea"

function SeaLobbyConfig.IsSeaPlace(placeId)
	return placeId == SeaLobbyConfig.PLACE_2_ID
end

function SeaLobbyConfig.IsBasePlace(placeId)
	return placeId ~= SeaLobbyConfig.PLACE_2_ID
end

return SeaLobbyConfig