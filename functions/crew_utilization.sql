CREATE OR REPLACE FUNCTION operational.crew_utilization(
 p_crew_id bigint,p_from timestamptz,p_to timestamptz,p_as_of timestamptz
) RETURNS numeric LANGUAGE plpgsql STABLE AS $$
DECLARE c operational.crew%ROWTYPE; a timestamptz; b timestamptz; denominator numeric; occupied numeric;
BEGIN
 IF p_crew_id IS NULL OR p_from IS NULL OR p_to IS NULL OR p_as_of IS NULL THEN RETURN NULL; END IF;
 IF NOT isfinite(p_from) OR NOT isfinite(p_to) OR NOT isfinite(p_as_of) THEN
  RAISE EXCEPTION 'Границы периода и дата среза должны быть конечными' USING ERRCODE='22023';
 END IF;
 IF p_to<=p_from THEN RAISE EXCEPTION 'Конец периода должен быть позже начала' USING ERRCODE='22023'; END IF;
 SELECT * INTO c FROM operational.crew WHERE id=p_crew_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'Неизвестная бригада %',p_crew_id USING ERRCODE='22023'; END IF;
 a:=greatest(p_from,c.active_from);b:=least(p_to,coalesce(c.active_to,p_to),p_as_of);
 denominator:=greatest(0,extract(epoch FROM(b-a)));
 IF denominator=0 THEN RETURN NULL; END IF;
 SELECT coalesce(sum(extract(epoch FROM(least(coalesce(w.occupied_end,b),b)-greatest(w.occupied_start,a)))),0)
 INTO occupied FROM operational.work_order w
 WHERE w.crew_id=p_crew_id AND w.occupied_start<b AND coalesce(w.occupied_end,b)>a;
 RETURN occupied/denominator;
END $$;
COMMENT ON FUNCTION operational.crew_utilization(bigint,timestamptz,timestamptz,timestamptz)
 IS 'Доля календарной занятости бригады; дата среза задана явно; отсутствие фонда возвращает NULL';
