import json
from datetime import datetime, timedelta 
from jinja2 import Environment, FileSystemLoader
from dateutil.relativedelta import relativedelta
from orquestador2.emailer import Emailer
import holidays_co
from collections import defaultdict
import time
import os
import win32cred

class Scheduler():
    """
    Clase utilitaria para el manejo de fechas hábiles y festivos en Colombia.
    Usa la librería `holidays_co` para saltarse fines de semana o feriados.

    Ejemplo de instanciación:
        scheduler = Scheduler(fecha=datetime.now())
        fechas = scheduler.fn_fechas_sustentacion()
    """
    CANTIDAD_REINTENTOS = 24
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

    
    def _to_in_clause(self, values: list[int]) -> str:
        if not values:
            return "()"
        resultado = f"({', '.join(map(str, values))})"
        print("resultado",resultado)
        return resultado

    
    def fn_fechas_acumuladas(self, fecha_revisar: str) -> str:
        ayer = self.fecha 
        fecha_revisar = datetime.strptime(fecha_revisar, "%Y%m%d")
        fecha_revisar = fecha_revisar + timedelta(days=1)

        # Agrupar los días por (año, mes)
        particiones = defaultdict(list)

        while fecha_revisar <= ayer:
            particiones[(fecha_revisar.year, fecha_revisar.month)].append(fecha_revisar.day)
            fecha_revisar += timedelta(days=1)

        bloques = []

        for (anio, mes), dias in sorted(particiones.items()):
            dias_sql = ", ".join(map(str, dias))

            bloques.append(
                f"""(
                    ingestion_year = {anio}
                    AND ingestion_month = {mes}
                    AND ingestion_day IN ({dias_sql})
                )"""
            )

        particiones = []
        for bloque in bloques:
            particiones.append(bloque.replace("ingestion_", ""))

        return "\nOR\n".join(particiones), "\nOR\n".join(bloques)

    
    def __restar_tiempo_reintento(self, path):
        with open(os.path.join(path, "config.json"), "r") as f:
            config = json.load(f)
        config["global"]["parametros_lz"]["cant_reintento"] = config["global"]["parametros_lz"]["cant_reintento"] - 1
        with open(os.path.join(path, "config.json"), "w") as f:
            json.dump(config, f, indent=4)

    def __leer_reintentos(self, path):
        with open(os.path.join(path, "config.json"), "r") as f:
            config = json.load(f)
        return config["global"]["parametros_lz"]["cant_reintento"]


    def fn_reintentos(self, params, path,  pasos):
        """"
        Maneja los reintentos dandoles el tiempo del config, y escribe en el config la cantidad restante, para tener un archivo con el estado
        de los reintentos, y si se agotan, lanza una excepción personalizada SeAgotaronReintentos.
        """
        cantidad_reintentos = self.__leer_reintentos(path)
        tiempo_reintento = params.get("dur_reintento", 1800)
        if cantidad_reintentos == 0:
            print("Se agotaron los reintentos")
            raise SeAgotaronReintentos("Se agotaron los reintentos")
        for intento in range(cantidad_reintentos):
            print(f"Intento {intento + 1} de {cantidad_reintentos}")
            print(f"Esperando {tiempo_reintento} segundos antes del siguiente intento")
            self.__restar_tiempo_reintento(path)
            print("esperando...")
            time.sleep(tiempo_reintento)
            print("Reintentando...")
            for paso in pasos:
                paso()

    def fn_limpiar_reintentos(self, path):
        with open(os.path.join(path, "config.json"), "r") as f:
            config = json.load(f)
        config["global"]["parametros_lz"]["cant_reintento"] = self.CANTIDAD_REINTENTOS  # Importante cambiar tambien cuando se requiera cambiar la cantidad en el json, para que se mantenga sincronizado
        with open(os.path.join(path, "config.json"), "w") as f:
            json.dump(config, f, indent=4)

    def fn_3_meses(self):
        fecha = self.fecha

        # Últimos tres meses (incluyendo el actual)
        fechas = [
            fecha - relativedelta(months=2),
            fecha - relativedelta(months=1),
            fecha,
        ]

        # Agrupar meses por año
        anios_meses = defaultdict(list)

        for f in fechas:
            if f.month not in anios_meses[f.year]:
                anios_meses[f.year].append(f.month)

        bloques = []

        for anio in sorted(anios_meses):
            meses = ",".join(map(str, sorted(anios_meses[anio])))

            bloques.append(
                f"""(
                ingestion_year = {anio}
                AND ingestion_month IN ({meses})
                )"""
            )

        return "\nOR\n".join(bloques)

    def fn_fechas_rechazos(self) -> dict:
        fecha = self.fecha
        mes_anetrior = fecha - timedelta(days=30)
        meses_fecha_consulta = (mes_anetrior.month, fecha.month)
        if mes_anetrior.year != fecha.year:
            anios_fecha_consulta = f"IN {(mes_anetrior.year, fecha.year)}"
        else:
            anios_fecha_consulta = f"= {fecha.year}"

        return {"ingestion_month": meses_fecha_consulta, "ingestion_year": anios_fecha_consulta}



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
            self.df = self.df.head(10)
        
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


class Credentials():
    
    """
    Clase utilitaria para manejar credenciales de Windows usando win32cred.
    Permite guardar y recuperar credenciales de manera segura.

    Ejemplo de uso:
        cred = Credentials()
        cred.guardar_credenciales("mi_usuario", "mi_contraseña")
        usuario, contraseña = cred.obtener_credenciales()
    """
    def __init__(self):
        self.target_name = "impala-prod-cdppc"
    
    def obtener_credenciales(self):
        """
        Recupera las credenciales del almacén seguro de Windows.
        Retorna una tupla (username, password).
        """
        try:
            credential = win32cred.CredRead(self.target_name, win32cred.CRED_TYPE_GENERIC)
            username = credential['UserName']
            password = credential['CredentialBlob'].decode('utf-16')
            return username, password
        except Exception as e:
            print(f"Error al obtener credenciales: {e}")
            return None, None

class SeAgotaronReintentos(Exception):
    """
    Excepción personalizada para indicar que se han agotado los reintentos.
    """
    pass
