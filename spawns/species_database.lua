local Database = {}

-- Legendary Pokemon Excluded from Standard Wild Overworld Spawns
Database.EXCLUDED_LEGENDARIES = {
  ARTICUNO = true,
  ZAPDOS = true,
  MOLTRES = true,
  MEWTWO = true,
  MEW = true,
}

-- Town Exclusions (No Wild Spawns inside Towns or Cities)
Database.TOWNS = {
  PALLET_TOWN = true, VIRIDIAN_CITY = true, PEWTER_CITY = true,
  CERULEAN_CITY = true, VERMILION_CITY = true, CELADON_CITY = true,
  FUCHSIA_CITY = true, SAFFRON_CITY = true, CINNABAR_ISLAND = true,
  INDIGO_PLATEAU = true,
}

-- Biome Classification for Map IDs
Database.BIOMES = {
  -- Small Routes (4-5 active overworld Pokemon)
  SMALL_ROUTES = {
    ROUTE_1 = true, ROUTE_2 = true, ROUTE_3 = true, ROUTE_4 = true,
    ROUTE_5 = true, ROUTE_6 = true, ROUTE_7 = true, ROUTE_8 = true,
    ROUTE_11 = true, ROUTE_22 = true, ROUTE_24 = true, ROUTE_25 = true,
  },
  -- Large Routes (5-8 active overworld Pokemon)
  LARGE_ROUTES = {
    ROUTE_9 = true, ROUTE_10 = true, ROUTE_12 = true, ROUTE_13 = true,
    ROUTE_14 = true, ROUTE_15 = true, ROUTE_16 = true, ROUTE_17 = true,
    ROUTE_18 = true, ROUTE_21 = true, ROUTE_23 = true, SAFARI_ZONE_CENTER = true,
    SAFARI_ZONE_EAST = true, SAFARI_ZONE_NORTH = true, SAFARI_ZONE_WEST = true,
  },
  -- Caves & Tunnels
  CAVES = {
    MT_MOON_1F = true, MT_MOON_B1F = true, MT_MOON_B2F = true,
    ROCK_TUNNEL_1F = true, ROCK_TUNNEL_B1F = true, DIGLETTS_CAVE = true,
    VICTORY_ROAD_1F = true, VICTORY_ROAD_2F = true, VICTORY_ROAD_3F = true,
    CERULEAN_CAVE_1F = true, CERULEAN_CAVE_2F = true, CERULEAN_CAVE_B1F = true,
    SEAFOAM_ISLANDS_1F = true, SEAFOAM_ISLANDS_B1F = true, SEAFOAM_ISLANDS_B2F = true,
    SEAFOAM_ISLANDS_B3F = true, SEAFOAM_ISLANDS_B4F = true,
  },
  -- Water & Surfing Maps
  WATER = {
    ROUTE_19 = true, ROUTE_20 = true, ROUTE_21 = true,
  }
}

-- Species Pools by Biome and Time-of-Day (MORN, DAY, NITE)
Database.POOLS = {
  GRASS_EARLY = {
    MORN = { "PIDGEY", "RATTATA", "CATERPIE", "WEEDLE", "BELLSPROUT", "NIDORAN_F", "NIDORAN_M" },
    DAY  = { "PIDGEY", "RATTATA", "SPEAROW", "BULBASAUR", "ODDISH", "PIDGEY" },
    NITE = { "ODDISH", "VENONAT", "MEOWTH", "ZUBAT", "DROWZEE", "GASTLY" },
  },
  GRASS_MID = {
    MORN = { "PIDGEOTTO", "RATICATE", "MANKEY", "PRIMEAPE", "NIDORINO", "NIDORINA", "BUTTERFREE", "BEEDRILL" },
    DAY  = { "PIDGEOTTO", "RATICATE", "SPEAROW", "FEAROW", "GROWLITHE", "VULPIX", "JIGGLYPUFF", "ABRA" },
    NITE = { "GLOOM", "VENOMOTH", "PERSIAN", "GOLBAT", "HYPNO", "HAUNTER" },
  },
  FOREST = {
    MORN = { "CATERPIE", "METAPOD", "WEEDLE", "KAKUNA", "PARAS", "BELLSPROUT" },
    DAY  = { "BUTTERFREE", "BEEDRILL", "PIKACHU", "PARAS", "EXEGGCUTE", "SCYTHER", "PINSIR" },
    NITE = { "PARASECT", "VENONAT", "VENOMOTH", "GASTLY", "ZUBAT", "ODDISH" },
  },
  CAVE = {
    MORN = { "ZUBAT", "GEODUDE", "MACHOP", "PARAS", "DIGLETT", "ONIX" },
    DAY  = { "GEODUDE", "GRAVELER", "MACHOP", "MACHOKE", "ONIX", "RHYHORN", "CUBONE", "CLEFAIRY" },
    NITE = { "ZUBAT", "GOLBAT", "GASTLY", "HAUNTER", "PARASECT", "DUGTRIO", "MAROWAK" },
  },
  WATER = {
    MORN = { "POLIWAG", "GOLDEEN", "TENTACOOL", "PSYDUCK", "SLOWPOKE", "HORSEA" },
    DAY  = { "MAGIKARP", "POLIWAG", "GOLDEEN", "SEAKING", "TENTACOOL", "STARYU", "SHELLDER", "LAPRAS" },
    NITE = { "GYARADOS", "POLIWHIRL", "TENTACRUEL", "GOLDUCK", "SLOWBRO", "SEADRA", "STARMIE", "CLOYSTER" },
  }
}

-- Check if map allows wild overworld Pokemon spawns
function Database.isWildMap(mapId)
  if not mapId or Database.TOWNS[mapId] then
    return false
  end
  if mapId:find("_GATE", 1, true) or mapId:find("_HOUSE", 1, true) then
    return false
  end
  return Database.BIOMES.SMALL_ROUTES[mapId] or Database.BIOMES.LARGE_ROUTES[mapId] or Database.BIOMES.CAVES[mapId] or Database.BIOMES.WATER[mapId] or mapId:find("ROUTE") or mapId:find("FOREST") or mapId:find("CAVE") or mapId:find("SAFARI")
end

-- Return active pool for mapId & time of day
function Database.getPoolForMap(mapId, period)
  period = period or "DAY"
  if not Database.isWildMap(mapId) then return nil end

  if Database.BIOMES.CAVES[mapId] or mapId:find("CAVE") or mapId:find("TUNNEL") then
    return Database.POOLS.CAVE[period] or Database.POOLS.CAVE.DAY
  end

  if Database.BIOMES.WATER[mapId] then
    return Database.POOLS.WATER[period] or Database.POOLS.WATER.DAY
  end

  if mapId == "VIRIDIAN_FOREST" or mapId:find("SAFARI") then
    return Database.POOLS.FOREST[period] or Database.POOLS.FOREST.DAY
  end

  if mapId:find("ROUTE_1") or mapId:find("ROUTE_2") or mapId:find("ROUTE_3") or mapId:find("ROUTE_4") or mapId:find("ROUTE_5") or mapId:find("ROUTE_22") then
    return Database.POOLS.GRASS_EARLY[period] or Database.POOLS.GRASS_EARLY.DAY
  end

  return Database.POOLS.GRASS_MID[period] or Database.POOLS.GRASS_MID.DAY
end

-- Return target count of active overworld Pokemon for mapId
function Database.getTargetCount(mapId)
  if not Database.isWildMap(mapId) then return 0 end

  if Database.BIOMES.SMALL_ROUTES[mapId] then
    return 4 -- Small route limit: 4 active overworld Pokemon
  end
  if Database.BIOMES.LARGE_ROUTES[mapId] or Database.BIOMES.CAVES[mapId] then
    return 7 -- Large route limit: 7 active overworld Pokemon
  end
  return 4
end

return Database
