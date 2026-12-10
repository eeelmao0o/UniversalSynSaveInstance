-- Laporan Asset
-- Lists every asset ID the place uses (meshes, unions, textures, sounds, ...), looks up who owns each one,
-- and flags assets that are NOT owned by the game's owner (user or group). Those are the ones that show
-- "User is not authorized to access Asset" in Studio and need permission or a re-upload under the group.
-- Run in-game with an executor, or from Studio's command bar.

local VERSION = "1.1"
local EMBED_PARENT = ... -- optional: a Frame to draw into (used by menu.luau); nil = own window
local MAX_ROWS = 400 -- rows drawn at once (use search/filter to narrow down)
local USE_UGC_FALLBACK = true -- read hidden properties (union AssetId) through UGCValidationService when needed

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local UserInputService = game:GetService("UserInputService")

local env = (getgenv and getgenv()) or _G
local STATE_KEY = EMBED_PARENT and "__ASSET_REPORT_EMBED" or "__ASSET_REPORT"
if env[STATE_KEY] and env[STATE_KEY].close then
	pcall(env[STATE_KEY].close)
end
local state = { alive = true, scanId = 0 }
env[STATE_KEY] = state

--------------------------------------------------------------------------------
-- Reading asset IDs
--------------------------------------------------------------------------------

local GHP = gethiddenproperty -- executor global; nil in Studio
local UGC
pcall(function()
	UGC = game:GetService("UGCValidationService")
end)

local PROPS = {
	{ "MeshPart", "Mesh", { "MeshId", "TextureID" } },
	{ "PartOperation", "Union", { "AssetId" } },
	{ "FileMesh", "Mesh", { "MeshId", "TextureId" } },
	{ "Decal", "Gambar", { "Texture" } },
	{ "SurfaceAppearance", "Tekstur", { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" } },
	{ "MaterialVariant", "Tekstur", { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" } },
	{ "Sound", "Suara", { "SoundId" } },
	{ "Animation", "Animasi", { "AnimationId" } },
	{ "ParticleEmitter", "Efek", { "Texture" } },
	{ "Beam", "Efek", { "Texture" } },
	{ "Trail", "Efek", { "Texture" } },
	{ "ImageLabel", "UI", { "Image" } },
	{ "ImageButton", "UI", { "Image", "HoverImage", "PressedImage" } },
	{ "Sky", "Langit", { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp", "SunTextureId", "MoonTextureId" } },
	{ "Shirt", "Pakaian", { "ShirtTemplate" } },
	{ "Pants", "Pakaian", { "PantsTemplate" } },
	{ "ShirtGraphic", "Pakaian", { "Graphic" } },
	{ "VideoFrame", "Video", { "Video" } },
	{ "Tool", "Ikon", { "TextureId" } },
}

local function toId(v)
	if typeof(v) == "Content" then
		v = v.Uri
	end
	if type(v) == "number" then
		return v > 0 and v or nil
	end
	if type(v) ~= "string" or v == "" then
		return nil
	end
	local id = v:match("^rbxassetid://(%d+)") or v:match("[?&][iI][dD]=(%d+)") or v:match("^(%d+)$")
	return id and tonumber(id)
end

local function isEmpty(v)
	return v == nil or v == "" or v == 0 or (typeof(v) == "Content" and v.Uri == nil)
end

-- returns value, readable(bool)
local function readProp(inst, prop)
	local ok, v = pcall(function()
		return inst[prop]
	end)
	if ok and not isEmpty(v) then
		return v, true
	end
	local readable = ok
	if GHP then
		local ok2, v2 = pcall(GHP, inst, prop)
		if ok2 and not isEmpty(v2) then
			return v2, true
		end
		readable = readable or ok2
	end
	if USE_UGC_FALLBACK and UGC then
		local ok3, v3 = pcall(function()
			return UGC:GetPropertyValue(inst, prop)
		end)
		if ok3 and not isEmpty(v3) then
			return v3, true
		end
	end
	return nil, readable
end

local function fullName(inst)
	local ok, n = pcall(inst.GetFullName, inst)
	return ok and n or "?"
end

--------------------------------------------------------------------------------
-- Game owner
--------------------------------------------------------------------------------

local OWNER = { type = "?", id = game.CreatorId, name = "?" }
if game.CreatorType == Enum.CreatorType.Group then
	OWNER.type = "Group"
	pcall(function()
		OWNER.name = game:GetService("GroupService"):GetGroupInfoAsync(game.CreatorId).Name
	end)
else
	OWNER.type = "User"
	pcall(function()
		OWNER.name = Players:GetNameFromUserIdAsync(game.CreatorId)
	end)
end

--------------------------------------------------------------------------------
-- Data
--------------------------------------------------------------------------------

local STATUS = {
	pending = { text = "Mengecek...", color = Color3.fromRGB(140, 140, 140), order = 5 },
	own = { text = "Milik game", color = Color3.fromRGB(70, 200, 110), order = 6 },
	roblox = { text = "Roblox", color = Color3.fromRGB(90, 170, 230), order = 7 },
	other = { text = "Milik lain - perlu izin", color = Color3.fromRGB(235, 80, 80), order = 1 },
	unknown = { text = "Tidak diketahui", color = Color3.fromRGB(240, 160, 50), order = 2 },
	unread = { text = "Tidak terbaca", color = Color3.fromRGB(170, 110, 230), order = 0 },
}

local assets, assetList = {}, {}
local scanned = 0

local function addUse(key, id, kind, prop, inst)
	local a = assets[key]
	if not a then
		a = {
			key = key,
			id = id,
			kind = kind,
			props = {},
			uses = {},
			status = id and "pending" or "unread",
		}
		assets[key] = a
		table.insert(assetList, a)
	end
	a.props[prop] = true
	table.insert(a.uses, inst)
end

local function scanInstance(inst)
	for _, entry in PROPS do
		if inst:IsA(entry[1]) then
			for _, prop in entry[3] do
				local v, readable = readProp(inst, prop)
				local id = toId(v)
				if id then
					addUse(id, id, entry[2], prop, inst)
				elseif entry[2] == "Union" then
					-- every union has geometry: no AssetId means we could not read it
					addUse("unread_union", nil, "Union", prop, inst)
				elseif not readable and v == nil then
					-- property exists on this class but executor could not read it; ignore silently
				end
			end
		end
	end
end

--------------------------------------------------------------------------------
-- GUI helpers
--------------------------------------------------------------------------------

local function make(class, props, children)
	local o = Instance.new(class)
	for k, v in props or {} do
		o[k] = v
	end
	for _, c in children or {} do
		c.Parent = o
	end
	return o
end

local FONT = Enum.Font.Gotham
local BG = Color3.fromRGB(28, 28, 32)
local BG2 = Color3.fromRGB(38, 38, 44)
local BG3 = Color3.fromRGB(52, 52, 60)
local FG = Color3.fromRGB(230, 230, 235)
local FG2 = Color3.fromRGB(160, 160, 170)

local function corner(r)
	return make("UICorner", { CornerRadius = UDim.new(0, r or 6) })
end

local function button(text, w)
	return make("TextButton", {
		Size = UDim2.new(0, w or 90, 0, 24),
		BackgroundColor3 = BG3,
		TextColor3 = FG,
		Font = FONT,
		TextSize = 13,
		Text = text,
		AutoButtonColor = true,
	}, { corner(5) })
end

local function label(props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or FG
	props.TextSize = props.TextSize or 13
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	return make("TextLabel", props)
end

local guiParent
if gethui then
	pcall(function()
		guiParent = gethui()
	end)
end
if not guiParent then
	pcall(function()
		local cg = game:GetService("CoreGui")
		local probe = Instance.new("Folder")
		probe.Parent = cg
		probe:Destroy()
		guiParent = cg
	end)
end
if not guiParent and Players.LocalPlayer then
	guiParent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

--------------------------------------------------------------------------------
-- GUI layout
--------------------------------------------------------------------------------

local gui, win, titleBar, closeBtn
local TOP -- height taken by the title bar
if EMBED_PARENT then
	TOP = 0
	win = make("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Parent = EMBED_PARENT })
else
	TOP = 30
	gui = make("ScreenGui", { Name = "AssetReport", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999 })
	win = make("Frame", {
		Size = UDim2.new(0, 760, 0, 470),
		Position = UDim2.new(0.5, -380, 0.5, -235),
		BackgroundColor3 = BG,
		BorderSizePixel = 0,
		Parent = gui,
	}, { corner(8) })
	titleBar = make("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = BG2, BorderSizePixel = 0, Parent = win }, { corner(8) })
	label({ Text = "  eeelmao SaveInstance - Laporan Asset  v" .. VERSION, Size = UDim2.new(1, -40, 1, 0), TextSize = 14, Font = Enum.Font.GothamBold, Parent = titleBar })
	closeBtn = button("X", 26)
	closeBtn.Position = UDim2.new(1, -30, 0, 3)
	closeBtn.Parent = titleBar
end

local ownerLabel = label({
	Text = string.format("Pemilik game: %s %s (%s)", OWNER.type == "Group" and "Grup" or "Akun", OWNER.name, tostring(OWNER.id)),
	Position = UDim2.new(0, 10, 0, TOP + 4),
	Size = UDim2.new(1, -20, 0, 18),
	TextColor3 = FG2,
	Parent = win,
})
local summaryLabel = label({ Text = "", Position = UDim2.new(0, 10, 0, TOP + 22), Size = UDim2.new(1, -20, 0, 18), Parent = win })

-- toolbar
local toolbar = make("Frame", { Position = UDim2.new(0, 10, 0, TOP + 44), Size = UDim2.new(1, -20, 0, 24), BackgroundTransparency = 1, Parent = win }, {
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local FILTERS = {
	{ "all", "Semua" },
	{ "other", "Perlu izin" },
	{ "unknown", "Tak diketahui" },
	{ "unread", "Tak terbaca" },
	{ "okish", "OK" },
}
local filterButtons = {}
for i, f in FILTERS do
	local b = button(f[2], 84)
	b.LayoutOrder = i
	b.Parent = toolbar
	filterButtons[f[1]] = b
end
local searchBox = make("TextBox", {
	Size = UDim2.new(0, 130, 0, 24),
	BackgroundColor3 = BG2,
	TextColor3 = FG,
	PlaceholderText = "Cari ID / nama / path",
	PlaceholderColor3 = FG2,
	Font = FONT,
	TextSize = 13,
	Text = "",
	ClearTextOnFocus = false,
	LayoutOrder = 10,
	Parent = toolbar,
}, { corner(5) })
local rescanBtn = button("Scan ulang", 80)
rescanBtn.LayoutOrder = 11
rescanBtn.Parent = toolbar
local exportBtn = button("Export", 60)
exportBtn.LayoutOrder = 12
exportBtn.Parent = toolbar

-- scope toggles
local scopeBar = make("Frame", { Position = UDim2.new(0, 10, 0, TOP + 72), Size = UDim2.new(1, -20, 0, 22), BackgroundTransparency = 1, Parent = win }, {
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }),
})
local scopeAllBtn = button("", 200)
scopeAllBtn.Size = UDim2.new(0, 200, 0, 22)
scopeAllBtn.Parent = scopeBar
local charBtn = button("", 200)
charBtn.Size = UDim2.new(0, 200, 0, 22)
charBtn.Parent = scopeBar

-- list
local header = make("Frame", { Position = UDim2.new(0, 10, 0, TOP + 98), Size = UDim2.new(0, 460, 0, 18), BackgroundTransparency = 1, Parent = win })
label({ Text = "Status", Position = UDim2.new(0, 22, 0, 0), Size = UDim2.new(0, 140, 1, 0), TextColor3 = FG2, TextSize = 12, Parent = header })
label({ Text = "Tipe", Position = UDim2.new(0, 160, 0, 0), Size = UDim2.new(0, 60, 1, 0), TextColor3 = FG2, TextSize = 12, Parent = header })
label({ Text = "ID", Position = UDim2.new(0, 220, 0, 0), Size = UDim2.new(0, 130, 1, 0), TextColor3 = FG2, TextSize = 12, Parent = header })
label({ Text = "Dipakai", Position = UDim2.new(0, 350, 0, 0), Size = UDim2.new(0, 60, 1, 0), TextColor3 = FG2, TextSize = 12, Parent = header })

local list = make("ScrollingFrame", {
	Position = UDim2.new(0, 10, 0, TOP + 118),
	Size = UDim2.new(0, 460, 1, -(TOP + 128)),
	BackgroundColor3 = BG2,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	Parent = win,
}, { corner(6), make("UIListLayout", { Padding = UDim.new(0, 1), SortOrder = Enum.SortOrder.LayoutOrder }) })

-- detail
local detail = make("ScrollingFrame", {
	Position = UDim2.new(0, 480, 0, TOP + 98),
	Size = UDim2.new(1, -490, 1, -(TOP + 140)),
	BackgroundColor3 = BG2,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	Parent = win,
}, { corner(6), make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 6) }) })
local detailText = label({
	Text = "Klik salah satu baris untuk melihat detail.",
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Top,
	RichText = true,
	Parent = detail,
})

local actionBar = make("Frame", { Position = UDim2.new(0, 480, 1, -38), Size = UDim2.new(1, -490, 0, 28), BackgroundTransparency = 1, Parent = win }, {
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }),
})
local copyIdBtn = button("Salin ID", 80)
copyIdBtn.Parent = actionBar
local copyLinkBtn = button("Salin link", 80)
copyLinkBtn.Parent = actionBar
local highlightBtn = button("Sorot", 80)
highlightBtn.Parent = actionBar

--------------------------------------------------------------------------------
-- GUI behaviour
--------------------------------------------------------------------------------

local currentFilter = "all"
local scopeAll = false
local includeChars = false
local selected
local rowByKey = {}
local highlight, highlightIndex = nil, 0

local function setClipboard(text)
	local fn = setclipboard or toclipboard or (syn and syn.write_clipboard)
	if fn then
		pcall(fn, text)
		return true
	end
	print("[Laporan Asset] " .. text)
	return false
end

local function counts()
	local c = { other = 0, unknown = 0, own = 0, roblox = 0, pending = 0, unread = 0 }
	for _, a in assetList do
		if a.status == "unread" then
			c.unread += #a.uses
		else
			c[a.status] += 1
		end
	end
	return c
end

local function updateSummary(extra)
	local c = counts()
	local total = #assetList - (assets.unread_union and 1 or 0)
	summaryLabel.Text = string.format(
		"%d asset  |  Perlu izin: %d  |  Tak diketahui: %d  |  OK: %d  |  Union tak terbaca: %d  |  Mengecek: %d%s",
		total,
		c.other,
		c.unknown,
		c.own + c.roblox,
		c.unread,
		c.pending,
		extra and ("  |  " .. extra) or ""
	)
end

local function matchesFilter(a)
	if currentFilter == "okish" then
		if a.status ~= "own" and a.status ~= "roblox" then
			return false
		end
	elseif currentFilter ~= "all" and a.status ~= currentFilter then
		return false
	end
	local q = searchBox.Text:lower()
	if q == "" then
		return true
	end
	local hay = (tostring(a.id or "") .. " " .. a.kind .. " " .. (a.name or "") .. " " .. (a.creator or "")):lower()
	if hay:find(q, 1, true) then
		return true
	end
	for i = 1, math.min(#a.uses, 50) do
		if fullName(a.uses[i]):lower():find(q, 1, true) then
			return true
		end
	end
	return false
end

local function styleRow(row, a)
	local s = STATUS[a.status]
	local dot, status, kind, id, count =
		row:FindFirstChild("Dot"), row:FindFirstChild("Status"), row:FindFirstChild("Kind"), row:FindFirstChild("Id"), row:FindFirstChild("Count")
	dot.BackgroundColor3 = s.color
	status.Text = s.text
	status.TextColor3 = s.color
	kind.Text = a.kind
	id.Text = a.id and tostring(a.id) or "-"
	count.Text = tostring(#a.uses) .. "x"
end

local function showDetail(a)
	selected = a
	highlightIndex = 0
	if not a then
		detailText.Text = "Klik salah satu baris untuk melihat detail."
		return
	end
	local props = {}
	for p in a.props do
		table.insert(props, p)
	end
	local lines = {}
	local s = STATUS[a.status]
	table.insert(lines, string.format('<b>Status:</b> <font color="#%s">%s</font>', s.color:ToHex(), s.text))
	if a.id then
		table.insert(lines, "<b>ID:</b> " .. a.id)
	end
	table.insert(lines, "<b>Tipe:</b> " .. a.kind .. "  (" .. table.concat(props, ", ") .. ")")
	if a.name then
		table.insert(lines, "<b>Nama asset:</b> " .. a.name)
	end
	if a.creator then
		table.insert(lines, string.format("<b>Pemilik:</b> %s %s (%s)", a.creatorType == "Group" and "Grup" or "Akun", a.creator, tostring(a.creatorId)))
	end
	if a.error then
		table.insert(lines, "<b>Info gagal:</b> " .. a.error)
	end
	if a.status == "other" then
		table.insert(lines, '<font color="#eb5050">Asset ini bukan milik pemilik game. Minta pemiliknya menambahkan experience ini di Creator Dashboard > Permissions, atau upload ulang atas nama grup.</font>')
	elseif a.status == "unread" then
		table.insert(lines, '<font color="#aa6ee6">AssetId union ini tidak bisa dibaca executor, jadi geometrinya tidak akan ikut tersimpan.</font>')
	elseif a.status == "unknown" then
		table.insert(lines, '<font color="#f0a032">Roblox tidak memberi info pemilik (biasanya asset private atau tipe CSG). Cek manual di Creator Dashboard.</font>')
	end
	table.insert(lines, "")
	table.insert(lines, string.format("<b>Dipakai %d kali:</b>", #a.uses))
	for i = 1, math.min(#a.uses, 40) do
		table.insert(lines, "• " .. fullName(a.uses[i]):gsub("<", "&lt;"))
	end
	if #a.uses > 40 then
		table.insert(lines, string.format("... dan %d lagi", #a.uses - 40))
	end
	detailText.Text = table.concat(lines, "\n")
end

local function newRow(a, order)
	local row = make("TextButton", {
		Size = UDim2.new(1, -6, 0, 22),
		BackgroundColor3 = BG,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = true,
		LayoutOrder = order,
	})
	make("Frame", { Name = "Dot", Size = UDim2.new(0, 8, 0, 8), Position = UDim2.new(0, 8, 0.5, -4), BorderSizePixel = 0, Parent = row }, { corner(4) })
	label({ Name = "Status", Position = UDim2.new(0, 22, 0, 0), Size = UDim2.new(0, 138, 1, 0), TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
	label({ Name = "Kind", Position = UDim2.new(0, 160, 0, 0), Size = UDim2.new(0, 60, 1, 0), TextSize = 12, Parent = row })
	label({ Name = "Id", Position = UDim2.new(0, 220, 0, 0), Size = UDim2.new(0, 130, 1, 0), TextSize = 12, Font = Enum.Font.Code, Parent = row })
	label({ Name = "Count", Position = UDim2.new(0, 350, 0, 0), Size = UDim2.new(0, 60, 1, 0), TextSize = 12, TextColor3 = FG2, Parent = row })
	styleRow(row, a)
	row.MouseButton1Click:Connect(function()
		showDetail(a)
	end)
	return row
end

local function refreshList()
	for _, child in list:GetChildren() do
		if child:IsA("TextButton") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	rowByKey = {}
	table.sort(assetList, function(x, y)
		local ox, oy = STATUS[x.status].order, STATUS[y.status].order
		if ox ~= oy then
			return ox < oy
		end
		return #x.uses > #y.uses
	end)
	local shown, matched = 0, 0
	for _, a in assetList do
		if matchesFilter(a) then
			matched += 1
			if shown < MAX_ROWS then
				shown += 1
				local row = newRow(a, shown)
				row.Parent = list
				rowByKey[a.key] = row
			end
		end
	end
	if matched > shown then
		label({ Text = string.format("  %d baris lagi disembunyikan, persempit dengan filter/cari.", matched - shown), Size = UDim2.new(1, -6, 0, 22), TextColor3 = FG2, LayoutOrder = shown + 1, Parent = list })
	end
	for key, b in filterButtons do
		b.BackgroundColor3 = key == currentFilter and Color3.fromRGB(210, 50, 50) or BG3
	end
end

local function updateScopeButtons()
	scopeAllBtn.Text = scopeAll and "Area: semua service" or "Area: Workspace saja"
	charBtn.Text = includeChars and "Karakter pemain: ikut" or "Karakter pemain: dilewati"
end

for key, b in filterButtons do
	b.MouseButton1Click:Connect(function()
		currentFilter = key
		refreshList()
	end)
end
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	local text = searchBox.Text
	task.delay(0.3, function()
		if searchBox.Text == text then
			refreshList()
		end
	end)
end)

copyIdBtn.MouseButton1Click:Connect(function()
	if selected and selected.id then
		setClipboard(tostring(selected.id))
	end
end)
copyLinkBtn.MouseButton1Click:Connect(function()
	if selected and selected.id then
		setClipboard("https://create.roblox.com/store/asset/" .. selected.id)
	end
end)

local function clearHighlight()
	if highlight then
		highlight:Destroy()
		highlight = nil
	end
end

highlightBtn.MouseButton1Click:Connect(function()
	if not selected or #selected.uses == 0 then
		return
	end
	-- cycles through every place this asset is used
	for _ = 1, #selected.uses do
		highlightIndex = highlightIndex % #selected.uses + 1
		local inst = selected.uses[highlightIndex]
		local target = inst:IsA("BasePart") and inst or inst:FindFirstAncestorWhichIsA("BasePart") or inst:FindFirstAncestorWhichIsA("Model")
		if target and target:IsDescendantOf(workspace) then
			clearHighlight()
			highlight = make("Highlight", {
				Adornee = target,
				FillColor = Color3.fromRGB(255, 220, 0),
				FillTransparency = 0.4,
				OutlineColor = Color3.new(1, 1, 1),
				DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
				Parent = target,
			})
			local pos = target:IsA("BasePart") and target.Position or target:GetPivot().Position
			highlightBtn.Text = string.format("Sorot %d/%d", highlightIndex, #selected.uses)
			print(string.format("[Laporan Asset] %s  posisi (%d, %d, %d)", fullName(inst), pos.X, pos.Y, pos.Z))
			return
		end
	end
end)

--------------------------------------------------------------------------------
-- Owner lookup
--------------------------------------------------------------------------------

local infoCache = {}

local function fetchInfo(id)
	for attempt = 1, 4 do
		local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, id, Enum.InfoType.Asset)
		if ok then
			return info
		end
		local msg = tostring(info)
		if msg:find("429") or msg:lower():find("too many") or msg:lower():find("throttl") then
			task.wait(2 * attempt)
		else
			return nil, msg
		end
	end
	return nil, "terlalu banyak permintaan (rate limit)"
end

local function classify(a, info, err)
	if not info or not info.Creator then
		a.status = "unknown"
		a.error = err
		return
	end
	local c = info.Creator
	local ctype = tostring(c.CreatorType or "")
	ctype = ctype:find("Group") and "Group" or "User"
	local cid = c.CreatorTargetId or c.Id
	a.name = info.Name
	a.creator = c.Name
	a.creatorType = ctype
	a.creatorId = cid
	if ctype == OWNER.type and cid == OWNER.id then
		a.status = "own"
	elseif ctype == "User" and cid == 1 then
		a.status = "roblox"
	else
		a.status = "other"
	end
end

local function lookupOwners(scanId)
	local done, lastRefresh = 0, os.clock()
	for _, a in table.clone(assetList) do
		if not state.alive or state.scanId ~= scanId then
			return
		end
		if a.status == "pending" then
			local cached = infoCache[a.id]
			if not cached then
				local info, err = fetchInfo(a.id)
				cached = { info = info, err = err }
				infoCache[a.id] = cached
				task.wait(0.05)
			end
			classify(a, cached.info, cached.err)
			done += 1
			local row = rowByKey[a.key]
			if row then
				styleRow(row, a)
			end
			if selected == a then
				showDetail(a)
			end
			updateSummary()
			if os.clock() - lastRefresh > 5 then
				lastRefresh = os.clock()
				refreshList()
			end
		end
	end
	refreshList()
	updateSummary("selesai")
end

--------------------------------------------------------------------------------
-- Scan
--------------------------------------------------------------------------------

local function characterSet()
	local set = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			set[p.Character] = true
		end
	end
	return set
end

local function runScan()
	state.scanId += 1
	local scanId = state.scanId
	table.clear(assets)
	table.clear(assetList)
	scanned = 0
	showDetail(nil)
	clearHighlight()
	refreshList()

	local roots = {}
	local chars = includeChars and {} or characterSet()
	for _, child in workspace:GetChildren() do
		if not chars[child] then
			table.insert(roots, child)
		end
	end
	if scopeAll then
		for _, name in { "Lighting", "MaterialService", "ReplicatedStorage", "ReplicatedFirst", "StarterGui", "StarterPack", "StarterPlayer", "SoundService", "Teams" } do
			local ok, svc = pcall(game.GetService, game, name)
			if ok and svc then
				table.insert(roots, svc)
			end
		end
	end

	for _, root in roots do
		if state.scanId ~= scanId or not state.alive then
			return
		end
		scanInstance(root)
		local ok, desc = pcall(root.GetDescendants, root)
		if ok then
			for _, inst in desc do
				scanInstance(inst)
				scanned += 1
				if scanned % 1500 == 0 then
					updateSummary(string.format("memindai %d instance...", scanned))
					task.wait()
					if state.scanId ~= scanId or not state.alive then
						return
					end
				end
			end
		end
	end

	updateSummary(string.format("%d instance dipindai, mengecek pemilik...", scanned))
	refreshList()
	lookupOwners(scanId)
end

--------------------------------------------------------------------------------
-- Export
--------------------------------------------------------------------------------

local function csvField(v)
	v = tostring(v == nil and "" or v)
	if v:find('[,"\n]') then
		v = '"' .. v:gsub('"', '""') .. '"'
	end
	return v
end

exportBtn.MouseButton1Click:Connect(function()
	local lines = { "id,tipe,status,properti,pemilik_tipe,pemilik_id,pemilik_nama,nama_asset,dipakai,contoh_path" }
	for _, a in assetList do
		local props = {}
		for p in a.props do
			table.insert(props, p)
		end
		table.insert(lines, table.concat({
			csvField(a.id or "-"),
			csvField(a.kind),
			csvField(STATUS[a.status].text),
			csvField(table.concat(props, " ")),
			csvField(a.creatorType),
			csvField(a.creatorId),
			csvField(a.creator),
			csvField(a.name),
			csvField(#a.uses),
			csvField(a.uses[1] and fullName(a.uses[1]) or ""),
		}, ","))
	end
	local csv = table.concat(lines, "\n")
	if writefile then
		local path = "ussi_dev/asset_report_" .. tostring(game.PlaceId) .. ".csv"
		pcall(function()
			if makefolder then
				makefolder("ussi_dev")
			end
		end)
		local ok = pcall(writefile, path, csv)
		updateSummary(ok and ("disimpan ke " .. path) or "gagal menyimpan file")
	else
		setClipboard(csv)
		updateSummary("CSV disalin ke clipboard")
	end
end)

--------------------------------------------------------------------------------
-- Window: drag, scope toggles, close
--------------------------------------------------------------------------------

if titleBar then
	local dragging, dragStart, startPos
	titleBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, dragStart, startPos = true, input.Position, win.Position
		end
	end)
	titleBar.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	state.dragConn = UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - dragStart
			win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
end

scopeAllBtn.MouseButton1Click:Connect(function()
	scopeAll = not scopeAll
	updateScopeButtons()
	task.spawn(runScan)
end)
charBtn.MouseButton1Click:Connect(function()
	includeChars = not includeChars
	updateScopeButtons()
	task.spawn(runScan)
end)
rescanBtn.MouseButton1Click:Connect(function()
	task.spawn(runScan)
end)

function state.close()
	state.alive = false
	clearHighlight()
	if state.dragConn then
		state.dragConn:Disconnect()
	end
	if gui then
		gui:Destroy()
	else
		win:Destroy()
	end
end
if closeBtn then
	closeBtn.MouseButton1Click:Connect(state.close)
end

updateScopeButtons()
updateSummary()
if gui then
	gui.Parent = guiParent
end
task.spawn(runScan)

return state
