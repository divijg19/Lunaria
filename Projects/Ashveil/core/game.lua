local Map = require("core.map")
local Camera = require("Engine.camera.camera")
local Transition = require("Engine.runtime.transition")
local SceneManager = require("Engine.runtime.scene_manager")

local Compositions = require("world.compositions")
local movement = require("systems.movement")
local combat_system = require("systems.combat")
local ai = require("systems.ai")

local Game = {}

function Game:new()
	local map, rooms = Map.create(80, 80)

	local spawn = rooms[1].center

	local obj = {
		map = map,
		rooms = rooms,

		player = {
			x = spawn.x,
			y = spawn.y,
			hp = 10,
		},

		enemies = {},

		props = {},

		scene = SceneManager:new("explore"),

		camera = Camera:new(),

		combat = nil,

		transition = Transition:new(0.6),

		log = "Welcome to Ashveil.",

		is_game_over = false,
	}

	-- place enemies in random rooms
	for i = 2, #rooms do
		local room = rooms[i]

		table.insert(obj.enemies, {
			x = room.center.x,
			y = room.center.y,
			hp = 3,
		})
	end

	-- ========================================
	-- Environmental Composition
	-- ========================================

	for i = 2, #rooms do
		local room = rooms[i]

		if room.type == "shrine" then
			Compositions.shrine(
				room,
				obj.props
			)

		elseif room.type == "crypt" then
			Compositions.crypt(
				room,
				obj.props
			)

		elseif room.type == "arena" then
			Compositions.arena(
				room,
				obj.props
			)

		elseif room.type == "ruin" then
			Compositions.ruin(
				room,
				obj.props
			)

		elseif room.type == "hall" then
			Compositions.hall(
				room,
				obj.props
			)
		end
	end

	setmetatable(obj, self)
	self.__index = self

	return obj
end

function Game:update(action)
	if self.is_game_over then
		return
	end

	self.log = ""

	if self.scene:is("explore") then
		self:update_explore(action)
	elseif self.scene:is("transition") then
		self:update_transition()
	elseif self.scene:is("combat") then
		self:update_combat(action)
	end

	if self.player.hp <= 0 then
		self.is_game_over = true
		self.log = "You died in the Veil."
	end
end

-- =========================
-- EXPLORE
-- =========================

function Game:update_explore(action)
	self:player_turn(action)
	self:world_turn()
end

function Game:player_turn(action)
	if not action then
		return
	end

	local nx, ny = movement.player(self, action)

	if not nx then
		return
	end

	local enemy = self:get_enemy_at(nx, ny)

	if enemy then
		self:start_combat(enemy)
		return
	end

	self.player.x = nx
	self.player.y = ny
end

function Game:world_turn()
	for i = #self.enemies, 1, -1 do
		local e = self.enemies[i]

		if e.hp <= 0 then
			table.remove(self.enemies, i)
		else
			local before_hp = self.player.hp

			ai.enemy_turn(self, e)

			if self.player.hp < before_hp then
				self.log = "Enemy hit you."
			end
		end
	end
end

-- =========================
-- COMBAT
-- =========================

function Game:start_combat(enemy)
	self.scene:set("transition")

	self.transition:start({
		enemy = enemy,
	})

	self.log = "A Veil stirs..."
end

function Game:update_transition()
	local finished =
		self.transition:update(
			1 / 60
		)

	if finished then
		self.scene:set("combat")

		self.combat = {
			enemy =
				self.transition.data.enemy,

			player_hp =
				self.player.hp,

			enemy_hp =
				self.transition.data.enemy.hp,
		}

		self.log =
			"The battle begins!"
	end
end

function Game:update_combat(action)
	if not action then
		return
	end

	local c = self.combat

	if action == "attack" then
		c.enemy_hp = c.enemy_hp - 1

		self.log = "You strike the Veilbeast."

		if c.enemy_hp <= 0 then
			self:exit_combat(true)
			return
		end

		c.player_hp = c.player_hp - 1

		if c.player_hp <= 0 then
			self.player.hp = 0
			self.is_game_over = true
			self.log = "You were slain."
			return
		end
	elseif action == "guard" then
		self.log = "You brace for impact."
	elseif action == "skill" then
		self.log = "No skills learned yet."
	elseif action == "flee" then
		self:exit_combat(false)
		self.log = "You fled the encounter."
	end
end

function Game:exit_combat(player_won)
	local c = self.combat

	if player_won then
		c.enemy.hp = 0
	end

	self.player.hp = c.player_hp

	self.combat = nil

	self.scene:set("explore")
end

-- =========================
-- HELPERS
-- =========================

function Game:get_enemy_at(x, y)
	for _, e in ipairs(self.enemies) do
		if e.x == x and e.y == y then
			return e
		end
	end

	return nil
end

-- =========================
-- DRAW STATE
-- =========================

function Game:get_draw_data()
	return {
		map = self.map,
		rooms = self.rooms,

		player = self.player,
		enemies = self.enemies,
		props = self.props,

		camera = self.camera,

		combat = self.combat,

		transition = self.transition,

		log = self.log,

		scene = self.scene,

		is_game_over = self.is_game_over,
	}
end

return Game
