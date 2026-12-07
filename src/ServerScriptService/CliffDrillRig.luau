--!strict
-- Fixed hardware shared by all players. Each client supplies its own cable and bit.
local CliffDrillRig = {}

function CliffDrillRig.ensure(site: Instance)
	if site:FindFirstChild("CliffDrillRig") then
		return
	end

	local earth = site:FindFirstChild("EarthColumn")
	local grass = earth and earth:FindFirstChild("GrassCap")
	local strip = site:FindFirstChild("YellowLaunchStrip")
	if not grass or not grass:IsA("BasePart") or not strip or not strip:IsA("BasePart") then
		return
	end

	local rig = Instance.new("Model")
	rig.Name = "CliffDrillRig"
	rig.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local deck = grass.Position.Y + grass.Size.Y / 2
	local lip = grass.Position.Z + grass.Size.Z / 2
	local origin = Vector3.new(grass.Position.X, deck, lip)
	local frame = Color3.fromRGB(40, 47, 61)
	local steel = Color3.fromRGB(83, 95, 112)
	local yellow = Color3.fromRGB(252, 194, 32)
	local blue = Color3.fromRGB(43, 96, 174)

	local function part(name: string, size: Vector3, offset: Vector3, color: Color3, parent: Instance?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Position = origin + offset
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Parent = parent or rig
		return p
	end

	local function brace(name: string, a: Vector3, b: Vector3, width: number, height: number, color: Color3)
		local p = part(name, Vector3.new(width, height, (b - a).Magnitude), (a + b) / 2, color)
		p.CFrame = CFrame.lookAt(origin + (a + b) / 2, origin + b)
	end

	local foundation = part("Foundation", Vector3.new(8.5, 0.75, 7.5), Vector3.new(0, 0.45, -5.6), frame)
	rig.PrimaryPart = foundation
	part("Mount", Vector3.new(6.4, 1.1, 5.8), Vector3.new(0, 1.35, -5.8), steel)
	part("WinchHousing", Vector3.new(5.5, 5.2, 4.7), Vector3.new(0, 4.4, -6.3), frame)
	part("ServicePanel", Vector3.new(3.9, 2.7, 0.17), Vector3.new(0, 4.15, -8.72), blue)
	for _, x in {-3.55, 3.55} do
		for _, z in {-8.4, -2.95} do
			part("AnchorBolt", Vector3.new(0.48, 0.22, 0.48), Vector3.new(x, 0.94, z), steel)
		end
	end

	for _, x in {-2.65, 2.65} do
		brace("TowerUpright", Vector3.new(x, 1.6, -7.7), Vector3.new(x, 14.8, -5.8), 1.34, 1.2, frame)
		brace("TowerBrace", Vector3.new(x, 1.5, -3.3), Vector3.new(x, 12.8, -5.9), 0.9, 0.9, steel)
		brace("BoomRail", Vector3.new(x, 14.5, -6.8), Vector3.new(x, 15.9, 9.45), 1.12, 1.15, yellow)
		brace("BoomSupport", Vector3.new(x, 7.2, -5.1), Vector3.new(x, 14.95, 3.7), 0.87, 0.9, frame)
	end
	for _, z in {-5.2, 2.35, 8.15} do
		part("Crossmember", Vector3.new(5.5, 0.75, 0.85), Vector3.new(0, 14.5 + (z + 6.8) * 1.4 / 16.25, z), frame)
	end

	local head = part("PulleyMount", Vector3.new(6.1, 0.52, 3.3), Vector3.new(0, 17.35, 8.2), frame)
	local payout = Instance.new("Attachment")
	payout.Name = "CableExit"
	payout.Position = Vector3.new(0, -3.25, 0)
	payout.Parent = head

	local wheel = Instance.new("Model")
	wheel.Name = "Pulley"
	wheel.Parent = rig
	local axle = part("Axle", Vector3.new(5.5, 0.62, 0.62), Vector3.new(0, 15.9, 8.2), steel, wheel)
	axle.Shape = Enum.PartType.Cylinder
	wheel.PrimaryPart = axle
	local drum = part("CableDrum", Vector3.new(2.25, 2.65, 2.65), Vector3.new(0, 15.9, 8.2), frame, wheel)
	drum.Shape = Enum.PartType.Cylinder
	for _, x in {-1.18, 1.18} do
		local rim = part("PulleyRim", Vector3.new(0.28, 3.25, 3.25), Vector3.new(x, 15.9, 8.2), blue, wheel)
		rim.Shape = Enum.PartType.Cylinder
		for _, angle in {0, math.pi / 3, 2 * math.pi / 3} do
			local spoke = part("PulleySpoke", Vector3.new(0.12, 2.72, 0.2), Vector3.new(x * 1.17, 15.9, 8.2), steel, wheel)
			spoke.CFrame *= CFrame.Angles(angle, 0, 0)
		end
	end

	-- Keep the open-bottom loading housing clear of the drill's vertical axis.
	for _, x in {-3.18, 3.18} do
		part("HousingCheek", Vector3.new(0.44, 2.3, 3.05), Vector3.new(x, 15.25, 8.2), frame)
	end

	rig.Parent = site
end

return CliffDrillRig