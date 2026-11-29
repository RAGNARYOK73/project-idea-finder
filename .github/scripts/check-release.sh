#!/usr/bin/env bash
set -euo pipefail

base=http://localhost:8080
sample='Фотонаблюдения за городской природой'
container_name=project-idea-finder-check

capture() {
    if [[ "${CAPTURE:-0}" == 1 ]]; then
        mkdir -p "$SCREENSHOTS"
        google-chrome --headless --no-sandbox --disable-dev-shm-usage --hide-scrollbars \
            --window-size=1120,620 --screenshot="$SCREENSHOTS/$1.png" "$base$2"
    fi
}

wait_app() {
    local page
    page=$(curl -fsS --retry 20 --retry-all-errors --retry-delay 1 --max-time 4 "$base/")
    grep -Fq "Версия $1" <<< "$page"
    curl -fsS -o /dev/null "$base/static/style.css"
    if (( LAB >= 4 )); then curl -fsS -o /dev/null "$base/static/vendor/bootstrap.min.css"; fi
}

submit_survey() {
    curl -sS --data-urlencode 'goal=study' --data-urlencode 'activity=research' \
        --data-urlencode "interests=$sample" --data-urlencode 'experience=Фотосъёмка и Python' \
        --data-urlencode 'detail=Наблюдать изменения в течение сезона' "$base/surveys/new" \
        -o /dev/null -w '%{redirect_url}'
}

check_rejection() {
    local rejected code
    rejected=$(curl -sS --data '' "$base/surveys/new" -o /dev/null -w '%{redirect_url}')
    [[ "$rejected" == "$base/surveys/error?"* ]]
    code=$(curl -sS "$rejected" -o "$RUNNER_TEMP/survey-rejection.html" -w '%{http_code}')
    [[ "$code" == 422 ]]
    grep -Fq 'Анкету не удалось сохранить' "$RUNNER_TEMP/survey-rejection.html"
    grep -Fq 'Выберите цель проекта' "$RUNNER_TEMP/survey-rejection.html"
    if (( LAB == 2 || LAB == 4 )); then capture error "${rejected#"$base"}"; fi
}

cleanup() {
    if (( LAB == 2 )); then
        docker rm -f "$container_name" >/dev/null 2>&1 || true
    else
        docker compose down -v
    fi
}
trap cleanup EXIT

if (( LAB == 2 )); then
    docker run --rm -d --name "$container_name" -p 8080:8080 "$IMAGE"
else
    docker pull postgres:16
    docker compose up -d --pull never
fi
wait_app "0.0.$LAB"
curl -fsS "$base/surveys" | grep -F 'Список пока пуст'
if (( LAB == 3 || LAB == 4 )); then capture empty /surveys; fi
if (( LAB == 5 )); then
    curl -fsS "$base/notifications" | grep -F 'Уведомлений пока нет'
    capture before /notifications
fi
created=$(submit_survey)
[[ "$created" == "$base/surveys/1" ]]
curl -fsS "$created" | grep -F 'Анкета сохранена'
curl -fsS "$base/surveys" | grep -F "$sample"
if (( LAB == 3 )); then
    docker compose down
    docker compose up -d --pull never
    wait_app 0.0.3
    curl -fsS "$base/surveys" | grep -F "$sample"
fi
if (( LAB == 2 )); then
    capture success "${created#"$base"}"
elif (( LAB == 3 || LAB == 4 )); then
    capture success /surveys
elif (( LAB == 5 )); then
    notifications=$(curl -fsS "$base/notifications")
    grep -Fq 'Анкета №1 сохранена' <<< "$notifications"
    grep -Fq "$sample" <<< "$notifications"
    grep -Fq 'Новое' <<< "$notifications"
    capture after /notifications
    curl -fsS --data '' -o /dev/null "$base/notifications/1/read"
    curl -fsS "$base/notifications" | grep -F 'Прочитано'
fi
check_rejection
