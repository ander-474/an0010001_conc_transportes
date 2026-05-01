

SELECT
    TARJETA_TD,
    EMPRESA,
    TAR_TRANSPORT,
    FECHA,
    VALOR,
    DOC_IDEN,
    NOMBRE,
    NATURALEZA
    ingestion_year,
    ingestion_month,
    ingestion_day
FROM {zn_r}.{comprobantes}
WHERE ingestion_year = {year}
    and ingestion_month = {month}
    and ingestion_day = {day}
    
/*

colocar:
TARJETA_TD
EMPRESA
TAR_TRANSPORT
FECHA
VALOR
DOC_IDEN
NOMBRE
NATURALEZA
*/
