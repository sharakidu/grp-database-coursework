-- Пояснения из этого файла видны в DBeaver и в пункте 5 сценария защиты.
COMMENT ON CONSTRAINT work_order_status_check ON operational.work_order IS
    '0. Допустим один из девяти статусов. Например, planned означает, что выезд запланирован.';
COMMENT ON CONSTRAINT work_order_reservation ON operational.work_order IS
    '1. Резерв. Заполняем обе даты или оставляем обе пустыми. Конец позже начала.';
COMMENT ON CONSTRAINT work_order_state ON operational.work_order IS
    '2. Статус. Для planned нужны бригада и резерв до старта. В работе и на паузе есть начало, но нет окончания.';
COMMENT ON CONSTRAINT work_order_periods ON operational.work_order IS
    '3. Время. Работы на скважине должны укладываться в период занятости бригады.';
COMMENT ON CONSTRAINT work_order_acceptance ON operational.work_order IS
    '4. Приёмка. Нужны завершённые работы, исходный срок, дата и номер акта, подтверждение расхода.';
COMMENT ON CONSTRAINT crew_calendar ON operational.work_order IS
    '5. Календарь. У одной бригады не могут пересекаться выезды. Фактическая занятость заменяет резерв.';
COMMENT ON CONSTRAINT equipment_calendar ON operational.equipment_assignment IS
    'Один агрегат нельзя назначить на два пересекающихся выезда.';
COMMENT ON TRIGGER order_update ON operational.work_order IS
    'Сохраняет исходный срок, бригаду после старта и приёмку. При отмене освобождает технику.';
COMMENT ON TRIGGER material_unit_history ON operational.material IS
    'Если уже были списания, менять единицу измерения нельзя.';
COMMENT ON TRIGGER usage_material_lock ON operational.material_usage IS
    'При списании удерживает строку материала, чтобы одновременно не поменялась единица.';
COMMENT ON TRIGGER cancelled_assignment_release ON operational.equipment_assignment IS
    'Для отменённого наряда сразу освобождает резерв техники.';
