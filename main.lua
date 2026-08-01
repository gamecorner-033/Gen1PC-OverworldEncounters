return function(mod)
  print("[OverworldEncounters] Initializing Overworld Wild Encounters Mod (Voxel 3D Compatible)...")

  local Game = require("src.core.Game")
  local PaletteFX = require("src.render.PaletteFX")
  local SpriteRenderer = require("src.render.SpriteRenderer")
  local Assets = require("src.render.Assets")
  local BattleState = require("src.battle.BattleState")
  local OverworldState = require("src.world.OverworldController")
  local PikachuFollower = require("src.world.PikachuFollower")
  local NPC = require("src.world.NPC")
  local Collision = require("src.world.Collision")

  -- Load modular species database
  local Database = require(mod.path:gsub("[/\\]", ".") .. ".spawns.species_database")

  -- Pre-register all 151 Gen 1 wild Pokemon sprites at boot initialization
  local allGen1Species = {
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
    "DODRIO", "SEEL", "DEGONG", "GRIMER", "MUK", "SHELLDER",
    "CLOYSTER", "GASTLY", "HAUNTER", "GENGAR", "ONIX", "DROWZEE",
    "HYPNO", "KRABBY", "KINGLER", "VOLTORB", "ELECTRODE", "EXEGGCUTE",
    "EXEGGUTOR", "CUBONE", "MAROWAK", "HITMONLEE", "HITMONCHAN", "LICKITUNG",
    "KOFFING", "WEEZING", "RHYHORN", "RHYDON", "CHANSEY", "TANGELA",
    "KANGASKHAN", "HORSEA", "SEADRA", "GOLDEEN", "SEAKING", "STARYU",
    "STARMIE", "MR_MIME", "SCYTHER", "JYNX", "ELECTABUZZ", "MAGMAR",
    "PINSIR", "TAUROS", "MAGIKARP", "GYARADOS", "LAPRAS", "DITTO",
    "EEVEE", "VAPOREON", "JOLTEON", "FLAREON", "PORYGON", "OMANYTE",
    "OMASTAR", "KABUTO", "KABUTOPS", "AERODACTYL", "SNORLAX", "DRATINI",
    "DRAGONAIR", "DRAGONITE"
  }

  for _, species in ipairs(allGen1Species) do
    local spriteId = "SPRITE_WILD_" .. species
    local spritePath = mod.path .. "/assets/sprites/follower_" .. species .. ".png"
    pcall(function()
      mod.content.sprites:register(spriteId, {
        image = spritePath,
        frames = 6,
        walker = true,
        trueColor = true,
      })
    end)
  end

  -- Time of Day Resolver: Direct query to DramaticShapeVoxelMod's active rendering clock & sky phase
  local currentPeriod = "DAY"

  local function getActiveTimePeriod()
    local t = nil
    if _G.DRAMATIC_SHAPE and _G.DRAMATIC_SHAPE.DayNight and _G.DRAMATIC_SHAPE.DayNight.time then
      t = _G.DRAMATIC_SHAPE.DayNight.time()
    else
      local h = _G.YELLOW_CRYSTAL_TIME_OVERRIDE or (os.date("*t") and os.date("*t").hour) or 12
      t = ((h - 6) * (1200 / 24)) % 1200
    end

    t = (t or 300) % 1200
    if t >= 0 and t < 200 then
      return "MORN"
    elseif t >= 200 and t < 550 then
      return "DAY"
    else
      return "NITE"
    end
  end

  -- Active Roaming Wild Pokemon Tracker & Spawn Cooldown
  local activeWildNpcs = {}
  local lastSpawnTime = 0

  local function removeWildNpc(ow, wildNpc)
    if not ow or not ow.npcs or not wildNpc then return end
    for i, npc in ipairs(ow.npcs) do
      if npc == wildNpc then
        table.remove(ow.npcs, i)
        break
      end
    end
    for j, e in ipairs(ow.entities or {}) do
      if e == wildNpc then
        table.remove(ow.entities, j)
        break
      end
    end
    activeWildNpcs[wildNpc] = nil
  end

  local function clearAllWildNpcs(ow)
    if not ow then return end
    for wildNpc, _ in pairs(activeWildNpcs) do
      removeWildNpc(ow, wildNpc)
    end
    activeWildNpcs = {}
  end

  -- Spawn a single overworld wild Pokemon on a random valid tile
  local function spawnWildPokemon(game, ow)
    if not ow or not ow.map then return end
    local map = ow.map
    local mapId = map.id

    if not Database.isWildMap(mapId) then return end

    local period = getActiveTimePeriod()
    local pool = Database.getPoolForMap(mapId, period)
    if not pool or #pool == 0 then return end

    local species = pool[math.random(1, #pool)]
    if Database.EXCLUDED_LEGENDARIES[species] then return end

    local player = ow.player
    local px, py = player and player.cellX or 5, player and player.cellY or 5

    local widthCells = map.widthCells or (map.width and map.width * 2) or 20
    local heightCells = map.heightCells or (map.height and map.height * 2) or 20

    local spawnX, spawnY = nil, nil
    for attempt = 1, 100 do
      local rx = math.random(0, math.max(0, widthCells - 1))
      local ry = math.random(0, math.max(0, heightCells - 1))
      local dist = math.abs(rx - px) + math.abs(ry - py)
      if dist >= 3 and dist <= 12 and map:inBounds(rx, ry) and (map:isWalkableCell(rx, ry) or map:isGrassCell(rx, ry)) then
        if not Collision.occupied(ow.entities, rx, ry, nil) then
          spawnX, spawnY = rx, ry
          break
        end
      end
    end

    if not spawnX or not spawnY then return end

    local spriteId = "SPRITE_WILD_" .. species
    local spritePath = mod.path .. "/assets/sprites/follower_" .. species .. ".png"

    if game and game.data and game.data.sprites and not game.data.sprites[spriteId] then
      game.data.sprites[spriteId] = {
        id = spriteId,
        image = spritePath,
        frames = 6,
        walker = true,
        trueColor = true,
      }
    end

    local npcIndex = 200 + math.random(1, 50)
    local wildNpc = NPC.new(game.data, mapId, {
      index = npcIndex,
      name = "WILD_" .. species,
      sprite = spriteId,
      movement = "WALK",
      range = "ANY",
      x = spawnX,
      y = spawnY,
    })

    wildNpc.isOverworldWildPokemon = true
    wildNpc.mapId = mapId
    wildNpc.wildSpecies = species
    wildNpc.wildLevel = math.random(3, 15)
    wildNpc.passable = true
    wildNpc.lifespan = 30 + math.random(0, 15)

    table.insert(ow.npcs, wildNpc)
    table.insert(ow.entities, wildNpc)
    activeWildNpcs[wildNpc] = true
  end

  -- Maintain target overworld wild Pokemon count on current map with gradual spawn rate
  local function updateWildSpawns(game, ow)
    if not ow or not ow.map then return end
    local mapId = ow.map.id

    if not Database.isWildMap(mapId) then
      clearAllWildNpcs(ow)
      return
    end

    -- Check if sky time period changed (e.g. from DAY to NITE during CYCLE or manual toggle)
    local period = getActiveTimePeriod()
    if period ~= currentPeriod then
      currentPeriod = period
      clearAllWildNpcs(ow)
    end

    local targetCount = Database.getTargetCount(mapId)

    local count = 0
    for wildNpc, _ in pairs(activeWildNpcs) do
      if wildNpc.mapId == mapId then
        count = count + 1
      else
        removeWildNpc(ow, wildNpc)
      end
    end

    local now = love.timer and love.timer.getTime() or os.time()
    if count < targetCount and (now - lastSpawnTime >= 2.0) then
      lastSpawnTime = now
      spawnWildPokemon(game, ow)
    end
  end

  -- Hook PikachuFollower.update & PikachuFollower.onMapEntered
  local origFollowerUpdate = PikachuFollower.update
  PikachuFollower.update = function(game, ow, ...)
    local result = origFollowerUpdate and origFollowerUpdate(game, ow, ...)
    pcall(updateWildSpawns, game, ow)
    return result
  end

  local origFollowerMapEntered = PikachuFollower.onMapEntered
  PikachuFollower.onMapEntered = function(game, ow, ...)
    local result = origFollowerMapEntered and origFollowerMapEntered(game, ow, ...)
    clearAllWildNpcs(ow)
    pcall(updateWildSpawns, game, ow)
    return result
  end

  -- Hook OverworldState.update for lifespan countdown & encounter collision
  local origOverworldUpdate = OverworldState.update
  OverworldState.update = function(self, dt)
    if origOverworldUpdate then origOverworldUpdate(self, dt) end

    local player = self.player
    if not player or not Game then return end

    pcall(updateWildSpawns, Game, self)

    local dtSec = dt or 0.016
    for wildNpc, _ in pairs(activeWildNpcs) do
      wildNpc.lifespan = (wildNpc.lifespan or 30) - dtSec

      local dist = math.abs(wildNpc.cellX - player.cellX) + math.abs(wildNpc.cellY - player.cellY)

      if wildNpc.lifespan <= 0 or dist > 18 then
        removeWildNpc(self, wildNpc)
      elseif wildNpc.cellX == player.cellX and wildNpc.cellY == player.cellY then
        local species = wildNpc.wildSpecies or "PIDGEY"
        local level = wildNpc.wildLevel or 5

        removeWildNpc(self, wildNpc)

        if BattleState and BattleState.newWild then
          local battle = BattleState.newWild(Game, species, level)
          if battle then
            Game.stack:push(battle)
          end
        end
        break
      end
    end
  end

  -- Suppress vanilla hidden random grass encounters when overworld wild Pokemon mod is active
  mod.hooks:wrap("encounter.roll", function(nextFn, encDef, ctx)
    return nil
  end)

  print("[OverworldEncounters] Mod initialized successfully.")
end
