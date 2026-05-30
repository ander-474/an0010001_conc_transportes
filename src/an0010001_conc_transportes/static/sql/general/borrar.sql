 WITH BASE AS (
                SELECT
                    'MATFFTRHUS' AS origen,
                    TREHUFEP AS fecha_proceso,
                    TRHUSFEC AS fecha_trx,
                    '' AS fecha_contable,
                    CASE
                        WHEN TREHUSIDC = 0 THEN NULL
                        ELSE TREHUSIDC
                    END AS documento,
                    TREHUSSET AS tarjeta_transporte,
                    TRHUSCBC AS codigo_trx,
                    TREHUSMT AS valor,
                    'PAGO A EMPRESAS DE TRANSPORTES' AS descripcion
                FROM s_productos.MAT_MATLIBRAMD_MATFFTRHUS
                WHERE (
                        (
                            TRHUSCBC = 'P15'
                            AND TREHUFEP = 20260526
                        )
                     OR (
                            TRHUSCBC = 'B15'
                            AND TREHUFEP = 20260527
                        )
                        AND year = 2026 AND ingestion_month=5 AND ingestion_day=27 AND ingestion_year=2026
                )
            ),
            USOS_COMPLETO AS (
                SELECT origen, fecha_proceso, fecha_trx, fecha_contable, documento, tarjeta_transporte, codigo_trx, valor, descripcion
                FROM proceso.conc_transporte_temp_pagos_cta_banco
                WHERE ingestion_year = 2026
                AND ingestion_month = 5
                AND ingestion_day = 27
                UNION 
                SELECT origen, fecha_proceso, fecha_trx, fecha_contable, documento, tarjeta_transporte, codigo_trx, valor, descripcion
                FROM BASE
            ),
            MDM_INFO AS (
                SELECT DISTINCT
                    A.origen, 
                    CAST(A.fecha_proceso AS STRING) AS fecha_proceso, 
                    A.fecha_trx, 
                    A.fecha_contable,
                    CAST(COALESCE(NULLIF(A.documento,0), E.tjnrodoc) AS STRING) AS documento, 
                    C.nombre_o_razon_social AS nombre,
                    CAST(COALESCE(NULLIF(B.TRNROCTA,0), B2.TRNROCTA) AS STRING) AS nro_cuenta,
                    COALESCE(NULLIF(B.TRTPOCTA,'0'), B2.TRTPOCTA) AS tipo_cuenta,
                    A.tarjeta_transporte, 
                    A.codigo_trx, 
                    A.valor, 
                    A.descripcion
                FROM USOS_COMPLETO AS A
                LEFT JOIN s_productos.MAT_MATLIBRAMD_MATFFTRMAE AS B ON A.tarjeta_transporte = B.TRNROTJT
                                            AND A.codigo_trx = B.TRCODEMP
                                            --AND B.TRUSER02 = 'A'
                                            AND B.year = 2026
                                            AND B.ingestion_day=27 AND  B.month=5
                LEFT JOIN s_productos.MAT_MATLIBRAMD_MATFFTRMOR AS D ON A.tarjeta_transporte = LPAD(D.TRMORTT,8,'0')
                                            AND A.documento IS NULL
                                            AND D.year = 2026 AND D.month = 5 AND D.ingestion_day = 27
                LEFT JOIN s_canales.CAB_CABLIBRAMD_CABFFTARJ AS E ON RIGHT(CAST(D.TRMORTB as string),10) = LPAD(CAST(E.TJNROTRJ AS STRING),10,'0')
                                            AND A.documento IS NULL
                                            AND E.year = 2026 AND E.month = 5 AND E.day = 27
                LEFT JOIN s_productos.MAT_MATLIBRAMD_MATFFTRMAE AS B2 ON A.documento = B2.TRNRODOC
                                                AND A.codigo_trx = B2.TRCODEMP
                                                --AND B.TRNROCTA IS NULL
                                                --AND B2.TRUSER02 = 'A'
                                                AND B2.year = 2026 AND B2.ingestion_month=5 AND B2.ingestion_day=27 AND B2.ingestion_year=2026 AND B2.month=5
                LEFT JOIN resultados_fcr.fcr_mdm_datos_generales_clientes AS C ON CAST(A.documento AS STRING) = C.numero_id
                                                        AND C.year = 2026 
                                                        AND C.month=5 
                                                        AND C.day=27
            )
            --INSERT OVERWRITE TABLE proceso.comprobantes_conc_transporte PARTITION(ingestion_year='2026', ingestion_month='5', ingestion_day = '27') (
                SELECT 
                        origen, 
                        fecha_proceso, 
                        fecha_trx,
                        fecha_contable, 
                        documento, 
                        nombre, 
                        nro_cuenta, 
                        tipo_cuenta,
                        tarjeta_transporte,
                        codigo_trx,
                        valor,
                        descripcion
                FROM MDM_INFO
                where nro_cuenta is null or documento is null
            --);
 