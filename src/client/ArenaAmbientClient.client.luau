--[[
	ArenaAmbientClient.client.luau  (AI 3)
	Spins and bobs anything tagged "ArenaAnimated" (attributes SpinSpeed deg/s, BobHeight, BobSpeed, Phase).
	Runs per client on RenderStepped; purely cosmetic. Re-written to the described behaviour (the user's original
	script text was not available), so compare with the original if you have it.
	STATUS: UNTESTED.
]]
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local items = {} -- [instance] = {base = CFrame}
local function add(inst)
	if inst:IsA("BasePart") then
		items[inst] = inst.CFrame
	elseif inst:IsA("Model") then
		items[inst] = inst:GetPivot()
	end
end
for _, i in CollectionService:GetTagged("ArenaAnimated") do
	add(i)
end
CollectionService:GetInstanceAddedSignal("ArenaAnimated"):Connect(add)
CollectionService:GetInstanceRemovedSignal("ArenaAnimated"):Connect(function(i)
	items[i] = nil
end)

local t0 = os.clock()
RunService.RenderStepped:Connect(function()
	local t = os.clock() - t0
	for inst, base in items do
		if not inst.Parent then
			items[inst] = nil
			continue
		end
		local spin = inst:GetAttribute("SpinSpeed") or 0
		local bob = inst:GetAttribute("BobHeight") or 0
		local speed = inst:GetAttribute("BobSpeed") or 1
		local phase = inst:GetAttribute("Phase") or 0
		local cf = base * CFrame.Angles(0, math.rad(spin * t), 0) + Vector3.new(0, math.sin(t * speed + phase) * bob, 0)
		if inst:IsA("Model") then
			inst:PivotTo(cf)
		else
			inst.CFrame = cf
		end
	end
end)
