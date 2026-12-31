# Only called on the private bus, after the external notification fixture has quit.
notification_ready() { busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus NameHasOwner s org.freedesktop.Notifications | grep -q 'b true'; }
until_ok notification_ready
# Game mode suppresses presentation only. Urgency and user DND still apply.
game_banner() { [[ $(launcher_call panel-winit-top banner) == "$1" ]]; }
game_icon() { [[ $(launcher_call panel-winit-top gameIcon) == "$1" ]]; }
until_ok game_icon false
notify-send -a GameTest -t 10000 "BeforeGame"
until_ok game_banner BeforeGame
"$bin" game on | jq -e '.active'
until_ok game_banner ""
until_ok game_icon true
notify-send -a GameTest -t 10000 "NormalGame"
game_history() { "$bin" notifications list | jq -e '.notifications[0].summary=="NormalGame"' >/dev/null; }
until_ok game_history
game_banner ""
notify-send -a GameTest -u critical -t 10000 "CriticalGame"
until_ok game_banner CriticalGame
"$bin" config set preferences '{"game_pause_notifications":false}' | jq -e .game_active
notify-send -a GameTest -t 10000 "AllowedGame"
until_ok game_banner AllowedGame
"$bin" config set preferences '{"game_pause_notifications":true}' | jq -e .game_active
until_ok game_banner CriticalGame
"$bin" config set do_not_disturb true | jq -e .game_active
until_ok game_banner ""
notify-send -a GameTest -u critical -t 10000 "QuietGame"
sleep .2
game_banner ""
"$bin" game off | jq -e '.active==false'
until_ok game_icon false
"$bin" config get | jq -e '.config.do_not_disturb'
"$bin" config set do_not_disturb false | jq -e .ok
"$bin" notifications clear
echo "Game: preserved history, critical alerts, independent presentation and DND OK"
notify-send -a "Hoshira" -t 15000 --action=read=Открыть "Сборка завершена" "Все проверки пройдены" >"$HOME/action.log" &
has_notice() { "$bin" notifications list | jq -e '.unread and .notifications[0].summary=="Сборка завершена"' >/dev/null; }
until_ok has_notice
launcher_call panel-winit-top banner | grep -q "Сборка завершена"
capture banner
launcher_call noticeTest open
notice_page() { [[ $(launcher_call panel-winit-bottom inboxOpen) == true ]]; }
until_ok notice_page
capture notifications
launcher_call panel-winit-bottom action
until_ok grep -q read "$HOME/action.log"
launcher_call inboxTest quiet
quiet_enabled() { "$bin" config get | jq -e .config.do_not_disturb >/dev/null; }
until_ok quiet_enabled
notify-send -a "Напоминания" -t 300 "Тихое уведомление"
second_notice() { "$bin" notifications list | jq -e '.notifications | length==2' >/dev/null; }
until_ok second_notice
[[ -z $(launcher_call panel-winit-top banner) ]]
launcher_call inboxTest quiet
notify-send -a "Календарь" -t 2000 "Встреча в 19:00" "Обсудить план на неделю"
notify-send -a "Команда" -t 2000 "Макеты готовы" "Можно посмотреть изменения"
notify-send -a "Команда" -t 2000 "Алина" "Оставила комментарии к настройкам рабочего стола."
all_notices() { "$bin" notifications list | jq -e '.notifications | length==5' >/dev/null; }
until_ok all_notices
capture notification-groups
launcher_call panel-winit-bottom dismissArchived
removed_notice() { "$bin" notifications list | jq -e '[.notifications[] | select(.summary=="Тихое уведомление")] == []' >/dev/null; }
until_ok removed_notice
launcher_call panel-winit-bottom dismiss
"$bin" notifications clear
"$bin" notifications list | jq -e '.notifications==[] and .unread==false'
echo 'Notifications: banner, history, actions, quiet mode and clear OK'
# Use a window spanning midnight as well as either side of the current minute.
minute=$((10#$(date +%H)*60 + 10#$(date +%M)))
"$bin" config set preferences "{\"quiet_schedule\":true,\"quiet_start\":$(((minute+1430)%1440)),\"quiet_end\":$(((minute+10)%1440))}" | jq -e .ok
sleep 0.25
notify-send -a Hoshira -t 800 Schedule
received_schedule() { "$bin" notifications list | jq -e '.notifications[0].summary=="Schedule"' >/dev/null; }
until_ok received_schedule
[[ -z $(launcher_call panel-winit-top banner) ]]
notify-send -a Calendar -t 800 Unrelated
received_unrelated() { "$bin" notifications list | jq -e '[.notifications[].summary]==["Unrelated","Schedule"]' >/dev/null; }
until_ok received_unrelated
"$bin" config set preferences '{"quiet_schedule":false,"notice_rules":{"Hoshira":{"banner":false,"sound":false,"history":false}}}' | jq -e .ok
sleep 0.2
notify-send -a Hoshira -t 500 Private
sleep 0.2
[[ -z $(launcher_call panel-winit-top banner) ]]
# History opt-out removes old entries from that sender and excludes new ones.
"$bin" notifications list | jq -e '[.notifications[].summary]==["Unrelated"] and .snoozed==[] and .unread_count==1'
"$bin" notifications clear
echo 'Notifications: schedule and sender exclusions OK'
launcher_call hoshiraDev reload
reloaded_inbox(){ [[ $(grep -c "Configuration Loaded" "$HOME/inbox.log") -ge 2 ]] && [[ $(launcher_call noticeTest available) == true ]]; }
until_ok reloaded_inbox
notify-send -a Reload -t 1000 Reloaded
after_reload(){ "$bin" notifications list | jq -e '.notifications[0].summary=="Reloaded"' >/dev/null; }
until_ok after_reload
echo 'Notifications: bell and delivery after reload OK'
