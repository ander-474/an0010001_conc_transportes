
INSERT OVERWRITE TABLE {zn_r}.{acroni}_contabilidad PARTITION(ingestion_year={year}, ingestion_month={month}, ingestion_day={day}) (
SELECT
    GNDTEN AS fecha_efectiva,
    gndttr AS fecha_contable,
    gnnoac AS nro_cuenta,
    gnnoba AS record,
    SUM(gntram) AS valor,
    gndesc AS descripcion,
    cast(GNTRCD as string) AS naturaleza
FROM {zn_saf}.{gldytd}
WHERE gndttr = {fecha_ayer}
    and gnnoac in (279505328, 168795327)
    and year = {year} --particiones
    and ingestion_month ={month}
    and ingestion_day = {day}
GROUP BY fecha_efectiva, fecha_contable, nro_cuenta, record, descripcion, naturaleza, ingestion_day);

COMPUTE INCREMENTAL STATS {zn_r}.{acroni}_contabilidad PARTITION(ingestion_year={year}, ingestion_month={month}, ingestion_day={day});
