# Фактические ограничения

## crew / crew_active_from_not_null

`NOT NULL active_from`

## crew / crew_check

`CHECK ((active_to > active_from))`

## crew / crew_code_key

`UNIQUE (code)`

## crew / crew_code_not_null

`NOT NULL code`

## crew / crew_id_not_null

`NOT NULL id`

## crew / crew_name_not_null

`NOT NULL name`

## crew / crew_pkey

`PRIMARY KEY (id)`

## crew / crew_specialization_check

`CHECK ((specialization = ANY (ARRAY['single'::text, 'multi'::text, 'universal'::text])))`

## crew / crew_specialization_not_null

`NOT NULL specialization`

## crew / membership_period

`TRIGGER DEFERRABLE INITIALLY DEFERRED`

## crew_membership / crew_membership_check

`CHECK ((valid_to > valid_from))`

## crew_membership / crew_membership_crew_id_fkey

`FOREIGN KEY (crew_id) REFERENCES operational.crew(id) ON DELETE RESTRICT`

## crew_membership / crew_membership_crew_id_not_null

`NOT NULL crew_id`

## crew_membership / crew_membership_crew_id_tstzrange_excl

`EXCLUDE USING gist (crew_id WITH =, tstzrange(valid_from, valid_to, '[)'::text) WITH &&) WHERE ((role = 'foreman'::text))`

## crew_membership / crew_membership_employee_id_fkey

`FOREIGN KEY (employee_id) REFERENCES operational.employee(id) ON DELETE RESTRICT`

## crew_membership / crew_membership_employee_id_not_null

`NOT NULL employee_id`

## crew_membership / crew_membership_employee_id_tstzrange_excl

`EXCLUDE USING gist (employee_id WITH =, tstzrange(valid_from, valid_to, '[)'::text) WITH &&)`

## crew_membership / crew_membership_id_not_null

`NOT NULL id`

## crew_membership / crew_membership_pkey

`PRIMARY KEY (id)`

## crew_membership / crew_membership_role_check

`CHECK ((role = ANY (ARRAY['foreman'::text, 'engineer'::text, 'operator'::text, 'driver'::text])))`

## crew_membership / crew_membership_role_not_null

`NOT NULL role`

## crew_membership / crew_membership_valid_from_not_null

`NOT NULL valid_from`

## crew_membership / membership_period

`TRIGGER DEFERRABLE INITIALLY DEFERRED`

## customer / customer_active_not_null

`NOT NULL active`

## customer / customer_code_key

`UNIQUE (code)`

## customer / customer_code_not_null

`NOT NULL code`

## customer / customer_id_not_null

`NOT NULL id`

## customer / customer_name_not_null

`NOT NULL name`

## customer / customer_pkey

`PRIMARY KEY (id)`

## downtime / downtime_check

`CHECK ((ended_at > started_at))`

## downtime / downtime_comment_not_null

`NOT NULL comment`

## downtime / downtime_id_not_null

`NOT NULL id`

## downtime / downtime_pkey

`PRIMARY KEY (id)`

## downtime / downtime_reason_check

`CHECK ((reason = ANY (ARRAY['well_not_ready'::text, 'delivery'::text, 'equipment'::text, 'weather'::text])))`

## downtime / downtime_reason_not_null

`NOT NULL reason`

## downtime / downtime_started_at_not_null

`NOT NULL started_at`

## downtime / downtime_work_order_id_fkey

`FOREIGN KEY (work_order_id) REFERENCES operational.work_order(id) ON DELETE RESTRICT`

## downtime / downtime_work_order_id_not_null

`NOT NULL work_order_id`

## downtime / downtime_work_order_id_tstzrange_excl

`EXCLUDE USING gist (work_order_id WITH =, tstzrange(started_at, ended_at, '[)'::text) WITH &&)`

## downtime / order_integrity

`TRIGGER DEFERRABLE INITIALLY DEFERRED`

## employee / employee_check

`CHECK ((employed_to > employed_from))`

## employee / employee_employed_from_not_null

`NOT NULL employed_from`

## employee / employee_full_name_not_null

`NOT NULL full_name`

## employee / employee_id_not_null

`NOT NULL id`

## employee / employee_personnel_number_key

`UNIQUE (personnel_number)`

## employee / employee_personnel_number_not_null

`NOT NULL personnel_number`

## employee / employee_pkey

`PRIMARY KEY (id)`

## employee / employee_qualification_not_null

`NOT NULL qualification`

## employee / membership_period

`TRIGGER DEFERRABLE INITIALLY DEFERRED`

## equipment / equipment_available_not_null

`NOT NULL available`

## equipment / equipment_category_check

`CHECK ((category = ANY (ARRAY['pump'::text, 'blender'::text, 'control'::text, 'hydration'::text, 'chemical'::text])))`

## equipment / equipment_category_not_null

`NOT NULL category`

## equipment / equipment_id_not_null

`NOT NULL id`

## equipment / equipment_inventory_number_key

`UNIQUE (inventory_number)`

## equipment / equipment_inventory_number_not_null

`NOT NULL inventory_number`

## equipment / equipment_model_not_null

`NOT NULL model`

## equipment / equipment_pkey

`PRIMARY KEY (id)`

## equipment_assignment / assignment_finite_rate

`CHECK ((hourly_rate <> 'NaN'::numeric))`

## equipment_assignment / equipment_assignment_check

`CHECK ((reserved_end > reserved_start))`

## equipment_assignment / equipment_assignment_check1

`CHECK ((actual_end > actual_start))`

## equipment_assignment / equipment_assignment_check2

`CHECK (((actual_end IS NULL) OR (actual_start IS NOT NULL)))`

## equipment_assignment / equipment_assignment_equipment_id_fkey

`FOREIGN KEY (equipment_id) REFERENCES operational.equipment(id) ON DELETE RESTRICT`

## equipment_assignment / equipment_assignment_equipment_id_not_null

`NOT NULL equipment_id`

## equipment_assignment / equipment_assignment_hourly_rate_check

`CHECK ((hourly_rate >= (0)::numeric))`

## equipment_assignment / equipment_assignment_hourly_rate_not_null

`NOT NULL hourly_rate`

## equipment_assignment / equipment_assignment_id_not_null

`NOT NULL id`

## equipment_assignment / equipment_assignment_pkey

`PRIMARY KEY (id)`

## equipment_assignment / equipment_assignment_released_not_null

`NOT NULL released`

## equipment_assignment / equipment_assignment_reserved_end_not_null

`NOT NULL reserved_end`

## equipment_assignment / equipment_assignment_reserved_start_not_null

`NOT NULL reserved_start`

## equipment_assignment / equipment_assignment_work_order_id_fkey

`FOREIGN KEY (work_order_id) REFERENCES operational.work_order(id) ON DELETE RESTRICT`

## equipment_assignment / equipment_assignment_work_order_id_not_null

`NOT NULL work_order_id`

## equipment_assignment / equipment_calendar

`EXCLUDE USING gist (equipment_id WITH =, (
CASE
    WHEN (actual_start IS NOT NULL) THEN tstzrange(actual_start, actual_end, '[)'::text)
    ELSE tstzrange(reserved_start, reserved_end, '[)'::text)
END) WITH &&) WHERE (((actual_start IS NOT NULL) OR (NOT released))) DEFERRABLE`

## equipment_assignment / order_integrity

`TRIGGER DEFERRABLE INITIALLY DEFERRED`

## material / material_active_not_null

`NOT NULL active`

## material / material_category_check

`CHECK ((category = ANY (ARRAY['proppant'::text, 'chemical'::text, 'fluid'::text])))`

## material / material_category_not_null

`NOT NULL category`

## material / material_code_key

`UNIQUE (code)`

## material / material_code_not_null

`NOT NULL code`

## material / material_id_not_null

`NOT NULL id`

## material / material_name_not_null

`NOT NULL name`

## material / material_pkey

`PRIMARY KEY (id)`

## material / material_unit_check

`CHECK ((unit = ANY (ARRAY['kg'::text, 'l'::text, 'm3'::text])))`

## material / material_unit_not_null

`NOT NULL unit`

## material_usage / material_usage_id_not_null

`NOT NULL id`

## material_usage / material_usage_material_id_fkey

`FOREIGN KEY (material_id) REFERENCES operational.material(id) ON DELETE RESTRICT`

## material_usage / material_usage_material_id_not_null

`NOT NULL material_id`

## material_usage / material_usage_operation_id_fkey

`FOREIGN KEY (operation_id) REFERENCES operational.operation(id) ON DELETE RESTRICT`

## material_usage / material_usage_operation_id_not_null

`NOT NULL operation_id`

## material_usage / material_usage_pkey

`PRIMARY KEY (id)`

## material_usage / material_usage_quantity_check

`CHECK ((quantity > (0)::numeric))`

## material_usage / material_usage_quantity_not_null

`NOT NULL quantity`

## material_usage / material_usage_recorded_at_not_null

`NOT NULL recorded_at`

## material_usage / material_usage_unit_price_check

`CHECK ((unit_price >= (0)::numeric))`

## material_usage / material_usage_unit_price_not_null

`NOT NULL unit_price`

## material_usage / order_integrity

`TRIGGER DEFERRABLE INITIALLY DEFERRED`

## material_usage / usage_finite_values

`CHECK (((quantity <> 'NaN'::numeric) AND (unit_price <> 'NaN'::numeric)))`

## operation / operation_check

`CHECK ((planned_end > planned_start))`

## operation / operation_check1

`CHECK ((actual_end > actual_start))`

## operation / operation_check2

`CHECK (((actual_end IS NULL) OR (actual_start IS NOT NULL)))`

## operation / operation_check3

`CHECK (((status <> 'completed'::text) OR ((actual_start IS NOT NULL) AND (actual_end IS NOT NULL))))`

## operation / operation_check4

`CHECK (((status <> 'running'::text) OR ((actual_start IS NOT NULL) AND (actual_end IS NULL))))`

## operation / operation_check5

`CHECK (((status <> ALL (ARRAY['planned'::text, 'skipped'::text])) OR ((actual_start IS NULL) AND (actual_end IS NULL))))`

## operation / operation_finite_parameters

`CHECK ((((fluid_m3 IS NULL) OR (fluid_m3 <> 'NaN'::numeric)) AND ((max_pressure_mpa IS NULL) OR (max_pressure_mpa <> 'NaN'::numeric))))`

## operation / operation_fluid_m3_check

`CHECK ((fluid_m3 >= (0)::numeric))`

## operation / operation_id_not_null

`NOT NULL id`

## operation / operation_max_pressure_mpa_check

`CHECK ((max_pressure_mpa >= (0)::numeric))`

## operation / operation_operation_type_check

`CHECK ((operation_type = ANY (ARRAY['preparation'::text, 'test'::text, 'injection'::text, 'displacement'::text, 'demobilization'::text])))`

## operation / operation_operation_type_not_null

`NOT NULL operation_type`

## operation / operation_pkey

`PRIMARY KEY (id)`

## operation / operation_planned_end_not_null

`NOT NULL planned_end`

## operation / operation_planned_start_not_null

`NOT NULL planned_start`

## operation / operation_sequence_no_check

`CHECK ((sequence_no > 0))`

## operation / operation_sequence_no_not_null

`NOT NULL sequence_no`

## operation / operation_stage_no_check

`CHECK ((stage_no > 0))`

## operation / operation_status_check

`CHECK ((status = ANY (ARRAY['planned'::text, 'running'::text, 'completed'::text, 'skipped'::text])))`

## operation / operation_status_not_null

`NOT NULL status`

## operation / operation_work_order_id_fkey

`FOREIGN KEY (work_order_id) REFERENCES operational.work_order(id) ON DELETE RESTRICT`

## operation / operation_work_order_id_not_null

`NOT NULL work_order_id`

## operation / operation_work_order_id_sequence_no_key

`UNIQUE (work_order_id, sequence_no)`

## operation / order_integrity

`TRIGGER DEFERRABLE INITIALLY DEFERRED`

## well / well_active_not_null

`NOT NULL active`

## well / well_code_key

`UNIQUE (code)`

## well / well_code_not_null

`NOT NULL code`

## well / well_depth_m_check

`CHECK ((depth_m > (0)::numeric))`

## well / well_depth_m_not_null

`NOT NULL depth_m`

## well / well_field_name_not_null

`NOT NULL field_name`

## well / well_field_name_pad_number_well_number_key

`UNIQUE (field_name, pad_number, well_number)`

## well / well_finite_depth

`CHECK ((depth_m <> 'NaN'::numeric))`

## well / well_id_not_null

`NOT NULL id`

## well / well_pad_number_not_null

`NOT NULL pad_number`

## well / well_pkey

`PRIMARY KEY (id)`

## well / well_trajectory_check

`CHECK ((trajectory = ANY (ARRAY['vertical'::text, 'horizontal'::text])))`

## well / well_trajectory_not_null

`NOT NULL trajectory`

## well / well_well_number_not_null

`NOT NULL well_number`

## work_order / crew_calendar

`EXCLUDE USING gist (crew_id WITH =, (
CASE
    WHEN (occupied_start IS NOT NULL) THEN tstzrange(occupied_start, occupied_end, '[)'::text)
    ELSE tstzrange(reserved_start, reserved_end, '[)'::text)
END) WITH &&) WHERE (((crew_id IS NOT NULL) AND ((occupied_start IS NOT NULL) OR (status = 'planned'::text)))) DEFERRABLE`

## work_order / order_integrity

`TRIGGER DEFERRABLE INITIALLY DEFERRED`

## work_order / work_order_check

`CHECK (((baseline_end IS NULL) OR (baseline_end > registered_at)))`

## work_order / work_order_check1

`CHECK ((planned_end > planned_start))`

## work_order / work_order_check10

`CHECK (((actual_start IS NULL) OR ((registered_at <= actual_start) AND (occupied_start <= actual_start))))`

## work_order / work_order_check11

`CHECK (((actual_end IS NULL) OR ((occupied_end IS NOT NULL) AND (occupied_end >= actual_end))))`

## work_order / work_order_check12

`CHECK (((planned_start IS NULL) OR ((registered_at <= planned_start) AND (reserved_start <= planned_start) AND (reserved_end >= planned_end))))`

## work_order / work_order_check13

`CHECK (((status <> ALL (ARRAY['planned'::text, 'in_progress'::text, 'paused'::text, 'completed'::text, 'accepted'::text, 'terminated'::text])) OR ((crew_id IS NOT NULL) AND (planned_start IS NOT NULL) AND (reserved_start IS NOT NULL) AND (baseline_end IS NOT NULL))))`

## work_order / work_order_check14

`CHECK (((status <> ALL (ARRAY['in_progress'::text, 'paused'::text, 'completed'::text, 'accepted'::text, 'terminated'::text])) OR (actual_start IS NOT NULL)))`

## work_order / work_order_check15

`CHECK (((status <> ALL (ARRAY['completed'::text, 'accepted'::text, 'terminated'::text])) OR (actual_end IS NOT NULL)))`

## work_order / work_order_check16

`CHECK (((status <> ALL (ARRAY['in_progress'::text, 'paused'::text])) OR ((actual_end IS NULL) AND (occupied_end IS NULL))))`

## work_order / work_order_check17

`CHECK (((status <> ALL (ARRAY['new'::text, 'approved'::text, 'planned'::text, 'cancelled'::text])) OR (actual_start IS NULL)))`

## work_order / work_order_check18

`CHECK (((status = 'accepted'::text) OR ((accepted_at IS NULL) AND (acceptance_number IS NULL))))`

## work_order / work_order_check19

`CHECK (((status <> 'accepted'::text) OR ((accepted_at IS NOT NULL) AND (acceptance_number IS NOT NULL) AND (length(btrim(acceptance_number)) > 0) AND (actual_end IS NOT NULL) AND (accepted_at >= actual_end) AND material_confirmed)))`

## work_order / work_order_check2

`CHECK ((reserved_end > reserved_start))`

## work_order / work_order_check3

`CHECK ((actual_end > actual_start))`

## work_order / work_order_check4

`CHECK ((occupied_end > occupied_start))`

## work_order / work_order_check5

`CHECK (((planned_start IS NULL) = (planned_end IS NULL)))`

## work_order / work_order_check6

`CHECK (((reserved_start IS NULL) = (reserved_end IS NULL)))`

## work_order / work_order_check7

`CHECK (((actual_end IS NULL) OR (actual_start IS NOT NULL)))`

## work_order / work_order_check8

`CHECK (((occupied_end IS NULL) OR (occupied_start IS NOT NULL)))`

## work_order / work_order_check9

`CHECK (((actual_start IS NULL) OR (occupied_start IS NOT NULL)))`

## work_order / work_order_crew_id_fkey

`FOREIGN KEY (crew_id) REFERENCES operational.crew(id) ON DELETE RESTRICT`

## work_order / work_order_customer_id_fkey

`FOREIGN KEY (customer_id) REFERENCES operational.customer(id) ON DELETE RESTRICT`

## work_order / work_order_customer_id_not_null

`NOT NULL customer_id`

## work_order / work_order_id_not_null

`NOT NULL id`

## work_order / work_order_material_confirmed_not_null

`NOT NULL material_confirmed`

## work_order / work_order_number_key

`UNIQUE (number)`

## work_order / work_order_number_not_null

`NOT NULL number`

## work_order / work_order_pkey

`PRIMARY KEY (id)`

## work_order / work_order_priority_check

`CHECK (((priority >= 1) AND (priority <= 3)))`

## work_order / work_order_priority_not_null

`NOT NULL priority`

## work_order / work_order_reason_not_null

`NOT NULL reason`

## work_order / work_order_registered_at_not_null

`NOT NULL registered_at`

## work_order / work_order_status_check

`CHECK ((status = ANY (ARRAY['new'::text, 'approved'::text, 'planned'::text, 'in_progress'::text, 'paused'::text, 'completed'::text, 'accepted'::text, 'cancelled'::text, 'terminated'::text])))`

## work_order / work_order_status_not_null

`NOT NULL status`

## work_order / work_order_well_id_fkey

`FOREIGN KEY (well_id) REFERENCES operational.well(id) ON DELETE RESTRICT`

## work_order / work_order_well_id_not_null

`NOT NULL well_id`

## work_order / work_order_well_id_tstzrange_excl

`EXCLUDE USING gist (well_id WITH =, tstzrange(actual_start, actual_end, '[)'::text) WITH &&) WHERE ((actual_start IS NOT NULL))`

## work_order / work_order_work_type_check

`CHECK ((work_type = ANY (ARRAY['single'::text, 'multi'::text])))`

## work_order / work_order_work_type_not_null

`NOT NULL work_type`
