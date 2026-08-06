-- Regression test: visible encounters must return through the overworld's
-- standard battle lifecycle so afterBattle can run evolution checks.
-- Run from the repository root with: luajit tests/post_battle_evolution.lua

local modFile = arg[1] or "main.lua"

local Game = {
  data = {
    encounters = {
      TEST_MAP = {
        grass = {
          slots = {
            { species = "CATERPIE", level = 5 },
          },
        },
      },
    },
    sprites = {},
  },
  stack = {
    push = function(self, state)
      self.lastPushed = state
    end,
  },
}

local BattleState = {}
function BattleState.newWild(game, species, level)
  return { game = game, species = species, level = level }
end

local OverworldController = {}
function OverworldController.update() end
function OverworldController:pushBattle(battle)
  self.pushedBattle = battle
end
function OverworldController:afterBattle(result, battle)
  self.afterBattleResult = result
  self.afterBattleBattle = battle
end

local PikachuFollower = {
  update = function() end,
  onMapEntered = function() end,
}

local NPC = {}
function NPC.new(_, _, definition)
  return {
    cellX = definition.x,
    cellY = definition.y,
  }
end

package.preload["src.core.Game"] = function() return Game end
package.preload["src.battle.BattleState"] = function() return BattleState end
package.preload["src.world.OverworldController"] = function() return OverworldController end
package.preload["src.world.PikachuFollower"] = function() return PikachuFollower end
package.preload["src.world.NPC"] = function() return NPC end
package.preload["src.world.Collision"] = function()
  return { occupied = function() return false end }
end
package.preload["src.render.Assets"] = function() return {} end
package.preload["test_mod.spawns.species_database"] = function()
  return {
    EXCLUDED_LEGENDARIES = {},
    getPoolForMap = function() return { "CATERPIE" } end,
    isWildMap = function() return true end,
    getTargetCount = function() return 1 end,
  }
end

local now = 0
love = {
  timer = {
    getTime = function()
      now = now + 3
      return now
    end,
  },
}

local randomValues = { 1, 3, 0, 1, 0 }
local randomIndex = 0
math.random = function(low, high)
  randomIndex = randomIndex + 1
  local value = assert(randomValues[randomIndex], "unexpected random call")
  assert(value >= low and value <= high, "random fixture is outside requested range")
  return value
end

local mod = {
  path = "test_mod",
  content = {
    sprites = {
      register = function() end,
    },
  },
  hooks = {
    wrap = function() end,
  },
  log = {
    warn = function() end,
    error = function() end,
    info = function() end,
  },
}

local initialize = assert(dofile(modFile))
initialize(mod)

local world = setmetatable({
  map = {
    id = "TEST_MAP",
    widthCells = 20,
    heightCells = 20,
    inBounds = function() return true end,
    isWalkableCell = function() return true end,
    isGrassCell = function() return true end,
  },
  player = { cellX = 0, cellY = 0 },
  npcs = {},
  entities = {},
}, { __index = OverworldController })

OverworldController.update(world, 0.016)
assert(#world.npcs == 1, "test setup failed to spawn a visible encounter")

world.player.cellX = world.npcs[1].cellX
world.player.cellY = world.npcs[1].cellY
OverworldController.update(world, 0.016)

local battle = assert(world.pushedBattle,
  "visible encounter bypassed OverworldController:pushBattle")
assert(type(battle.onFinish) == "function",
  "visible encounter did not install the post-battle callback")

battle.onFinish("win")
assert(world.afterBattleResult == "win",
  "battle result did not reach OverworldController:afterBattle")
assert(world.afterBattleBattle == battle,
  "afterBattle did not receive the completed battle and its leveledUp set")

print("PASS: visible encounters return through afterBattle for evolution checks")
