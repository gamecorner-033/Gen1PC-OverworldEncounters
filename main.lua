-- Overworld Encounters – Merged version
-- Combines working 0.0.2 (custom DB) with native-table fallback and robust error handling from 0.0.3.
-- Spawns visible wild Pokémon on maps, using game.encounters when available, otherwise falls back to the mod's species_database.

return function(mod)
  print("[OverworldEncounters] Initializing merged version...")

  -- Core dependencies
  local Game = require("src.core.Game")
  local BattleState = require("src.battle.BattleState")
  local OverworldController = require("src.world.OverworldController")
  local PikachuFollower = require("src.world.PikachuFollower")
  local NPC = require("src.world.NPC")
  local Collision = require("src.world.Collision")
  local Assets = require("src.render.Assets") -- used for sprite registration

  -- Custom species database (maps, pools, target counts, exclusions)
  local Database = require(mod.path:gsub("[/\\]", ".") .. ".spawns.species_database")

  ---------------------------------------------------------------------------
  -- Native encounter table support (from game.data.encounters)
  ---------------------------------------------------------------------------

  -- Generation I weighted grass encounter slots (same as vanilla)
  local ENCOUNTER_WEIGHTS = { 20, 20, 15, 10, 10, 10, 5, 5, 4, 1 }

  -- Select one species and level from the active encounter table.
  -- Returns nil if no native data is available for the map.
  local function getNativeEncounter(game, mapId)
    local encounters = game and game.data and game.data.encounters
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
        return { species = candidate.species, level = candidate.level, source = "native" }
      end
    end

    return nil
  end

  ---------------------------------------------------------------------------
  -- Fallback: custom species_database (period‑based pools)
  ---------------------------------------------------------------------------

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

  -- Prioritise native tables, fallback to DB
  local function chooseEncounter(game, mapId, period)
    return getNativeEncounter(game, mapId) or getFallbackEncounter(mapId, period)
  end

  ---------------------------------------------------------------------------
  -- Sprite registration (all 151 Gen 1 species)
  ---------------------------------------------------------------------------

  local ALL_GEN1_SPECIES = {
    "BULBASAUR", "IVYSAUR", "VENUSAUR", "CHARMANDER", "CHARMELEON", "CHARIZARD",
    "SQUIRTLE", "WARTORTLE", "BLASTOISE", "CATERPIE", "METAPOD", "BUTTERFREE",
    "WEEDLE", "KAKUNA", "BEEDRILL", "PIDGEY", "PIDGEOTTO", "PIDGEOT",
    "RATTATA", "RATICATE", "SPEAROW", "FEAROW", "EKANS", "ARBOK",
    "PIKACHU", "RAICHU", "SANDSHREW", "SANDSLASH", "NIDORAN_F", "NIDORINA",
    "NIDOQUEEN", "NIDORAN_M", "NIDORINO", "NIDOKING", "CLEFAIRY", "CLEFABLE",
    "VULPIX", "NINETALES", "JIGGLYPUFF", "WIGGLYTUFF", "ZUBAT", "GOLBAT",
    "ODDISH", "GLOOM", "VILEPLUME", "PARAS", "PARASECT", "VENONAT",
    "VENOMOTH", "DIGLETT", "DUGTRIO", "MEOWTH", "PERSIAN", "PSYDUCK",
    "GOLDUCK", "MANKEY", "PRIMEAPE", "GROWLITHE", "ARCANINE", "POLIWAG",
    "POLIWHIRL", "POLIWRATH", "ABRA", "KADABRA", "ALAKAZAM", "MACHOP",
    "MACHOKE", "MACHAMP", "BELLSPROUT", "WEEPINBELL", "VICTREEBEL", "TENTACOOL",
    "TENTACRUEL", "GEODUDE", "GRAVELER", "GOLEM", "PONYTA", "RAPIDASH",
    "SLOWPOKE", "SLOWBRO", "MAGNEMITE", "MAGNETON", "FARFETCHD", "DODUO",
    "DODRIO", "SEEL", "DEWGONG", "GRIMER", "MUK", "SHELLDER",
    "CLOYSTER", "GASTLY", "HAUNTER", "GENGAR", "ONIX", "DROWZEE",
    "HYPNO", "KRABBY", "KINGLER", "VOLTORB", "ELECTRODE", "EXEGGCUTE",
    "EXEGGUTOR", "CUBONE", "MAROWAK", "HITMONLEE", "HITMONCHAN", "LICKITUNG",
    "KOFFING", "WEEZING", "RHYHORN", "RHYDON", "CHANSEY", "TANGELA",
    "KANGASKHAN", "HORSEA", "SEADRA", "GOLDEEN", "SEAKING", "STARYU",
    "STARMIE", "MR_MIME", "SCYTHER", "JYNX", "ELECTABUZZ", "MAGMAR",
    "PINSIR", "TAUROS", "MAGIKARP", "GYARADOS", "LAPRAS", "DITTO",
    "EEVEE", "VAPOREON", "JOLTEON", "FLAREON", "PORYGON", "OMANYTE",
    "OMASTAR", "KABUTO", "KABUTOPS", "AERODACTYL", "SNORLAX", "ARTICUNO",
    "ZAPDOS", "MOLTRES", "DRATINI", "DRAGONAIR", "DRAGONITE", "MEWTWO", "MEW"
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
    if not ok and mod.log then
      mod.log:warn("Could not register sprite for %s: %s", species, tostring(err))
    end
  end

  ---------------------------------------------------------------------------
  -- Time‑of‑day detection (supports DramaticShapeVoxelMod and os.date fallback)
  ---------------------------------------------------------------------------

  local currentPeriod = "DAY"

  local function getActiveTimePeriod()
    local timeValue
    if _G.DRAMATIC_SHAPE and _G.DRAMATIC_SHAPE.DayNight and _G.DRAMATIC_SHAPE.DayNight.time then
      timeValue = _G.DRAMATIC_SHAPE.DayNight.time()
    else
      local date = os.date("*t")
      local hour = _G.YELLOW_CRYSTAL_TIME_OVERRIDE or (date and date.hour) or 12
      timeValue = ((hour - 6) * (1200 / 24)) % 1200
    end
    timeValue = (timeValue or 300) % 1200
    if timeValue < 200 then
      return "MORN"
    elseif timeValue < 550 then
      return "DAY"
    else
      return "NITE"
    end
  end

  ---------------------------------------------------------------------------
  -- Active wild NPC management
  ---------------------------------------------------------------------------

  local activeWildNpcs = {}
  local lastSpawnTime = 0

  local function removeFromArray(array, target)
    if not array then return end
    for i = #array, 1, -1 do
      if array[i] == target then
        table.remove(array, i)
        return
      end
    end
  end

  local function removeWildNpc(ow, wildNpc)
    if not ow or not wildNpc then return end
    removeFromArray(ow.npcs, wildNpc)
    removeFromArray(ow.entities, wildNpc)
    activeWildNpcs[wildNpc] = nil
  end

  local function clearAllWildNpcs(ow)
    if not ow then return end
    local pending = {}
    for wildNpc in pairs(activeWildNpcs) do
      pending[#pending + 1] = wildNpc
    end
    for _, wildNpc in ipairs(pending) do
      removeWildNpc(ow, wildNpc)
    end
    activeWildNpcs = {}
  end

  ---------------------------------------------------------------------------
  -- Spawning logic
  ---------------------------------------------------------------------------

  local function ensureSpriteDefinition(game, species)
    if not game or not game.data or not game.data.sprites then return end
    local id = spriteIdFor(species)
    if game.data.sprites[id] then return end
    game.data.sprites[id] = {
      id = id,
      image = spritePathFor(species),
      frames = 6,
      walker = true,
      trueColor = true,
    }
  end

  local function findSpawnCell(ow, map)
    local player = ow.player
    local px = player and player.cellX or 5
    local py = player and player.cellY or 5

    local width = map.widthCells or (map.width and map.width * 2) or 20
    local height = map.heightCells or (map.height and map.height * 2) or 20

    for _ = 1, 100 do
      local x = math.random(0, math.max(0, width - 1))
      local y = math.random(0, math.max(0, height - 1))
      local dist = math.abs(x - px) + math.abs(y - py)
      if dist >= 3 and dist <= 12 and map:inBounds(x, y) and (map:isWalkableCell(x, y) or map:isGrassCell(x, y)) then
        if not Collision.occupied(ow.entities, x, y, nil) then
          return x, y
        end
      end
    end
    return nil, nil
  end

  local function spawnWildPokemon(game, ow)
    if not game or not ow or not ow.map then return end
    local map = ow.map
    local mapId = map.id

    if not Database.isWildMap(mapId) then return end

    local period = getActiveTimePeriod()
    local encounter = chooseEncounter(game, mapId, period)
    if not encounter then return end

    local spawnX, spawnY = findSpawnCell(ow, map)
    if not spawnX or not spawnY then return end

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

  ---------------------------------------------------------------------------
  -- Periodic spawn update
  ---------------------------------------------------------------------------

  local function updateWildSpawns(game, ow)
    if not ow or not ow.map then return end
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

    local targetCount = Database.getTargetCount(mapId) or 3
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
    if activeCount < targetCount and (now - lastSpawnTime) >= 2.0 then
      lastSpawnTime = now
      spawnWildPokemon(game, ow)
    end
  end

  local function safeUpdateWildSpawns(game, ow)
    local ok, err = pcall(updateWildSpawns, game, ow)
    if not ok and mod.log then
      mod.log:error("Overworld spawn update failed: %s", tostring(err))
    end
  end

  ---------------------------------------------------------------------------
  -- Engine hooks (with guards against repeated wrapping)
  ---------------------------------------------------------------------------

  if not PikachuFollower.__overworldEncountersWrapped then
    PikachuFollower.__overworldEncountersWrapped = true

    local origUpdate = PikachuFollower.update
    PikachuFollower.update = function(game, ow, ...)
      local result = origUpdate and origUpdate(game, ow, ...)
      safeUpdateWildSpawns(game, ow)
      return result
    end

    local origMapEntered = PikachuFollower.onMapEntered
    PikachuFollower.onMapEntered = function(game, ow, ...)
      local result = origMapEntered and origMapEntered(game, ow, ...)
      clearAllWildNpcs(ow)
      safeUpdateWildSpawns(game, ow)
      return result
    end
  end

  if not OverworldController.__overworldEncountersWrapped then
    OverworldController.__overworldEncountersWrapped = true

    local origOverworldUpdate = OverworldController.update
    OverworldController.update = function(self, dt)
      if origOverworldUpdate then
        origOverworldUpdate(self, dt)
      end

      local player = self.player
      if not player then return end

      safeUpdateWildSpawns(Game, self)

      local elapsed = dt or 0.016
      local pendingRemoval = {}
      local collidedNpc

      for wildNpc in pairs(activeWildNpcs) do
        wildNpc.lifespan = (wildNpc.lifespan or 30) - elapsed

        local dist = math.abs(wildNpc.cellX - player.cellX) +
                     math.abs(wildNpc.cellY - player.cellY)

        if wildNpc.lifespan <= 0 or dist > 18 then
          pendingRemoval[#pendingRemoval + 1] = wildNpc
        elseif wildNpc.cellX == player.cellX and wildNpc.cellY == player.cellY then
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
            -- onFinish drives afterBattle -> Evolution.checkParty and
            -- blackout-on-loss; pushBattle adds the entry wipe and battle theme.
            battle.onFinish = function(result) self:afterBattle(result, battle) end
            self:pushBattle(battle)
          end
        end
      end
    end
  end

  -- Suppress vanilla random grass encounters while this mod is active
  mod.hooks:wrap("encounter.roll", function()
    return nil
  end)

  ---------------------------------------------------------------------------
  -- Final message
  ---------------------------------------------------------------------------

  if mod.log then
    mod.log:info("Overworld Encounters – merged version loaded successfully.")
  else
    print("[OverworldEncounters] Mod initialized successfully.")
  end
end