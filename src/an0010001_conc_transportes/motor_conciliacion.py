import pandas as pd


reglas = [
    "fecha_trx", "nro_cuenta", "tipo_cuenta",
    "fecha_proceso", "documento"
]
pesos = {
    frozenset(("nro_cuenta", "tipo_cuenta", "fecha_proceso_busqueda")): 8,
    frozenset(("nro_cuenta", "tipo_cuenta", "fecha_proceso")): 7,
    frozenset(("nro_cuenta", "tipo_cuenta", "fecha_trx")): 6,
    frozenset(("documento", "fecha_proceso")): 5,
    frozenset(("documento", "fecha_proceso_busqueda")): 4,
    frozenset(("documento_sin_prefijo", "fecha_proceso")): 3,
    frozenset(("documento_sin_prefijo", "fecha_proceso_busqueda")): 2
}

resultado = [[combo, pesos.get(frozenset(combo), 1)] for combo in pesos]

LLAVES = sorted(resultado, key=lambda x: x[1], reverse=True)




def generar_hash_grupo(llave, registros):

    texto = "|".join(
        str(registros.iloc[0][col])
        for col in llave
    )

    texto += "|"

    texto += "|".join(
        sorted(
            registros["valor"].astype(str)
        )
    )

    # return hashlib.md5(
    #     texto.encode("utf-8")
    # ).hexdigest()
    return texto

def registrar_conciliados(
        df,
        llave,
        peso,
        tipo_match):

    df = df.copy()

    hash_grupo = generar_hash_grupo(
        llave,
        df
    )

    codigos = sorted(
        df["codigo_trx"]
        .astype(str)
        .unique()
    )

    df["LLAVE_CONCILIACION"] = "|".join(llave)

    df["TIPO_MATCH"] = tipo_match

    df["PESO_LLAVE"] = peso

    df["HASH_GRUPO"] = hash_grupo

    df["TIPOS_TRX_GRUPO"] = "|".join(codigos)

    return df

def conciliacion_sumatoria(
        df,
        llave,
        columna_valor,
        tolerancia,
        peso):

    conciliados = []

    grupos = df.groupby(llave)

    ids_conciliados = []

    for _, grupo in grupos:

        if len(grupo) < 2:
            continue

        suma = grupo[columna_valor].sum()

        if abs(suma) <= tolerancia:

            grupo_conciliado = registrar_conciliados(
                grupo,
                llave,
                peso,
                "SUMATORIA"
            )

            conciliados.append(
                grupo_conciliado
            )

            ids_conciliados.extend(
                grupo["_RID"].tolist()
            )

    if conciliados:
        df_conciliado = pd.concat(
            conciliados,
            ignore_index=True
        )
    else:
        df_conciliado = pd.DataFrame()

    df_restante = df[
        ~df["_RID"].isin(ids_conciliados)
    ].copy()

    return df_restante, df_conciliado

def exclusion_1(
        df,
        llave,
        columna_valor,
        tolerancia,
        peso):

    conciliados = []
    ids_conciliados = []

    for _, grupo in df.groupby(llave):

        if len(grupo) < 3:
            continue

        descuadre = round(
            grupo[columna_valor].sum(),
            2
        )

        if abs(descuadre) <= tolerancia:
            continue

        candidato = grupo[
            (
                grupo[columna_valor]
                - descuadre
            ).abs()
            <= tolerancia
        ]

        if candidato.empty:
            continue

        rid_excluir = candidato.iloc[0]["_RID"]

        grupo_conciliado = grupo[
            grupo["_RID"] != rid_excluir
        ]

        if len(grupo_conciliado) < 2:
            continue

        if abs(
            grupo_conciliado[columna_valor].sum()
        ) > tolerancia:
            continue

        grupo_conciliado = registrar_conciliados(
            grupo_conciliado,
            llave,
            peso,
            "EXCLUSION_1"
        )

        conciliados.append(
            grupo_conciliado
        )

        ids_conciliados.extend(
            grupo_conciliado["_RID"].tolist()
        )

    if conciliados:
        conciliados = pd.concat(
            conciliados,
            ignore_index=True
        )
    else:
        conciliados = pd.DataFrame()

    df_restante = df[
        ~df["_RID"].isin(ids_conciliados)
    ]

    return df_restante, conciliados

def buscar_two_sum(
        candidatos,
        target,
        columna_valor,
        tolerancia):

    vistos = {}

    for _, row in candidatos.iterrows():

        valor = round(
            row[columna_valor],
            2
        )

        complemento = round(
            target - valor,
            2
        )

        if complemento in vistos:

            return [
                row["_RID"],
                vistos[complemento]
            ]

        vistos[valor] = row["_RID"]

    return None

def exclusion_2(
        df,
        llave,
        columna_valor,
        tolerancia,
        peso):

    conciliados = []
    ids_conciliados = []

    for _, grupo in df.groupby(llave):

        if len(grupo) < 4:
            continue

        descuadre = round(
            grupo[columna_valor].sum(),
            2
        )

        if abs(descuadre) <= tolerancia:
            continue

        candidatos = grupo[
            grupo[columna_valor]
            .abs()
            <= abs(descuadre)
        ]

        if len(candidatos) < 2:
            continue

        rids = buscar_two_sum(
            candidatos,
            descuadre,
            columna_valor,
            tolerancia
        )

        if not rids:
            continue

        grupo_conciliado = grupo[
            ~grupo["_RID"].isin(rids)
        ]

        if abs(
            grupo_conciliado[columna_valor].sum()
        ) > tolerancia:
            continue

        grupo_conciliado = registrar_conciliados(
            grupo_conciliado,
            llave,
            peso,
            "EXCLUSION_2"
        )

        conciliados.append(
            grupo_conciliado
        )

        ids_conciliados.extend(
            grupo_conciliado["_RID"].tolist()
        )

    if conciliados:
        conciliados = pd.concat(
            conciliados,
            ignore_index=True
        )
    else:
        conciliados = pd.DataFrame()

    df_restante = df[
        ~df["_RID"].isin(ids_conciliados)
    ]

    return df_restante, conciliados

def buscar_three_sum(
        candidatos,
        target,
        columna_valor):

    registros = candidatos.to_dict(
        "records"
    )

    n = len(registros)

    for i in range(n):

        a = registros[i]

        restante = round(
            target - a[columna_valor],
            2
        )

        vistos = {}

        for j in range(i + 1, n):

            b = registros[j]

            valor = round(
                b[columna_valor],
                2
            )

            complemento = round(
                restante - valor,
                2
            )

            if complemento in vistos:

                return [
                    a["_RID"],
                    b["_RID"],
                    vistos[complemento]
                ]

            vistos[valor] = b["_RID"]

    return None

def exclusion_3(
        df,
        llave,
        columna_valor,
        tolerancia,
        peso):

    conciliados = []
    ids_conciliados = []

    for _, grupo in df.groupby(llave):

        if len(grupo) < 5:
            continue

        hay_pos = (grupo[columna_valor] > 0).any()
        hay_neg = (grupo[columna_valor] < 0).any()

        if not (hay_pos and hay_neg):
            continue

        descuadre = round(
            grupo[columna_valor].sum(),
            2
        )

        if abs(descuadre) <= tolerancia:
            continue

        candidatos = grupo[
            grupo[columna_valor]
            .abs()
            <= abs(descuadre)
        ]

        if len(candidatos) < 3:
            continue

        rids = buscar_three_sum(
            candidatos,
            descuadre,
            columna_valor
        )

        if not rids:
            continue

        grupo_conciliado = grupo[
            ~grupo["_RID"].isin(rids)
        ]

        if len(grupo_conciliado) < 2:
            continue

        if abs(
            grupo_conciliado[columna_valor].sum()
        ) > tolerancia:
            continue

        grupo_conciliado = registrar_conciliados(
            grupo_conciliado,
            llave,
            peso,
            "EXCLUSION_3"
        )

        conciliados.append(
            grupo_conciliado
        )

        ids_conciliados.extend(
            grupo_conciliado["_RID"].tolist()
        )

    if conciliados:
        conciliados = pd.concat(
            conciliados,
            ignore_index=True
        )
    else:
        conciliados = pd.DataFrame()

    df_restante = df[
        ~df["_RID"].isin(ids_conciliados)
    ].copy()

    return df_restante, conciliados

def conciliacion_valor_opuesto(
        df,
        llave,
        columna_valor,
        peso):

    conciliados = []

    ids_conciliados = []

    grupos = df.groupby(llave)

    for _, grupo in grupos:

        if len(grupo) < 2:
            continue

        positivos = grupo[
            grupo[columna_valor] > 0
        ]

        negativos = grupo[
            grupo[columna_valor] < 0
        ]

        if positivos.empty or negativos.empty:
            continue

        usados = set()

        mapa_negativos = {}

        for idx, row in negativos.iterrows():

            valor = abs(
                row[columna_valor]
            )

            mapa_negativos.setdefault(
                valor,
                []
            ).append(row["_RID"])

        for idx, row in positivos.iterrows():

            valor = row[columna_valor]

            if valor not in mapa_negativos:
                continue

            if not mapa_negativos[valor]:
                continue

            rid_neg = mapa_negativos[valor].pop()

            rid_pos = row["_RID"]

            usados.add(rid_pos)
            usados.add(rid_neg)

        if usados:

            grupo_conciliado = grupo[
                grupo["_RID"].isin(usados)
            ]

            grupo_conciliado = registrar_conciliados(
                grupo_conciliado,
                llave,
                peso,
                "VALOR_OPUESTO"
            )

            conciliados.append(
                grupo_conciliado
            )

            ids_conciliados.extend(
                usados
            )

    if conciliados:

        df_conciliado = pd.concat(
            conciliados,
            ignore_index=True
        )

    else:

        df_conciliado = pd.DataFrame()

    df_restante = df[
        ~df["_RID"].isin(ids_conciliados)
    ].copy()

    return df_restante, df_conciliado

def procesar_llave(
        df,
        llave,
        peso,
        columna_valor,
        tolerancia):

    conciliados = []

    estrategias = [
        ("SUMATORIA", conciliacion_sumatoria),
        ("VALOR_OPUESTO", conciliacion_valor_opuesto),
        ("SUMATORIA", conciliacion_sumatoria),
        ("EXCLUSION_1", exclusion_1),
        ("SUMATORIA", conciliacion_sumatoria),
        ("EXCLUSION_2", exclusion_2),
        ("SUMATORIA", conciliacion_sumatoria),
        ("EXCLUSION_3", exclusion_3),
        ("SUMATORIA", conciliacion_sumatoria),
    ]

    for nombre, funcion in estrategias:

        if df.empty:
            break

        hay_pos = (df[columna_valor] > 0).any()
        hay_neg = (df[columna_valor] < 0).any()

        if not (hay_pos and hay_neg):
            continue

        if nombre == "VALOR_OPUESTO":
            df, c = funcion(
                df,
                llave,
                columna_valor,
                peso
            )
        else:
            df, c = funcion(
                df,
                llave,
                columna_valor,
                tolerancia,
                peso
            )
        print(f"{nombre} conciliados:  -> {len(c)} Registros")

        if not c.empty:
            conciliados.append(c)

    if conciliados:
        conciliados = pd.concat(
            conciliados,
            ignore_index=True
        )
    else:
        conciliados = pd.DataFrame()

    return df, conciliados

def ejecutar_conciliacion(
        df,
        columna_valor="valor",
        tolerancia=0.01):

    df = df.copy()

    df = df.reset_index(
        drop=True
    )

    df["_RID"] = df.index

    conciliados_totales = []

    for combo, peso in LLAVES:

        if df.empty:
            break

        print(
            f"Procesando {combo}"
        )

        df, conciliados = procesar_llave(
            df,
            list(combo),
            peso,
            columna_valor,
            tolerancia
        )

        if not conciliados.empty:

            conciliados_totales.append(
                conciliados
            )

            print(
                f"Conciliados: {len(conciliados)}"
            )

    if conciliados_totales:
        df_conciliado = pd.concat(
            conciliados_totales,
            ignore_index=True
        )
    else:
        df_conciliado = pd.DataFrame()

    df_no_conciliado = df.copy()

    df_conciliado = df_conciliado.drop(
        columns=["_RID"],
        errors="ignore"
    )

    df_no_conciliado = df_no_conciliado.drop(
        columns=["_RID"],
        errors="ignore"
    )

    return (
        df_conciliado,
        df_no_conciliado
    )