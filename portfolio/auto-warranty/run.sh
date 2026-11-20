#!/usr/bin/env bash
# 一時的な MySQL に教材を読み込み、帳票とテスト結果を表示する。
set -euo pipefail

if [[ $# -gt 1 || ( $# -eq 1 && $1 != --interactive ) ]]; then
    echo "使い方: bash run.sh [--interactive]" >&2
    exit 2
fi

cd "$(dirname "$0")"
container_id=$(docker run --detach --rm --network none --tmpfs /var/lib/mysql \
    --env MYSQL_ALLOW_EMPTY_PASSWORD=yes --env MYSQL_DATABASE=warranty_lab mysql:8.0)
trap 'docker stop "$container_id" >/dev/null' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

client=(mysql --protocol=TCP --host=127.0.0.1 --user=root --default-character-set=utf8mb4 warranty_lab)
# 公式イメージは初期化中だけソケット専用で起動する。本起動後のTCP接続を待つ。
echo "教材用の MySQL を起動しています。"
for ((attempt=1; ; attempt++)); do
    if docker exec "$container_id" "${client[@]}" -e 'SELECT 1' >/dev/null 2>&1; then
        break
    fi
    if (( attempt >= 90 )); then
        docker logs --tail 30 "$container_id" >&2
        exit 1
    fi
    sleep 1
done

files=(01_schema.sql 02_seed.sql 02b_apply_revision.sql 03_decisions.sql)
if [[ ${1:-} != --interactive ]]; then
    files+=(04_reports.sql)
fi
files+=(05_verify.sql)
for file in "${files[@]}"; do
    echo "実行中: $file"
    docker exec -i "$container_id" "${client[@]}" --table < "$file"
done

if [[ ${1:-} == --interactive ]]; then
    echo "自由演習を開始します。終了するときは exit と入力してください。"
    docker exec -it "$container_id" "${client[@]}"
fi
