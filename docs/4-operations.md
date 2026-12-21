# Трафик, доставка и наблюдаемость

Продолжение репозитория после [платформы](3-platform.md). Контракты в [3-contracts.md](3-contracts.md), бюджет, SLO и метрики в [4-budget.md](4-budget.md). Кластер не поднимаем. Канареечной версии нет. REQUESTS из ДЗ#3 не пересчитываю: на каждый прокси по-прежнему 0,1 CPU и 128 МиБ, это строка прокси в [3-platform.md](3-platform.md).

Чарты приложений те же, что в ДЗ#3, плюс чарт `deploy/mesh`. Окружения отличаются только `values-dev.yaml` и `values-prod.yaml`.

## Что взято из прошлых заданий

Сценарий для SLI - S2, просмотр карточки. Самый высокий перцентиль во всех LAT - p99.

| Величина | Значение | Откуда |
|---|---|---|
| NFT-LAT-2, p99 карточки | 1 000 мс | [требования](1-requirements.md), NFT-LAT-2 |
| NFT-AVL-1 | 99,9% | [требования](1-requirements.md), NFT-AVL-1. В SLO ДЗ#2 это поиск и карточка вместе |
| SLO задержки S2 | 99% за 28 суток | [4-budget.md](4-budget.md), таблица SLO, строка NFT-LAT-2 |
| SLO доступности | 99,9% за 28 суток | [4-budget.md](4-budget.md), строка NFT-AVL-1 |
| Объем карточек за 28 суток | 12 096 000 000 | [требования](1-requirements.md), раздел 5.4 |
| Бюджет LAT-2 | 120 960 000 | [4-budget.md](4-budget.md): 12 096 000 000 x 0,01 |
| Объем поиска и карточек | 14 515 200 000 | [требования](1-requirements.md), раздел 5.4 |
| Бюджет AVL-1 в ДЗ#2 | 14 515 200 | [4-budget.md](4-budget.md): 14 515 200 000 x 0,001 |
| Таймауты и повторы | таблицы бюджета | [4-budget.md](4-budget.md), сценарии 1-5 |
| Идемпотентность и коды повтора | таблица CONTRACTS | [3-contracts.md](3-contracts.md) |
| Источник SLI в ДЗ#2 | envoy_vhost_* на шлюзе | [4-budget.md](4-budget.md), METRICS. Здесь заменен на istio_requests_total и istio_request_duration_milliseconds_bucket шлюза, как разрешает задание |

Допущение по доступности: AVL-1 считает поиск и карточку вместе. Для выбранного сценария SLI доступности режется меткой `scenario="s2"`, цель 99,9% та же. Бюджет ошибок именно карточки: 12 096 000 000 x 0,001 = 12 096 000. Это не новая цель, а та же доля на объеме S2 из раздела 5.4.

Допущение по задержке: хорошее событие - ответ шлюза не медленнее 1 000 мс. Бизнес-отказы 404 для доступности успех, в гистограмму задержки они входят как обычные ответы.

## 1. Управление трафиком

Ресурсы Istio лежат в чарте `deploy/mesh`. В обоих окружениях они включены, отличаются только host: `booking.dev.example.com` и `booking.example.com`.

Gateway `booking-ingress` в `istio-system` выбирает входной шлюз ДЗ#3 по метке `istio: ingressgateway`. VirtualService `booking-ingress` принимает трафик с этого Gateway и раскладывает пути из OpenAPI по сервисам.

Строгий mTLS: PeerAuthentication `booking-strict` в namespace `booking` и `gateway-strict` на подах шлюза. Исключение одно: порт 9091 метрик приложения в режиме PERMISSIVE. Prometheus стоит вне mesh и клиентский сертификат Istio не предъявляет. Порт 15090 у Envoy и так открыт для сбора метрик прокси, это не пррт приложения.

Повторы на mesh делает только Istio. В клиенте сервиса на этих хопах повторов нет, иначе две попытки сверху и две в прокси дали бы четыре вызова, а наа связях вне mesh повторы остаются там, где их записали в ДЗ#2: клиент браузера, сам сервис к Redis, SQL, PSP.

Для n попыток в BUDGET в манифесте `retries.attempts = n - 1`. Если бы пауза не была задана, взял бы 25 мс. Во всех строках BUDGET с n > 1 пауза есть.

Общий `timeout` маршрута равен n x t + (n - 1) x p, как в формуле бюджета ДЗ#2.

### MAPPING

| Связь | Операция и идемпотентность | Бюджет, таймаут, попытки и пауза | Ресурс и маршрут | timeout | retries |
|---|---|---|---|---|---|
| 3 | searchListings, да, чтение. Шлюз не повторяет | участок связи 3: бюджет 1 150 мс, n = 1, t = 1 150, паузы нет. [бюджет поиска](4-budget.md) | VirtualService booking-ingress, маршрут search-listings | 1150ms | attempts: 0 |
| 4a | getListing, да, чтение. Шлюз не повторяет | связь 4 getListing: бюджет 960 мс, n = 1, t = 960. [бюджет карточки](4-budget.md) | booking-ingress, get-listing | 960ms | attempts: 0 |
| 4b | updateListing, да, Idempotency-Key. Шлюз не повторяет | связь 4 updateListing: бюджет 4 800 мс, n = 1, t = 4 800. [бюджет календаря и фото](4-budget.md) | booking-ingress, update-listing | 4800ms | attempts: 0 |
| 5 | updateCalendar, да, конечное состояние дней. Шлюз не повторяет | связь 5: бюджет 960 мс, n = 1, t = 960. [бюджет календаря](4-budget.md) | booking-ingress, update-calendar | 960ms | attempts: 0 |
| 6a | createBooking, да, Idempotency-Key. Шлюз не повторяет | связь 6 createBooking: бюджет 2 900 мс, n = 1, t = 2 900. [бюджет брони](4-budget.md) | booking-ingress, create-booking | 2900ms | attempts: 0 |
| 6b | getBooking, да, чтение. Шлюз не повторяет | связь 6 getBooking: бюджет 500 мс, n = 1, t = 500. [бюджет управления](4-budget.md) | booking-ingress, get-booking | 500ms | attempts: 0 |
| 6c | cancelBooking, да, Idempotency-Key. Шлюз не повторяет | связь 6 cancelBooking: бюджет 2 100 мс, n = 1, t = 2 100. [бюджет управления](4-budget.md) | booking-ingress, cancel-booking | 2100ms | attempts: 0 |
| 15a | QuoteStay, да, чтение | внутри createBooking: n = 2, t = 40, p = 10, 2 x 40 + 10 = 90 <= 100. [бюджет брони](4-budget.md) | VirtualService inventory-service, quote-stay | 90ms | attempts: 1, perTryTimeout: 40ms, retryOn: unavailable,deadline-exceeded, backoff: 10ms |
| 15b | ReserveStay, да, тот же idempotency_key | n = 2, t = 50, p = 10, 110 <= 120. [бюджет брони](4-budget.md) | inventory-service, reserve-stay | 110ms | attempts: 1, perTryTimeout: 50ms, retryOn: unavailable,deadline-exceded, backoff: 10ms |
| 15c | ReleaseStay, да, повтор по тому же hold | n = 2, t = 50, p = 10, 110. [бюджет брони, снятие резерва](4-budget.md) | inventory-service, release-stay | 110ms | attempts: 1, perTryTimeout: 50ms, retryOn: unavailable,deadline-exceeded, backoff: 10ms |
| 16a | Charge, да, ключ. Повтор всего charge на этом хопе запрещен, повтор к PSP внутри payment-service | n = 1, t = 1 700. [бюджет брони](4-budget.md) | VirtualService payment-service, charge | 1700ms | attempts: 0 |
| 16b | Refund, да, ключ. Повтор на этом хопе запрещен | n = 1, t = 1 500. [бюджет управления](4-budget.md) | payment-service, refund | 1500ms | attempts: 0 |

Связи вне mesh. Таймаут и повторы задает не Istio

| Связь | Где таймаут и повторы |
|---|---|
| 1a-1g | клиент, бюджет связи 1 в ДЗ#2 не режется: замер с момента, когда шлюз уже получил запрос |
| 2 | шлюз ходит за JWKS сам, n = 3, t = 1 000, p = 200, [связи вне ответа](4-budget.md) |
| 7a, 7b, 9a, 9b | клиент Redis внутри search-service и listing-service, числа в бюджете сценариев 1 и 2 и в блоке SET после ответа |
| 8 | search-service к OpenSearch, n = 1, t = 1 000 |
| 10a, 10b | listing-service к Postgres каталога |
| 11 | listing-service к бакету, n = 2, t = 1 500, p = 200 |
| 13a-13d | inventory-service к своему Postgres, на одну попытку gRPC n = 1 |
| 17a-17d | booking-service к Postgres броней |
| 19a, 19b, 21 | payment-service к PSP |
| 20 | payment-service к Postgres броней |
| 23 | search-indexer к OpenSearch, n = 3, t = 500, p = 100 |
| 25 | notification-service к провайдеру писем, n = 1, операция не идемпотентна |
| 26, 27 | клиент и CDN, в p99 API не входят |
| 28 | listing-service к OpenSearch, n = 2, t = 180, p = 20 |

Асинхронные 12, 14, 18, 22, 24 в эту таблицу не входят: это очередь, не синхронный вызов mesh.

gRPC inventory и payment слушают порт 9090. В ДЗ#3 booking ходил на 8080, отдельного gRPC-порта не было. Без имени порта `grpc` Istio не отличит HTTP от HTTP/2, поэтому порт добавлен в чарты, адрес в booking-service values теперь `:9090`

### POOL

Выбран listing-service: на нем самый большой пул реплик, в проде HPA от 56 до 64, [REPLICAS](3-platform.md). DestinationRule `listing-service`.

| Поле | Значение | Влияние на запросы при нагрузке или отказе |
|---|---|---|
| trafficPolicy.loadBalancer.simple | LEAST_REQUEST | При росте RPS новый запрос уходит на реплику с меньшим числом живых запросов. Медленный под не копит очередь так быстро, как при ROUND_ROBIN |
| trafficPolicy.connectionPool.http.http1MaxPendingRequests | 1024 | Если все реплики заняты и очередь прокси уже 1024, следующий запрос получает отказ сразу, а не ждет до таймаута 960 мс. Это режет хвост, когда карточка упирается в пул |
| trafficPolicy.outlierDetection.consecutive5xxErrors | 5 | После пяти 5xx подряд на одном endpoint этот под на время выпадает из балансировки. Остальные реплики продолжают отвечать. Рядом interval 10s, baseEjectionTime 30s, maxEjectionPercent 50: выкинуть можно не больше половины пула, иначе при общей аварии останемся без реплик |

## 2. Доставка через Argo CD

Манифесты в `deploy/argocd/`. Репозиторий один: `https://github.com/polyamikulich/High-load-system.git`. Кластеры условные, те же host, что в `infra/platform/envs`: `https://dev-eu.k8s.invalid` и `https://prod-eu.k8s.invalid`.

Проекты:

- `booking` - чарты семи приложений. Namespace только `booking`. Виды: Deployment, Service, HPA, PDB.
- `mesh` - чарт `deploy/mesh`. Namespace `booking` и `istio-system`, потому что Gateway и Telemetry шлюза живут рядом со шлюзом. Виды: Gateway, VirtualService, DestinationRule, PeerAuthentication, Telemetry.
- `observability` - `monitoring/scrape` и `monitoring/rules`. Namespace `monitoring`, `booking` и `istio-system`. Виды: ServiceMonitor, PodMonitor, PrometheusRule.

Других репозиториев, кластеров и видов пронкты не пускают. ClusterRole и CRD через эти проекты не ставятся.

Ревизия в обоих окружениях - ветка `hw4`. Отдельного релизного тега пока нет, выдумывать его не стал. Различие в синхронизации: в dev automated, prune и selfHeal включены, стенд можно снести и собрать из Git. В prod синхронизация ручная, prune выключен: плохой коммит не уезжает сам, и пропавший из Git объект не удаляется без человека. SelfHeal в prod тоже выключен, иначе ручная правка в кластере сразу откатится, а для прода это отдельное решение дежурного.

HPA: в prod у search-service, listing-service и search-indexer в Application стоит `ignoreDifferences` на `/spec/replicas` у Deployment и `RespectIgnoreDifferences=true`. Иначе синхронизация вернула бы число реплик из values и спорила бы с HPA. В values prod у этих чартов поле `replicas` и так не рендерится, пока HPA включен, это шаблон из ДЗ#3. В dev HPA выключен, игнорировать нечего

Мониторинг едет отдельными Application `monitoring-scrape-*` и `monitoring-rules-*`. Это обычные YAML в `monitoring/`, не Helm. Правила оформлены как PrometheusRule, не как сырой файл groups. Prometheus Operator подхватывает PrometheusRule, ServiceMonitor и PodMonitor по метке `release: kube-prometheus-stack`. В `monitoring-values-*.yaml` селекторы namespace пустые иначе объекты в `monitoring` не увидели бы цели в `booking` и `istio-system`. Сам Prometheus Operator и Prometheus по-прежнему ставит Terraform из ДЗ#3, Argo CD их не дублирует.

## 3. Сбор метрик

Источники: входной шлюз, семь приложений из чартов ДЗ#3, sidecar этих приложений. Очереди, базы и экспортеры в задание не входят. Обработчики очередей - search-indexer и notification-service, у них те же ServiceMonitor и PodMonitor, что у остальных приложений.

Интервал 15s. Самое короткое окно `rate` в алертах - 5m. За 5 минут при 15s получается 20 измерений, это больше четырех. Источник порога "не меньше четырех" - само задание. Запас: даже если scrape чуть опоздает, до четырех точек далеко.

Как Prometheus находит цели. У kube-prometheus-stack из ДЗ#3 селектор ресурсов сбора - метка `release: kube-prometheus-stack`. Она стоит на всех ServiceMonitor и PodMonitor. Дальше ServiceMonitor `booking-apps` выбирает Service в `booking` с меткой `app` из списка семи сервисов и ходит на порт `metrics`, путь `/metrics`. PodMonitor `booking-proxies` выбирает поды с той же меткой `app` и ходит на порт `http-envoy-prom`, путь `/stats/prometheus`. PodMonitor `istio-ingressgateway` выбирает поды `istio: ingressgateway` в `istio-system`, тот же порт 15090.

Порт 15090 отдает только ряды Envoy. Склейку метрик приложения с прокси не используем: приложение снимается отдельно с 9091. Так один и тот же ряд не приезжает дважды.

Доступ при STRICT. Приложение слушает метрики на 9091, этот порт в PeerAuthentication PERMISSIVE, Prometheus ходит HTTP без mTLS. Рабочие порты 8080 и 9090 остаются STRICT. Прокси на 15090 Prometheus снимает напрямую: этот порт Istio не закрывает mTLS.

В чарты добавлен порт metrics 9091. В ДЗ#3 его не было, без него ServiceMonitor не к чему привязать.

### SCRAPE

| Источник | Вид и имя ресурса сбора | Селектор | Порт | Путь | interval |
|---|---|---|---|---|---|
| входной шлюз, прокси Istio | PodMonitor istio-ingressgateway | istio: ingressgateway, namespace istio-system | http-envoy-prom | /stats/prometheus | 15s |
| search-service, приложение | ServiceMonitor booking-apps | app In [search-service, listing-service, inventory-service, booking-service, payment-service, search-indexer, notification-service], namespace booking | metrics | /metrics | 15s |
| listing-service, приложение | ServiceMonitor booking-apps | тот же | metrics | /metrics | 15s |
| inventory-service, приложение | ServiceMonitor booking-apps | тот же | metrics | /metrics | 15s |
| booking-service, приложение | ServiceMonitor booking-apps | тот же | metrics | /metrics | 15s |
| payment-service, приложение | ServiceMonitor booking-apps | тот же | metrics | /metrics | 15s |
| search-indexer, приложение | ServiceMonitor booking-apps | тот же | metrics | /metrics | 15s |
| notification-service, приложение | ServiceMonitor booking-apps | тот же | metrics | /metrics | 15s |
| search-service, прокси Istio | PodMonitor booking-proxies | тот же список app, namespace booking | http-envoy-prom | /stats/prometheus | 15s |
| listing-service, прокси Istio | PodMonitor booking-proxies | тот же | http-envoy-prom | /stats/prometheus | 15s |
| inventory-service, прокси Istio | PodMonitor booking-proxies | тот же | http-envoy-prom | /stats/prometheus | 15s |
| booking-service, прокси Istio | PodMonitor booking-proxies | тот же | http-envoy-prom | /stats/prometheus | 15s |
| payment-service, прокси Istio | PodMonitor booking-proxies | тот же | http-envoy-prom | /stats/prometheus | 15s |
| search-indexer, прокси Istio | PodMonitor booking-proxies | тот же | http-envoy-prom | /stats/prometheus | 15s |
| notification-service, прокси Istio | PodMonitor booking-proxies | тот же | http-envoy-prom | /stats/prometheus | 15s |

Prometheus выбирает сами ServiceMonitor и PodMonitor по метке `release: kube-prometheus-stack`.

## 4 и 5. SLI и алерты

Трафик сценария на шлюзе помечается Telemetry `gateway-scenario`: GET `/api/v1/listings/{id}` получает `scenario="s2"`. Без этой метки карточка смешалась бы с правкой описания на том же сервисе.

Правила лежат в `monitoring/rules/sli-alerts.yaml` как PrometheusRule `booking-s2-sli` в namespace `monitoring`. Оператор кладет `spec.groups` в Prometheus, потому что на объекте метка `release: kube-prometheus-stack`, та же, по которой Prometheus в чарте ДЗ#3 выбирает правила. Сырой файл groups в кластер не применяется.

Окно SLO 28 суток. В ДЗ#3 retention прода был 15d, этого мало. Поставил 30d в `infra/platform/monitoring-values-prod.yaml`. Диск оставил 100Gi

Оценка места, не замер. Источник: документация Prometheus, порядок 1-2 байта на точку после сжатия. Условие: scrape 15s, грубо 200 000 активных рядов на шлюз, семь сервисов, их прокси и служебные ряды kube-prometheus. 30 суток это 30 x 24 x 3600 / 15 = 172 800 точек на ряд. 200 000 x 172 800 x 2 байта = около 69 ГБ. Запас до 100Gi около 30%. Если рядов станет сильно больше из-за лишних меток, том придется увеличить. Метку `scenario` держу короткой, путь в метки не кладу.

Бакеты гистограммы Istio по умолчанию содержат 1 000 мс. Порог LAT-2 как раз 1 000, бакет не менял. Стандартный набор Istio: 1, 5, 10, 25, 50, 100, 250, 500, 1 000, 2 500, 5 000, 10 000, 30 000, 60 000, 300 000, 600 000, 1 800 000, 3 600 000 мс. Источник: документация Istio по метрике request duration. Условие: шлюз 1.25.5 из ДЗ#3, кастомных бакетов в чарте нет.

Алерт один на SLO, два окна, общий порог. Множитель 14,4 - обычная схема Google SRE для быстрого сжигания: длинное окно 1h, короткое 5m. За часс при таком burn сгорает около 2% бюджета 28 суток. Источник: глава Alerting on SLOs в книге Google SRE. Условие: окно SLO 28 суток, page-алерт. Короткое окно нужно, чтобы алерт гас, когда ошибка уже кончилась. `for: 2m` отсекает одиночный всплеск.

### SLI

| НФТ из ДЗ#1 | SLO и окно | Бюджет ошибок | Ряд и файл правил | Бакет | Алерт | Окна и порог алерта | severity |
|---|---|---|---|---|---|---|---|
| NFT-AVL-1, доступность просмотра. Для S2 считаю карточку, цель как у AVL-1 | 99,9% за 28 суток | 0,1%. На объеме карточки 12 096 000. В ДЗ#2 на поиск и карточку вместе 14 515 200 | scenario:s2_card:availability_bad_ratio_28d, monitoring/rules/sli-alerts.yaml | - | S2CardAvailabilityBurn | 1h и 5m, порог 14.4 x 0.001 = 0.0144 | page |
| NFT-LAT-2, p99 <= 1 000 мс | 99% за 28 суток | 1%, 120 960 000 | scenario:s2_card:latency_bad_ratio_28d, monitoring/rules/sli-alerts.yaml | 1000 | S2CardLatencyBurn | 1h и 5m, порог 14.4 x 0.01 = 0.144 | page |

В правилах доступности плохие события - `response_code` 5xx и 0. Ноль у Istio значит обрыв без HTTP-кода, для гостя это тот же таймаут.

## 6. Проверки

Из корня репозитория, в bash:

```
bash scripts/check-hw4.sh
```

Скрипт по очереди вызывает `check-helm.sh`, `check-argocd.sh`, `check-monitoring.sh`, `check-rules.sh`, `check-terraform.sh`, `check-platform-charts.sh`. Платформу гоняю снова, потому что менялись `monitoring-values-dev.yaml` и `monitoring-values-prod.yaml`.

Что должно стоять на машине: Helm 3, kubeconform, promtool, python3 или python с PyYAML, Terraform >= 1.10. Скрипт правил сначала ищет python3, потом python. Схема Kubernetes 1.31.0, как в ДЗ#3. Схемы CRD: `https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json`. Версии инструментов в репозитории не запинены, подойдут Helm 3, kubeconform 0.6 и старше, promtool 2.x. На проверке стояли promtool 2.53.5, Terraform с провайдерами yandex 0.265.0 и helm 2.17.0.

`check-platform-charts.sh` шаблонит Istio 1.25.5 и kube-prometheus-stack 65.1.1. Если архив уже лежит в кэше Helm `~/.cache/helm/repository`, скрипт берет его и не ходит в `blob.istio.io`. Если архива нет, качает из репозитория, как в ДЗ#3.

`check-helm.sh` для семи приложений и обоих values делает `helm lint` и `helm template` в kubeconform strict. Для `deploy/mesh` то же плюс схемы Istio CRD. `check-argocd.sh` и `check-monitoring.sh` гоняют kubeconform по манифестам. `check-rules.sh` достает `spec.groups` из PrometheusRule и вызывает `promtool check rules`.

Ограничения те же, что в ДЗ#3: кластер не нужен, apply нет, живость mTLS и scrape эти команды не доказывают