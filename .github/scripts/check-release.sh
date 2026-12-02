#!/usr/bin/env bash
set -euo pipefail

base=http://localhost:8080
sample='Учёт остатков и списаний в небольших кофейнях'
container_name=project-idea-finder-check
export COMPOSE_PROJECT_NAME="mispisit-ci-${GITHUB_RUN_ID:?}-${GITHUB_RUN_ATTEMPT:?}"

capture() {
    if [[ "${CAPTURE:-0}" == 1 ]]; then
        mkdir -p "$SCREENSHOTS"
        google-chrome --headless --no-sandbox --disable-dev-shm-usage --hide-scrollbars \
            --window-size=1120,620 --screenshot="$SCREENSHOTS/$1.png" "$base$2"
    fi
}

wait_app() {
    local page css
    page=$(curl -fsS --retry 20 --retry-all-errors --retry-delay 1 --max-time 4 "$base/")
    grep -Fq "Версия $1" <<< "$page"
    if [[ "${DESIGN_CHECK:-0}" == 1 ]]; then
        css=$(curl -fsS "$base/static/style.css")
        grep -Fq '#25243f' <<< "$css"
    fi
    if (( LAB >= 4 )); then curl -fsS -o /dev/null "$base/static/vendor/bootstrap.min.css"; fi
}

submit_survey() {
    curl -sS --data-urlencode 'goal=startup' --data-urlencode 'activity=make' \
        --data-urlencode "interests=$sample" --data-urlencode 'experience=Работа с таблицами и Python' \
        --data-urlencode 'detail=Сократить время на ручной учёт запасов' "$base/surveys/new" \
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

check_upgrade() {
    local legacy created legacy_image legacy_tag
    legacy="$RUNNER_TEMP/lab5-compose.yml"
    git show refs/remotes/origin/lab5:docker-compose.yml > "$legacy"
    docker pull postgres:16
    legacy_tag=ragnaryok/project-idea-finder:0.0.5
    legacy_image=${LEGACY_IMAGE:-$legacy_tag}
    docker pull "$legacy_image"
    if [[ "$legacy_image" != "$legacy_tag" ]]; then docker tag "$legacy_image" "$legacy_tag"; fi
    docker compose -f "$legacy" up -d --pull never
    wait_app 0.0.5
    created=$(submit_survey)
    [[ "$created" == "$base/surveys/1" ]]
    curl -fsS "$base/notifications" | grep -F 'Анкета №1 сохранена'
    docker compose run --rm -e BACKUP_FILE=pre-upgrade.sql backup
    test -s backup/pre-upgrade.sql
    docker compose up -d --pull never
    wait_app 0.0.6
    curl -fsS "$base/surveys/new" | grep -F 'Срок реализации'
    curl -fsS "$base/surveys" | grep -F 'Срок реализации: Гибкий'
    curl -fsS "$base/surveys" | grep -F 'Стартап'
    curl -fsS "$created" | grep -F "$sample"
    capture upgraded /surveys
    docker compose run --rm backup
    test -s backup/app.sql
    docker compose down -v
    docker compose up -d --pull never db
    docker compose run --rm restore
    docker compose up -d --pull never
    wait_app 0.0.6
    curl -fsS "$base/surveys" | grep -F 'Срок реализации: Гибкий'
    curl -fsS "$base/surveys" | grep -F 'Стартап'
    curl -fsS "$created" | grep -F "$sample"
    curl -fsS "$base/notifications" | grep -F 'Анкета №1 сохранена'
    capture restored /surveys/1
    docker compose exec -T db psql -U app -d app -Atc 'SELECT version_num FROM alembic_version' | grep -Fx '0002_timeframe'
    check_rejection
    docker compose down -v
    docker compose up -d --pull never
    wait_app 0.0.6
    curl -fsS "$base/surveys" | grep -F 'Список пока пуст'
    local fresh
    fresh=$(curl -sS --data-urlencode 'goal=startup' --data-urlencode 'activity=make' \
        --data-urlencode 'interests=Новый проект' --data-urlencode 'timeframe=month' \
        "$base/surveys/new" -o /dev/null -w '%{redirect_url}')
    [[ "$fresh" == "$base/surveys/1" ]]
    curl -fsS "$fresh" | grep -F 'До месяца'
}

if (( LAB == 6 )); then
    check_upgrade
    exit 0
fi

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
curl -fsS "$created" | grep -F '<dd>Стартап</dd>'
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
