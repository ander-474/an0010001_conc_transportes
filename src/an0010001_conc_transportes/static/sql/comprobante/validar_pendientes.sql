SELECT 
    SUM(VALOR)
    FROM {zn_r}.{acroni}_pagos_conciliados_hist
    WHERE year = {year} AND month = {month} AND day = {day}