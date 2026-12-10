--!nonstrict
-- Savaş durumu: bir karakter/düşman "savaşta" mı?
-- Kafa üstü can barları (client/UI/HealthBars) bunu okur.
--
-- Server'dan (ör. kılıç vuruşu, düşman saldırısı, aggro):
--   local CombatState = require(ReplicatedStorage.Shared.CombatState)
--   CombatState.Mark(attackerModel)          -- 5 sn savaşta say
--   CombatState.Mark(enemyModel, 8)          -- 8 sn
--   CombatState.Damage(targetModel, 10, attackerModel) -- hasar ver + iki tarafı da işaretle
--
-- Attribute'lar modele yazılır, böylece tüm client'lar görür:
--   CombatUntil (number, workspace:GetServerTimeNow() cinsinden)
--   InCombat    (bool, istenirse elle true tutulabilir: ör. boss arenası)

local CombatState = {}

CombatState.DEFAULT_SECONDS = 5

function CombatState.Mark(model: Instance?, seconds: number?)
	if not model then
		return
	end
	local untilT = workspace:GetServerTimeNow() + (seconds or CombatState.DEFAULT_SECONDS)
	local cur = model:GetAttribute("CombatUntil")
	if typeof(cur) ~= "number" or cur < untilT then
		model:SetAttribute("CombatUntil", untilT)
	end
end

function CombatState.IsInCombat(model: Instance?): boolean
	if not model then
		return false
	end
	if model:GetAttribute("InCombat") == true then
		return true
	end
	local untilT = model:GetAttribute("CombatUntil")
	return typeof(untilT) == "number" and untilT > workspace:GetServerTimeNow()
end

-- Hasar defteri (server): her vuruşta, can düşmeden ÖNCE çağrılır (hedef, gerçekten düşecek can, saldıran).
-- EnemyService doldurur (boss sandığını kimin hak ettiği).
CombatState.OnDamage = nil :: ((Model, number, Model?) -> ())?

-- Hasar ver (server). Hedefi ve saldıranı savaşta işaretler.
function CombatState.Damage(target: Model, amount: number, attacker: Model?)
	local hum = target and target:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	CombatState.Mark(target)
	CombatState.Mark(attacker)
	if CombatState.OnDamage then
		CombatState.OnDamage(target, math.min(amount, hum.Health), attacker)
	end
	hum:TakeDamage(amount)
end

return CombatState
