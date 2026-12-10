-- eeelmao SaveInstance - Menu
-- One window with two tabs: "Save Place" (runs saveinstance.luau with the options you pick)
-- and "Laporan Asset" (dev/asset_report.luau drawn inside the tab).
-- Based on UniversalSynSaveInstance by phoriah (AGPL-3.0).
--
-- loadstring(game:HttpGet("https://raw.githubusercontent.com/eeelmao0o/UniversalSynSaveInstance/refs/heads/fix/union-geometry/menu.luau"))()

local NAME = "eeelmao SaveInstance"
local VERSION = "1.0"
local BASE_URL = "https://raw.githubusercontent.com/eeelmao0o/UniversalSynSaveInstance/refs/heads/fix/union-geometry/"
local LOCAL_DIR = "ussi_dev/" -- fallback (and dev copy from dev/sync.ps1) in the executor workspace

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local env = (getgenv and getgenv()) or _G
if env.__ESI_MENU and env.__ESI_MENU.close then
	pcall(env.__ESI_MENU.close)
end
local menu = {}
env.__ESI_MENU = menu

--------------------------------------------------------------------------------
-- Loading the other scripts (GitHub first, then the local copy)
--------------------------------------------------------------------------------

local function fetchSource(path)
	local fileName = path:match("[^/]+$")
	if env.ESI_PREFER_LOCAL and readfile then
		local ok, src = pcall(readfile, LOCAL_DIR .. fileName)
		if ok and src and src ~= "" then
			return src, "lokal"
		end
	end
	local ok, src = pcall(function()
		return game:HttpGet(BASE_URL .. path, true)
	end)
	if ok and src and src ~= "" and not src:find("^404") then
		return src, "GitHub"
	end
	if readfile then
		local ok2, src2 = pcall(readfile, LOCAL_DIR .. fileName)
		if ok2 and src2 and src2 ~= "" then
			return src2, "lokal"
		end
	end
	return nil, "gagal mengambil " .. path
end

local function loadChunk(path)
	local src, from = fetchSource(path)
	if not src then
		return nil, from
	end
	local fn, err = loadstring(src, "=" .. path)
	if not fn then
		return nil, "error sintaks di " .. path .. ": " .. tostring(err)
	end
	return fn, from
end

--------------------------------------------------------------------------------
-- Theme and helpers
--------------------------------------------------------------------------------

local ACCENT = Color3.fromRGB(210, 50, 50)
local ACCENT_DARK = Color3.fromRGB(120, 30, 30)
local BG = Color3.fromRGB(24, 22, 24)
local BG2 = Color3.fromRGB(36, 32, 35)
local BG3 = Color3.fromRGB(52, 46, 50)
local FG = Color3.fromRGB(235, 230, 232)
local FG2 = Color3.fromRGB(165, 155, 160)
local FONT = Enum.Font.Gotham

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

local function corner(r)
	return make("UICorner", { CornerRadius = UDim.new(0, r or 6) })
end

local function label(props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or FG
	props.TextSize = props.TextSize or 13
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	return make("TextLabel", props)
end

local function button(text, size)
	return make("TextButton", {
		Size = size or UDim2.new(0, 100, 0, 26),
		BackgroundColor3 = BG3,
		TextColor3 = FG,
		Font = FONT,
		TextSize = 13,
		Text = text,
		AutoButtonColor = true,
	}, { corner(5) })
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
-- Window
--------------------------------------------------------------------------------

local gui = make("ScreenGui", { Name = "eeelmaoSaveInstance", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 1000 })
local win = make("Frame", {
	Size = UDim2.new(0, 780, 0, 520),
	Position = UDim2.new(0.5, -390, 0.5, -260),
	BackgroundColor3 = BG,
	BorderSizePixel = 0,
	Parent = gui,
}, { corner(10), make("UIStroke", { Color = ACCENT_DARK, Thickness = 1 }) })

local titleBar = make("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = BG2, BorderSizePixel = 0, Parent = win }, { corner(10) })
make("Frame", { Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -2), BackgroundColor3 = ACCENT, BorderSizePixel = 0, Parent = titleBar })
label({ Text = "  " .. NAME, Size = UDim2.new(0, 260, 1, 0), TextSize = 15, Font = Enum.Font.GothamBold, TextColor3 = ACCENT, Parent = titleBar })
label({ Text = "v" .. VERSION, Position = UDim2.new(0, 190, 0, 0), Size = UDim2.new(0, 60, 1, 0), TextSize = 12, TextColor3 = FG2, Parent = titleBar })

local closeBtn = button("X", UDim2.new(0, 28, 0, 24))
closeBtn.Position = UDim2.new(1, -32, 0, 5)
closeBtn.Parent = titleBar
local minBtn = button("-", UDim2.new(0, 28, 0, 24))
minBtn.Position = UDim2.new(1, -64, 0, 5)
minBtn.Parent = titleBar

-- tabs
local tabBar = make("Frame", { Position = UDim2.new(0, 10, 0, 40), Size = UDim2.new(1, -20, 0, 28), BackgroundTransparency = 1, Parent = win }, {
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }),
})
local body = make("Frame", { Position = UDim2.new(0, 0, 0, 72), Size = UDim2.new(1, 0, 1, -90), BackgroundTransparency = 1, Parent = win })

-- Credit required by LICENSE section 7(b)
local footer = label({
	Text = "  Based on UniversalSynSaveInstance https://discord.gg/wx4ThpAsmw  |  AGPL-3.0",
	Position = UDim2.new(0, 0, 1, -18),
	Size = UDim2.new(1, 0, 0, 16),
	TextSize = 11,
	TextColor3 = FG2,
	Parent = win,
})

local tabs = {}
local function addTab(name)
	local b = button(name, UDim2.new(0, 130, 0, 28))
	b.Parent = tabBar
	local page = make("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Visible = false, Parent = body })
	local tab = { button = b, page = page }
	table.insert(tabs, tab)
	return tab
end

local function selectTab(tab)
	for _, t in tabs do
		local on = t == tab
		t.page.Visible = on
		t.button.BackgroundColor3 = on and ACCENT or BG3
	end
	if tab.onOpen then
		tab.onOpen()
		tab.onOpen = nil
	end
end

--------------------------------------------------------------------------------
-- Tab: Save Place
--------------------------------------------------------------------------------

local saveTab = addTab("Save Place")
local savePage = saveTab.page

local OPTIONS = {
	{ key = "SafeMode", text = "Safe Mode", default = false, desc = "Putus dari server saat save (lebih stabil, disarankan)." },
	{ key = "Decompile", text = "Decompile script", default = true, desc = "Ubah LocalScript/ModuleScript client jadi source." },
	{ key = "NilInstances", text = "Nil instances", default = false, desc = "Ikut simpan objek yang di-parent ke nil." },
	{ key = "IgnoreNotArchivable", text = "Simpan Archivable = false", default = true, desc = "Ikut simpan objek yang Archivable-nya mati." },
	{ key = "SavePlayerCharacters", text = "Karakter pemain", default = false, desc = "Ikut simpan karakter semua pemain." },
	{ key = "TreatUnionsAsParts", text = "Union jadi Part", default = false, desc = "Pilihan terakhir kalau union tidak terbaca." },
	{ key = "ReadMe", text = "README di file", default = true, desc = "Tambah script README berisi info save." },
	{ key = "Binary", text = "Format binary (.rbxl)", default = true, desc = "Mati = XML (.rbxlx), lebih besar tapi mudah dibaca." },
	{ key = "ShutdownWhenDone", text = "Keluar setelah selesai", default = false, desc = "Tutup game otomatis setelah save berhasil." },
	{ key = "__UGC", text = "Paksa jalur UGC", default = false, desc = "Baca properti tersembunyi lewat UGCValidationService." },
}
local values = {}

local optGrid = make("Frame", { Position = UDim2.new(0, 14, 0, 6), Size = UDim2.new(1, -28, 0, 300), BackgroundTransparency = 1, Parent = savePage }, {
	make("UIGridLayout", { CellSize = UDim2.new(0.5, -6, 0, 52), CellPadding = UDim2.new(0, 12, 0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})

local function setToggle(sw, knob, on)
	sw.BackgroundColor3 = on and ACCENT or BG3
	knob.Position = on and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
end

for i, opt in OPTIONS do
	values[opt.key] = opt.default
	local cell = make("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = BG2, LayoutOrder = i, Parent = optGrid }, { corner(6) })
	label({ Text = opt.text, Position = UDim2.new(0, 10, 0, 6), Size = UDim2.new(1, -70, 0, 18), Font = Enum.Font.GothamBold, Parent = cell })
	label({ Text = opt.desc, Position = UDim2.new(0, 10, 0, 25), Size = UDim2.new(1, -70, 0, 22), TextSize = 11, TextColor3 = FG2, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = cell })
	local sw = make("Frame", { Size = UDim2.new(0, 38, 0, 20), Position = UDim2.new(1, -50, 0.5, -10), BorderSizePixel = 0, Parent = cell }, { corner(10) })
	local knob = make("Frame", { Size = UDim2.new(0, 16, 0, 16), BackgroundColor3 = FG, BorderSizePixel = 0, Parent = sw }, { corner(8) })
	setToggle(sw, knob, values[opt.key])
	cell.MouseButton1Click:Connect(function()
		values[opt.key] = not values[opt.key]
		setToggle(sw, knob, values[opt.key])
	end)
end

-- mode + file name row
local row = make("Frame", { Position = UDim2.new(0, 14, 0, 306), Size = UDim2.new(1, -28, 0, 28), BackgroundTransparency = 1, Parent = savePage }, {
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Center }),
})
label({ Text = "Mode:", Size = UDim2.new(0, 44, 1, 0), Parent = row })
local MODES = { { "optimized", "Optimized" }, { "full", "Full" } }
local mode = "optimized"
local modeButtons = {}
local function refreshModes()
	for key, b in modeButtons do
		b.BackgroundColor3 = key == mode and ACCENT or BG3
	end
end
for _, m in MODES do
	local b = button(m[2], UDim2.new(0, 90, 0, 26))
	b.Parent = row
	modeButtons[m[1]] = b
	b.MouseButton1Click:Connect(function()
		mode = m[1]
		refreshModes()
	end)
end
refreshModes()
label({ Text = "  Nama file:", Size = UDim2.new(0, 80, 1, 0), Parent = row })
local fileBox = make("TextBox", {
	Size = UDim2.new(0, 300, 0, 26),
	BackgroundColor3 = BG2,
	TextColor3 = FG,
	PlaceholderText = "kosong = otomatis (nama place)",
	PlaceholderColor3 = FG2,
	Font = FONT,
	TextSize = 13,
	Text = "",
	ClearTextOnFocus = false,
	Parent = row,
}, { corner(5), make("UIPadding", { PaddingLeft = UDim.new(0, 6) }) })

local saveBtn = button("SAVE PLACE", UDim2.new(0, 200, 0, 38))
saveBtn.Position = UDim2.new(0, 14, 1, -52)
saveBtn.BackgroundColor3 = ACCENT
saveBtn.Font = Enum.Font.GothamBold
saveBtn.TextSize = 15
saveBtn.Parent = savePage

local saveStatus = label({
	Text = "Siap. Jalan-jalan dulu ke seluruh map kalau game memakai StreamingEnabled.",
	Position = UDim2.new(0, 226, 1, -52),
	Size = UDim2.new(1, -240, 0, 38),
	TextColor3 = FG2,
	TextWrapped = true,
	Parent = savePage,
})

local saving = false
saveBtn.MouseButton1Click:Connect(function()
	if saving then
		return
	end
	saving = true
	saveBtn.Text = "MENYIMPAN..."
	saveBtn.BackgroundColor3 = ACCENT_DARK
	saveStatus.TextColor3 = FG2
	saveStatus.Text = "Mengambil script save..."

	task.spawn(function()
		local fn, from = loadChunk("saveinstance.luau")
		if not fn then
			saveStatus.TextColor3 = ACCENT
			saveStatus.Text = "Gagal: " .. tostring(from)
		else
			local opts = { mode = mode }
			for _, opt in OPTIONS do
				if opt.key ~= "__UGC" then
					opts[opt.key] = values[opt.key]
				end
			end
			if values.__UGC then
				opts.RiskyServicesDisabled = { UGC = false }
			end
			if fileBox.Text ~= "" then
				opts.FilePath = fileBox.Text
			end
			saveStatus.Text = "Menyimpan (script dari " .. from .. ")... lihat status di layar."
			local ok, err = pcall(function()
				local synsaveinstance = fn()
				synsaveinstance(opts)
			end)
			if ok then
				saveStatus.TextColor3 = Color3.fromRGB(90, 200, 120)
				saveStatus.Text = "Selesai. File ada di folder workspace executor."
			else
				saveStatus.TextColor3 = ACCENT
				saveStatus.Text = "Error: " .. tostring(err)
			end
		end
		saving = false
		if saveBtn.Parent then
			saveBtn.Text = "SAVE PLACE"
			saveBtn.BackgroundColor3 = ACCENT
		end
	end)
end)

--------------------------------------------------------------------------------
-- Tab: Laporan Asset
--------------------------------------------------------------------------------

local assetTab = addTab("Laporan Asset")
local assetPage = assetTab.page
local assetLoading = label({ Text = "  Memuat Laporan Asset...", Size = UDim2.new(1, 0, 0, 30), TextColor3 = FG2, Parent = assetPage })
local assetState

assetTab.onOpen = function()
	task.spawn(function()
		local fn, from = loadChunk("dev/asset_report.luau")
		if not fn then
			assetLoading.TextColor3 = ACCENT
			assetLoading.Text = "  Gagal: " .. tostring(from)
			return
		end
		assetLoading:Destroy()
		local ok, result = pcall(fn, assetPage)
		if ok then
			assetState = result
		else
			label({ Text = "  Error: " .. tostring(result), Size = UDim2.new(1, 0, 0, 30), TextColor3 = ACCENT, TextWrapped = true, Parent = assetPage })
		end
	end)
end

--------------------------------------------------------------------------------
-- Tab buttons, drag, minimise, close
--------------------------------------------------------------------------------

for _, t in tabs do
	t.button.MouseButton1Click:Connect(function()
		selectTab(t)
	end)
end

local dragConn
do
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
	dragConn = UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - dragStart
			win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
end

local minimised = false
minBtn.MouseButton1Click:Connect(function()
	minimised = not minimised
	tabBar.Visible = not minimised
	body.Visible = not minimised
	footer.Visible = not minimised
	win.Size = minimised and UDim2.new(0, 780, 0, 34) or UDim2.new(0, 780, 0, 520)
	minBtn.Text = minimised and "+" or "-"
end)

function menu.close()
	if assetState and assetState.close then
		pcall(assetState.close)
	end
	if dragConn then
		dragConn:Disconnect()
	end
	gui:Destroy()
end
closeBtn.MouseButton1Click:Connect(menu.close)

selectTab(saveTab)
gui.Parent = guiParent
