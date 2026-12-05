#!/usr/bin/env bash
set -euo pipefail

for command in docker kind kubectl ansible-playbook; do
    if ! command -v "$command" >/dev/null; then
        printf 'Не найдена команда %s.\n' "$command" >&2
        exit 1
    fi
done

repository_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cluster=${LAB4_CLUSTER_NAME:-devops-lab4}
context="kind-$cluster"
image=devops-mipt/health-service:lab4

if [[ -z ${LAB4_POSTGRES_PASSWORD:-} && -t 0 ]]; then
    IFS= read -rs -p 'Пароль PostgreSQL: ' LAB4_POSTGRES_PASSWORD
    printf '\n'
fi
if [[ -z ${LAB4_POSTGRES_PASSWORD:-} ]]; then
    printf 'Задайте LAB4_POSTGRES_PASSWORD. Для существующей БД используйте её текущий пароль.\n' >&2
    exit 1
fi
export LAB4_POSTGRES_PASSWORD

clusters=$(kind get clusters)
if ! grep -Fxq -- "$cluster" <<< "$clusters"; then
    kind create cluster --name "$cluster" --image kindest/node:v1.32.2
elif ! kubectl config get-contexts -o name | grep -Fx -- "$context" >/dev/null; then
    kind export kubeconfig --name "$cluster"
fi

docker build --provenance=false -t "$image" "$repository_dir/lab2"
kind load docker-image --name "$cluster" "$image"
image_id=$(docker image inspect -f '{{.Id}}' "$image")

ansible-playbook -i localhost, "$repository_dir/lab4/deploy.yml" \
    -e "kube_context=$context" -e "app_image_id=$image_id"
unset LAB4_POSTGRES_PASSWORD

kubectl --context "$context" -n lab4 get pods,svc,pvc
kubectl --context "$context" -n lab4 exec deploy/nginx -- \
    wget -qO- http://127.0.0.1/health
printf '\nДля проверки с хоста запустите port-forward, затем curl в другом терминале.\n'
printf 'kubectl --context %q -n lab4 port-forward svc/nginx 8080:80\n' "$context"
printf 'curl -i http://127.0.0.1:8080/health\n'
