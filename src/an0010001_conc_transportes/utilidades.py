import json
from datetime import datetime, timedelta,date
from jinja2 import Environment, FileSystemLoader
from orquestador2.emailer import Emailer
from orquestador2.logger import Logger
import pandas as pd
import holidays_co
import os









class Scheduler():
    """
    Clase utilitaria para el manejo de fechas hábiles y festivos en Colombia.
    Usa la librería `holidays_co` para saltarse fines de semana o feriados.

    Ejemplo de instanciación:
        scheduler = Scheduler(fecha=datetime.now())
        fechas = scheduler.fn_fechas_sustentacion()
    """
    def __init__(self, **kwargs):
        fecha =kwargs.get("fecha")
        self.fecha =  datetime.strptime(fecha, "%Y%m%d") if fecha else datetime.now()
        self.kwargs = kwargs
        self.holidays = [h.date for h in holidays_co.get_colombia_holidays_by_year(datetime.now().year)]

    def __is_habiles(self, start_date):
        while(True):
            start_date += timedelta(days=1)
            if start_date.weekday() <5 and start_date not in self.holidays:
                break
        return start_date.strftime("%Y%m%d")

    def fn_fechas_sustentacion(self) -> dict:
        # fechas para crear la consulta y la condición en el where
        
        fecha = self.fecha
        mes_anterior = fecha - timedelta(days=30) 
        mes_anterior_actual = f"in ({mes_anterior.month}, {fecha.month})"
        fecha_bogota = fecha
        fecha_pereira = fecha - timedelta(days=2)
        fecha_otras = fecha - timedelta(days=1)
        fecha_ayer = fecha - timedelta(days=1)
        

        # fechas para construir la columna fecha contable de pereira
        fecha_pereira_contable = fecha - timedelta(days=1)
        if fecha_pereira_contable in self.holidays or fecha_pereira_contable.weekday() >=5: # caso en el que no es un día hábil
            fecha_pereira_contable = self.__is_habiles(fecha_pereira_contable)
        else:
            fecha_pereira_contable = fecha_pereira_contable

        # fecha contable para bogota
        fecha_contable_bogota = fecha_otras
        if fecha_contable_bogota in self.holidays or fecha_contable_bogota.weekday() >=5: # caso en el que no es un día hábil
            fecha_contable_bogota = self.__is_habiles(fecha_contable_bogota)

        # anexo final en un diccionario
        fechas = {
            "mes_anterior_actual": mes_anterior_actual,
            "fecha_pereira": fecha_pereira.strftime("%Y%m%d"), 
            "fecha_otras": fecha_otras.strftime("%Y%m%d"), 
            "fecha_ayer": fecha_ayer, 
            "fecha_contable_pereira": fecha_pereira_contable, 
            "fecha_contable_bogota": fecha_contable_bogota,
            "fecha_bogota": fecha_bogota.strftime("%Y%m%d"),
            }
        return fechas    



class Debug():
    """
    Clase utilitaria para depuración que permite volcar los DataFrames 
    intermedios en archivos de Excel (.xlsx) si el parámetro `debug` en config.json es True.

    Ejemplo de instanciación:
        debug = Debug(config=self.params, ruta=ruta_base, log=self.log)
        debug.imprimir_dataframe_excel(df, 'nombre_archivo.xlsx')
    """
    def __init__(self, **kwargs):
        self.kwargs = kwargs
        self.config = kwargs.get("config")
        self.log = kwargs.get("log")
        self.ruta = os.path.join(kwargs.get("ruta"), "debug")
    
    def imprimir_dataframe_excel(self, df, nombre):
        if self.config["debug"]:
            self.log.info(f"Imprimiendo DataFrame {nombre}")
            self.log.info(f"Ruta de dataframe {self.ruta}\\{nombre}")
            df.to_excel(f"{self.ruta}\\{nombre}", index=False)
        else:
            pass
        




class EnviarReporte():
    """
    Maneja el envío automático de correos usando Jinja2 para cargar plantillas HTML tabulares
    y notifica errores a los destinatarios configurados en `config.json`.

    Ejemplo de instanciación y uso:
        reporte = EnviarReporte(log=self.log, ruta_config=ruta)
        reporte.enviar(df=df_errores, tipo_mensaje='error', mensaje='Hubo un fallo', asunto='Alerta')
    """
    def __init__(self, **kw):
        self.log = kw.get("log")
        self.ruta_config = kw.get("ruta_config") 
        self.emailer = Emailer(self.log)

    def __obtener_configuracion(self):
        
        with open(self.ruta_config + "/config.json", "r") as f:
            configuracion = json.load(f)
        configuracion = configuracion.get("global", {}).get("email", {})
        self.sender = configuracion.get("sender")
        self.receivers = configuracion.get("receivers")
        
        return configuracion

    def __obtener_ruta_asset(self):
        self.ruta_asset = os.path.join(self.ruta_config, "assets")
        
    def __validacion_df(self):
        if self.df.empty:
            self.log.info("DataFrame vacio enviado pro correo")
            self.mensaje += "<p>DataFrame vacio enviado pro correo</p>"
        else:
            self.df = self.df.head(5)
        
    def enviar(self, **kw):
        """
        Función para enviar un dataframe en formato HTML por correo
        df -> Dataframe que sera enviado por correo (solo se envia una muetra de 5 datos)
        tipo_mensaje -> tipo de mensaje que se enviara por correo (alerta, informacion, error)
        mensaje -> mensaje que se enviara por correo
        asunto -> asunto del correo
        """

        self.df = kw.get("df")
        self.tipo_mensaje = kw.get("tipo_mensaje")
        self.mensaje = kw.get("mensaje")
        self.asunto = kw.get("asunto")
        self.__obtener_configuracion()
        self.__obtener_ruta_asset()
        self.__validacion_df()
        env = Environment(loader=FileSystemLoader(self.ruta_asset))
        template = env.get_template("template.html")
        msg = template.render(
            tipo_mensaje=self.tipo_mensaje,
            mensaje_alerta=self.mensaje,
            columnas=self.df.columns.tolist(),
            filas=self.df.to_dict(orient="records")
        )
        self.emailer.send_email(self.sender, self.receivers, self.asunto, msg)
        self.log.info("Reporte enviado exitosamente")



def funcion_conciliacion(df_pendiente):
    # Extracción de información de parametros
    monedas_sum = [campo.split(' : ')[0] for campo in parametros_conciliacion["VALORES_SUMATORIA"]]
    monedas_exc = [campo.split(' : ')[0] for campo in parametros_conciliacion["VALORES_EXCLUSION"]]
    monedas_por = [campo.split(' : ')[0] for campo in parametros_conciliacion["VALORES_PORCENTAJE"]]
    campos_principales = [campo.split(' : ')[0] for campo in parametros_conciliacion["CAMPOS_PRINCIPALES"]]
    campos_secundarios = [campo.split(' : ')[0] for campo in parametros_conciliacion["CAMPOS_SECUNDARIOS"]]
    campos_complementarios = [campo.split(' : ')[0] for campo in parametros_conciliacion["CAMPOS_COMPLEMENTARIOS"]]
    filtros = []
    
    for secu in campos_secundarios:
        base = campos_principales + [secu]
        filtros.append(''.join(base))
    comp_combos = [()] + [(e,) for e in campos_complementarios]

    for secu in campos_secundarios:
        for comp in comp_combos:
            llave = campos_principales + [secu] + list(comp)
            filtros.append(''.join(llave))

    # Dataframe para almacenar transacciones conciliadas
    df_conciliado = pd.DataFrame()

    # Ciclo para aplicar las estrategias a cada uno de los filtros con posibilidad de iteracion
    if "SUMATORIA" in parametros_conciliacion["ESTRATEGIAS"]:
        for filtro in filtros:
            df_pendiente, df_conciliado_aux = solicitar_estrategias(filtro, df_pendiente, monedas_sum, ['SUM'])
            df_conciliado = pd.concat([df_conciliado , df_conciliado_aux], axis=0, ignore_index=True)
    
    if "EXCLUSION" in parametros_conciliacion["ESTRATEGIAS"]:
        for filtro in filtros:
            df_pendiente, df_conciliado_aux = solicitar_estrategias(filtro, df_pendiente, monedas_exc, ['EXC'])
            df_conciliado = pd.concat([df_conciliado , df_conciliado_aux], axis=0, ignore_index=True)

    if "PORCENTAJE" in parametros_conciliacion["ESTRATEGIAS"]:
        for filtro in filtros:
            df_pendiente, df_conciliado_aux = solicitar_estrategias(filtro, df_pendiente, monedas_por, ['POR'])
            df_conciliado = pd.concat([df_conciliado , df_conciliado_aux], axis=0, ignore_index=True)

    return df_pendiente, df_conciliado

def solicitar_estrategias(filtro, df_a_conciliar, monedas, estrategias):
    df_conciliado = pd.DataFrame()
    campos_principales = parametros_conciliacion['CAMPOS_PRINCIPALES']
    campos_secundarios = parametros_conciliacion['CAMPOS_SECUNDARIOS']
    campos_complementarios = parametros_conciliacion['CAMPOS_COMPLEMENTARIOS']

    # Ciclos para combinar todas las estrategias con cada una de las monedas
    for estrategia in estrategias:
        for moneda in monedas:
            llave_conciliacion = f"{estrategia}_{filtro}_{moneda}"
            df_a_conciliar[llave_conciliacion] = ""

            for campos_actuales in [campos_principales, campos_secundarios, campos_complementarios]:
                for campo_actual in campos_actuales:
                    clave = campo_actual.split(" : ")[1].strip() 
                    if campo_actual.split(" : ")[0].strip() in filtro: 
                        df_a_conciliar[llave_conciliacion] = df_a_conciliar[llave_conciliacion] + df_a_conciliar[clave].astype(str)
            
            # Aplicación de estrategia y acumulación de resultado
            df_a_conciliar[llave_conciliacion] = df_a_conciliar[llave_conciliacion] + "X"
            df_a_conciliar, df_temp = aplicacion_estrategia(llave_conciliacion, df_a_conciliar)
            df_conciliado = pd.concat([df_conciliado, df_temp], ignore_index=True)

    print(f"{filtro}: {len(df_conciliado)}")
    return df_a_conciliar, df_conciliado

def aplicacion_estrategia(llave, df_a_conciliar):
    # Parametros de toleracia
    tolerancia_porcentaje = float(parametros_conciliacion["TOLERANCIA_PORCENTAJE"][0])
    tolerancia_sumatoria = float(parametros_conciliacion["TOLERANCIA_SUMATORIA"][0])
    estrategia_llave = llave.split("_")[0]
    moneda_llave = llave.split("_")[-1]

    for entrada in parametros_conciliacion["VALORES_SUMATORIA"]:
        clave, columna = map(str.strip, entrada.split(":"))
        if clave == moneda_llave:
            columna_valor = columna
            break

    # Aplicacion de estrategias y moneda segun la llave con la que lleguen los datos
    if estrategia_llave == 'POR': df_a_conciliar, df_conciliado = aplicacion_porcentaje(llave, columna_valor, df_a_conciliar, tolerancia_porcentaje)
    elif estrategia_llave == 'SUM': df_a_conciliar, df_conciliado = aplicacion_sumatoria(llave, columna_valor, df_a_conciliar, tolerancia_sumatoria)
    elif estrategia_llave == 'EXC': df_a_conciliar, df_conciliado = aplicacion_exclusion(llave, columna_valor, df_a_conciliar, 0)
    return df_a_conciliar, df_conciliado

def aplicacion_sumatoria(llave,columna_valor,df):
    # Agrupar los registros y filtrar para quedarnos solo con los grupos de 2 o más registros
    grupos_filtrados = df.groupby(llave).filter(lambda x: len(x) >= 2)
    # Hacer la sumatoria de los valores en la columna de valor
    sumatoria = grupos_filtrados.groupby(llave, as_index=False)[columna_valor].sum()
    # Separar los registros que cumplen con la toleracia en su sumatoria
    sumatorias_toleradas = sumatoria[(sumatoria[columna_valor] == 0)]
    # Listado de llaves que cumplen la tolerancia en sumatoria y por tanto, se pueden conciliar
    llaves_conciliadas = sumatorias_toleradas[llave].tolist()
    # Registros en el dataframe conciliados
    df_dlt = df[df[llave].isin(llaves_conciliadas)]
    # Registrar el motivo de conciliacion y eliminacion de la columna de la llave
    df_dlt['MOTIVO'] = re.sub(r'\d+', '', llave)
    df_dlt = df_dlt.drop(columns=[llave])
    # Excluir del dataframe pendiente los registros conciliados
    df = df[~df[llave].isin(llaves_conciliadas)]
    df = df.drop(columns=[llave])
    return df, df_dlt

def aplicacion_exclusion(llave,columna_valor,df,toleracia):
    # Nombres de las columnas del groupby
    conVar = "COUNT_" + columna_valor
    sumVar = "SUMA_" + columna_valor
    # Groupby con el contador de transacciones sumadas y resultado de la sumarización
    sumatoria_conteo = df.groupby(llave, as_index=False)[columna_valor].agg({conVar: 'count', sumVar: 'sum'})
    # Redondeo a dos decimales la sumatoria
    sumatoria_conteo[sumVar] = sumatoria_conteo[sumVar].round(2)
    # Exclusion de sumatorias iguales a cero o de una sola transaccion
    sum_con_interes = sumatoria_conteo[(sumatoria_conteo[sumVar] != 0) & (sumatoria_conteo[conVar] > 2)]
    # Lista de exclusión para filtrado
    lista_de_exclusion = (sum_con_interes[llave].astype(str) + sum_con_interes[sumVar].astype(str) + "X").tolist()
    # Asignacion de columna de exclusion con llave de exclusion
    df['LLAVE_EXCLUSION'] = df[llave].astype(str) + df[columna_valor].astype(str) + "X"
    # Discriminacion de los registros que cumplen con la llave de exclusion, es decir, los que NO permiten la conciliacion de su grupo
    df_alt = df[df['LLAVE_EXCLUSION'].isin(lista_de_exclusion)].drop_duplicates(subset=['LLAVE_EXCLUSION'])
    # Lista de IDs de registros que NO permiten la conciliacion de su grupo
    id_excluir = df_alt['ID'].tolist()
    # Eliminacion de registros que no permiten la conciliacion de su grupo
    df = df[~df['ID'].isin(id_excluir)]
    # Eliminacion de la columna utilizada para discriminacion de registros
    df = df.drop(columns=['LLAVE_EXCLUSION'])
    df_alt = df_alt.drop(columns=['LLAVE_EXCLUSION'])
    df_alt = df_alt.drop(columns=[llave])
    # Aplicacion de estrategia de sumarizacion a los registros
    df, df_dlt = aplicacion_sumatoria(llave,columna_valor,df,toleracia)
    # Adicion a los registros sin conciliar de los registros que no permitían la conciliacion
    df = pd.concat([df, df_alt], ignore_index=True)
    return df, df_dlt

def aplicacion_porcentaje(llave, columna_valor, df, limite):
    # Nombres de las columnas del groupby
    maxVar = "MAX_" + columna_valor
    sumVar = "SUMA_" + columna_valor
    # Agrupacion de los datos, sumarizando los registros y determinando su maximo valor en valor absoluto
    sumatoria_maximo = df.groupby(llave, as_index=False).agg(
        **{
            maxVar: (columna_valor, lambda x: x.abs().max()),
            sumVar: (columna_valor, 'sum'),
            'conteo': (columna_valor, 'count')  # contar registros por grupo
        }
    )
    # Filtrar: sumatoria dentro del rango de tolerancia Y cantidad > 1
    sum_max_interes = sumatoria_maximo[
        (sumatoria_maximo[sumVar] >= -sumatoria_maximo[maxVar] * limite) &
        (sumatoria_maximo[sumVar] <= sumatoria_maximo[maxVar] * limite) &
        (sumatoria_maximo['conteo'] > 1)
    ]
    # Lista de exclusión para filtrado
    lista_de_exclusion = sum_max_interes[llave].tolist()
    # Registros en el dataframe conciliados
    df_dlt = df[df[llave].isin(lista_de_exclusion)]
    # Registrar el motivo de conciliacion y eliminacion de la columna de la llave
    df_dlt['MOTIVO'] = re.sub(r'\d+', '', llave)
    df_dlt = df_dlt.drop(columns=[llave])
    # Excluir del dataframe pendiente los registros conciliados
    df = df[~df[llave].isin(lista_de_exclusion)]
    df = df.drop(columns=[llave])
    return df, df_dlt
 