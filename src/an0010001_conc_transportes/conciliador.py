import os
import pandas as pd
from orquestador2.step import Step
from vspc_config_utils import Config_utils
from .utilidades import Debug, Scheduler, EnviarReporte

class Conciliador(Step):
    """
    Clase base para los diferentes pasos (steps) del proceso de conciliación de transportes.
    Hereda de `Step` del framework orquestador2 y provee la configuración inicial compartida,
    como el mapeo de fechas, carga de parámetros, y extracción base de la información de usos.

    Ejemplo de Uso:
        Esta clase no debe instanciarse directamente, sino a través de clases hijas como `Comprobante` o `SustentacionP`.
    """
    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.fecha_arg = kwargs["fecha_arg"]
        self.archivo_usos = kwargs["archivo_usos"]
        self.nombre_carpeta = kwargs["nombre_carpeta"]
        self.general = "general"
        self.scheduler = Scheduler(fecha = self.fecha_arg)# fecha que puede ver en rgumento del command line

    def __validar_ambiente(self):
        # se ajusta el parametro de zonas dependiendo del parametro enmascarado
        self.params["zonas"] = self.params["zonas"]["enmas"] if self.params["enmascarado"] else self.params["zonas"]["prod"]

        # actualizamos esos parametros y luego los borramos
        self.params.update(self.params["zonas"])
        self.params.update(self.params["tablas"])
        self.params.pop("tablas")
        self.params.pop("zonas")

    def cargar_configuracion(self):
        """
        Carga la configuración base ajustando los parámetros según si el ambiente 
        es enmascarado o producción, y parsea las fechas proporcionadas en los argumentos.
        """
        self.__validar_ambiente()
        # actualizamos los parametros de fecha segun si es en pruebas o no
        if self.fecha_arg:
            self.params.update({"year": self.fecha_arg[0:4], "month": self.fecha_arg[4:6], "day": self.fecha_arg[6:8]}) #20260301
            self.params.update({"fecha_num": int(self.fecha_arg)})
            self.log.info(f"Fecha del argumento: {self.fecha_arg}")


    def _unir_ruta(self, **kwargs):
        nombre = kwargs["nombre"]
        carpeta = kwargs.get("carpeta", None)

        if carpeta:
            ruta = os.path.join(self.getSQLPath(), f"{carpeta}/{nombre}.sql")
        else:
            ruta = os.path.join(self.getSQLPath(), f"{self.nombre_carpeta}/{nombre}.sql")
        self.log.info(f"ruta: {ruta}")
        return ruta
    
    #def validar_mdm(self):

    def extract_comun_usos(self):
        self.hp.ejecutar_archivo(self._unir_ruta(nombre="usos", carpeta=self.general), params=self.params)

    def extract_info_usos(self):
        """
        Descarga el set de datos de usos y, si está en modo debug, lo exporta a un archivo Excel.
        Utiliza el helper `hp` provisto por el orquestador.
        """
        self.hp.ejecutar_archivo(self._unir_ruta(nombre=self.archivo_usos), params=self.params)

    def validar_calidad_usos(self):
        """
        Verifica la calidad de los datos de la base temporal usando el query `verificar_calidad`.
        Si la data es inconsistente, envía una notificación por correo a través de `EnviarReporte`.
        """
        self.log.info("Validando calidad de usos")
        tbl_calidad = self.params.get("comprobantes") if self.archivo_usos == "usos_comprobante" else self.params.get("acroni") + "_usos_sustentacionP"
        ingestion_comprobantes = f"ingestion_year = '{self.params.get('year')}' AND ingestion_month = '{self.params.get('month')}' AND ingestion_day = '{self.params.get('day')}'"
        ingestion_sustentacion = f"ingestion_year = {self.params.get('year')} AND ingestion_month = {self.params.get('month')} AND ingestion_day = {self.params.get('day')}"
        ingestion = ingestion_comprobantes if self.archivo_usos == "usos_comprobante" else ingestion_sustentacion
        self.params.update({"tbl_calidad": tbl_calidad, "ingestion": ingestion})

        calidad = self.hp.obtener_dataframe_archivo(self._unir_ruta(nombre="verificar_calidad", carpeta=self.general), params=self.params)
        
        self.debug.imprimir_dataframe_excel(calidad, f"calidad_{self.params['fecha_num']}.xlsx")
        if calidad.empty:
            self.log.info("La calidad de la data es correcta")
        else:
            self.log.info("La calidad de la data que se trato de hacer no funciono por completo, por favor completar la información del cliente")
            self.enviar_reporte.enviar(
                df = calidad,
                tipo_mensaje = "error",
                mensaje = "La calidad de la data que se trato de hacer no funciono por completo, revisar los usos, no se pudo completar la informacion",
                asunto = "Error en la calidad de la data - an0010001-conc-transportes"
                )

    def ejecutar(self):
        #self.setGlobalConfig(self.initGlobalConfiguration())
        self.params = self.getGlobalConfiguration()["parametros_lz"]
        nube = self.getGlobalConfiguration()["nube"]
        self.hp = self.getHelper()
        self.sp = self.getSparky()
        self.debug = Debug(config=self.params, ruta = self.getFolderPath(), log=self.log)
        #self.hp.usuar = self.getGlobalConfiguration().get("username", "jhagalea") # solo es porque mi pc tiene otro usuario al de la LZ
        self.cdlz = Config_utils(sparky= self.sp, cloud=nube, ruta_config=self.getFolderPath())     
        self.enviar_reporte = EnviarReporte(log=self.log, ruta_config=self.getFolderPath())
        self.executeTasks()