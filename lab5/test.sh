#!/bin/sh
set -eu

for command in docker ansible-playbook; do
    if ! command -v "$command" >/dev/null 2>&1; then
        printf 'Не найдена команда %s.\n' "$command" >&2
        exit 1
    fi
done

repository_dir=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
cache_dir=${XDG_CACHE_HOME:-"$HOME/.cache"}/devops-mipt/lab5-maven
target_dir=$repository_dir/lab2/target
mkdir -p "$cache_dir"

docker run --rm --user "$(id -u):$(id -g)" \
    -e MAVEN_CONFIG=/tmp/maven \
    -v "$repository_dir/lab2:/workspace:Z" \
    -v "$cache_dir:/maven-cache:Z" \
    -w /workspace maven:3.9.9-eclipse-temurin-21 \
    mvn --batch-mode --no-transfer-progress \
    -Dmaven.repo.local=/maven-cache clean verify

playbook=$repository_dir/lab5/ansible/deploy.yml
ansible-playbook -i "$repository_dir/lab5/ansible/inventory.example.ini" \
    --syntax-check "$playbook"

if inventory_check=$(ansible-playbook -i 'localhost,' "$playbook" 2>&1) ||
    ! printf '%s\n' "$inventory_check" | grep -Fq 'Inventory must define at least one host in the health_service group.'; then
    printf 'Проверка инвентаря без целевых хостов не прошла.\n%s\n' "$inventory_check" >&2
    exit 1
fi

set -- "$target_dir"/allure-results/*-result.json
for artifact in "$target_dir/health-service-1.0.0.jar" "$target_dir/site/jacoco/jacoco.xml" "$1"; do
    if [ ! -s "$artifact" ]; then
        printf 'Не найден результат сборки: %s\n' "$artifact" >&2
        exit 1
    fi
done

printf '\nПроверка Lab 5 прошла.\n'
printf 'JAR: %s\n' "$target_dir/health-service-1.0.0.jar"
printf 'Allure: %s\n' "$target_dir/allure-results/"
printf 'JaCoCo: %s\n' "$target_dir/site/jacoco/index.html"
