from datetime import datetime, timedelta

from an0010001_conc_transportes.conciliador import Conciliador


class Rechazos(Conciliador):
    def __init__(self, **kwargs):
         kwargs.update({"nombre_carpeta": "rechazos"})
         super().__init__(**kwargs)
         self.params = self.getPayload()

    def consulta_fecha_consulta(self):
        fechas = self.scheduler.fn_fechas_rechazos()
        self.params.update(fechas)
        print(f"[INFO] la configuracion es la siguiente: {self.params}")
        self.fecha_consulta = self.hp.obtener_dataframe_archivo(self._unir_ruta(nombre="fecha_consulta"), params=self.params)

    def recalcular_fechas(self):
        fecha_hoy = datetime.strptime(self.params.get("fecha_num"), "%Y%m%d").date()
        self.log.info("Validando si nos pasamos de la fecha para recalcular")
        #validemos si en el movimeinto contable veo que ya sacaron las partidas del P&G
        partidas_p_g = self.hp.obtener_dataframe_archivo(self._unir_ruta(nombre="mov_cont_p_g"), params=self.params)
        if partidas_p_g.empty:
            self.log.info("No nos hemos pasado de la fecha, no necesitamos recalcular")
            return
        else:
            #recalculamos fecha_consulta
            registro = datetime.now().strftime("%d/%m/%Y %H:%M:%S")
            self.params.update({"registro": registro})
            self.hp.ejecutar_archivo(self._unir_ruta(nombre="cambiar_ftemp_fcon"), params=self.params)


            self.log.info("Nos hemos pasado de la fecha, necesitamos recalcular")
            fecha_proyectada = (fecha_hoy + timedelta(months=2)).replace(day = 1)
            fecha_fuera_temporalidad = fecha_proyectada - timedelta(days=60)
            self.params.update({"fecha_fuera_temporalidad": fecha_fuera_temporalidad})
            self.hp.ejecutar_archivo(self._unir_ruta(nombre="insertar_ftemp"), params=self.params)
            
            



    def consulta_hist_rechazos(self):
        self.fecha_consulta = self.fecha_consulta.iloc[0,0]
        self.log.info(f"fecha_consulta: {self.fecha_consulta}")
        self.params.update({"fecha_consulta": self.fecha_consulta})
        self.hp.ejecutar_archivo(self._unir_ruta(nombre="hist_rechazos"), params=self.params)

    def adicionar_pendientes(self):
        self.log.info("validando si tenemos comprobantes pendientes para adicionarlo en negativo")
        self.log.info(self.params)
        f2 = self.params["fecha_revisar"] #ultimo dia con comprobante
        f1 = self.params["fecha_ayer"] # dia de ayer (dia a sustentar)
        if f2 == f1:
            self.log.info("No necesitamos adicionar pendientes, no hay acumulación")
            return
        else:
            self.log.info("Necesitamos adicionar pendientes, hay acumulación")
            self.hp.ejecutar_archivo(self._unir_ruta(nombre="adicionar_pendientes"), params=self.params)



    