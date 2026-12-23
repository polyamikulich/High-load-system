# Бронирование жилья

Сервис бронирования жилья для гостей и партнёров. Три региона: Европа, Северная Америка и Азия.

Отчет по контейнерам разнесен на три документа: схема и трассировка, контракты с нагрузкой, бюджет со SLO и метриками.

## Куда смотреть

[Требования, сценарии и расчет нагрузки](docs/1-requirements.md)

- [Роли](docs/1-requirements.md#req-roles)
- [Сценарии](docs/1-requirements.md#req-scenarios)
- [Функциональные требования](docs/1-requirements.md#req-fr)
- [Нефункциональные требования](docs/1-requirements.md#req-nft)
- [Расчет нагрузки](docs/1-requirements.md#req-load)

[Схема и трассировка](docs/2-architecture.md)

- [Границы](docs/2-architecture.md#granicy)
- [Состав](docs/2-architecture.md#sostav)
- [Схема](docs/2-architecture.md#shema)
- [Связи](docs/2-architecture.md#svyazi)
- [Трассировка](docs/2-architecture.md#trace)

[Контракты и нагрузка](docs/3-contracts.md)

- [Контракты](docs/3-contracts.md#contracts)
- [RPS по связям](docs/3-contracts.md#load)
- [Трафик](docs/3-contracts.md#traffic)

[Бюджет, SLO и метрики](docs/4-budget.md)

- [Бюджет задержки](docs/4-budget.md#budget)
- [SLO](docs/4-budget.md#slo)
- [Метрики](docs/4-budget.md#metrics)

[Платформа](docs/3-platform.md)

- [Схема выкладки прода](docs/diagrams/deployment.puml)

[Трафик, доставка и наблюдаемость](docs/4-operations.md)
