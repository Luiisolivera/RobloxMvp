--!strict
-- Dos formas con una sola progresión. Cada efecto pertenece al jugador y a la sala que lo creó.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local AbilityMath = require(Shared:WaitForChild("AbilityMath"))
local CombatFolder = script.Parent.Parent
local KitTypes = require(CombatFolder:WaitForChild("KitTypes"))
local CombatUtil = require(CombatFolder:WaitForChild("CombatUtil"))

type Context = KitTypes.CastContext
type Effect = { Rank: Types.AbilityRankDef, EndsAt: number }
type State = {
	Context: Context,
	Stacks: number,
	Effects: { [string]: Effect },
}

local Kit: KitTypes.CharacterKit = {}
local states: { [Player]: State } = {}
local random = Random.new()

local function getState(ctx: Context): State
	local st = states[ctx.Player]
	if not st then
		st = { Context = ctx, Stacks = 0, Effects = {} }
		states[ctx.Player] = st
	end
	st.Context = ctx
	return st
end

local function isCurrent(st: State): boolean
	local ctx = st.Context
	return states[ctx.Player] == st and ctx.IsActive()
end

local function emit(ctx: Context, action: string, data: { [string]: any })
	data.Action = action
	data.Character = ctx.Character
	data.CasterUserId = ctx.Player.UserId
	data.CastId = ctx.CastId
	ctx.FireEffect("Vessel", data)
end

local function passiveBonus(st: State): number
	local innate = st.Context.CharDef.Innate
	return st.Stacks * (if innate then innate.BonusPerStack or 0 else 0)
end

local function attackBonus(st: State): number
	local flash = st.Effects.Flash
	return passiveBonus(st) + (if flash then flash.Rank.PowerBoost or 0 else 0)
end

-- La escala se revierte sobre el máximo actual para conservar mejoras recibidas durante la forma.
local function setHealthScale(humanoid: Humanoid, scale: number)
	local old = (humanoid:GetAttribute("MaxHealthScale") :: number?) or 1
	if scale == old then
		return
	end
	local maximum = humanoid.MaxHealth
	local ratio = math.clamp(humanoid.Health / math.max(maximum, 1), 0, 1)
	humanoid:SetAttribute("MaxHealthScale", if scale == 1 then nil else scale)
	humanoid.MaxHealth = maximum * scale / old
	if ratio > 0 and humanoid.Health > 0 then
		humanoid.Health = humanoid.MaxHealth * ratio
	end
end

local function sync(st: State, endRun: boolean)
	local ctx = st.Context
	local effects = st.Effects
	local defense = passiveBonus(st)
	for _, effect in pairs(effects) do
		defense += effect.Rank.DefenseBoost or 0
	end
	local possession = effects.Possession
	local flash, guard, shrine = effects.Flash, effects.Guard, effects.Shrine
	local player = ctx.Player
	player:SetAttribute("VesselStacks", if endRun then nil else st.Stacks)
	player:SetAttribute("VesselPowerBonus", if endRun then nil else attackBonus(st))
	player:SetAttribute("ManaRegenBoost", if flash then flash.Rank.ManaRegenBoost else nil)
	player:SetAttribute("VesselFlashEnd", if flash then flash.EndsAt else nil)
	player:SetAttribute("VesselGuardEnd", if guard then guard.EndsAt else nil)
	player:SetAttribute("VesselPossessionEnd", if possession then possession.EndsAt else nil)
	player:SetAttribute("VesselShrineEnd", if shrine then shrine.EndsAt else nil)
	ctx.Humanoid:SetAttribute("DefenseBonus", if defense > 0 then defense else nil)
	setHealthScale(ctx.Humanoid, if possession then possession.Rank.MaxHealthScale or 1 else 1)
	local stance = if possession then "Possessed" else "Melee"
	if not endRun and ctx.GetWeaponStance() ~= stance then
		ctx.SetWeaponStance(stance)
	end
end

local function removeEffect(st: State, key: string)
	if not st.Effects[key] then
		return
	end
	st.Effects[key] = nil
	if key == "Possession" then
		st.Effects.Shrine = nil
	end
	if key ~= "Flash" then
		emit(st.Context, "End", { Effect = key })
	end
end

local function startEffect(st: State, key: string, rank: Types.AbilityRankDef, duration: number)
	local effect = { Rank = rank, EndsAt = workspace:GetServerTimeNow() + duration }
	st.Effects[key] = effect
	sync(st, false)
	if key ~= "Flash" then
		emit(st.Context, "Start", { Effect = key, EndsAt = effect.EndsAt })
	end
	task.delay(duration, function()
		-- Un temporizador anterior nunca puede quitar una renovación ni afectar a una partida nueva.
		if states[st.Context.Player] ~= st or st.Effects[key] ~= effect then
			return
		end
		removeEffect(st, key)
		sync(st, false)
	end)
end

function Kit.Reset(player: Player, endRun: boolean)
	local st = states[player]
	if not st then
		return
	end
	table.clear(st.Effects)
	emit(st.Context, "Reset", {})
	if endRun then
		st.Stacks = 0
		states[player] = nil
	else
		-- Una sala nueva conserva las cargas, pero invalida los golpes y proyectiles de la anterior.
		states[player] = { Context = st.Context, Stacks = st.Stacks, Effects = {} }
	end
	sync(st, endRun)
end

local function validRoot(enemy: Model): BasePart?
	if not CombatUtil.IsAlive(enemy) or enemy:GetAttribute("Invulnerable") == true
		or enemy:GetAttribute("VaelInvulnerable") == true or enemy:GetAttribute("VorakInvulnerable") == true
		or enemy:FindFirstChildOfClass("ForceField") then
		return nil
	end
	local root = CombatUtil.GetRoot(enemy)
	if root and CombatUtil.IsInsideArena(root.Position) then
		return root
	end
	return nil
end

-- Los puños sólo alcanzan al enemigo más próximo del arco frontal. El cálculo usa el plano del mapa.
local function punch(ctx: Context, reach: number): Model?
	local origin = ctx.Root.Position
	local endpoint = origin + ctx.AimDirection * reach
	local nearest: Model? = nil
	local best = math.huge
	for _, enemy in ipairs(ctx.GetEnemies()) do
		local root = validRoot(enemy)
		if root then
			local delta = CombatUtil.Flat(root.Position - origin)
			local distance = delta.Magnitude
			local radius = reach + (if CombatUtil.IsBoss(enemy) then CombatUtil.BOSS_HIT_BONUS else 0)
			if distance <= radius and distance < best and delta:Dot(ctx.AimDirection) >= distance * 0.45 then
				nearest, best = enemy, distance
				endpoint = root.Position
			end
		end
	end
	-- La estela termina en el blanco real o marca el límite del golpe si se falla.
	emit(ctx, "Punch", { Origin = origin, Direction = ctx.AimDirection, Position = endpoint })
	return nearest
end

local function hit(ctx: Context, target: Model, damage: number, action: string): Vector3?
	local root = validRoot(target)
	if not root then
		return nil
	end
	local position = root.Position
	if not ctx.DealDamage(target, damage) then
		return nil
	end
	emit(ctx, action, { Position = position, Direction = ctx.AimDirection })
	return position
end

local function tryFlash(ctx: Context, st: State, position: Vector3)
	local rank = ctx.GetAbilityRank("Passive")
	if rank <= 0 or not isCurrent(st) then
		return
	end
	local rd = AbilityMath.GetEffectiveRank(ctx.CharDef.Passive, rank, ctx.HasAugment)
	if random:NextNumber() >= (rd.ProcChance or 0) then
		return
	end
	local innate = ctx.CharDef.Innate
	if not innate then
		return
	end
	st.Stacks = math.min(st.Stacks + 1, innate.MaxStacks or 0)
	startEffect(st, "Flash", rd, rd.Duration or 2)
	emit(ctx, "Flash", { Position = position })
end

local function attackDamage(ctx: Context, st: State, ratio: number): number
	-- El servicio ya aplicó nivel e ítems. Se redondea una sola vez al terminar el golpe.
	return math.max(1, math.floor(ctx.GetBasicAttackDamage() * (1 + attackBonus(st)) * ratio + 0.5))
end

-- Relicario sustituye al proyectil. Copiar la lista evita saltar enemigos al retirarlos por muerte.
local function strikeRoom(ctx: Context, st: State, damage: number)
	local seen: { [Model]: boolean } = {}
	local positions: { Vector3 } = {}
	for _, enemy in ipairs(table.clone(ctx.GetEnemies())) do
		if states[ctx.Player] ~= st then
			break
		end
		if not seen[enemy] then
			seen[enemy] = true
			local root = validRoot(enemy)
			if root then
				local position = root.Position
				if ctx.DealDamage(enemy, damage) then
					table.insert(positions, position)
				end
			end
		end
	end
	emit(ctx, "RoomCut", { Positions = positions, Direction = ctx.AimDirection })
end

local function cut(ctx: Context, st: State, damage: number, range: number, radius: number, speed: number, piercing: boolean)
	local form = st.Effects.Possession
	if not form then
		return
	end
	local shrine = st.Effects.Shrine
	if shrine and workspace:GetServerTimeNow() < shrine.EndsAt then
		strikeRoom(ctx, st, damage)
		return
	end

	local origin, dir = ctx.Root.Position, ctx.AimDirection
	emit(ctx, "Cut", { Origin = origin, Direction = dir, Range = range, Speed = speed, Radius = radius })
	local seen: { [Model]: boolean } = {}
	local previous = 0
	local stop = CombatUtil.SimulateProjectile(origin, dir, speed, range, function(pos: Vector3): boolean
		if not isCurrent(st) or st.Effects.Possession ~= form then
			return true
		end
		-- Barrido entre fotogramas. Un salto de tiempo no atraviesa un enemigo sin comprobarlo.
		local traveled = (pos - origin).Magnitude
		local closest: Model? = nil
		local first = math.huge
		for _, enemy in ipairs(table.clone(ctx.GetEnemies())) do
			if states[ctx.Player] ~= st then
				return true
			end
			if seen[enemy] then
				continue
			end
			local root = validRoot(enemy)
			if not root then
				continue
			end
			local delta = CombatUtil.Flat(root.Position - origin)
			local along = delta:Dot(dir)
			local width = radius + (if CombatUtil.IsBoss(enemy) then CombatUtil.BOSS_HIT_BONUS else 0)
			if along >= 0 and along <= range and (delta - dir * math.clamp(along, previous, traveled)).Magnitude <= width then
				if piercing then
					seen[enemy] = true
					hit(ctx, enemy, damage, "Slice")
				elseif along < first then
					closest, first = enemy, along
				end
			end
		end
		previous = traveled
		if closest then
			return hit(ctx, closest, damage, "Slice") ~= nil
		end
		return false
	end)
	emit(ctx, "CutEnd", { Position = stop })
end

function Kit.BasicAttack(ctx: Context)
	local st = getState(ctx)
	local stance = ctx.GetWeaponStance()
	local basic = AbilityMath.GetBasicAttack(ctx.CharDef, stance)
	ctx.FireEffect("AttackMotion", { Character = ctx.Character, Direction = ctx.AimDirection })
	if stance == "Possessed" then
		local rank = ctx.GetAbilityRank("Passive")
		local passive = AbilityMath.GetAbility(ctx.CharDef, "Passive", stance)
		local ratio = if rank > 0 then AbilityMath.GetRankDef(passive, rank).AttackRatio or 1 else 1
		cut(ctx, st, attackDamage(ctx, st, ratio), basic.Range, basic.HitRadius, basic.ProjectileSpeed, false)
		return
	end
	local enemy = punch(ctx, basic.Range)
	if enemy then
		local position = hit(ctx, enemy, attackDamage(ctx, st, 1), "Strike")
		if position then
			tryFlash(ctx, st, position)
		end
	end
end

function Kit.Skill1(ctx: Context)
	local st = getState(ctx)
	local rd = ctx.RankDef
	local damage = attackDamage(ctx, st, rd.AttackRatio or 1)
	if ctx.AbilityId == "VesselSlash" then
		cut(ctx, st, damage, rd.Range or 50, rd.Radius or 3.5, rd.ProjectileSpeed or 130, true)
		return
	end
	local target = punch(ctx, rd.Range or AbilityMath.GetBasicAttack(ctx.CharDef).Range)
	if target and hit(ctx, target, damage, "Strike") then
		task.delay(rd.EchoDelay or 0.25, function()
			-- La descarga queda adherida al primer objetivo. No busca otro si muere o sale de la sala.
			if ctx.IsActive() and states[ctx.Player] == st and table.find(ctx.GetEnemies(), target) then
				hit(ctx, target, math.floor(damage * (rd.EchoMultiplier or 1) + 0.5), "Echo")
			end
		end)
	end
end

function Kit.Skill2(ctx: Context)
	local st = getState(ctx)
	local rd = ctx.RankDef
	if ctx.AbilityId == "VesselShrine" then
		local form = st.Effects.Possession
		if form then
			local remaining = form.EndsAt - workspace:GetServerTimeNow()
			startEffect(st, "Shrine", rd, math.clamp(remaining, 0, rd.Duration or 7))
		end
	else
		startEffect(st, "Guard", rd, rd.Duration or 10)
	end
end

function Kit.Ultimate(ctx: Context)
	local st = getState(ctx)
	removeEffect(st, "Guard")
	removeEffect(st, "Flash")
	startEffect(st, "Possession", ctx.RankDef, ctx.RankDef.Duration or 15)
end

return Kit
