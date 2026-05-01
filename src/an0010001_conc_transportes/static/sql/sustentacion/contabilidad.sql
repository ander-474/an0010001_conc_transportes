

SELECT
    GNDTEN AS fecha_efectva,
    gndttr AS fecha_contable,
    gnnoac AS nro_cuenta,
    gnnoba AS record,
    SUM(gntram) AS valor,
    gndesc AS descripcion,
    GNTRCD AS naturaleza


FROM {zn_saf}.{gldytd}
WHERE gndttr = {fecha_ayer}
    and gnnoac in (279505328, 168795327)
GROUP BY fecha_efectva, fecha_contable, nro_cuenta, record, descripcion, naturaleza;
