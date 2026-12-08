# Словарь данных

Сформирован по созданной схеме. NULL означает отсутствие значения; единицы указаны в назначении полей.

## Заказчик — customer

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | bigint | нет | Первичный идентификатор |
| code | text | нет | Уникальный деловой код |
| name | text | нет | Наименование |
| contact_email | text | да | Учебный контактный адрес |
| active | boolean | нет | Доступность объекта для нового учёта |

## Скважина — well

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | bigint | нет | Первичный идентификатор |
| code | text | нет | Уникальный деловой код |
| field_name | text | нет | Условное месторождение |
| pad_number | text | нет | Номер куста |
| well_number | text | нет | Номер скважины на кусте |
| depth_m | numeric(7,2) | нет | Глубина скважины в метрах |
| trajectory | text | нет | Тип траектории скважины |
| active | boolean | нет | Доступность объекта для нового учёта |

## Бригада — crew

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | bigint | нет | Первичный идентификатор |
| code | text | нет | Уникальный деловой код |
| name | text | нет | Наименование |
| specialization | text | нет | Специализация бригады |
| active_from | timestamp with time zone | нет | Начало деятельности бригады |
| active_to | timestamp with time zone | да | Окончание деятельности, NULL — продолжается |

## Сотрудник — employee

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | bigint | нет | Первичный идентификатор |
| personnel_number | text | нет | Уникальный табельный номер |
| full_name | text | нет | Синтетическое имя сотрудника |
| qualification | text | нет | Квалификационная категория |
| employed_from | timestamp with time zone | нет | Начало работы в организации |
| employed_to | timestamp with time zone | да | Окончание работы, NULL — продолжается |

## Участие в бригаде — crew_membership

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | bigint | нет | Первичный идентификатор |
| employee_id | bigint | нет | Ссылка на сотрудника |
| crew_id | bigint | нет | Ссылка на бригаду |
| role | text | нет | Роль сотрудника в бригаде |
| valid_from | timestamp with time zone | нет | Начало действия участия включительно |
| valid_to | timestamp with time zone | да | Окончание участия исключительно, NULL — открыто |

## Заявка-наряд — work_order

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | bigint | нет | Первичный идентификатор |
| number | text | нет | Уникальный номер наряда |
| customer_id | bigint | нет | Ссылка на заказчика |
| well_id | bigint | нет | Ссылка на скважину |
| crew_id | bigint | да | Ссылка на бригаду |
| work_type | text | нет | Вид работ: single или multi |
| reason | text | нет | Основание работ или код причины простоя |
| priority | smallint | нет | Приоритет 1–3 |
| status | text | нет | Текущее состояние объекта |
| registered_at | timestamp with time zone | нет | Дата регистрации обращения |
| baseline_end | timestamp with time zone | да | Неизменяемый исходный срок завершения |
| planned_start | timestamp with time zone | да | Текущее плановое начало исполнения |
| planned_end | timestamp with time zone | да | Текущее плановое окончание исполнения |
| reserved_start | timestamp with time zone | да | Начало плановой занятости ресурса |
| reserved_end | timestamp with time zone | да | Окончание плановой занятости ресурса |
| actual_start | timestamp with time zone | да | Фактическое начало исполнения |
| actual_end | timestamp with time zone | да | Фактическое окончание исполнения, NULL — открыто |
| occupied_start | timestamp with time zone | да | Начало фактической занятости бригады с подготовкой |
| occupied_end | timestamp with time zone | да | Окончание занятости бригады с завершением выезда |
| accepted_at | timestamp with time zone | да | Дата приёмки результата заказчиком |
| acceptance_number | text | да | Реквизит условного акта приёмки |
| material_confirmed | boolean | нет | Расход проверен, отсутствие строк может означать подтверждённый ноль |

## Операция — operation

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | bigint | нет | Первичный идентификатор |
| work_order_id | bigint | нет | Ссылка на заявку-наряд |
| sequence_no | smallint | нет | Порядок операции внутри наряда |
| operation_type | text | нет | Код учитываемой операции |
| stage_no | smallint | да | Номер стадии ГРП, не равен числу операций |
| status | text | нет | Текущее состояние объекта |
| planned_start | timestamp with time zone | нет | Текущее плановое начало исполнения |
| planned_end | timestamp with time zone | нет | Текущее плановое окончание исполнения |
| actual_start | timestamp with time zone | да | Фактическое начало исполнения |
| actual_end | timestamp with time zone | да | Фактическое окончание исполнения, NULL — открыто |
| fluid_m3 | numeric(12,3) | да | Сводный объём жидкости, м³ |
| max_pressure_mpa | numeric(7,3) | да | Сводное максимальное давление, МПа |

## Оборудование — equipment

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | bigint | нет | Первичный идентификатор |
| inventory_number | text | нет | Уникальный инвентарный номер |
| category | text | нет | Категория оборудования или материала |
| model | text | нет | Условная модель агрегата |
| available | boolean | нет | Текущая доступность для нового назначения |

## Назначение техники — equipment_assignment

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | bigint | нет | Первичный идентификатор |
| work_order_id | bigint | нет | Ссылка на заявку-наряд |
| equipment_id | bigint | нет | Ссылка на агрегат |
| reserved_start | timestamp with time zone | нет | Начало плановой занятости ресурса |
| reserved_end | timestamp with time zone | нет | Окончание плановой занятости ресурса |
| actual_start | timestamp with time zone | да | Фактическое начало исполнения |
| actual_end | timestamp with time zone | да | Фактическое окончание исполнения, NULL — открыто |
| hourly_rate | numeric(12,2) | нет | Историческая учётная ставка, руб/ч |
| released | boolean | нет | Резерв освобождён; отмена не стирает запись |

## Материал — material

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | bigint | нет | Первичный идентификатор |
| code | text | нет | Уникальный деловой код |
| name | text | нет | Наименование |
| category | text | нет | Категория оборудования или материала |
| unit | text | нет | Базовая единица измерения |
| active | boolean | нет | Доступность объекта для нового учёта |

## Расход — material_usage

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | bigint | нет | Первичный идентификатор |
| operation_id | bigint | нет | Ссылка на производственную операцию |
| material_id | bigint | нет | Ссылка на материал |
| recorded_at | timestamp with time zone | нет | Момент регистрации расхода |
| quantity | numeric(14,3) | нет | Израсходованное количество в базовой единице |
| unit_price | numeric(12,2) | нет | Цена единицы при расходе, руб |

## Простой — downtime

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | bigint | нет | Первичный идентификатор |
| work_order_id | bigint | нет | Ссылка на заявку-наряд |
| started_at | timestamp with time zone | нет | Начало простоя включительно |
| ended_at | timestamp with time zone | да | Окончание простоя исключительно, NULL — открыто |
| reason | text | нет | Основание работ или код причины простоя |
| comment | text | нет | Пояснение причины простоя |
