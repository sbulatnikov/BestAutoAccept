-- Подсветка роли на штатной карточке активности. Не участвует в ответе на приглашение.
local names = { "Tank", "Healer", "DamageDealer" }
local outline, lastX, lastY, lastW, lastH
local queuedRole, queueCount, retries, dirty = nil, 0, 3, true

local function Child( parent, name )
	if parent then return parent:GetChildUnchecked( name, false ) end
end

local listWatch, panelWatch, countWatch

-- SetOnShowNotification меняет счётчик, поэтому на каждый экземпляр подписываемся один раз.
local function Watch( previous, nextWidget )
	if previous and previous:IsValid() then
		if nextWidget and previous:GetId() == nextWidget:GetId() then return previous end
		previous:SetOnShowNotification( false )
	end
	if nextWidget then nextWidget:SetOnShowNotification( true ) end
	return nextWidget
end

local function Detach()
	listWatch = Watch( listWatch, nil )
	panelWatch = Watch( panelWatch, nil )
	countWatch = Watch( countWatch, nil )
end

local function Panel()
	local form = common.GetAddonMainForm( "LFG" )
	local list = Child( form, "LFG" )
	local panel = Child( Child( Child( list, "Current" ), "Event" ), "EventInfo" )
	listWatch = Watch( listWatch, list )
	panelWatch = Watch( panelWatch, panel )
	countWatch = Watch( countWatch, Child( Child( panel, "Tank" ), "Count" ) )
	if list and list:IsVisibleEx() and panel and panel:IsVisibleEx()
		and countWatch and countWatch:IsVisibleEx() then return panel end
end

local function RoleName( role )
	if role == nil then return end
	if role == ENUM_LFGRole_Tank then return "Tank" end
	if role == ENUM_LFGRole_Healer then return "Healer" end
	if role == ENUM_LFGRole_DamageDealer then return "DamageDealer" end
end

-- Для нескольких очередей допускаем общий ответ лишь при полном совпадении.
local function ReadQueues()
	local same = true
	queuedRole, queueCount = nil, 0
	for _, id in pairs( matchMaking.GetEvents() or {} ) do
		local info = matchMaking.GetEventInfo( id )
		if info and info.isAvatarJoined then
			queueCount = queueCount + 1
			local role
			for _, member in pairs( matchMaking.GetMembersRoles( id ) or {} ) do
				if member.id == avatar.GetId() then
					role = RoleName( member.role )
					break
				end
			end
			if not role or ( queuedRole and queuedRole ~= role ) then same = false end
			queuedRole = role
		end
	end
	if not same then queuedRole = nil end
	dirty = false
end

-- Штатный ClassCurrentEventInfo выставляет Current/Icon для выбранной очереди.
local function IconRole( panel )
	local icon = Child( Child( panel, "Current" ), "Icon" )
	local texture = icon and icon:GetBackgroundTexture()
	if not texture then return end
	local match
	for _, name in ipairs( names ) do
		local w = Child( panel, name )
		if w and w:GetBackgroundTexture() == texture then
			if match then return end
			match = name
		end
	end
	return match
end

local function Draw( target )
	if not target or not target:IsVisibleEx() then return BAA.Show( outline, false ) end
	local r, c = target:GetRealRect(), common.GetPosConverterParams()
	if c.realSizeX <= 0 or c.realSizeY <= 0 or r.x2 <= r.x1 or r.y2 <= r.y1 then
		return BAA.Show( outline, false )
	end
	-- Округляем каждую грань отдельно. Пять единиц снаружи под контур и свечение.
	local sx, sy = c.fullVirtualSizeX / c.realSizeX, c.fullVirtualSizeY / c.realSizeY
	local x = math.floor( r.x1 * sx + 0.5 ) - 5
	local y = math.floor( r.y1 * sy + 0.5 ) - 5
	local w = math.floor( r.x2 * sx + 0.5 ) + 5 - x
	local h = math.floor( r.y2 * sy + 0.5 ) + 5 - y
	if x ~= lastX or y ~= lastY or w ~= lastW or h ~= lastH then
		outline:SetPlacementPlain( { posX = x, posY = y, sizeX = w, sizeY = h } )
		lastX, lastY, lastW, lastH = x, y, w, h
	end
	BAA.Show( outline, true )
end

local function Hide()
	dirty, retries = true, 3
	BAA.Show( outline, false )
end

local function Refresh()
	local panel = Panel()
	if not panel then return Hide() end
	if dirty then ReadQueues() end
	local role = IconRole( panel )
	-- Событие очереди может прийти раньше обновления штатной карточки.
	local conflict = role and queuedRole and role ~= queuedRole
	if queueCount == 0 or conflict or not ( role or queuedRole ) then
		if retries > 0 then dirty, retries = true, retries - 1 end
		return Draw( nil )
	end
	Draw( Child( panel, role or queuedRole ) )
end

local function Invalidate()
	dirty, retries = true, 3
	Refresh()
end

local function Matches( watched, id )
	return watched and watched:IsValid() and watched:GetId() == id
end

local function VisibilityChanged( p )
	local widget = p.widget
	if not widget or not widget:IsValid() then return end
	local id = widget:GetId()
	if Matches( listWatch, id ) or Matches( panelWatch, id ) or Matches( countWatch, id ) then
		if not widget:IsVisibleEx() then return Hide() end
		Invalidate()
	end
end

local function StateChanged( p )
	if p.name == "LFG" then
		if p.state == ADDON_STATE_LOADED then return Invalidate() end
		Detach()
		Hide()
	elseif p.name == "UserAddon/BestAutoAccept" and
		( p.state == ADDON_STATE_UNLOADING or p.state == ADDON_STATE_RELOADING ) then
		Detach()
	end
end

function BAA.InitRoleOutline()
	outline = BAA.W( "BAARoleOutline" )
	common.RegisterEventHandler( VisibilityChanged, "EVENT_WIDGET_SHOW_CHANGED" )
	common.RegisterEventHandler( StateChanged, "EVENT_ADDON_LOAD_STATE_CHANGED" )
	common.RegisterEventHandler( Refresh, "EVENT_SECOND_TIMER" )
	for _, event in ipairs( { "EVENT_MATCH_MAKING_EVENT_QUEUE_ADDED",
		"EVENT_MATCH_MAKING_EVENT_QUEUE_REMOVED", "EVENT_MATCH_MAKING_EVENT_QUEUES_REMOVED",
		"EVENT_MATCH_MAKING_MEMBERS_ROLES_CHANGED", "EVENT_POS_CONVERTER_CHANGED" } ) do
		common.RegisterEventHandler( Invalidate, event )
	end
	Refresh()
end
