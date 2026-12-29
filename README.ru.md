# k3s-gitops

[English version](README.md)

[![app](https://github.com/Kevin-Haus24/k3s-gitops/actions/workflows/app.yml/badge.svg)](https://github.com/Kevin-Haus24/k3s-gitops/actions/workflows/app.yml)
[![infra](https://github.com/Kevin-Haus24/k3s-gitops/actions/workflows/infra.yml/badge.svg)](https://github.com/Kevin-Haus24/k3s-gitops/actions/workflows/infra.yml)

Отказоустойчивый кластер Kubernetes в Yandex Cloud, который поднимается с нуля одной командой `make up`. Дальше каждый `git push` доходит до кластера сам.

В кластере работает моё небольшое приложение: раз в минуту оно проверяет список сайтов, хранит результаты в PostgreSQL, показывает страницу статуса и пишет в Telegram, если сайт перестал отвечать.

![Доска Grafana: состояние сайтов, доступность и время ответа](docs/images/grafana-sites.png)

## Как это работает

```mermaid
flowchart TD
    dev([git push]) --> repo[Репозиторий GitHub]
    repo --> ci[GitHub Actions<br/>сборка и проверка]
    ci -->|образ| ghcr[GHCR]
    ci -->|новый тег образа| repo

    subgraph cluster[k3s: 3 мастера, 2 worker]
        argo[Argo CD]
        traefik[Traefik<br/>Gateway API]
        web[web x2]
        checker[checker]
        db[(PostgreSQL x2<br/>CloudNativePG)]
        prom[Prometheus x2]
        am[Alertmanager x2]
        graf[Grafana]
    end

    repo -->|забирает настройки| argo
    argo -->|разворачивает| web
    ghcr -->|забирает образ| web
    user([посетитель]) -->|HTTPS| traefik --> web --> db
    checker --> db
    checker -->|метрики| prom --> am -->|оповещение| tg([Telegram])
    prom --> graf
```

1. **Terraform** создаёт сеть, пять виртуальных машин, правила доступа и DNS-записи, а также выпускает TLS-сертификат.
2. **Ansible** ставит k3s, настраивает Traefik, передаёт секреты и ставит Argo CD.
3. **Argo CD** ставит всё остальное из этого репозитория и следит, чтобы кластер ему соответствовал.
4. **GitHub Actions** собирает образ, проверяет его вместе с настоящей базой, отправляет в GHCR и записывает новый тег в Git. Доступа к кластеру у него нет.

## Что где лежит

| Папка | Содержимое |
|---|---|
| `terraform/bootstrap` | Сервисный аккаунт и бакет для удалённого state |
| `terraform/infra` | Сеть, виртуальные машины, группы безопасности, DNS |
| `terraform/cert` | TLS-сертификат, у него свой state |
| `ansible` | k3s, Traefik, секреты, Argo CD |
| `argocd/apps` | Что ставит Argo CD: один файл на приложение |
| `charts/status-page` | Helm-чарт приложения, его доска и правила оповещений |
| `app` | Приложение: Python, FastAPI, PostgreSQL |

## Решения и чем за них платим

| Решение | Почему | Чем платим |
|---|---|---|
| Три мастера в трёх зонах | etcd продолжает работать после потери одного из них | Машин больше, чем с одним мастером |
| Прерываемые машины | Намного дешевле: весь кластер стоит около 9 ₽ в час | Облако может выключить их в любой момент |
| Argo CD сам забирает изменения из Git | CI не нужен доступ к кластеру, ручные правки отменяются | Ещё один компонент в кластере |
| Две копии PostgreSQL на разных worker | Отказ одной машины не уносит обе копии | Репликация асинхронная, последние записи могут потеряться |
| Сертификат выпускает Terraform через DNS-01 | HTTP-01 срывался: часть серверов Let's Encrypt не могла подключиться к машинам. К тому же сертификат переживает пересоздание кластера | Продлевать нужно командой `make cert`, а закрытый ключ хранится в state |
| В CI запускается `validate`, а не `plan` | Для `plan` пришлось бы отдать GitHub ключи от облака и state | План я смотрю сам перед каждым `apply` |
| Список сайтов хранится в Git | Страница открыта всем, и через форму любой мог бы слать запросы изнутри кластера (SSRF) | Чтобы добавить сайт, нужен коммит |

## Что измерено

Каждое число получено за один прогон.

| Что измерял | Результат |
|---|---|
| От коммита до новой версии в кластере | 2 мин 3 с |
| Запросы к API, пока выключен один мастер из трёх | успешны 720 из 720 |
| Ряды метрик после удаления повторов, которые k3s отдаёт дважды | 290 000 → 160 000 |

## Как запустить у себя

Понадобятся аккаунт в Yandex Cloud, домен в Cloudflare и бот в Telegram, а на компьютере Terraform 1.17, Ansible, kubectl, `yc`, `jq`, `make` и SSH-ключ `~/.ssh/id_ed25519`.

**1. Сделайте форк репозитория.** Замените `Kevin-Haus24/k3s-gitops` на свой форк в `argocd/apps` и `ansible/roles/argocd/files/root.yaml`, а имя образа в `charts/status-page/values.yaml` и `.github/workflows/app.yml`.

**2. Заполните настройки.** Ни один из этих файлов не попадает в Git.

```bash
cp .env.example .env    # ваш домен и номер чата в Telegram
```

Токен Cloudflare (Zone: Read, DNS: Edit) положите в `~/.cloudflare_token`, токен бота в `~/.telegram_token`.

**3. Создайте бакет для state.** Это делается один раз.

```bash
cd terraform/bootstrap
echo "folder_id = \"$(yc config get folder-id)\"" > terraform.tfvars
export YC_TOKEN=$(yc iam create-token)
terraform init && terraform apply
cd ../..
```

**4. Поднимите кластер.** Terraform показывает каждый план и ждёт `yes`.

```bash
make init
make up
```

| Команда | Что делает |
|---|---|
| `make plan` | Показать, что изменится в облаке |
| `make cert` | Выпустить или продлить сертификат |
| `make status` | Показать узлы кластера |
| `make argocd` | Открыть панель Argo CD |
| `make grafana` | Открыть Grafana |
| `make down` | Удалить машины, сеть и DNS-записи |

Страница статуса откроется по адресу `https://k3s-status.<ваш домен>`.

## Оповещения

![Сообщения бота в Telegram](docs/images/telegram-alerts.png)

- `SiteDown`: сайт не отвечает две минуты.
- `CheckerDown`: сам проверяльщик пять минут не отдаёт метрики.

Бот пересылает и стандартные оповещения о кластере из kube-prometheus-stack.

## Чего пока не хватает

- У базы нет резервных копий.
- Адрес API это три DNS-записи без проверки живости. В рабочей системе здесь стоял бы балансировщик.
- Посетители тоже распределяются только через DNS, поэтому при отказе одного worker сайт у части из них может открываться медленнее.
