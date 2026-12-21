-- Карточка очереди LFG. Ни один штатный виджет не должен получить Show.
local seq = 0
local function Add( parent, name, x )
	seq = seq + 1
	local w = { id = seq, visible = true, children = {}, requests = 0 }
	if parent then parent.children[ name ] = w end
	function w:GetId() return self.id end
	function w:GetInstanceId() return self.id end
	function w:IsValid() return not self.destroyed end
	function w:GetChildUnchecked( key ) return self.children[ key ] end
	function w:IsVisibleEx() return self.visible and ( not parent or parent:IsVisibleEx() ) end
	function w:GetBackgroundTexture() return self.texture end
	function w:GetRealRect() return { x1 = x, x2 = x + 40, y1 = 100, y2 = 140 } end
	function w:SetOnShowNotification( on )
		assert( self:IsValid() )
		self.requests = self.requests + ( on and 1 or -1 )
		assert( self.requests == 0 or self.requests == 1 )
	end
	return w
end

local form = Add( nil, "Root" )
local list = Add( form, "LFG" )
local panel = Add( Add( Add( list, "Current" ), "Event" ), "EventInfo" )
local icon = Add( Add( panel, "Current" ), "Icon" )
local count = Add( Add( panel, "Tank", 100 ), "Count" )
Add( panel, "Healer", 200 )
Add( panel, "DamageDealer", 300 )
local previous = common.GetAddonMainForm
common.GetAddonMainForm = function( name )
	if name == "LFG" then return form end
	return previous( name )
end
common.GetPosConverterParams = function()
	return { realSizeX = 1920, realSizeY = 1080, fullVirtualSizeX = 1440, fullVirtualSizeY = 810 }
end
local roles = { [1] = ENUM_LFGRole_Healer }
local reads = 0
matchMaking = {
	GetEvents = function() reads = reads + 1 return { [0] = 1, [1] = 2 } end,
	GetEventInfo = function( id ) return { isAvatarJoined = roles[ id ] ~= nil } end,
	GetMembersRoles = function( id )
		return { [0] = { id = {}, role = ENUM_LFGRole_Tank }, [1] = { id = ME.id, role = roles[ id ] } }
	end
}
local outline = BAA.W( "BAARoleOutline" )
local function State( state ) EVENTS.EVENT_ADDON_LOAD_STATE_CHANGED( { name = "LFG", state = state } ) end
local function Visible( w, value )
	w.visible = value
	assert( w.requests == 1 )
	EVENTS.EVENT_WIDGET_SHOW_CHANGED( { widget = w } )
end
local changed = EVENTS.EVENT_MATCH_MAKING_MEMBERS_ROLES_CHANGED
BAA.cfg.paused, BAA.cfg.acc.activity = true, false
count.visible = false
State( ADDON_STATE_LOADED )
assert( not outline.visible and reads == 0 )
Visible( count, true )
assert( outline.visible and outline.pl.posX == 145 and outline.pl.posY == 70 )
assert( outline.pl.sizeX == 40 and outline.pl.sizeY == 40 )
EVENTS.EVENT_SECOND_TIMER( {} )
assert( reads == 1 )
Visible( list, false )
assert( not outline.visible )
Visible( list, true )
assert( outline.visible )
Visible( panel, false )
assert( not outline.visible )
Visible( panel, true )
assert( outline.visible )
Visible( count, false )
assert( not outline.visible )
roles[1] = ENUM_LFGRole_Tank
Visible( count, true )
assert( outline.visible and outline.pl.posX == 70 )
roles[2] = ENUM_LFGRole_DamageDealer
changed( {} )
assert( not outline.visible )
icon.texture = 42
panel.children.DamageDealer.texture = 42
changed( {} )
assert( outline.visible and outline.pl.posX == 220 )
roles[2] = nil
changed( {} )
assert( not outline.visible )
roles[1] = ENUM_LFGRole_DamageDealer
changed( {} )
assert( outline.visible )
roles[1] = nil
EVENTS.EVENT_MATCH_MAKING_EVENT_QUEUE_REMOVED( {} )
assert( not outline.visible )
roles[1] = ENUM_LFGRole_DamageDealer
EVENTS.EVENT_MATCH_MAKING_EVENT_QUEUE_ADDED( {} )
assert( outline.visible )
State( 4 )
assert( not outline.visible and list.requests == 0 and panel.requests == 0 and count.requests == 0 )
State( ADDON_STATE_LOADED )
assert( outline.visible and list.requests == 1 )
list.destroyed = true
form = nil
EVENTS.EVENT_SECOND_TIMER( {} )
assert( not outline.visible and panel.requests == 0 and count.requests == 0 )
print( "LFG role outline OK" )
