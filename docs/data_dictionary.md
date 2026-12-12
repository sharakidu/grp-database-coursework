# Словарь данных

Сформирован по созданной схеме. NULL означает отсутствие значения. Единицы указаны в назначении полей.

## Заказчик — customer

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | smallint | нет | Внутренний номер записи. PostgreSQL присваивает его автоматически |
| code | text | нет | Уникальный код для поиска и обмена данными |
| name | text | нет | Наименование |
| contact_email | text | да | Адрес для связи с заказчиком, если он известен |
| active | boolean | нет | Доступность объекта для нового учёта |

## Скважина — well

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | smallint | нет | Внутренний номер записи. PostgreSQL присваивает его автоматически |
| code | text | нет | Уникальный код для поиска и обмена данными |
| field_name | text | нет | Условное месторождение |
| pad_number | text | нет | Номер куста |
| well_number | text | нет | Номер скважины на кусте |
| depth_m | numeric(7,2) | нет | Глубина скважины в метрах |
| trajectory | text | нет | Тип траектории скважины |
| active | boolean | нет | Доступность объекта для нового учёта |

## Бригада — crew

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | smallint | нет | Внутренний номер записи. PostgreSQL присваивает его автоматически |
| code | text | нет | Уникальный код для поиска и обмена данными |
| name | text | нет | Наименование |
| specialization | text | нет | Специализация бригады |
| active_from | timestamp with time zone | нет | Начало деятельности бригады |
| active_to | timestamp with time zone | да | Окончание деятельности, NULL — продолжается |

## Сотрудник — employee

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | smallint | нет | Внутренний номер записи. PostgreSQL присваивает его автоматически |
| personnel_number | text | нет | Уникальный табельный номер |
| full_name | text | нет | ФИО сотрудника |
| qualification | text | нет | Квалификационная категория |
| employed_from | timestamp with time zone | нет | Начало работы в организации |
| employed_to | timestamp with time zone | да | Окончание работы, NULL — продолжается |

## Участие в бригаде — crew_membership

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | smallint | нет | Внутренний номер записи. PostgreSQL присваивает его автоматически |
| employee_id | smallint | нет | Ссылка на сотрудника |
| crew_id | smallint | нет | Ссылка на бригаду |
| role | text | нет | Роль в бригаде. Значение foreman обозначает бригадира |
| valid_from | timestamp with time zone | нет | Начало действия участия включительно |
| valid_to | timestamp with time zone | да | С этого момента сотрудник уже не в бригаде. NULL означает открытый период |

## Заявка-наряд — work_order

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | smallint | нет | Внутренний номер записи. PostgreSQL присваивает его автоматически |
| number | text | нет | Уникальный номер наряда |
| customer_id | smallint | нет | Ссылка на заказчика |
| well_id | smallint | нет | Ссылка на скважину |
| crew_id | smallint | да | Назначенная бригада. У новой заявки поле может быть пустым |
| work_type | text | нет | Вид ГРП. В Q5 длительность сравнивается внутри одного вида |
| reason | text | нет | Основание для проведения работ |
| priority | smallint | нет | Приоритет заявки. В учебных данных используются значения от 1 до 3 |
| status | text | нет | Этап наряда. В витрину входят только принятые наряды со статусом accepted |
| registered_at | timestamp with time zone | нет | Дата регистрации обращения |
| baseline_end | timestamp with time zone | да | Первый согласованный срок. От него считаем просрочку, даже если план изменился |
| planned_start | timestamp with time zone | да | Когда по текущему плану должны начаться работы |
| planned_end | timestamp with time zone | да | Когда по текущему плану должны закончиться работы |
| reserved_start | timestamp with time zone | да | С какого момента ресурс забронирован |
| reserved_end | timestamp with time zone | да | Когда заканчивается бронь ресурса |
| actual_start | timestamp with time zone | да | Когда фактически начались работы |
| actual_end | timestamp with time zone | да | Когда закончились работы. До завершения поле пустое |
| occupied_start | timestamp with time zone | да | Когда бригада стала занята, включая подготовку |
| occupied_end | timestamp with time zone | да | Когда бригада освободилась после выезда |
| accepted_at | timestamp with time zone | да | Дата приёмки результата заказчиком |
| acceptance_number | text | да | Номер акта приёмки. Для принятого наряда обязателен |
| material_confirmed | boolean | нет | Расход проверен. Даже если ничего не списали, это нужно подтвердить |

## Операция — operation

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | smallint | нет | Внутренний номер записи. PostgreSQL присваивает его автоматически |
| work_order_id | smallint | нет | Ссылка на заявку-наряд |
| sequence_no | smallint | нет | Порядок операции внутри наряда |
| operation_type | text | нет | Код учитываемой операции |
| stage_no | smallint | да | Номер стадии ГРП. В одной стадии может быть несколько операций |
| status | text | нет | Текущее состояние объекта |
| planned_start | timestamp with time zone | нет | Когда по текущему плану должны начаться работы |
| planned_end | timestamp with time zone | нет | Когда по текущему плану должны закончиться работы |
| actual_start | timestamp with time zone | да | Когда фактически начались работы |
| actual_end | timestamp with time zone | да | Когда закончились работы. До завершения поле пустое |
| fluid_m3 | numeric(12,3) | да | Сводный объём жидкости, м³ |
| max_pressure_mpa | numeric(7,3) | да | Сводное максимальное давление, МПа |

## Оборудование — equipment

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | smallint | нет | Внутренний номер записи. PostgreSQL присваивает его автоматически |
| inventory_number | text | нет | Уникальный инвентарный номер |
| category | text | нет | Вид техники |
| model | text | нет | Условная модель агрегата |
| available | boolean | нет | Текущая доступность для нового назначения |

## Назначение техники — equipment_assignment

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | smallint | нет | Внутренний номер записи. PostgreSQL присваивает его автоматически |
| work_order_id | smallint | нет | Ссылка на заявку-наряд |
| equipment_id | smallint | нет | Ссылка на агрегат |
| reserved_start | timestamp with time zone | нет | С какого момента ресурс забронирован |
| reserved_end | timestamp with time zone | нет | Когда заканчивается бронь ресурса |
| actual_start | timestamp with time zone | да | Когда начали использовать агрегат |
| actual_end | timestamp with time zone | да | Когда закончили использовать агрегат |
| hourly_rate | numeric(12,2) | нет | Историческая учётная ставка, руб/ч |
| released | boolean | нет | Резерв снят. Фактическое использование техники остаётся в истории |

## Материал — material

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | smallint | нет | Внутренний номер записи. PostgreSQL присваивает его автоматически |
| code | text | нет | Уникальный код для поиска и обмена данными |
| name | text | нет | Наименование |
| category | text | нет | Группа материалов |
| unit | text | нет | Базовая единица измерения |
| active | boolean | нет | Доступность объекта для нового учёта |

## Расход — material_usage

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | smallint | нет | Внутренний номер записи. PostgreSQL присваивает его автоматически |
| operation_id | smallint | нет | Ссылка на производственную операцию |
| material_id | smallint | нет | Ссылка на материал |
| recorded_at | timestamp with time zone | нет | Момент регистрации расхода |
| quantity | numeric(14,3) | нет | Израсходованное количество в базовой единице |
| unit_price | numeric(12,2) | нет | Цена единицы при расходе, руб |

## Простой — downtime

| Поле | Тип PostgreSQL | NULL | Назначение |
|---|---|---|---|
| id | smallint | нет | Внутренний номер записи. PostgreSQL присваивает его автоматически |
| work_order_id | smallint | нет | Ссылка на заявку-наряд |
| started_at | timestamp with time zone | нет | Начало простоя включительно |
| ended_at | timestamp with time zone | да | С этого момента простой закончился. NULL означает, что он продолжается |
| reason | text | нет | Код причины простоя |
| comment | text | нет | Пояснение причины простоя |
