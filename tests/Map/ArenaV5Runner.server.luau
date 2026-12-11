--[[
	ArenaV5Runner.server.luau  (AI 3 — TEST/VIEW ONLY)
	Builds the Celestial Colosseum (ArenaBuilder = user's v4 recoloured) with the craterable floor, and enables the
	click-to-blast test controls (use with Stage3TestClient: left click small, right click big, R reset).
	At this step only the FLOOR (r 20-85) is destructible; everything else is static until StructureConverter lands.
	STATUS: UNTESTED.
]]
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Destruction = ServerScriptService:WaitForChild("Destruction")
local DestructionManager = require(Destruction:WaitForChild("DestructionManager"))
local ArenaBuilder = require(ServerScriptService:WaitForChild("Map"):WaitForChild("ArenaBuilder"))

local info = ArenaBuilder.build({})
print(`MEASURED ArenaBuilder objects: {info.partCount}`)
if not info.floor then
	warn("[ArenaV5] Destruction modules missing: floor is a static fallback disc")
	return
end
print(`MEASURED floor tile cells: {info.floorInfo.tileCells}, floor Parts: {info.floorInfo.parts}`)

local manager = DestructionManager.new({ floor = info.floor })
for _, pad in info.pads do
	manager:addProtectedSphere(pad.Position, pad:GetAttribute("ProtectionRadius") or 14)
end
_G.WVArena = { manager = manager, info = info }

local remote = Instance.new("RemoteEvent")
remote.Name = "WV_TestBlast"
remote.Parent = ReplicatedStorage
local last, busy = {}, false
remote.OnServerEvent:Connect(function(player, kind, pos)
	if type(kind) ~= "string" or typeof(pos) ~= "Vector3" or pos.X ~= pos.X or pos.Y ~= pos.Y or pos.Z ~= pos.Z then
		return
	end
	local now = os.clock()
	if now - (last[player] or 0) < 0.25 then
		return
	end
	last[player] = now
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or (root.Position - pos).Magnitude > 500 then
		return
	end
	if kind == "reset" then
		if not busy then
			busy = true
			manager:reset()
			busy = false
		end
	elseif kind == "small" then
		manager:explode(pos, 8, 150, "Blast", player)
	elseif kind == "big" then
		manager:explode(pos, 20, 400, "Blast", player)
	end
end)
Players.PlayerRemoving:Connect(function(pl)
	last[pl] = nil
end)
print("[ArenaV5] ready: left click = small blast, right click = big blast, R = reset")
