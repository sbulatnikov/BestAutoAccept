--------------------------------------------------------------------------------
-- BestAutoAccept / UI.lua
-- Кнопка, окно настроек, чёрный список и подтверждение следования.
--------------------------------------------------------------------------------
BAA.UI = {}
local UI = BAA.UI
local W, Child, Show, Enable, Fade, SetText, SetVariant, SetTex = BAA.W, BAA.Child, BAA.Show, BAA.Enable, BAA.Fade, BAA.SetText,
	BAA.SetVariant, BAA.SetTex
local S, WS = BAA.S, BAA.WS

local ui = {}
UI.ui = ui
UI.view = "main"            -- main | settings
local blocked = nil         -- сегмент, который нельзя снять: { key, left }
local editing = {}          -- ["c" или "a" + номер строки] = true, пока поле задержки в фокусе
local blDirty = true

local SEG_KEYS = { SegAll = "all", SegFriends = "friends", SegGuild = "guild" }
local VAR_OFF, VAR_ON, VAR_BLOCKED = 0, 1, 2

--------------------------------------------------------------------------------
-- Инициализация
--------------------------------------------------------------------------------
function UI.Init()
	ui.window = W( "BAAWindow" )
	ui.host = W( "BAAHost" )
	ui.button = W( "BAAButton" )
	ui.icon = W( "BAAIcon" )
	ui.ring = W( "BAARing" )
	ui.bar = W( "BAABar" )
	ui.barFill = W( "BAABarFill" )
	ui.header = W( "Header" )
	ui.mainPage = W( "MainPage" )
	ui.settingsPage = W( "SettingsPage" )
	ui.statusActive = W( "StatusActive" )
	ui.statusPause = W( "StatusPause" )
	ui.gear = W( "HdrGear" ); ui.gearIcon = W( "HdrGearIcon" )
	ui.pause = W( "HdrPause" ); ui.pauseIcon = W( "HdrPauseIcon" )
	ui.segs = { all = W( "SegAll" ), friends = W( "SegFriends" ), guild = W( "SegGuild" ) }
	ui.cmds = {}
	for i, c in ipairs( BAA.CMDS ) do
		local row = W( "CmdRow" .. i )
		local box = Child( row, "CdBox" )
		local r = { row = row, chip = Child( row, "CmdChip" ), name = Child( row, "CmdName" ), switch = Child( row, "CmdSwitch" ), box = box,
			minus = Child( box, "CdMinus" ), plus = Child( box, "CdPlus" ), edit = Child( box, "CdEdit" ), focus = Child( box, "CdFocus" ),
			unit = Child( box, "CdUnit" ) }
		SetText( Child( r.chip, "CmdCode" ), c.code )
		SetText( r.name, c.label )
		SetText( r.unit, "с" )
		ui.cmds[ i ] = r
	end
	ui.accs = {}
	for i, a in ipairs( BAA.ACCS ) do
		local row = W( "AccRow" .. i )
		local r = { row = row, icon = Child( row, "AccIcon" ), name = Child( row, "AccName" ), switch = Child( row, "AccSwitch" ) }
		if a.cd then
			local box = Child( row, "CdBox" )
			r.box, r.minus, r.plus, r.edit = box, Child( box, "CdMinus" ), Child( box, "CdPlus" ), Child( box, "CdEdit" )
			r.focus, r.unit = Child( box, "CdFocus" ), Child( box, "CdUnit" )
			SetText( r.unit, "с" )
		end
		SetText( r.name, a.label )
		ui.accs[ i ] = r
	end
	SetText( W( "WhoTitle" ), "На кого реагируем" )
	SetText( W( "CmdTitle" ), "Команды в личке" )
	SetText( W( "AccTitle" ), "Автопринятие" )
	SetText( W( "BlTitle" ), "Чёрный список" )
	SetText( W( "BlEmpty" ), "Список пуст" )
	SetText( W( "BlHint" ), "Ник персонажа" )
	ui.blEdit = W( "BlEdit" )
	ui.blHint = W( "BlHint" )
	ui.blErr = W( "BlInputErr" )
	ui.blList = W( "BlList" )
	ui.blRow = W( "BlRow" )
	ui.blEmpty = W( "BlEmpty" )
	ui.blCount = W( "BlCount" )
	ui.follow = W( "FollowPrompt" )
	ui.followText = W( "FollowText" )
	Show( ui.window, false )
	Show( ui.blRow, false )
end

--------------------------------------------------------------------------------
-- Отрисовка
--------------------------------------------------------------------------------
local function Plural( n )
	local m10, m100 = n % 10, n % 100
	if m10 == 1 and m100 ~= 11 then return n .. " персонаж" end
	if m10 >= 2 and m10 <= 4 and ( m100 < 12 or m100 > 14 ) then return n .. " персонажа" end
	return n .. " персонажей"
end

local RenderCd

-- Число и «с» стоят по центру поля задержки (строка ввода сама выравнивает текст только влево)
local CD_BOX, CD_SIDE, CD_DIGIT, CD_GAP, CD_UNIT = 101, 26, 9, 4, 8
local function PlaceCd( row, digits )
	if row.digits == digits or not row.edit or not row.unit then return end
	row.digits = digits
	local numW = digits * CD_DIGIT
	local x = CD_SIDE + math.floor( ( CD_BOX - 2 * CD_SIDE - ( numW + CD_GAP + CD_UNIT ) ) / 2 + 0.5 )
	local pe = row.edit:GetPlacementPlain()
	pe.posX = x
	row.edit:SetPlacementPlain( pe )
	local pu = row.unit:GetPlacementPlain()
	pu.posX = x + numW + CD_GAP
	row.unit:SetPlacementPlain( pu )
end

local function RenderButton()
	local n, total = BAA.Cfg.CountOn()
	local v, icon
	if BAA.cfg.paused then v, icon = 3, "MAIN_PAUSE"
	elseif n == total then v, icon = 0, "MAIN_ON"
	elseif n == 0 then v, icon = 2, "MAIN_OFF"
	else v, icon = 1, "MAIN_PART" end
	SetVariant( ui.button, v )
	SetTex( ui.icon, icon )
	Show( ui.bar, v == 1 )
	if v == 1 and ui.barFill then
		local pl = ui.barFill:GetPlacementPlain()
		local w = math.max( 2, math.floor( 16 * n / total + 0.5 ) )
		if pl.sizeX ~= w then pl.sizeX = w ui.barFill:SetPlacementPlain( pl ) end
	end
	Show( ui.ring, ui.window and ui.window:IsVisible() )
end


-- rows хранит фактический порядок контейнера; позиции API начинаются с 1.
local function SyncRows( list, rows, keys, create )
	local wanted = {}
	for _, key in ipairs( keys ) do wanted[ key ] = true end
	for i = #rows, 1, -1 do
		if not wanted[ rows[ i ].key ] then
			list:RemoveAt( i )
			rows[ i ].widget:DestroyWidget()
			table.remove( rows, i )
		end
	end
	for i, key in ipairs( keys ) do
		local pos
		for j = i, #rows do if rows[ j ].key == key then pos = j break end end
		if not pos then
			local row = create( key )
			list:PushBack( row )
			rows[ #rows + 1 ] = { key = key, widget = row }
			pos = #rows
		end
		if pos ~= i then
			list:MoveElement( pos, i )
			table.insert( rows, i, table.remove( rows, pos ) )
		end
	end
end

local function RenderBlacklist()
	local bl = BAA.cfg.bl
	SetText( ui.blCount, #bl > 0 and Plural( #bl ) or "" )
	Show( ui.blEmpty, #bl == 0 )
	if not blDirty or not ui.blList or not ui.blRow then return end
	blDirty = false
	ui.blRows = ui.blRows or {}
	local keys = {}
	for i, name in ipairs( bl ) do keys[ i ] = BAA.Lower( name ) end
	SyncRows( ui.blList, ui.blRows, keys, function()
		return mainForm:CreateChildByDesc( ui.blRow:GetWidgetDesc() )
	end )
	for i, entry in ipairs( ui.blRows ) do
		local row = entry.widget
		row:SetName( "BlRow" .. i )
		SetText( Child( row, "BlRowName" ), bl[ i ] )
		Show( row, true )
	end
end

-- Поле задержки: одинаковое у строк команд и у автопринятия с задержкой
function RenderCd( row, id, on, cd )
	Fade( row.box, on and 1 or 0.38 )
	Enable( row.minus, on )
	Enable( row.plus, on )
	Enable( row.edit, on )
	Show( row.focus, editing[ id ] and true or false )
	if not editing[ id ] and row.edit then
		local s = tostring( cd )
		if row.shown ~= s then row.shown = s row.edit:SetText( WS( s ) ) end
		PlaceCd( row, #s )
	elseif editing[ id ] then
		PlaceCd( row, 2 )
	end
end

function UI.Render()
	if not ui.window then return end
	local cfg = BAA.cfg
	RenderButton()
	if not ui.window:IsVisible() then return end
	local paused = cfg.paused
	Show( ui.statusActive, not paused )
	Show( ui.statusPause, paused )
	local settings = UI.view == "settings"
	Show( ui.mainPage, not settings )
	Show( ui.settingsPage, settings )
	SetVariant( ui.gear, settings and 1 or 0 )
	SetTex( ui.gearIcon, settings and "GEAR_ON" or "GEAR" )
	SetVariant( ui.pause, paused and 1 or 0 )
	SetTex( ui.pauseIcon, paused and "PLAY" or "PAUSE" )
	Fade( ui.mainPage, paused and 0.45 or 1 )

	-- на кого реагируем
	local r = cfg.react
	for key, w in pairs( ui.segs ) do
		local disabled = key ~= "all" and r.all
		Enable( w, not disabled )
		if blocked and blocked.key == key then SetVariant( w, VAR_BLOCKED )
		else SetVariant( w, r[ key ] and VAR_ON or VAR_OFF ) end
	end

	-- команды
	for i, c in ipairs( BAA.CMDS ) do
		local st, row = cfg.cmds[ c.k ], ui.cmds[ i ]
		SetVariant( row.switch, st.on and 1 or 0 )
		Fade( row.chip, st.on and 1 or 0.4 )
		Fade( row.name, st.on and 1 or 0.55 )
		RenderCd( row, "c" .. i, st.on, st.cd )
	end

	-- автопринятие
	for i, a in ipairs( BAA.ACCS ) do
		local on, row = cfg.acc[ a.k ], ui.accs[ i ]
		SetVariant( row.switch, on and 1 or 0 )
		SetTex( row.icon, "ACC_" .. a.icon .. ( on and "_ON" or "_OFF" ) )
		Fade( row.name, on and 1 or 0.55 )
		if a.cd then RenderCd( row, "a" .. i, on and true or false, cfg.accCd[ a.k ] ) end
	end

	if settings then
		RenderBlacklist()
	end
end

function UI.Changed()
	BAA.Cfg.Save()
	UI.Render()
end

function UI.ShowWindow( on )
	Show( ui.window, on )
	UI.Render()
end

function UI.ToggleWindow()
	UI.ShowWindow( not ui.window:IsVisible() )
end

--------------------------------------------------------------------------------
-- Подсказки
--------------------------------------------------------------------------------
local function RowIndex( w, prefix )
	local p = w
	for _ = 1, 3 do
		if not p then return nil end
		local n = tonumber( string.match( p:GetName() or "", "^" .. prefix .. "(%d+)$" ) or "" )
		if n then return n end
		p = p:GetParent()
	end
	return nil
end

local followId, followCall = nil, nil

function UI.FollowPrompt( name, id )
	followId = id
	if followCall then common.CancelDelayedCall( followCall ) followCall = nil end
	followCall = common.DelayedCall( 15000, function()
		followCall, followId = nil, nil
		Show( ui.follow, false )
	end )
	SetText( ui.followText, "Следовать за " .. name .. "?" )
	Show( ui.follow, true )
end

function UI.OnFollow()
	if followCall then common.CancelDelayedCall( followCall ) followCall = nil end
	Show( ui.follow, false )
	local id = followId
	followId = nil
	if not id then return end
	-- Ожидаем: пока игрок думал, тот мог уйти из видимости
	if not object.IsExist( id ) then return end
	avatar.SelectTarget( id )  -- по клику SelectTarget разрешён
	avatar.SetFollowTarget( true )
end

--------------------------------------------------------------------------------
-- Таймер
--------------------------------------------------------------------------------
function UI.OnSecond()
	if blocked then
		blocked.left = blocked.left - 1
		if blocked.left <= 0 then blocked = nil UI.Render() end
	end
end

--------------------------------------------------------------------------------
-- Реакции
--------------------------------------------------------------------------------
function UI.OnSeg( params )
	local key = SEG_KEYS[ params.sender or "" ] or ( params.widget and SEG_KEYS[ params.widget:GetName() ] )
	if not key then return end
	local r = BAA.cfg.react
	if key == "all" then
		if r.all then
			local f, g = r.memF, r.memG
			if not f and not g then f = true end
			r.all, r.friends, r.guild = false, f, g
		else
			r.memF, r.memG = r.friends, r.guild
			r.all, r.friends, r.guild = true, false, false
		end
	else
		if r.all then return end
		local other = key == "friends" and "guild" or "friends"
		if r[ key ] and not r[ other ] then
			blocked = { key = key, left = 3 }
			UI.Render()
			return
		end
		r[ key ] = not r[ key ]
	end
	blocked = nil
	UI.Changed()
end

local function CmdIndex( params )
	return params.widget and RowIndex( params.widget, "CmdRow" )
end

function UI.OnCmdSwitch( params )
	local i = CmdIndex( params )
	local c = i and BAA.CMDS[ i ]
	if not c then return end
	local st = BAA.cfg.cmds[ c.k ]
	st.on = not st.on
	UI.Changed()
end

-- Поле задержки, в котором сработала реакция: строка команды или автопринятия с задержкой
local function CdRef( params )
	local w = params.widget
	if not w then return nil end
	local i = RowIndex( w, "CmdRow" )
	if i and BAA.CMDS[ i ] then
		local st = BAA.cfg.cmds[ BAA.CMDS[ i ].k ]
		return { id = "c" .. i, row = ui.cmds[ i ], on = st.on,
			get = function() return st.cd end, set = function( v ) st.cd = v end }
	end
	i = RowIndex( w, "AccRow" )
	local a = i and BAA.ACCS[ i ]
	if a and a.cd then
		local k = a.k
		return { id = "a" .. i, row = ui.accs[ i ], on = BAA.cfg.acc[ k ] and true or false,
			get = function() return BAA.cfg.accCd[ k ] end, set = function( v ) BAA.cfg.accCd[ k ] = v end }
	end
	return nil
end

local function SetCd( ref, v )
	if not ref.on then return end
	v = math.max( 0, math.min( BAA.CD_MAX, math.floor( v ) ) )
	if ref.get() ~= v then
		ref.set( v )
		ref.row.shown = nil
		UI.Changed()
	end
end

local function Step( params, dir )
	local ref = CdRef( params )
	if not ref then return end
	local cd = ref.get()
	if dir > 0 then SetCd( ref, math.floor( cd / 5 ) * 5 + 5 )
	else SetCd( ref, cd - 5 < 0 and 0 or math.ceil( cd / 5 ) * 5 - 5 ) end
end

function UI.OnCdMinus( params ) Step( params, -1 ) end
function UI.OnCdPlus( params ) Step( params, 1 ) end
function UI.OnCdUp( params ) Step( params, 1 ) end
function UI.OnCdDown( params ) Step( params, -1 ) end

-- Значение проверяется после ввода: Enter или потеря фокуса; Esc возвращает прежнее
local function Commit( ref )
	editing[ ref.id ] = nil
	local v = tonumber( BAA.Trim( S( ref.row.edit:GetText() ) ) )
	ref.row.shown = nil
	if v then SetCd( ref, v ) end
	UI.Render()
end

function UI.OnCdFocus( params )
	local ref = CdRef( params )
	if not ref then return end
	if params.active then
		editing[ ref.id ] = true
		UI.Render()
	elseif editing[ ref.id ] then
		Commit( ref )
	end
end

function UI.OnCdEnter( params )
	local ref = CdRef( params )
	if not ref then return end
	Commit( ref )
	params.widget:SetFocus( false )
end

function UI.OnCdEsc( params )
	local ref = CdRef( params )
	if not ref then return end
	editing[ ref.id ] = nil
	ref.row.shown = nil
	params.widget:SetFocus( false )
	UI.Render()
end

function UI.OnAccSwitch( params )
	local i = params.widget and RowIndex( params.widget, "AccRow" )
	local a = i and BAA.ACCS[ i ]
	if not a then return end
	BAA.cfg.acc[ a.k ] = not BAA.cfg.acc[ a.k ]
	UI.Changed()
end

function UI.OnGear()
	UI.view = UI.view == "settings" and "main" or "settings"
	if UI.view == "settings" then blDirty = true end
	UI.Render()
end

function UI.OnPause()
	BAA.cfg.paused = not BAA.cfg.paused
	UI.Changed()
end

-- Чёрный список
local function BlText() return BAA.Trim( S( ui.blEdit:GetText() ) ) end

local function BlUpdateHint()
	Show( ui.blHint, BlText() == "" )
end

function UI.OnBlChanged()
	Show( ui.blErr, false )
	SetText( W( "BlErrorText" ), "" )
	BlUpdateHint()
end

function UI.OnBlAdd()
	local text = BlText()
	if text == "" then return end
	local err = BAA.Cfg.BlacklistAdd( text )
	if err then
		Show( ui.blErr, true )
		SetText( W( "BlErrorText" ), err )
		return
	end
	Show( ui.blErr, false )
	SetText( W( "BlErrorText" ), "" )
	ui.blEdit:SetText( WS( "" ) )
	BlUpdateHint()
	blDirty = true
	UI.Render()
end

function UI.OnBlEsc()
	ui.blEdit:SetText( WS( "" ) )
	Show( ui.blErr, false )
	SetText( W( "BlErrorText" ), "" )
	BlUpdateHint()
	ui.blEdit:SetFocus( false )
end

function UI.OnBlRemove( params )
	local row = params.widget and params.widget:GetParent()
	local i = row and tonumber( string.match( row:GetName() or "", "^BlRow(%d+)$" ) or "" )
	if not i then return end
	BAA.Cfg.BlacklistRemove( i )
	blDirty = true
	UI.Render()
end
