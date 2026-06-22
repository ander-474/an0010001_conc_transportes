from datetime import datetime, timedelta
from dateutil.relativedelta import relativedelta
from an0010001_conc_transportes.conciliador import Conciliador


class Rechazos(Conciliador):
    def __init__(self, **kwargs):
         kwargs.update({"nombre_carpeta": "rechazos"})
         super().__init__(**kwargs)
         self.params = self.getPayload()

    def recalcular_fechas(self):
        self.fecha_hoy = datetime.strptime(str(self.params.get("fecha_num")), "%Y%m%d").date()
        self.log.info("Validando si nos pasamos de la fecha para recalcular")
        #validemos si en el movimeinto contable veo que ya sacaron las partidas del P&G
        partidas_p_g = self.hp.obtener_dataframe_archivo(self._unir_ruta(nombre="mov_cont_p_g"), params=self.params)
        
        if partidas_p_g.empty:
            self.log.info("No nos hemos pasado de la fecha, no necesitamos recalcular")
            self.fecha_p_g = self.fecha_hoy + timedelta(days=1)
            
            return
        else:
            #recalculamos fecha_consulta
            self.fecha_p_g = datetime.strptime(partidas_p_g.iloc[0,0],"%Y%m%d").date()
            self.log.info("Encontramos en la contabilidad la sacada de la plata de los que estan fuera de temporalidad, necesitamos recalcular")
            registro = datetime.now().strftime("%d/%m/%Y %H:%M:%S")
            self.params.update({"registro": registro})
            # lo que hace es que cambia la fecha fuera de temporalidad en la fecha consulta
            self.hp.ejecutar_archivo(self._unir_ruta(nombre="cambiar_ftemp_fcon"), params=self.params) 
            fecha_proyectada = (self.fecha_hoy + relativedelta(months=2)).replace(day = 1)
            fecha_fuera_temporalidad = fecha_proyectada - timedelta(days=60)
            self.params.update({"fecha_fuera_temporalidad": fecha_fuera_temporalidad})
            self.hp.ejecutar_archivo(self._unir_ruta(nombre="insertar_ftemp"), params=self.params)

    def consulta_fecha_consulta(self):
        fechas = self.scheduler.fn_fechas_rechazos()
        self.params.update(fechas)
        self.log.info(f"la configuracion es la siguiente: {self.params}")
        self.fecha_consulta = self.hp.obtener_dataframe_archivo(self._unir_ruta(nombre="fecha_consulta"), params=self.params)

    def consulta_fecha_temporalidad(self):
        self.fecha_temporalidad = self.hp.obtener_dataframe_archivo(self._unir_ruta(nombre="fecha_temporalidad"), params=self.params)
        if self.fecha_temporalidad.empty:
            self.log.info(
                "No se encontró fecha de temporalidad"
            )
            self.fecha_temporalidad = self.fecha_hoy
        else:
            self.fecha_temporalidad = self.fecha_temporalidad.iloc[0,0]
            self.log.info(f"Se consulto la fecha fecha fuera de tempralidad, la cual es: {self.fecha_temporalidad}")
            self.params.update({"fecha_fuera_temporalidad": self.fecha_temporalidad})

    def consulta_hist_rechazos(self):
        if self.fecha_consulta.empty:
            self.log.info("No se encontro una fecha consulta")
        else:
            self.fecha_consulta = self.fecha_consulta.iloc[0,0]
            self.log.info(f"fecha_consulta: {self.fecha_consulta}")
            self.params.update({"fecha_consulta": self.fecha_consulta})
            self.hp.ejecutar_archivo(self._unir_ruta(nombre="hist_rechazos"), params=self.params)
    
    def adicionar_pendientes(self):
        self.log.info("validando si tenemos comprobantes pendientes para adicionarlo en negativo")
        self.log.info(self.params)
        f2 = self.params.get("fecha_revisar") #ultimo dia con comprobante
        f1 = self.params.get("fecha_ayer") # dia de ayer (dia a sustentar)
        if f2 == f1:
            self.log.info("No necesitamos adicionar pendientes, no hay acumulación")
            return
        else:
            self.log.info("Necesitamos adicionar pendientes, hay acumulación")
            self.hp.ejecutar_archivo(self._unir_ruta(nombre="adicionar_pendientes"), params=self.params)

    def recuperaciones(self):
        self.fecha_corte = self.hp.obtener_dataframe_archivo(self._unir_ruta(nombre="fecha_corte"), params=self.params)
        if not self.fecha_corte.empty:
            self.fecha_corte = self.fecha_corte.iloc[0,0]
            self.fecha_corte = datetime.strptime(self.fecha_corte, "%Y%m%d") 
            if self.fecha_hoy >= self.fecha_corte and self.fecha_p_g >= self.fecha_hoy:
                # insetamos las recuperaciones en una tabla resultado
                self.log.info("Realizando la busqueda de alguna recuperacion e insertandola en la tabla")
                self.hp.ejecutar_archivo(self._unir_ruta(nombre="insertar_recuperaciones"), params=self.params)
                self.log.info("buscando si dejamos alguna recuperacion y llendo a buscarla")
                recuperaciones = self.hp.obtener_dataframe_archivo(nombre="obtener_recuperaciones", params=self.params)
                if not recuperaciones.empty:
                    self.enviar_reporte.enviar(
                    df = recuperaciones,
                    tipo_mensaje = "advertencia",
                    mensaje = f"Se encontraron recuperaciones en la fecha de ejecucion {self.params.get('fecha_num')}, verificar la totalidad en la tabla resultados_vspc_medios_pago.conc_transporte_temp_recuperaciones",
                    asunto = "Recuperaciones - Conciliacion Transporte"
                    )
                else:
                    self.log.info("No se encontraron recuperaciones")


    