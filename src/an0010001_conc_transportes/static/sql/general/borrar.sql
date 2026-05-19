WITH BASE AS (
    SELECT
        'MATFFTRHUS' AS origen,
        TREHUFEP AS fecha_proceso,
        TRHUSFEC AS fecha_trx,
        CASE WHEN TRHUSCBC IN ('M15','T15') THEN 
            '20260507'
            WHEN TRHUSCBC = 'P15' THEN '20260508'
            ELSE 
            '20260508' END AS fecha_contable,
        CASE
            WHEN TREHUSIDC = '0' THEN NULL
        ELSE TREHUSIDC
        END AS documento,
        TREHUSSET AS tarjeta_transporte,
        TRHUSCBC AS codigo_trx,
        TREHUSMT AS valor,
        CASE WHEN TRHUSCBC IN ('M15','T15') THEN
            'ABONO A EMPRESAS DE TRANSPORTES' ELSE
            'PAGO A EMPRESAS DE TRANSPORTES' END AS descripcion
        
    FROM MATLIBRAMD.MATFFTRHUS
    WHERE 
        (
            (TRHUSCBC IN ('M15','T15','P15')
                AND TREHUFEP = '20260507')
            OR (
                TRHUSCBC = 'B15'
                AND TREHUFEP = '20260508'
            )
        )
),
MDM_INFO AS (
                SELECT DISTINCT
                    A.origen, 
                    A.fecha_proceso, 
                    A.fecha_trx, 
                    A.fecha_contable,
                    COALESCE(NULLIF(A.documento,0), E.tjnrodoc) AS documento, 
                    COALESCE(NULLIF(B.TRNROCTA,0), B2.TRNROCTA) AS nro_cuenta,
                    COALESCE(NULLIF(B.TRTPOCTA,0), B2.TRTPOCTA) AS tipo_cuenta,
                    A.tarjeta_transporte, 
                    A.codigo_trx, 
                    A.valor, 
                    A.descripcion
                FROM USOS_COMPLETO AS A
                LEFT JOIN proceso_enmascarado.MAT_MATLIBRAMD_MATFFTRMAE AS B ON A.tarjeta_transporte = B.TRNROTJT
                                            AND A.codigo_trx = B.TRCODEMP
                                            AND B.TRUSER02 = 'A'
                LEFT JOIN proceso_enmascarado.MAT_MATLIBRAMD_MATFFTRMOR AS D ON A.tarjeta_transporte = LPAD(D.TRMORTT,8,'0')
                                            AND CAST(A.documento AS STRING) = '0'
                LEFT JOIN proceso_enmascarado.CAB_CABLIBRAMD_CABFFTARJ AS E ON RIGHT(D.TRMORTB,10) = RIGHT(E.TJNROTRJ,10)
                                            AND CAST(A.documento AS STRING) = '0'
                LEFT JOIN proceso_enmascarado.MAT_MATLIBRAMD_MATFFTRMAE AS B2 ON A.documento = B2.TRNRODOC
                                                AND A.codigo_trx = B2.TRCODEMP
                                                AND B.TRNROCTA IS NULL
                                                AND B2.TRUSER02 = 'A'
                
),
WITH USOS_AGRUPADO AS (
SELECT 
            origen, 
            fecha_proceso, 
            LEFT(fecha_trx, 8) AS fecha_trx, 
            documento, 
            nro_cuenta, 
            tipo_cuenta,
            tarjeta_transporte,
            codigo_trx,
            SUM(valor) AS valor,
            
    FROM MDM_INFO
    GROUP BY 1,2,3,4,6,7,8,9
),


WITH DEPO_AGRUPADOS AS (
    SELECT
    origen,
    fecha_proceso,
    fecha_trx,
    documento, 
    nro_cuenta,
    tipo_cuenta,
    tarjeta_transporte,
    codigo_trx,
    SUM(valor) AS valor,
    GROUP_CONCAT(CONCAT(origen, CAST(codigo_trx AS STRING), ' ', CAST(valor AS STRING)), ' | ') AS detalle --DTRNP6075 5000 | DTRNP6071 5000 
    FROM {zn_r}.{acroni}_depositos
    GROUP BY 1,2,3,4,6,7,8,9
)

INSERT OVERWRITE TABLE {zn_r}.{acroni}_marcaciones PARTITION(ingestion_year={year}, ingestion_month={month}) (
    SELECT
        A.origen,
        A.fecha_proceso,
        A.fecha_trx,
        A.documento,
        A.nombre,
        A.nro_cuenta,
        A.tipo_cuenta,
        A.tarjeta_transporte,
        A.codigo_trx,
        IFNULL(A.valor, 0),
        B.origen AS origen_depositos,
        B.fecha_proceso AS fecha_proceso_depositos,
        B.fecha_trx AS fecha_trx_depositos,
        B.documento AS documento_depositos,
        IFNULL(B.valor, 0) AS valor_depositos,
        B.detalle AS detalle_depositos,
        A.valor - B.valor AS valor_conciliado
        CASE WHEN valor_conciliado = 0 THEN 'CONCILIADO'
             ELSE 'NO CONCILIADO'
        END AS estado_conciliacion,
        CASE WHEN ((A.origen = 'MATFFTRHUS' AND A.codigo_trx IN ('P15', 'B15')) OR estado_conciliacion = 'NO CONCILIADO') THEN 'NO CONCILIADO'
        ELSE 'CONCILIADO'
        END AS saldo_cuenta,
        {day} AS ingestion_day
    FROM USOS_AGRUPADO AS A
    FULL OUTER JOIN DEPO_AGRUPADOS AS B
    ON A.documento = B.documento
    AND A.fecha_trx = B.fecha_trx
    AND A.nro_cuenta = B.nro_cuenta
    AND A.tipo_cuenta = B.tipo_cuenta
)

