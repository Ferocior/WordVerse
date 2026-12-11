--[[
	Stage3TestClient.client.luau  (AI 3 — TEST ONLY)
	Place as a LocalScript in StarterPlayer > StarterPlayerScripts.
	Left click / tap = small blast, right click = big blast, R = reset arena.
	Sends only the aim point; the server (Stage3PrototypeTest) validates, clamps and rate-limits.
	STATUS: UNTESTED.
]]
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("WV_TestBlast")
local cam = workspace.CurrentCamera

local gui = Instance.new("ScreenGui")
gui.Name = "WVTestHint"
gui.ResetOnSpawn = false
local label = Instance.new("TextLabel")
label.Size = UDim2.new(0, 420, 0, 28)
label.Position = UDim2.new(0.5, -210, 0, 8)
label.BackgroundTransparency = 0.4
label.BackgroundColor3 = Color3.new(0, 0, 0)
label.TextColor3 = Color3.new(1, 1, 1)
label.TextSize = 16
label.Text = "Click: small blast | Right-click: big blast | R: reset"
label.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui")

local function aim(ray: Ray)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	local res = workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
	return res and res.Position
end

UIS.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local kind, ray
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
		kind = if input.UserInputType == Enum.UserInputType.MouseButton1 then "small" else "big"
		local m = UIS:GetMouseLocation()
		ray = cam:ViewportPointToRay(m.X, m.Y)
	elseif input.UserInputType == Enum.UserInputType.Touch then
		kind = "small"
		ray = cam:ScreenPointToRay(input.Position.X, input.Position.Y)
	elseif input.KeyCode == Enum.KeyCode.R then
		remote:FireServer("reset", cam.CFrame.Position)
		return
	end
	if kind and ray then
		local pos = aim(ray)
		if pos then
			remote:FireServer(kind, pos)
		end
	end
end)
