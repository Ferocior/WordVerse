--[[
	ArenaV5Runner.server.luau  (AI 3 — TEST/VIEW ONLY)
	Builds the Celestial Colosseum (ArenaBuilder = user's v4 recoloured) with the craterable floor, and enables the
	click-to-blast test controls (use with Stage3TestClient: left click small, right click big, R reset).
	Floor (r 20-85) is voxel-destructible; everything else except the ground is converted by StructureConverter.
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

local StructureGraph = require(Destruction:WaitForChild("StructureGraph"))
local StructureConverter = require(Destruction:WaitForChild("StructureConverter"))

local manager = DestructionManager.new({ floor = info.floor })
local graph = StructureGraph.new({ arena = info.floor, parent = workspace, name = "ArenaStructures" })
local t0 = os.clock()
local cs = StructureConverter.convert(info.arena, graph)
print(`MEASURED convert: {string.format("%.2f", os.clock() - t0)}s components={cs.components} static={cs.static} decor={cs.decorAttached} waterfalls={cs.waterfalls} supportsBelow={cs.supportsBelow} weak={cs.supportsWeak} orphans={cs.orphans}`)
local falling = graph:finalize()
print(`MEASURED components that would fall at start (should be 0): {#falling}`)
manager:addGraph(graph)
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
