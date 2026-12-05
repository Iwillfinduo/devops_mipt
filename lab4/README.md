# Лабораторная работа 4. Docker Compose → Kubernetes

Nginx проксирует запросы к Spring Boot из [Lab 2](../lab2/README.md). Приложение выполняет `SELECT 1` в PostgreSQL при запросе `/health`. Сервисы используют внутренние адреса `nginx`, `app` и `db`. Данные PostgreSQL хранятся в PVC `pgdata`. Для NetworkPolicy, разрешающих путь Nginx → приложение → БД, нужен CNI с поддержкой сетевых политик. В стандартном kind эти политики сохраняются в API, но не применяются к трафику.

## Запуск на другой машине

Нужны Docker, kind, kubectl, Ansible и доступ к Docker Hub и Maven Central. Команды выполняются из корня репозитория.

```bash
./lab4/start.sh
```

Скрипт создаёт кластер `devops-lab4` или использует уже запущенный, собирает и загружает образ, запускает плейбук и проверяет `/health` из Pod Nginx. При первом запуске кластер скачивает образы Nginx и PostgreSQL. Пароль вводится по запросу или передаётся через `LAB4_POSTGRES_PASSWORD`. Для отдельного кластера запустите `LAB4_CLUSTER_NAME=devops-lab4-test ./lab4/start.sh`.

### Запуск по шагам

```bash
kind create cluster --name devops-lab4 --image kindest/node:v1.32.2
docker build --provenance=false -t devops-mipt/health-service:lab4 lab2
kind load docker-image --name devops-lab4 devops-mipt/health-service:lab4
read -rsp 'PostgreSQL password: ' LAB4_POSTGRES_PASSWORD
echo
export LAB4_POSTGRES_PASSWORD
ansible-playbook -i localhost, lab4/deploy.yml
unset LAB4_POSTGRES_PASSWORD
```

На существующем кластере передайте `-e kube_context=<context>` и обеспечьте доступ узлов к образу приложения. Хранилищу нужен StorageClass по умолчанию. Используйте один и тот же пароль при повторном запуске с существующим PVC: PostgreSQL применяет начальный пароль только при создании БД.

## Проверка

```bash
kubectl --context kind-devops-lab4 -n lab4 get pods,svc,pvc
kubectl --context kind-devops-lab4 -n lab4 exec deploy/nginx -- \
  wget -qO- http://127.0.0.1/health
kubectl --context kind-devops-lab4 -n lab4 port-forward svc/nginx 8080:80
```

В другом терминале выполните `curl -i http://127.0.0.1:8080/health`. Ожидается HTTP `200` с `status: UP`. После проверки остановите port-forward. Команда `kind delete cluster --name devops-lab4` удалит тестовый кластер и данные внутри него.

### Результаты проверки в kind

Все три Deployment готовы, а `pgdata` получил статус `Bound`. Тестовая запись в PostgreSQL сохранилась после замены Pod.

![Статус Deployment, Pod, сервисов и PVC](evidence/kubernetes.png)

![Запрос из Pod Nginx и HTTP 200 через port-forward](evidence/http.png)
