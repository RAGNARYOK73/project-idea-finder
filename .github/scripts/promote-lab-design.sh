#!/usr/bin/env bash
set -Eeuo pipefail

repository=${REPOSITORY:?}
run=${GITHUB_RUN_ID:?}
record="${RUNNER_TEMP:?}/design-image-digests.txt"
: > "$record"

digest() {
    local found
    found=$(docker buildx imagetools inspect "$1" | awk '$1 == "Digest:" && !seen++ { print $2 }') || return 1
    [[ "$found" =~ ^sha256:[a-f0-9]{64}$ ]] || return 1
    printf '%s\n' "$found"
}

for lab in {1..6}; do
    tag="$repository:0.0.$lab"
    candidate="$tag-design-$run"
    archive="$tag-before-design-$run"
    old[$lab]=$(digest "$tag")
    new[$lab]=$(digest "$candidate")
    docker buildx imagetools create --prefer-index=false --tag "$archive" "$repository@${old[$lab]}"
    [[ "$(digest "$archive")" == "${old[$lab]}" ]]
    printf '%s %s %s %s\n' "$tag" "${old[$lab]}" "${new[$lab]}" "$archive" >> "$record"
done

applied=()
rollback() {
    local status=$?
    trap - ERR
    for lab in "${applied[@]}"; do
        docker buildx imagetools create --prefer-index=false --tag "$repository:0.0.$lab" "$repository@${old[$lab]}" || printf 'Could not restore lab %s\n' "$lab" >&2
    done
    exit "$status"
}
trap rollback ERR

for lab in {1..6}; do
    tag="$repository:0.0.$lab"
    [[ "$(digest "$tag")" == "${old[$lab]}" ]]
    applied+=("$lab")
    docker buildx imagetools create --prefer-index=false --tag "$tag" "$repository@${new[$lab]}"
    [[ "$(digest "$tag")" == "${new[$lab]}" ]]
done
trap - ERR
