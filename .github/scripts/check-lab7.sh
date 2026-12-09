#!/usr/bin/env bash
set -euo pipefail

base=http://localhost:8080
coffee='Учёт остатков в кофейне'
coffee_delivery='Доставка кофе в офис'
workshops='Расписание мастерских'

check_home() {
    local page
    page=$(curl -fsS --retry 20 --retry-all-errors --retry-delay 1 --max-time 4 "$base/")
    grep -Fq 'Версия 0.0.7' <<< "$page"
}

save() {
    local card
    card=$(curl -fsS -o /dev/null -w '%{redirect_url}' --data 'goal=startup&activity=make' --data-urlencode "interests=$1" --data-urlencode "timeframe=$2" "$base/surveys/new")
    [[ "$card" == "$base/surveys/"[0-9]* ]]
    printf '%s\n' "$card"
}

search() {
    curl -fsSG --data-urlencode "q=$1" --data-urlencode "timeframe=$2" "$base/surveys"
}

capture() {
    mkdir -p "$SCREENSHOTS"
    google-chrome --headless --no-sandbox --disable-dev-shm-usage --hide-scrollbars --window-size=1120,620 --screenshot="$SCREENSHOTS/$1.png" "$2"
}

check_home
history=$(curl -fsS "$base/surveys")
grep -Fq 'Список пока пуст' <<< "$history"
card=$(save "$coffee" month)
save "$coffee_delivery" flexible >/dev/null
save "$workshops" month >/dev/null
result=$(curl -fsS "$card")
grep -Fq 'Анкета сохранена' <<< "$result"
grep -Fq "$coffee" <<< "$result"

by_keyword=$(search 'кОфЕ' '')
grep -Fq "$coffee" <<< "$by_keyword"
grep -Fq "$coffee_delivery" <<< "$by_keyword"
[[ "$by_keyword" != *"$workshops"* ]]
by_timeframe=$(search '' month)
grep -Fq "$coffee" <<< "$by_timeframe"
grep -Fq "$workshops" <<< "$by_timeframe"
[[ "$by_timeframe" != *"$coffee_delivery"* ]]
filtered=$(search 'кофе' month)
grep -Fq "$coffee" <<< "$filtered"
grep -Fq 'Найдено анкет — 1' <<< "$filtered"
[[ "$filtered" != *"$coffee_delivery"* && "$filtered" != *"$workshops"* ]]
missing=$(search 'велопрокат' month)
grep -Fq 'Подходящих анкет нет' <<< "$missing"
literal=$(search '%' '')
grep -Fq 'Подходящих анкет нет' <<< "$literal"

rejected=$(curl -sS -d '' -o /dev/null -w '%{redirect_url}' "$base/surveys/new")
[[ "$rejected" == "$base/surveys/error?"* ]]
code=$(curl -sS -o "$RUNNER_TEMP/lab7-rejection.html" -w '%{http_code}' "$rejected")
[[ "$code" == 422 ]]
grep -Fq 'Выберите цель проекта' "$RUNNER_TEMP/lab7-rejection.html"
history=$(curl -fsS "$base/surveys")
[[ "$(grep -c 'class="list-group-item"' <<< "$history")" == 3 ]]

notifications=$(curl -fsS "$base/notifications")
grep -Fq 'Анкета №1 сохранена' <<< "$notifications"
grep -Fq 'Новое' <<< "$notifications"
if [[ -n "${SCREENSHOTS:-}" ]]; then
    capture search "$base/surveys?q=%D0%BA%D0%BE%D1%84%D0%B5&timeframe=month"
    capture survey "$card"
    capture notifications "$base/notifications"
fi
curl -fsS -d '' -o /dev/null "$base/notifications/1/read"
notifications=$(curl -fsS "$base/notifications")
grep -Fq 'Прочитано' <<< "$notifications"

if [[ "${BACKUP_CHECK:-0}" == 1 ]]; then
    docker compose run --rm backup
    test -s backup/app.sql
    docker compose down -v
    docker compose up -d db
    docker compose run --rm restore
    docker compose up -d
    check_home
    restored=$(search 'кофе' month)
    grep -Fq "$coffee" <<< "$restored"
    grep -Fq 'Найдено анкет — 1' <<< "$restored"
fi
