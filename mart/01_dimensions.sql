CREATE TABLE IF NOT EXISTS mart.dim_well (
 well_key bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 well_id bigint NOT NULL UNIQUE,
 code text NOT NULL,field_name text NOT NULL,pad_number text NOT NULL,well_number text NOT NULL
);
CREATE TABLE IF NOT EXISTS mart.dim_date (
 date_key date PRIMARY KEY,year smallint NOT NULL,month smallint NOT NULL,day smallint NOT NULL
);
CREATE TABLE IF NOT EXISTS mart.dim_crew (
 crew_key bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 crew_id bigint NOT NULL,code text NOT NULL,foreman_employee_id bigint,foreman_name text,
 headcount integer NOT NULL CHECK(headcount>=0),
 valid_from timestamptz NOT NULL,valid_to timestamptz CHECK(valid_to>valid_from),
 EXCLUDE USING gist(crew_id WITH =,tstzrange(valid_from,valid_to,'[)') WITH &&)
);
