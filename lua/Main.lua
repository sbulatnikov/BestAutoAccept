--------------------------------------------------------------------------------
-- BestAutoAccept / Main.lua
-- Запуск, события, реакции, команда /baa.
--------------------------------------------------------------------------------
local UI, A = BAA.UI, BAA.Act
local started = false

-- Кнопка может прислать реакцию дважды: при нажатии (active = true) и при
-- отпускании (active = false). Обрабатываем клик один раз.
local pressed = {}
local function Click( name, fn )
	return function( params )
		local w = params.widget
		local key = name .. ":" .. tostring( w and w:GetInstanceId() or params.sender )
		if params.active == true then
			pressed[ key ] = true
		elseif params.active == false and pressed[ key ] then
			pressed[ key ] = nil
			return
		end
		fn( params )
	end
end

-- клик по кнопке сразу после перетаскивания не открывает окно
local dragEnd = nil
local function ButtonDragMoved()
	local id = DnD.Dragging
	local w = id and DnD.Widgets and DnD.Widgets[ id ]
	if not w or w.wtMovable:GetName() ~= "BAAHost" then return false end
	local p, r = DnD.Place, DnD.Reset
	return ( p and r and ( p.posX ~= r.posX or p.posY ~= r.posY ) ) and true or false
end

local function OnMain()
	if ButtonDragMoved() then return end
	if dragEnd and BAA.tick - dragEnd <= 1 then
		dragEnd = nil
		return
	end
	dragEnd = nil
	UI.ToggleWindow()
end

local CLICKS = {
	baa_main = OnMain,
	baa_main_rc = UI.OnPause,
	baa_close = function() UI.ShowWindow( false ) end,
	baa_gear = UI.OnGear,
	baa_pause = UI.OnPause,
	baa_seg = UI.OnSeg,
	baa_cmd_switch = UI.OnCmdSwitch,
	baa_auto_raid = UI.OnAutoRaid,
	baa_cd_minus = UI.OnCdMinus,
	baa_cd_plus = UI.OnCdPlus,
	baa_acc_switch = UI.OnAccSwitch,
	baa_bl_add = UI.OnBlAdd,
	baa_bl_remove = UI.OnBlRemove,
	baa_follow = UI.OnFollow,
}

local OTHER_REACTIONS = {
	baa_cd_up = UI.OnCdUp,
	baa_cd_down = UI.OnCdDown,
	baa_cd_enter = UI.OnCdEnter,
	baa_cd_esc = UI.OnCdEsc,
	baa_cd_focus = UI.OnCdFocus,
	baa_bl_enter = UI.OnBlAdd,
	baa_bl_esc = UI.OnBlEsc,
	baa_bl_changed = UI.OnBlChanged,
}

local function OnSecond()
	BAA.tick = BAA.tick + 1
	A.OnSecond()
	UI.CheckPanel()
end

local function OnSlash( p )
	local text = BAA.Lower( BAA.Trim( BAA.S( p.text ) ) )
	if text == "/baa" then UI.ShowWindow( true ) end
	--@debug
	if text == "/baa debug" then
		BAA.DEBUG = not BAA.DEBUG
		BAA.Cfg.Save()
		BAA.Chat( "отладка " .. ( BAA.DEBUG and "включена: пишу в Personal\\Logs\\mods.txt" or "выключена" ) )
		if BAA.DEBUG then BAA.Probe.Report() end
	end
	--@end
end

local function FriendsChanged() BAA.Filter.RebuildFriends() end

local function On( ev, fn )
	common.RegisterEventHandler( fn, ev )
end

-- AOPanel: подписки ставятся до появления аватара, а кнопка - после готовности UI.
local panelReady, panelSeen, panelRegistered = false, false, false
local panelNames = { "UserAddon/AOPanelMod", "UserAddon/AOPanel", "UserAddon/AOPanelModFetish" }

local function PanelLoaded()
	for _, name in ipairs( panelNames ) do
		local info = common.GetAddonInfo( name )
		-- Ожидаем: панель не установлена или выключена - оставляем отдельную кнопку.
		if info and info.state == ADDON_STATE_LOADED then return true end
	end
	return false
end

-- Панель копирует дескриптор и пересоздаёт контейнер при изменении настроек.
-- При снятой галочке Show контейнер скрыт или с самого входа отсутствует.
local panelSlot
local function WatchSlot( slot )
	if panelSlot and panelSlot:IsValid() then
		if slot and panelSlot:GetInstanceId() == slot:GetInstanceId() then return end
		panelSlot:SetOnShowNotification( false )
	end
	panelSlot = slot
	if slot then slot:SetOnShowNotification( true ) end
end

local function SyncPanel()
	if not panelRegistered then return end
	for _, name in ipairs( panelNames ) do
		local form = common.GetAddonMainForm( name )
		-- Ожидаем: другая версия панели или форма ещё не создана — проверим снова на секундном событии.
		local main = form and form:GetChildUnchecked( "MainPanel", false )
		if main then
			local slot = main:GetChildUnchecked( "BestAutoAccept", false )
			WatchSlot( slot )
			BAA.Show( BAA.W( "BAAHost" ), not slot or not slot:IsVisible() )
			if slot then
				BAA.SetTex( slot:GetChildUnchecked( "BestAutoAccepticon", false ), UI.panelIcon )
			end
			return
		end
	end
	WatchSlot( nil )
	local info = common.GetAddonInfo( "UserAddon/AOPanelModFetish" )
	BAA.Show( BAA.W( "BAAHost" ), info and info.state == ADDON_STATE_LOADED or false )
end
UI.SyncPanel = SyncPanel

-- Пересоздание кнопки не всегда сопровождается событием видимости старого виджета.
function UI.CheckPanel()
	if panelRegistered and ( not panelSlot or not panelSlot:IsValid() ) then SyncPanel() end
end

common.RegisterEventHandler( function( p )
	if panelSlot and panelSlot:IsValid() and p.widget and p.widget:IsValid()
		and p.widget:GetInstanceId() == panelSlot:GetInstanceId() then SyncPanel() end
end, "EVENT_WIDGET_SHOW_CHANGED" )

local function PanelRegister()
	if not panelReady then return end
	common.SendUserModsEvent( "AOPANEL_SEND_ADDON", {
		name = "BestAutoAccept", sysName = "BestAutoAccept",
		param = { ptype = "button", size = 22, icon = BAA.W( "AOPanelIcon" ),
			header = { val = userMods.ToWString( "" ) } }
	} )
	panelRegistered = true
	SyncPanel()
end

local function PanelStart()
	panelSeen = true
	PanelRegister() -- повторный START означает, что панель пересоздала свои кнопки
end

local function PanelState( p )
	if p.name == "UserAddon/BestAutoAccept" and ( p.state == ADDON_STATE_UNLOADING or p.state == ADDON_STATE_RELOADING ) then
		panelRegistered = false
		WatchSlot( nil )
		return
	end
	if p.name ~= panelNames[ 1 ] and p.name ~= panelNames[ 2 ] and p.name ~= panelNames[ 3 ] then return end
	if p.state == ADDON_STATE_LOADED then
		panelSeen = true
		if not panelRegistered then PanelRegister() end
	elseif p.state == ADDON_STATE_UNLOADING or p.state == ADDON_STATE_NOT_LOADED
		or p.state == ADDON_STATE_NOT_INITED or p.state == ADDON_STATE_RELOADING then
		panelSeen, panelRegistered = false, false
		WatchSlot( nil )
		if panelReady then BAA.Show( BAA.W( "BAAHost" ), true ) end
	end
end

local function InitPanel()
	panelReady = true
	if panelSeen or PanelLoaded() then PanelRegister() end
end

common.RegisterEventHandler( PanelStart, "AOPANEL_START" )
common.RegisterEventHandler( PanelState, "EVENT_ADDON_LOAD_STATE_CHANGED" )
common.RegisterEventHandler( function( p )
	if panelReady and p.sender == "BestAutoAccept" then UI.ToggleWindow() end
end, "AOPANEL_BUTTON_LEFT_CLICK" )
common.RegisterEventHandler( function( p )
	if panelReady and p.sender == "BestAutoAccept" then UI.OnPause() end
end, "AOPANEL_BUTTON_RIGHT_CLICK" )

local function Start()
	if started then return end
	started = true
	BAA.Cfg.Load()
	UI.Init()

	BAA.MoveWindowPlaces()
	DnD.Init( BAA.W( "BAAHost" ), BAA.W( "BAAButton" ), true, true )
	DnD.Init( BAA.W( "BAAWindow" ), BAA.W( "Header" ), true, true )
	local stop = DnD.StopDragging
	DnD.StopDragging = function( ... )
		if ButtonDragMoved() then dragEnd = BAA.tick end
		return stop( ... )
	end

	for name, fn in pairs( CLICKS ) do common.RegisterReactionHandler( Click( name, fn ), name ) end
	for name, fn in pairs( OTHER_REACTIONS ) do common.RegisterReactionHandler( fn, name ) end

	--@debug
	for _, ev in ipairs( BAA.Probe.EVENTS ) do On( ev, BAA.Probe.Event( ev ) ) end
	On( "EVENT_QUESTION_RESULTS_CHANGED", BAA.Probe.QuestionResults )
	--@end
	On( "EVENT_SECOND_TIMER", OnSecond )
	On( "EVENT_UNKNOWN_SLASH_COMMAND", OnSlash )
	On( "EVENT_CHAT_MESSAGE", A.OnChatMessage )
	On( "EVENT_GROUP_INVITE_FAILED", A.OnGroupInviteFailed )
	On( "EVENT_ITEMS_EXCHANGE_ERROR", A.OnExchangeError )
	On( "EVENT_GROUP_INVITE", A.OnGroupInvite )
	On( "EVENT_RAID_INVITE", A.OnRaidInvite )
	On( "EVENT_RESURRECT_REQUESTED", A.OnResurrect )
	On( "EVENT_RESURRECT_REJECTED", A.OnResurrectRejected )
	On( "EVENT_READY_CHECK_STARTED", A.OnReadyCheckStarted )
	On( "EVENT_READY_CHECK_ENDED", A.OnReadyCheckEnded )
	On( "EVENT_LFG_VOTE", A.OnLfgVote )
	On( "EVENT_LFG_JOIN", A.OnLfgJoin )
	On( "EVENT_QUESTION_REMOVED", A.OnQuestionRemoved )
	On( "EVENT_TELEPORT_OFFER_REQUEST", A.OnTeleportOffer )
	On( "EVENT_MATCH_MAKING_EVENT_TELEPORT_REQUEST", A.OnMatchTeleport )
	On( "EVENT_QUESTION_ADDED", A.OnQuestionAdded )
	On( "EVENT_QUESTION_RESULTS_CHANGED", A.OnRoleResults )
	On( "EVENT_LFG_VOTE_TERMINATE", A.OnVoteEnd )
	On( "EVENT_AVATAR_FRIEND_LIST_LOADED", FriendsChanged )
	On( "EVENT_AVATAR_FRIEND_LIST_CHANGED", FriendsChanged )
	On( "EVENT_AVATAR_FRIEND_ADDED", FriendsChanged )
	On( "EVENT_AVATAR_FRIEND_REMOVED", FriendsChanged )
	-- «Взять на руки»: события нет в документации с 15.0.03, подписка на него проходит без ошибок
	-- Ожидаем: если клиент перестанет знать это событие, ошибка подписки попадёт в mods.txt; подписка стоит последней, чтобы не сорвать остальной запуск
	On( "EVENT_TAKE_ON_HANDS_REQUEST", A.OnTakeOnHands )

	BAA.Filter.RebuildFriends()
	UI.Render()
	BAA.Log( "BestAutoAccept " .. BAA.VERSION .. " загружен" ) --@debug
	if BAA.DEBUG then BAA.Probe.Report() end --@debug
	InitPanel()
	BAA.InitRoleOutline()
end

common.RegisterEventHandler( Start, "EVENT_AVATAR_CREATED" )
if avatar.IsExist() then Start() end
