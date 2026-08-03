return function(mod)
  print("[OverworldEncounters] Initializing Native Tables Fork...")

  local Game = require("src.core.Game")
  local BattleState = require("src.battle.BattleState")
  local OverworldController = require("src.world.OverworldController")
  local PikachuFollower = require("src.world.PikachuFollower")
  local NPC = require("src.world.NPC")
  local Collision = require("src.world.Collision")

  -- Original biome/time-of-day database.
  -- Native encounter tables are preferred; these pools are fallback data.
  local Database = require(
    mod.path:gsub("[/\\]", ".") .. ".spawns.species_database"
  )

  ---------------------------------------------------------------------------
  -- Native encounter data
  ---------------------------------------------------------------------------

  -- Generation I weighted grass encounter slots.
  local ENCOUNTER_WEIGHTS = {
    20, 20, 15, 10, 10, 10, 5, 5, 4, 1,
  }

  -- Select one species and level from the active encounter table.
  --
  -- Because this reads game.data.encounters at runtime, it automatically
  -- supports vanilla version data, randomizers, and encounter-table mods.
  local function getNativeEncounter(game, mapId)
    local encounters = game
      and game.data
      and game.data.encounters

    local mapEncounter = encounters and encounters[mapId]
    local grass = mapEncounter and mapEncounter.grass
    local slots = grass and grass.slots

    if not slots or #slots == 0 then
      return nil
    end

    local candidates = {}
    local totalWeight = 0

    for index, slot in ipairs(slots) do
      local weight = ENCOUNTER_WEIGHTS[index]

      if weight and slot.species and slot.level then
        totalWeight = totalWeight + weight

        candidates[#candidates + 1] = {
          species = slot.species,
          level = slot.level,
          cumulativeWeight = totalWeight,
        }
      end
    end

    if totalWeight == 0 then
      return nil
    end

    local roll = math.random(1, totalWeight)

    for _, candidate in ipairs(candidates) do
      if roll <= candidate.cumulativeWeight then
        return {
          species = candidate.species,
          level = candidate.level,
          source = "native",
        }
      end
    end

    return nil
  end

  ---------------------------------------------------------------------------
  -- Sprite registration
  ---------------------------------------------------------------------------

  local ALL_GEN1_SPECIES = {
    "BULBASAUR", "IVYSAUR", "VENUSAUR",
    "CHARMANDER", "CHARMELEON", "CHARIZARD",
    "SQUIRTLE", "WARTORTLE", "BLASTOISE",
    "CATERPIE", "METAPOD", "BUTTERFREE",
    "WEEDLE", "KAKUNA", "BEEDRILL",
    "PIDGEY", "PIDGEOTTO", "PIDGEOT",
    "RATTATA", "RATICATE",
    "SPEAROW", "FEAROW",
    "EKANS", "ARBOK",
    "PIKACHU", "RAICHU",
    "SANDSHREW", "SANDSLASH",
    "NIDORAN_F", "NIDORINA", "NIDOQUEEN",
    "NIDORAN_M", "NIDORINO", "NIDOKING",
    "CLEFAIRY", "CLEFABLE",
    "VULPIX", "NINETALES",
    "JIGGLYPUFF", "WIGGLYTUFF",
    "ZUBAT", "GOLBAT",
    "ODDISH", "GLOOM", "VILEPLUME",
    "PARAS", "PARASECT",
    "VENONAT", "VENOMOTH",
    "DIGLETT", "DUGTRIO",
    "MEOWTH", "PERSIAN",
    "PSYDUCK", "GOLDUCK",
    "MANKEY", "PRIMEAPE",
    "GROWLITHE", "ARCANINE",
    "POLIWAG", "POLIWHIRL", "POLIWRATH",
    "ABRA", "KADABRA", "ALAKAZAM",
    "MACHOP", "MACHOKE", "MACHAMP",
    "BELLSPROUT", "WEEPINBELL", "VICTREEBEL",
    "TENTACOOL", "TENTACRUEL",
    "GEODUDE", "GRAVELER", "GOLEM",
    "PONYTA", "RAPIDASH",
    "SLOWPOKE", "SLOWBRO",
    "MAGNEMITE", "MAGNETON",
    "FARFETCHD",
    "DODUO", "DODRIO",
    "SEEL", "DEWGONG",
    "GRIMER", "MUK",
    "SHELLDER", "CLOYSTER",
    "GASTLY", "HAUNTER", "GENGAR",
    "ONIX",
    "DROWZEE", "HYPNO",
    "KRABBY", "KINGLER",
    "VOLTORB", "ELECTRODE",
    "EXEGGCUTE", "EXEGGUTOR",
    "CUBONE", "MAROWAK",
    "HITMONLEE", "HITMONCHAN",
    "LICKITUNG",
    "KOFFING", "WEEZING",
    "RHYHORN", "RHYDON",
    "CHANSEY",
    "TANGELA",
    "KANGASKHAN",
    "HORSEA", "SEADRA",
    "GOLDEEN", "SEAKING",
    "STARYU", "STARMIE",
    "MR_MIME",
    "SCYTHER",
    "JYNX",
    "ELECTABUZZ",
    "MAGMAR",
    "PINSIR",
    "TAUROS",
    "MAGIKARP", "GYARADOS",
    "LAPRAS",
    "DITTO",
    "EEVEE", "VAPOREON", "JOLTEON", "FLAREON",
    "PORYGON",
    "OMANYTE", "OMASTAR",
    "KABUTO", "KABUTOPS",
    "AERODACTYL",
    "SNORLAX",
    "ARTICUNO", "ZAPDOS", "MOLTRES",
    "DRATINI", "DRAGONAIR", "DRAGONITE",
    "MEWTWO", "MEW",
  }

  local function spriteIdFor(species)
    return "SPRITE_WILD_" .. species
  end

  local function spritePathFor(species)
    return mod.path .. "/assets/sprites/follower_" .. species .. ".png"
  end

  for _, species in ipairs(ALL_GEN1_SPECIES) do
    local ok, err = pcall(function()
      mod.content.sprites:register(spriteIdFor(species), {
        image = spritePathFor(species),
        frames = 6,
        walker = true,
        trueColor = true,
      })
    end)

    if not ok then
      mod.log:warn(
        "Could not register overworld sprite for %s: %s",
        species,
        tostring(err)
      )
    end
  end

  ---------------------------------------------------------------------------
  -- Time-of-day fallback
  ---------------------------------------------------------------------------

  local currentPeriod = "DAY"

  local function getActiveTimePeriod()
    local timeValue

    if _G.DRAMATIC_SHAPE
      and _G.DRAMATIC_SHAPE.DayNight
      and _G.DRAMATIC_SHAPE.DayNight.time
    then
      timeValue = _G.DRAMATIC_SHAPE.DayNight.time()
    else
      local date = os.date("*t")
      local hour = _G.YELLOW_CRYSTAL_TIME_OVERRIDE
        or (date and date.hour)
        or 12

      timeValue = ((hour - 6) * (1200 / 24)) % 1200
    end

    timeValue = (timeValue or 300) % 1200

    if timeValue < 200 then
      return "MORN"
    elseif timeValue < 550 then
      return "DAY"
    end

    return "NITE"
  end

  ---------------------------------------------------------------------------
  -- Active overworld Pokémon
  ---------------------------------------------------------------------------

  local activeWildNpcs = {}
  local lastSpawnTime = 0

  local function removeFromArray(array, target)
    if not array then
      return
    end

    for index = #array, 1, -1 do
      if array[index] == target then
        table.remove(array, index)
        return
      end
    end
  end

  local function removeWildNpc(ow, wildNpc)
    if not ow or not wildNpc then
      return
    end

    removeFromArray(ow.npcs, wildNpc)
    removeFromArray(ow.entities, wildNpc)
    activeWildNpcs[wildNpc] = nil
  end

  local function clearAllWildNpcs(ow)
    if not ow then
      return
    end

    local pending = {}

    for wildNpc in pairs(activeWildNpcs) do
      pending[#pending + 1] = wildNpc
    end

    for _, wildNpc in ipairs(pending) do
      removeWildNpc(ow, wildNpc)
    end

    activeWildNpcs = {}
  end

  local function getFallbackEncounter(mapId, period)
    local pool = Database.getPoolForMap(mapId, period)

    if not pool or #pool == 0 then
      return nil
    end

    local species = pool[math.random(1, #pool)]

    if not species or Database.EXCLUDED_LEGENDARIES[species] then
      return nil
    end

    return {
      species = species,
      level = math.random(3, 15),
      source = "fallback",
    }
  end

  local function chooseEncounter(game, mapId, period)
    return getNativeEncounter(game, mapId)
      or getFallbackEncounter(mapId, period)
  end

  local function ensureSpriteDefinition(game, species)
    if not game or not game.data or not game.data.sprites then
      return
    end

    local spriteId = spriteIdFor(species)

    if game.data.sprites[spriteId] then
      return
    end

    game.data.sprites[spriteId] = {
      id = spriteId,
      image = spritePathFor(species),
      frames = 6,
      walker = true,
      trueColor = true,
    }
  end

  local function findSpawnCell(ow, map)
    local player = ow.player
    local playerX = player and player.cellX or 5
    local playerY = player and player.cellY or 5

    local widthCells = map.widthCells
      or (map.width and map.width * 2)
      or 20

    local heightCells = map.heightCells
      or (map.height and map.height * 2)
      or 20

    for _ = 1, 100 do
      local x = math.random(0, math.max(0, widthCells - 1))
      local y = math.random(0, math.max(0, heightCells - 1))
      local distance = math.abs(x - playerX) + math.abs(y - playerY)

      local validDistance = distance >= 3 and distance <= 12
      local validTile = map:inBounds(x, y)
        and (map:isWalkableCell(x, y) or map:isGrassCell(x, y))
      local occupied = Collision.occupied(ow.entities, x, y, nil)

      if validDistance and validTile and not occupied then
        return x, y
      end
    end

    return nil, nil
  end

  local function spawnWildPokemon(game, ow)
    if not game or not ow or not ow.map then
      return
    end

    local map = ow.map
    local mapId = map.id

    if not Database.isWildMap(mapId) then
      return
    end

    local period = getActiveTimePeriod()
    local encounter = chooseEncounter(game, mapId, period)

    if not encounter then
      return
    end

    local spawnX, spawnY = findSpawnCell(ow, map)

    if not spawnX or not spawnY then
      return
    end

    local species = encounter.species
    local level = encounter.level

    ensureSpriteDefinition(game, species)

    local wildNpc = NPC.new(game.data, mapId, {
      index = 200 + math.random(1, 50),
      name = "WILD_" .. species,
      sprite = spriteIdFor(species),
      movement = "WALK",
      range = "ANY",
      x = spawnX,
      y = spawnY,
    })

    wildNpc.isOverworldWildPokemon = true
    wildNpc.mapId = mapId
    wildNpc.wildSpecies = species
    wildNpc.wildLevel = level
    wildNpc.passable = true
    wildNpc.lifespan = 30 + math.random(0, 15)

    table.insert(ow.npcs, wildNpc)
    table.insert(ow.entities, wildNpc)

    activeWildNpcs[wildNpc] = true
  end

  local function updateWildSpawns(game, ow)
    if not ow or not ow.map then
      return
    end

    local mapId = ow.map.id

    if not Database.isWildMap(mapId) then
      clearAllWildNpcs(ow)
      return
    end

    local period = getActiveTimePeriod()

    if period ~= currentPeriod then
      currentPeriod = period
      clearAllWildNpcs(ow)
    end

    local targetCount = Database.getTargetCount(mapId)
    local activeCount = 0
    local staleNpcs = {}

    for wildNpc in pairs(activeWildNpcs) do
      if wildNpc.mapId == mapId then
        activeCount = activeCount + 1
      else
        staleNpcs[#staleNpcs + 1] = wildNpc
      end
    end

    for _, wildNpc in ipairs(staleNpcs) do
      removeWildNpc(ow, wildNpc)
    end

    local now = love.timer and love.timer.getTime() or os.time()

    if activeCount < targetCount and now - lastSpawnTime >= 2.0 then
      lastSpawnTime = now
      spawnWildPokemon(game, ow)
    end
  end

  local function safeUpdateWildSpawns(game, ow)
    local ok, err = pcall(updateWildSpawns, game, ow)

    if not ok then
      mod.log:error("Overworld spawn update failed: %s", tostring(err))
    end
  end

  ---------------------------------------------------------------------------
  -- Engine hooks
  ---------------------------------------------------------------------------

  if not PikachuFollower.__nativeTablesSpawnWrapped then
    PikachuFollower.__nativeTablesSpawnWrapped = true

    local originalFollowerUpdate = PikachuFollower.update

    PikachuFollower.update = function(game, ow, ...)
      local result

      if originalFollowerUpdate then
        result = originalFollowerUpdate(game, ow, ...)
      end

      safeUpdateWildSpawns(game, ow)
      return result
    end

    local originalMapEntered = PikachuFollower.onMapEntered

    PikachuFollower.onMapEntered = function(game, ow, ...)
      local result

      if originalMapEntered then
        result = originalMapEntered(game, ow, ...)
      end

      clearAllWildNpcs(ow)
      safeUpdateWildSpawns(game, ow)

      return result
    end
  end

  if not OverworldController.__nativeTablesSpawnWrapped then
    OverworldController.__nativeTablesSpawnWrapped = true

    local originalOverworldUpdate = OverworldController.update

    OverworldController.update = function(self, dt)
      if originalOverworldUpdate then
        originalOverworldUpdate(self, dt)
      end

      local player = self.player

      if not player then
        return
      end

      safeUpdateWildSpawns(Game, self)

      local elapsed = dt or 0.016
      local pendingRemoval = {}
      local collidedNpc

      for wildNpc in pairs(activeWildNpcs) do
        wildNpc.lifespan = (wildNpc.lifespan or 30) - elapsed

        local distance =
          math.abs(wildNpc.cellX - player.cellX)
          + math.abs(wildNpc.cellY - player.cellY)

        if wildNpc.lifespan <= 0 or distance > 18 then
          pendingRemoval[#pendingRemoval + 1] = wildNpc
        elseif wildNpc.cellX == player.cellX
          and wildNpc.cellY == player.cellY
        then
          collidedNpc = wildNpc
          break
        end
      end

      for _, wildNpc in ipairs(pendingRemoval) do
        removeWildNpc(self, wildNpc)
      end

      if collidedNpc then
        local species = collidedNpc.wildSpecies or "PIDGEY"
        local level = collidedNpc.wildLevel or 5

        removeWildNpc(self, collidedNpc)

      if BattleState and BattleState.newWild then
        local battle = BattleState.newWild(Game, species, level)

      if battle then
        battle.onFinish = function(result)
        self:afterBattle(result, battle)
      end

        self:pushBattle(battle)
          end
        end
      end
    end
  end

  -- Visible overworld Pokémon replace hidden random grass encounters.
  mod.hooks:wrap("encounter.roll", function()
    return nil
  end)

  mod.log:info(
    "Overworld Encounters - Native Tables Fork loaded successfully."
  )
end