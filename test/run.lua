-- Прогон логики BestAutoAccept на заглушках:
--   texlua test/run.lua <папка исходников> <папка скриптов>
-- Скрипты — lua/, пропущенные через tools/strip_debug.py (обычная сборка без отладки).
local ROOT = arg and arg[ 1 ] or "."
local L = ( arg and arg[ 2 ] or ( ROOT .. "/lua" ) ) .. "/"
dofile( ROOT .. "/test/mock.lua" )
for _, f in ipairs( { "LibDnD", "Util", "Config", "Filter", "Probe", "Actions", "UI", "RoleOutline", "Main" } ) do
	local fh = io.open( L .. f .. ".lua" )
	if fh then fh:close() dofile( L .. f .. ".lua" ) end
end

local function ev( name, p ) if name == "EVENT_SECOND_TIMER" then AdvanceDelay( 1000 ) end print( "EVENT " .. name ) EVENTS[ name ]( p or {} ) end
local function click( r, w, extra )
	print( "CLICK " .. r .. " " .. ( w and w.name or "" ) )
	local p = { widget = w, sender = w and w.name, active = true }
	for k, v in pairs( extra or {} ) do p[ k ] = v end
	REACTIONS[ r ]( p )
end
local function WS( s ) return userMods.ToWString( s ) end
local function whisper( from, text, extra )
	local p = { sender = WS( from ), msg = WS( text ), chatType = CHAT_TYPE_WHISPER, isEcho = false, senderUniqueId = { u = from }, spamWeight = 0 }
	for k, v in pairs( extra or {} ) do p[ k ] = v end
	ev( "EVENT_CHAT_MESSAGE", p )
end
local W = BAA.W

assert( BAA.cfg.react.friends and BAA.cfg.react.guild and not BAA.cfg.react.all )
click( "baa_main", W( "BAAButton" ) )
assert( W( "BAAWindow" ).visible, "окно не открылось" )
-- сегменты
click( "baa_seg", W( "SegFriends" ) )       -- friends off (guild still on)
assert( not BAA.cfg.react.friends )
for _ = 1, 2 do
	click( "baa_seg", W( "SegGuild" ) )
	assert( BAA.cfg.react.guild and W( "SegGuild" ).variant == 1 )
end
click( "baa_seg", W( "SegAll" ) )
assert( BAA.cfg.react.all and not BAA.cfg.react.guild )
click( "baa_seg", W( "SegAll" ) )
assert( not BAA.cfg.react.all and BAA.cfg.react.guild and not BAA.cfg.react.friends, "память выбора" )
click( "baa_seg", W( "SegFriends" ) )
-- команды
local row3 = W( "CmdRow3" )
click( "baa_cmd_switch", BAA.Child( row3, "CmdSwitch" ) )
assert( BAA.cfg.cmds.ready.on == false )
click( "baa_cmd_switch", BAA.Child( row3, "CmdSwitch" ) )
local box1 = BAA.Child( W( "CmdRow1" ), "CdBox" )
click( "baa_cd_plus", BAA.Child( box1, "CdPlus" ) )
assert( BAA.cfg.cmds.invite.cd == 5, BAA.cfg.cmds.invite.cd )
REACTIONS.baa_cd_down( { widget = box1 } )
assert( BAA.cfg.cmds.invite.cd == 0 )
local edit = BAA.Child( box1, "CdEdit" )
REACTIONS.baa_cd_focus( { widget = edit, active = true } )
edit.text = "42"
REACTIONS.baa_cd_enter( { widget = edit } )
assert( BAA.cfg.cmds.invite.cd == 30, BAA.cfg.cmds.invite.cd )
REACTIONS.baa_cd_focus( { widget = edit, active = true } )
edit.text = "abc"
REACTIONS.baa_cd_focus( { widget = edit, active = false } )
assert( BAA.cfg.cmds.invite.cd == 30 and edit.text == "30", edit.text )
edit.text = "9999"; REACTIONS.baa_cd_enter( { widget = edit } )
assert( BAA.cfg.cmds.invite.cd == 30 )
BAA.cfg.cmds.invite.cd = 0
-- автопринятие
click( "baa_acc_switch", BAA.Child( W( "AccRow3" ), "AccSwitch" ) )
assert( BAA.cfg.acc.vehicle == false )
assert( W( "BAAButton" ).variant == 1 )
click( "baa_acc_switch", BAA.Child( W( "AccRow3" ), "AccSwitch" ) )
-- подсказки
assert( not W( "Tooltip" ).visible )
-- чёрный список
click( "baa_gear", W( "HdrGear" ) )
assert( W( "SettingsPage" ).visible )
local ed = W( "BlEdit" )
ed.text = "Борогрим"; click( "baa_bl_add", W( "BlAdd" ) )
ed.text = "  борогрим "; click( "baa_bl_add", W( "BlAdd" ) )
print( "BL:", table.concat( BAA.cfg.bl, "," ) )
ed.text = "Ки"; click( "baa_bl_add", W( "BlAdd" ) )
assert( W( "BlInputErr" ).visible )
ed.text = "Злобоглаз"; click( "baa_bl_add", W( "BlAdd" ) )
assert( #BAA.cfg.bl == 2, #BAA.cfg.bl )
assert( W( "BlCount" ).val == "2 персонажа", W( "BlCount" ).val )
local rowW = { name = "BlRemove", GetParent = function() return { GetName = function() return "BlRow1" end } end, GetInstanceId = function() return "x" end }
REACTIONS.baa_bl_remove( { widget = rowW, active = true } )
assert( #BAA.cfg.bl == 1 and BAA.cfg.bl[ 1 ] == "Борогрим" )
assert( CONFIG.BestAutoAccept.baa.bl[ 1 ] == "Борогрим" )
-- Добавление в начало двигает существующие виджеты, удаление уничтожает только свой.
local list = W( "BlList" )
local kept = list.items[ 1 ]
ed.text = "Злобоглаз"; click( "baa_bl_add", W( "BlAdd" ) )
assert( list.items[ 2 ] == kept and not kept.destroyed )
local removed = list.items[ 1 ]
REACTIONS.baa_bl_remove( { widget = rowW, active = true } )
assert( list.items[ 1 ] == kept and removed.destroyed and not kept.destroyed )

click( "baa_gear", W( "HdrGear" ) )

click( "baa_main_rc", W( "BAAButton" ) ) assert( BAA.cfg.paused and W( "BAAButton" ).variant == 3 )
click( "baa_main_rc", W( "BAAButton" ) ) assert( not BAA.cfg.paused )
print( "\n=== команды ===" )
BAA.cfg.cmds.invite.cd = 2
whisper( "Арагорн", "++" )          -- друг, вне группы: ждёт 2 с
whisper( "Арагорн", "++" )          -- уже ждёт
assert( #CALLS == 0, "сработало без задержки" )
ev( "EVENT_SECOND_TIMER" ) assert( #CALLS == 0 )
ev( "EVENT_SECOND_TIMER" ) assert( #CALLS == 1 and CALLS[ 1 ] == "group.InviteByName Арагорн", CALLS[ 1 ] )
BAA.cfg.cmds.invite.cd = 0
whisper( "Борогрим", "++" )         -- ЧС
whisper( "Чужой", "++" )            -- не друг
whisper( "Луноликая", " ++ " )      -- согильдейка, пробелы
STATE.kind = "party"; STATE.members = { "Я", "Луноликая", "Арагорн" }
NOW = NOW + 60000
whisper( "Арагорн", "!!" )
whisper( "Арагорн", "??" )
whisper( "Арагорн", "##" )
STATE.units = { { o = "Арагорн" } }
whisper( "Арагорн", ">>", { senderId = { o = "Арагорн" } } )
assert( W( "FollowPrompt" ).visible )
click( "baa_follow", W( "FollowButton" ) )
do
	local switch = W( "AutoRaidSwitch" )
	local full = { name = WS( "Арагорн" ), sysReason = "ENUM_GROUP_INVITE_FAILED_FULL_GROUP" }
	local n = #CALLS
	assert( BAA.cfg.autoRaid == false and switch.variant == 0 )
	STATE.members = { "Я", "a", "b", "c", "d" }
	whisper( "Арагорн", "++" )
	assert( CALLS[ n + 1 ] == "group.InviteByName Арагорн" )
	STATE.members[ 6 ] = "e"
	ev( "EVENT_GROUP_INVITE_FAILED", full )
	whisper( "Арагорн", "++" )
	ev( "EVENT_SECOND_TIMER" )
	assert( #CALLS == n + 1 and STATE.kind == "party" and not BAA.Act.pendingRaidInvite )
	click( "baa_auto_raid", switch )
	BAA.Cfg.Load()
	assert( BAA.cfg.autoRaid and switch.variant == 1 )
	whisper( "Арагорн", "++" )
	assert( CALLS[ n + 2 ] == "raid.Create" )
	ev( "EVENT_SECOND_TIMER" )
	assert( CALLS[ n + 3 ] == "raid.InviteByName Арагорн" )
	STATE.kind, STATE.members[ 6 ] = "party", nil
	whisper( "Арагорн", "++" )
	ev( "EVENT_GROUP_INVITE_FAILED", full )
	assert( CALLS[ n + 5 ] == "raid.Create" )
	click( "baa_auto_raid", switch )
	ev( "EVENT_SECOND_TIMER" )
	assert( #CALLS == n + 5 and not BAA.Act.pendingRaidInvite )
	whisper( "Арагорн", "++" )
	assert( CALLS[ n + 6 ] == "raid.InviteByName Арагорн" )
end
whisper( "Арагорн", "++", { chatType = 1 } ) -- не личка
BAA.cfg.paused = true; NOW = NOW + 60000; whisper( "Арагорн", "??" ); BAA.cfg.paused = false

print( "\n=== автопринятие ===" )
ev( "EVENT_GROUP_INVITE", { inviterName = WS( "Луноликая" ) } )
ev( "EVENT_RAID_INVITE", { inviterName = WS( "Чужой" ) } )
ev( "EVENT_RESURRECT_REQUESTED", { resurrecterName = WS( "Арагорн" ), unitId = { o = "Арагорн" } } )
ev( "EVENT_LFG_VOTE", { initiator = WS( "Арагорн" ), roles = { 2 } } )
ev( "EVENT_TELEPORT_OFFER_REQUEST", { requesterId = { o = "Луноликая" } } )
STATE.question = { type = "x", questionData = { questionCustomData = { text = WS( "<html>[<r name=\"caster\"/>] предлагает вам занять пассажирское место Молнии. Вы согласны?</html>" ) } },
	clientData = { [ 0 ] = { name = "caster", text = WS( "Арагорн" ) } } }
ev( "EVENT_QUESTION_ADDED", { id = 1 } )
STATE.question = { type = "x", questionData = { questionCustomData = { text = WS( "Хотите на руки?" ) } }, clientData = {} }
ev( "EVENT_QUESTION_ADDED", { id = 2 } )
STATE.question = { type = "QuizQuestion", questionData = { questionCustomData = { text = WS( "<html>Выбрано сражение: «<r name=\"event\"/>». Вы готовы вступить в очередь?</html>" ) } }, clientData = { [ 0 ] = { name = "event" } } }
ev( "EVENT_QUESTION_ADDED", { id = 5 } )
local n0 = #CALLS
STATE.question = { type = "QuizQuestion", questionData = { questionCustomData = { sysType = "ENUM_QuizQuestionType_CHOICE_ROLES", text = WS( "x" ) } }, clientData = { [ 0 ] = { name = "event" } } }
ev( "EVENT_QUESTION_ADDED", { id = 6 } )
assert( CALLS[ #CALLS ]:find( "roles=6" ), CALLS[ #CALLS ] )
for i = 1, 6 do ev( "EVENT_SECOND_TIMER" ) end
assert( not W( "Toast1" ).visible )
ev( "EVENT_UNKNOWN_SLASH_COMMAND", { text = WS( "/baa" ) } )
assert( W( "BAAWindow" ).visible )
print( "\n=== проверка готовности ===" )
local function uid( n ) for _, m in pairs( group.GetMembers() ) do if m.name.s == n then return m.uniqueId end end end
STATE.kind = "party"; STATE.members = { "Я", "Луноликая", "Арагорн", "Чужой" }
local MEMBERS = group.GetMembers()
group.GetMembers = function() return MEMBERS end
ME.uid = MEMBERS[ 1 ].uniqueId
local function check( left, mine ) STATE.ready = { isInProgress = true, remainingTimeMs = left, members = { { uniqueId = ME.uid, state = mine or 0 } } } end
-- строка 7: переключатель и поле задержки
local row6 = W( "AccRow6" )
local box6 = BAA.Child( row6, "CdBox" )
assert( BAA.cfg.acc.ready == true and BAA.cfg.accCd.ready == 0 )
click( "baa_cd_plus", BAA.Child( box6, "CdPlus" ) )
assert( BAA.cfg.accCd.ready == 5 and BAA.cfg.cmds.invite.cd == 0 )
local e7 = BAA.Child( box6, "CdEdit" )
REACTIONS.baa_cd_focus( { widget = e7, active = true } ); e7.text = "99"; REACTIONS.baa_cd_enter( { widget = e7 } )
assert( BAA.cfg.accCd.ready == 30 and e7.text == "30", e7.text )
REACTIONS.baa_cd_down( { widget = box6 } ) assert( BAA.cfg.accCd.ready == 25 )
BAA.cfg.accCd.ready = 0
local n = #CALLS
check( 30000 ); ev( "EVENT_READY_CHECK_STARTED", { initiatorId = MEMBERS[ 3 ].uniqueId } )   -- друг, сразу
assert( #CALLS == n + 1 and CALLS[ #CALLS ] == "group.ReportReadyCheck true", CALLS[ #CALLS ] )
assert( #RELOADS == 0 ) ev( "EVENT_SECOND_TIMER" )
assert( #RELOADS == 1 and RELOADS[ 1 ] == "ContextUniMessageBox", "окно игры не закрыто" )
ev( "EVENT_SECOND_TIMER" ) assert( #RELOADS == 1, "перезагрузка повторилась" )
ev( "EVENT_READY_CHECK_STARTED", { initiatorId = MEMBERS[ 4 ].uniqueId } )   -- чужой
ev( "EVENT_READY_CHECK_STARTED", { initiatorId = ME.uid } )                  -- сам
assert( #CALLS == n + 1, "ответил чужому или себе" )
BAA.cfg.accCd.ready = 3
ev( "EVENT_READY_CHECK_STARTED", { initiatorId = MEMBERS[ 2 ].uniqueId } )
ev( "EVENT_SECOND_TIMER" ) ev( "EVENT_SECOND_TIMER" ) assert( #CALLS == n + 1 )
ev( "EVENT_SECOND_TIMER" ) assert( #CALLS == n + 2, "не ответил после задержки" )
-- ответил сам за время задержки
ev( "EVENT_READY_CHECK_STARTED", { initiatorId = MEMBERS[ 2 ].uniqueId } )
check( 30000, 2 ) for i = 1, 4 do ev( "EVENT_SECOND_TIMER" ) end assert( #CALLS == n + 2, "перебил ручной ответ" )
-- проверка закончилась раньше
check( 30000 ); ev( "EVENT_READY_CHECK_STARTED", { initiatorId = MEMBERS[ 2 ].uniqueId } )
ev( "EVENT_READY_CHECK_ENDED" ) for i = 1, 4 do ev( "EVENT_SECOND_TIMER" ) end assert( #CALLS == n + 2 )
-- задержка длиннее остатка проверки: укорачиваем
BAA.cfg.accCd.ready = 30; check( 5000 ); ev( "EVENT_READY_CHECK_STARTED", { initiatorId = MEMBERS[ 2 ].uniqueId } )
for i = 1, 3 do ev( "EVENT_SECOND_TIMER" ) end assert( #CALLS == n + 3, "не уложился в остаток" )
-- выключено / пауза
click( "baa_acc_switch", BAA.Child( row6, "AccSwitch" ) ) assert( BAA.cfg.acc.ready == false )
BAA.cfg.accCd.ready = 0; check( 30000 ); ev( "EVENT_READY_CHECK_STARTED", { initiatorId = MEMBERS[ 2 ].uniqueId } )
assert( #CALLS == n + 3 )
click( "baa_cd_plus", BAA.Child( box6, "CdPlus" ) ) assert( BAA.cfg.accCd.ready == 0, "поле меняется у выключенного" )
click( "baa_acc_switch", BAA.Child( row6, "AccSwitch" ) )
assert( CONFIG.BestAutoAccept.baa.accCd.ready == 0 and CONFIG.BestAutoAccept.baa.acc.ready == true )
ev( "EVENT_SECOND_TIMER" ) assert( #RELOADS == 1, #RELOADS )   -- новая проверка отменяет закрытие окна предыдущей
STATE.boxState = 2; BAA.cfg.accCd.ready = 0; check( 30000 ); ev( "EVENT_READY_CHECK_STARTED", { initiatorId = MEMBERS[ 2 ].uniqueId } )
ev( "EVENT_SECOND_TIMER" ) assert( #RELOADS == 1, "перезагрузил незагруженный аддон" )
-- Действия работают без всплывающих сообщений и без переключателя уведомлений.
local nquiet = #CALLS
ev( "EVENT_RESURRECT_REQUESTED", { resurrecterName = WS( "Арагорн" ), unitId = { o = "Арагорн" } } )
assert( #CALLS == nquiet + 1 and not W( "Toast1" ).visible )
assert( REACTIONS.baa_tip == nil and REACTIONS.baa_notify_switch == nil )
CONFIG.BestAutoAccept.baa.toasts = true
BAA.Cfg.Load()
assert( BAA.cfg.toasts == nil )
if BAA.DEBUG ~= nil then
	print( "\n=== отладочная сборка ===" )
	ev( "EVENT_UNKNOWN_SLASH_COMMAND", { text = WS( "/baa debug" ) } )
	ev( "EVENT_QUESTION_ADDED", { id = 3 } )
else
	assert( BAA.Log == nil and BAA.Probe == nil, "в обычной сборке осталась отладка" )
end
-- Форма раньше называлась MainForm: места кнопки и окон, сохранённые LibDnD, переезжают на новое имя формы
CONFIG.BestAutoAccept = CONFIG.BestAutoAccept or {}
CONFIG.BestAutoAccept.keepMe = 7
CONFIG.BestAutoAccept[ "DnD:MainForm.BAAWindow" ] = { posX = 111, posY = 222 }
CONFIG.BestAutoAccept[ "DnD:MainForm.Twice" ] = { posX = 1 }
CONFIG.BestAutoAccept[ "DnD:BestAutoAccept.Twice" ] = { posX = 2 }
BAA.MoveWindowPlaces()
do
	local cfg = CONFIG.BestAutoAccept
	local moved = cfg[ "DnD:BestAutoAccept.BAAWindow" ]
	assert( mainForm:GetName() == "BestAutoAccept", "форма называется именем аддона" )
	assert( moved and moved.posX == 111 and moved.posY == 222 and cfg[ "DnD:MainForm.BAAWindow" ] == nil, "место окна переехало на новое имя формы, старый ключ убран" )
	assert( cfg[ "DnD:BestAutoAccept.Twice" ].posX == 2 and cfg[ "DnD:MainForm.Twice" ] == nil, "место, уже сохранённое под новым именем, не затирается" )
	assert( cfg.keepMe == 7, "остальные настройки при переносе не тронуты" )
end
BAA.MoveWindowPlaces()
assert( CONFIG.BestAutoAccept[ "DnD:BestAutoAccept.BAAWindow" ].posX == 111, "повторный перенос ничего не меняет" )

-- Отмена ожидания при паузе сохраняется после снятия паузы; таймеры работают без секундного события.
STATE.kind = "none"; STATE.members = {}; NOW = NOW + 60000
BAA.cfg.cmds.invite.cd = 2
local before = #CALLS
whisper( "Арагорн", "++" )
AdvanceDelay( 1999 ) assert( #CALLS == before )
click( "baa_main_rc", W( "BAAButton" ) )
click( "baa_main_rc", W( "BAAButton" ) )
AdvanceDelay( 1 ) assert( #CALLS == before, "отменённая команда ожила после паузы" )
whisper( "Арагорн", "++" )
AdvanceDelay( 1999 ) assert( #CALLS == before )
AdvanceDelay( 1 ) assert( #CALLS == before + 1, "команда зависит от секундного события" )

-- Подтверждение своего ответа скрывает только VotePopup, список остаётся открыт.
local originalForm = common.GetAddonMainForm
local hidden, popupId, available, visible = 0, 18909, true, true
local popup = {
	GetId = function() return popupId end,
	IsVisibleEx = function() return visible end,
	Show = function( _, show )
		assert( show == false and visible )
		hidden = hidden + 1
	end,
}
local lfg = { GetChildUnchecked = function( _, key, deep )
	assert( not deep )
	if key == "VotePopup" then return popup end
end }
common.GetAddonMainForm = function( name )
	if name == "LFG" then return available and lfg end
	return originalForm( name )
end
local originalManaged = common.GetStateManagedAddons
common.GetStateManagedAddons = function() return { { name = "LFG", state = ADDON_STATE_LOADED } } end
local reloadBase = #RELOADS
STATE.question = { questionData = { questionCustomData = { sysType = "ENUM_QuizQuestionType_CHOICE_ROLES" } }, results = {} }
ev( "EVENT_QUESTION_ADDED", { id = 901 } )
AdvanceDelay( 1000 ) assert( #RELOADS == reloadBase and hidden == 0 )
STATE.question.results = { { playerId = {}, clientData = { { name = "roles", int = 7 } } } }
ev( "EVENT_QUESTION_RESULTS_CHANGED", { id = 901 } )
AdvanceDelay( 500 ) assert( #RELOADS == reloadBase and hidden == 0 )
STATE.question.results[ 1 ].playerId = ME.id
STATE.question.results[ 1 ].clientData[ 1 ].int = 2
ev( "EVENT_QUESTION_RESULTS_CHANGED", { id = 901 } )
AdvanceDelay( 500 ) assert( #RELOADS == reloadBase and hidden == 0 )
STATE.question.results[ 1 ].clientData[ 1 ].int = 7
ev( "EVENT_QUESTION_RESULTS_CHANGED", { id = 901 } )
AdvanceDelay( 499 ) assert( #RELOADS == reloadBase and hidden == 0 )
AdvanceDelay( 1 ) assert( #RELOADS == reloadBase and hidden == 1 )
ev( "EVENT_QUESTION_RESULTS_CHANGED", { id = 901 } )
AdvanceDelay( 1000 ) assert( #RELOADS == reloadBase and hidden == 1 )
-- Новый вопрос отменяет закрытие предыдущего.
ev( "EVENT_QUESTION_ADDED", { id = 902 } )
STATE.question.results = {}
ev( "EVENT_QUESTION_ADDED", { id = 903 } )
AdvanceDelay( 500 ) assert( #RELOADS == reloadBase and hidden == 1 )
-- Если модуль выгружен, не трогаем UI.
available = false
common.GetStateManagedAddons = function() return { { name = "LFG", state = 0 } } end
STATE.question.results = { { playerId = ME.id, clientData = { { name = "roles", int = 7 } } } }
ev( "EVENT_QUESTION_RESULTS_CHANGED", { id = 903 } )
AdvanceDelay( 500 ) assert( #RELOADS == reloadBase and hidden == 1 )
common.GetStateManagedAddons = originalManaged

available = true
-- Реальная последовательность: после SendData сервер присылает новый observer ID.
common.GetStateManagedAddons = function() return { { name = "LFG", state = ADDON_STATE_LOADED } } end
local beforeObserver = #RELOADS
local beforeAnswers = #CALLS
local otherId = {}
STATE.question = { questionData = { questionCustomData = { sysType = "ENUM_QuizQuestionType_CHOICE_ROLES" } },
 endTimeMs = 123456, results = { { playerId = ME.id, clientData = { { name = "roles" } } }, { playerId = otherId } } }
ev( "EVENT_QUESTION_ADDED", { id = 1000 } )
assert( #CALLS == beforeAnswers + 1 )
STATE.question.isObserver = true
STATE.question.results[ 1 ].clientData[ 1 ].int = 6
-- Наблюдательский вопрос с другим сроком не подтверждает наш ответ.
STATE.question.endTimeMs = 999999
ev( "EVENT_QUESTION_ADDED", { id = 2000 } )
AdvanceDelay( 500 ) assert( #RELOADS == beforeObserver and hidden == 1 )
-- Другой состав при том же сроке также не подходит.
STATE.question.endTimeMs = 123456
STATE.question.results[ 2 ].playerId = {}
ev( "EVENT_QUESTION_ADDED", { id = 2001 } )
AdvanceDelay( 500 ) assert( #RELOADS == beforeObserver and hidden == 1 )
STATE.question.results[ 2 ].playerId = otherId
ev( "EVENT_QUESTION_ADDED", { id = 1001 } )
AdvanceDelay( 499 ) assert( #RELOADS == beforeObserver and hidden == 1 )
AdvanceDelay( 1 )
assert( #RELOADS == beforeObserver and hidden == 2 )
assert( #CALLS == beforeAnswers + 1, "наблюдательскому вопросу отправлен лишний ответ" )
common.GetStateManagedAddons = originalManaged

-- Подтверждение на шестом тике с новым ID раньше игнорировалось.
common.GetStateManagedAddons = function()
	return { { name = "LFG", state = 3 }, { name = "ContextUniMessageBox", state = 3 } }
end
local base = #RELOADS
STATE.question.isObserver = false
STATE.question.results[ 1 ].clientData[ 1 ].int = nil
ev( "EVENT_QUESTION_ADDED", { id = 1010 } )
for i = 1, 6 do ev( "EVENT_SECOND_TIMER" ) end
STATE.question.isObserver = true
STATE.question.results[ 1 ].clientData[ 1 ].int = 6
STATE.questions = { [ 0 ] = 1011 }
ev( "EVENT_QUESTION_ADDED", { id = 1011 } )
AdvanceDelay( 500 )
assert( hidden == 3 and #RELOADS == base + 1 and RELOADS[ base + 1 ] == "ContextUniMessageBox" )
STATE.questions = nil
base = #RELOADS
ev( "EVENT_LFG_VOTE", { initiator = WS( "Арагорн" ) } )
AdvanceDelay( 500 )
assert( #RELOADS == base and hidden == 4 )
ev( "EVENT_LFG_VOTE", { initiator = WS( "Арагорн" ) } )
ev( "EVENT_LFG_VOTE_TERMINATE" )
AdvanceDelay( 500 )
assert( #RELOADS == base and hidden == 4 )
local function Queue()
	STATE.question = { clientData = { { name = "event" } } }
	STATE.questions = { [ 0 ] = 1100 }
	ev( "EVENT_QUESTION_ADDED", { id = 1100 } )
end
Queue()
AdvanceDelay( 499 ) assert( #RELOADS == base and hidden == 4 )
AdvanceDelay( 1 ) assert( #RELOADS == base + 1 and RELOADS[ #RELOADS ] == "ContextUniMessageBox" )
Queue()
STATE.question = nil
AdvanceDelay( 500 )
Queue()
STATE.questions[ 1 ] = 1111
AdvanceDelay( 500 )
Queue()
STATE.question = {}
ev( "EVENT_QUESTION_ADDED", { id = 1112 } )
AdvanceDelay( 500 )
assert( #RELOADS == base + 1, "закрыли другой вопрос" )
STATE.question = { endTimeMs = 70000, clientData = { { name = "event" } }, results = { { playerId = ME.id } } }
ev( "EVENT_QUESTION_ADDED", { id = 1200 } )
STATE.questions = { [ 0 ] = 1201 }
STATE.question.isObserver = true
STATE.question.results[ 1 ].clientData = { { name = "choice", int = 1 } }
local answers = #CALLS
ev( "EVENT_QUESTION_ADDED", { id = 1201 } )
AdvanceDelay( 500 )
assert( #CALLS == answers and #RELOADS == base + 2 )
STATE.questions = nil
common.GetStateManagedAddons = originalManaged

-- Одиночный вход: заявка уже в очереди, результатов голосования нет.
do
	local oldKind, before = STATE.kind, #RELOADS
	STATE.kind = "none"
	common.GetStateManagedAddons = function() return { { name = "LFG", state = 3 } } end
	local function Solo( id )
		STATE.question = { questionData = { questionCustomData = { sysType = "ENUM_QuizQuestionType_CHOICE_ROLES" } } }
		ev( "EVENT_QUESTION_ADDED", { id = id } )
	end
	Solo( 1300 )
	local sent = #CALLS
	ev( "EVENT_LFG_JOIN", { destination = 71 } )
	AdvanceDelay( 500 )
	assert( #RELOADS == before and hidden == 5, "заявка подана без results, окно роли осталось" )
	assert( #CALLS == sent )
	ev( "EVENT_LFG_JOIN", { destination = 71 } )
	AdvanceDelay( 500 )
	assert( #RELOADS == before and hidden == 5 )
	Solo( 1301 )
	STATE.question = nil
	ev( "EVENT_QUESTION_REMOVED", { id = 1301 } )
	AdvanceDelay( 500 )
	assert( #RELOADS == before and hidden == 6 )
	Solo( 1302 )
	ev( "EVENT_QUESTION_REMOVED", { id = 999 } )
	AdvanceDelay( 500 )
	assert( #RELOADS == before and hidden == 6 )
	ev( "EVENT_LFG_JOIN", { destination = 71 } )
	STATE.question = {}
	ev( "EVENT_QUESTION_ADDED", { id = 1303 } )
	AdvanceDelay( 500 )
	assert( #RELOADS == before and hidden == 6 )
	Solo( 1305 )
	popupId = popupId + 1
	ev( "EVENT_LFG_JOIN", { destination = 71 } )
	AdvanceDelay( 500 )
	Solo( 1306 )
	ev( "EVENT_LFG_JOIN", { destination = 71 } )
	visible = false
	AdvanceDelay( 500 )
	visible = true
	Solo( 1307 )
	ev( "EVENT_LFG_JOIN", { destination = 71 } )
	STATE.questions = { [0] = 8888 }
	AdvanceDelay( 500 )
	STATE.questions = nil
	assert( hidden == 6 and #RELOADS == before )
	STATE.kind = "party"
	Solo( 1304 )
	ev( "EVENT_LFG_JOIN", { destination = 71 } )
	AdvanceDelay( 500 )
	assert( #RELOADS == before and hidden == 6 )
	ev( "EVENT_LFG_VOTE_TERMINATE" )
	STATE.kind = oldKind
	common.GetStateManagedAddons = originalManaged
end

common.GetAddonMainForm = originalForm
for _, name in ipairs( RELOADS ) do assert( name ~= "LFG", "перезагрузили весь LFG" ) end

-- Настоящий обработчик ПКМ и повторное создание копии иконки панелью.
do
	local slot = W( "TestSlot" )
	local icon = W( "TestIcon" )
	slot.visible = true
	slot.IsValid = function() return true end
	slot.GetChildUnchecked = function() return icon end
	local main = { GetChildUnchecked = function() return slot end }
	common.GetAddonMainForm = function( name ) return name ~= "LFG" and { GetChildUnchecked = function() return main end } end
	common.SendUserModsEvent = function() end
	ev( "AOPANEL_START" )
	assert( not W( "BAAHost" ).visible and icon.tex == W( "BAAIcon" ).tex )
	ev( "AOPANEL_BUTTON_RIGHT_CLICK", { sender = "BestAutoAccept" } )
	assert( BAA.cfg.paused and icon.tex == "tex:MAIN_PAUSE" )
	slot.visible = false
	ev( "EVENT_WIDGET_SHOW_CHANGED", { widget = slot } )
	assert( W( "BAAHost" ).visible )
	slot.IsValid = function() return false end
	slot = W( "RecreatedSlot" )
	slot.visible = true
	slot.IsValid = function() return true end
	slot.GetChildUnchecked = function() return icon end
	icon = W( "NewTestIcon" )
	ev( "EVENT_SECOND_TIMER" )
	assert( not W( "BAAHost" ).visible and icon.tex == "tex:MAIN_PAUSE" )
	ev( "AOPANEL_BUTTON_RIGHT_CLICK", { sender = "BestAutoAccept" } )
	assert( not BAA.cfg.paused and icon.tex == W( "BAAIcon" ).tex )
end

-- При проверке Зарубы описание может исчезнуть раньше события выхода из очереди.
if BAA.DEBUG then
	local saved, savedFile = matchMaking, BAA.File
	local messages = {}
	BAA.File = function( text ) messages[ #messages + 1 ] = text end
	matchMaking = {
		IsEventIdExist = function( id ) return id == 42 end,
		GetEventInfo = function( id )
			assert( id == 42 )
			return { name = "Заруба 3х3", resourceId = 77, eventTypeInfo = { isRatingShuffle = true } }
		end,
	}
	local count = #CALLS
	ev( "EVENT_MATCH_MAKING_EVENT_QUEUE_ADDED", { eventId = 42 } )
	assert( messages[ #messages ]:find( "isRatingShuffle=true", 1, true ) )
	ev( "EVENT_MATCH_MAKING_EVENT_QUEUE_REMOVED", { eventId = 43 } )
	assert( #CALLS == count )
	matchMaking, BAA.File = saved, savedFile
end

-- Отдельные задержки и повторная проверка запроса перед ответом.
do
	local cfg = BAA.cfg
	cfg.paused, cfg.react.all = false, true
	for i, item in ipairs( BAA.ACCS ) do
		cfg.acc[ item.k ] = true
		local box = BAA.Child( W( "AccRow" .. i ), "CdBox" )
		cfg.accCd[ item.k ] = 0
		click( "baa_cd_plus", BAA.Child( box, "CdPlus" ) )
		assert( cfg.accCd[ item.k ] == 5 )
	end
	cfg.acc.activity = false
	local n = #CALLS
	local exists = object.IsExist
	object.IsExist = function() return false end
	local offer = { requesterId = {}, timeoutMs = 30000 }
	ev( "EVENT_TELEPORT_OFFER_REQUEST", offer )
	AdvanceDelay( 4999 ) assert( #CALLS == n )
	AdvanceDelay( 1 ) assert( CALLS[ n + 1 ] == "avatar.TeleportOfferReply true" )
	cfg.react.all = false
	ev( "EVENT_TELEPORT_OFFER_REQUEST", offer )
	AdvanceDelay( 5000 ) assert( #CALLS == n + 1 )
	object.IsExist = exists
	cfg.react.all = true
	ev( "EVENT_TELEPORT_OFFER_REQUEST", offer )
	cfg.acc.summon = false
	BAA.Act.CancelDisabled()
	cfg.acc.summon = true
	AdvanceDelay( 5000 ) assert( #CALLS == n + 1 )
	STATE.question = { questionData = { questionCustomData = { text = WS( "Желаете переместиться к призывающему?" ) } }, remainingTimeMs = 3000 }
	ev( "EVENT_QUESTION_ADDED", { id = 320 } )
	AdvanceDelay( 1999 ) assert( #CALLS == n + 1 )
	AdvanceDelay( 1 ) assert( CALLS[ n + 2 ] == "questionLib.SendData 1" )
	STATE.question = { questionData = { text = WS( "На руки" ) } }
	ev( "EVENT_QUESTION_ADDED", { id = 321 } )
	ev( "EVENT_QUESTION_REMOVED", { id = 321 } )
	STATE.question = { questionData = { text = WS( "В транспорт" ) } }
	ev( "EVENT_QUESTION_ADDED", { id = 322 } )
	STATE.question.results = { { playerId = ME.id, clientData = { { name = "choice", int = 2 } } } }
	ev( "EVENT_GROUP_INVITE", { inviterName = WS( "Луноликая" ) } )
	STATE.inviter = "Другой"
	ev( "EVENT_RESURRECT_REQUESTED", { resurrecterName = WS( "Луноликая" ), timeOutMs = 10000 } )
	ev( "EVENT_RESURRECT_REJECTED" )
	AdvanceDelay( 5000 ) assert( #CALLS == n + 2 )
	STATE.inviter = "Луноликая"
	ev( "EVENT_RAID_INVITE", { inviterName = WS( "Луноликая" ) } )
	AdvanceDelay( 5000 ) assert( CALLS[ n + 3 ] == "raid.Accept" )
	cfg.acc.activity = true
	ev( "EVENT_LFG_VOTE", { initiator = WS( "Луноликая" ) } )
	ev( "EVENT_LFG_VOTE_TERMINATE" )
	AdvanceDelay( 5000 ) assert( #CALLS == n + 3 )
end

dofile( ROOT .. "/test/role_outline.lua" )
print( "\nALL OK" )
