# Лабораторная работа 5. Jenkins CI/CD

Исходники Spring Boot находятся в [lab2](../lab2). Две Pipeline job используют один Git-репозиторий. Сборка тестирует и анализирует код, публикует JAR и его SHA-256 в Nexus и передаёт идентификатор сборки и Git SHA в деплой. Деплой сверяет контрольную сумму и запускает Ansible с плейбуком из того же коммита.

## Настройка Jenkins и Nexus

1. Создайте две job типа **Pipeline** с определением **Pipeline script from SCM**, Git-репозиторием этого проекта и веткой `*/lab5`.
   - `lab5-build` → `lab5/Jenkinsfile.build`.
   - `lab5-deploy` → `lab5/Jenkinsfile.deploy`. Включите полное клонирование истории, чтобы можно было повторить деплой предыдущей версии.
2. Установите плагины Pipeline (включая Pipeline: Build Step), Git, Credentials Binding, JUnit, Allure и SonarQube Scanner. В **Manage Jenkins → Tools** настройте Java 21 как `jdk21`, Maven как `maven3` и Allure Commandline. Агентам нужны `git`, `curl`, `sha256sum`, а агенту деплоя также `ansible-playbook` и SSH-клиент.
3. Добавьте сервер SonarQube под именем `SonarQube` и токен с правом анализа проекта `devops-mipt-health-service`. Настройте вебхук на `<jenkins-url>/sonarqube-webhook/`.
4. Создайте в Nexus hosted-репозиторий формата **raw** с именем `health-service-releases` и запретом перезаписи артефактов. По умолчанию job используют `http://nexus:8081` в общей доверенной сети Jenkins. При другом адресе настройте `NEXUS_URL` в обоих Jenkinsfile. Для внешнего Nexus используйте HTTPS.
5. Добавьте Jenkins Credentials из таблицы.

Для создания или обновления обеих job администратор Jenkins может выполнить `create-jobs.groovy` в **Manage Jenkins → Script Console** после установки плагинов. Скрипт настраивает те же репозиторий, ветку и пути к Jenkinsfile.

| ID | Тип | Назначение |
| --- | --- | --- |
| `nexus_cred` | Username with password | Запись в raw-репозиторий |
| `nexus_read` | Username with password | Чтение из raw-репозитория |
| `lab5_deploy_ssh` | SSH Username with private key | SSH-доступ к хосту и sudo без пароля |
| `lab5_known_hosts` | Secret file | Проверенные публичные SSH-ключи хостов |
| `lab5_inventory` | Secret file | Инвентарь с хотя бы одним хостом в группе `health_service` |
| `lab5_app_env` | Secret file | Datasource для systemd в формате `KEY=VALUE` |

Примеры инвентаря и окружения находятся в `ansible/`. Целевой хост — Ubuntu 24.04 с systemd и доступом к PostgreSQL. Подготовьте БД и пользователя заранее. JAR и конфигурация устанавливаются в `/opt/health-service`, приложение запускается от отдельного пользователя. Если `/health` не отвечает HTTP `200` и `UP`, job завершается ошибкой.

## Запуск и проверка

Запустите `lab5-build`. Отчёт Allure публикуется на странице сборки. SonarQube проверяет код и получает отчёт покрытия JaCoCo. В Nexus появляются `<release-id>/health-service.jar` и `<release-id>/health-service.jar.sha256`. Job `lab5-deploy` запускается автоматически после публикации и проверки Quality Gate.

Для локальной проверки нужны Docker и Ansible. Из корня репозитория выполните:

```bash
./lab5/test.sh
```

Скрипт запускает Maven с Java 21 в Docker, проверяет синтаксис Ansible-плейбука и убеждается, что деплой без целевых хостов завершается ошибкой. После проверки он выводит пути к JAR, результатам Allure и отчёту JaCoCo. Maven хранит скачанные зависимости в `${XDG_CACHE_HOME:-$HOME/.cache}/devops-mipt/lab5-maven`. Полный прогон с SonarQube, Nexus и деплоем запускается в Jenkins.

При установленном JDK 21 можно выполнить проверки вручную:

```bash
(cd lab2 && mvn --batch-mode verify)
ansible-playbook -i lab5/ansible/inventory.example.ini --syntax-check lab5/ansible/deploy.yml
```

Для повторного деплоя запустите `lab5-deploy` с исходными `RELEASE_ID` и `APP_COMMIT`. На целевом хосте доступны `systemctl status health-service` и `curl -i http://127.0.0.1:8080/health`.
