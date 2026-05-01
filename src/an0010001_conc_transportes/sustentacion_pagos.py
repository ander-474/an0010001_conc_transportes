from orquestador2.step import Step
from vspc_config_utils.envio import EnvioCorreos
from vspc_config_utils.carga_descarga_lz import CargaDescargaLz
from .utilidades import Scheduler, Debug
import pandas as pd
import os
# from utilidades import ConsultarTablas
# INSERT OVERWRITE TABLE {zona_r}.{t_tabla_temp} PARTITION (year = {year}, month = {month})
class SustentacionP(Step):
    def __init__(self, fecha, **kwargs):
        super().__init__(**kwargs)
        self.fecha_arg = fecha
        self.scheduler = Scheduler()
        
        


    def cargar_configuracion(self):
        # se ajusta el parametro de zonas dependiendo del parametro enmascarado
        self.params["zonas"] = self.params["zonas"]["enmas"] if self.params["enmascarado"] else self.params["zonas"]["prod"]

        self.debug = Debug(config=self.params, ruta = self.getFolderPath(), log=self.log)

        # actualizamos esos parametros y luego los borramos
        self.params.update(self.params["zonas"])
        self.params.update(self.params["tablas"])
        self.params.pop("tablas")
        self.params.pop("zonas")
        # actualizamos los parametros de fecha segun si es en pruebas o no
        self.params.update({"year": self.fecha_arg[0:4], "month": self.fecha_arg[4:6], "day": self.fecha_arg[6:8]}) #20260301
        self.params.update({"fecha_num": int(self.fecha_arg)})
        self.log.info(f"Fecha del argumento: {self.fecha_arg}")
        fechas = self.scheduler.fn_fechas_sustentacion(self.fecha_arg)
        self.params.update(fechas)

        self.cdlz = CargaDescargaLz(
            helper =self.hp,
            logger = self.log,
            ruta_config = self.getFolderPath(),
            cloud = self.params["nube"]
        )
        # self,
        # sparky=object,
        # logger=object,
        # helper=object,
        # cloud: bool = False,
        # helper_clasico: bool = False,
        # ruta_config: str = "",

        #cargamos los parametros al payload para los proximos pasos y evitar duplicar código
        self.setPayload(self.params)

    def __unir_ruta(self, nombre):
        return os.path.join(self.getSQLPath(), f"sustentacion/{nombre}.sql")


    def extract_info_usos(self):
        
        self.usos = self.hp.obtener_dataframe_archivo(self.__unir_ruta("usos"), params=self.params)
        self.cdlz.cargar_lz(
            df = self.usos,
            nombre_tabla = f"conc_transporte_usos_{self.params['fecha_num']}",
            zona_r = "proceso"
        )
        
        if ((self.usos["documento"].isna()).any() or (self.usos["documento"] == 0).any()):

            self.log.info("Hay documentos con valor 0")
            self.hp.ejecutar_archivo(os.path.join(self.getSQLPath(), "sustentacion/docs_cero.sql"), params=self.params)

        elif ((self.usos["nro_cuenta"].isna()).any() or (self.usos["nro_cuenta"] == 0).any()):

            self.log.info("No hay numeros de cuenta. Realizando el cruce con el MAE con nro de documento")
            self.hp.ejecutar_archivo(os.path.join(self.getSQLPath(), "sustentacion/mae_completo.sql"), params=self.params)

        else:
            self.log.info("Datos completos de usos")
        # se recupera de nuevo el dataframe con todas las columnas de datos faltantes
        self.usos = self.hp.obtener_dataframe_archivo(self.__unir_ruta("usos"), params=self.params)
        self.debug.imprimir_dataframe_excel(self.usos, f"usos_sustentacion_{self.params['fecha_num']}.xlsx")

        self.log.info("Realizando la consulta y bajada de informacion de las tablas de depositos")



        
        # self.params.update(self.params["tablas"])
        # self.params.update(self.params["zonas"])
        #print(self.params)
        # ruta = os.path.join(self.getSQLPath(),'sustentacion/usos.sql')
        # with open(ruta, 'r', encoding='utf-8') as f:
        #     sql = f.read()
        # sql_renderizado = sql.format(**self.params)
        # print(sql_renderizado)
        #usos = self.hp.obtener_dataframe_archivo('sql/sustentacion/usos.sql', params=self.params)



    def extract_info_depositos(self):
        #TODO: cambiar los SQL de create table a selects
        self.log.info("Consultando DTRNP")
        self.dtrnp = self.hp.obtener_dataframe_archivo(self.__unir_ruta("dtrnp"), params=self.params)
        self.log.info("DTRNP ejecutado exitosamente")
        self.log.info("Consultando DRECO")
        self.dreco = self.hp.obtener_dataframe_archivo(self.__unir_ruta("dreco"), params=self.params)
        self.log.info("DRECO ejecutado exitosamente")
    
    def marcacion(self):
        self.log.info("Realizando la marcacion de documentos con su tipo de transaccion - Agrupando consumos por cliente")
        usos_agrupado = self.usos.groupby(["documento", "fecha_proceso", "tarjeta_transporte","codigo_trx"], as_index=False)["valor"].sum()
        self.debug.imprimir_dataframe_excel(usos_agrupado, f"usos_agrupado_{self.params['fecha_num']}.xlsx")
        #dtrnp_agrupado = self.dtrnp.groupby(["documento", "fecha_proceso", "nro_cuenta","tipo_cuenta", "codigo_trx"], as_index=False)["valor"].sum()
        #self.debug.imprimir_dataframe_excel(dtrnp_agrupado, f"dtrnp_agrupado_{self.params['fecha_num']}.xlsx")

        usos_agrupado.sort_values("documento", inplace=True)
        self.dtrnp.sort_values("documento", inplace=True)
        self.dreco.sort_values("documento", inplace=True)
        usos_agrupado.insert(2,"marcacion",[None]*len(usos_agrupado))
        pendientes = pd.DataFrame(columns=usos_agrupado.columns)
        for index, row in usos_agrupado.iterrows():
            valor_saldar = row["valor"]
            cliente_dtrnp = self.dtrnp[self.dtrnp["documento"] == row["documento"]].copy()
            cliente_dreco = self.dreco[self.dreco["documento"] == row["documento"]].copy()
            i, j = 0, 0
            marcacion_dtrnp = ""
            marcacion_dreco = ""
            while (len(cliente_dtrnp) > 0 or len(cliente_dreco) > 0) or valor_saldar != 0:
                if len(cliente_dtrnp) > 0:
                    marcacion_dtrnp += f"DTRNP{cliente_dtrnp.iloc[i]['codigo_trx']}{cliente_dtrnp.iloc[i]['valor']} | "
                    valor_saldar -= cliente_dtrnp.iloc[i]['valor']
                    cliente_dtrnp.drop(i, inplace=True)
                    
                elif len(cliente_dreco) > 0:
                    marcacion_dreco += f"DRECO{cliente_dreco.iloc[j]['codigo_trx']}{cliente_dreco.iloc[j]['valor']} | "
                    valor_saldar -= cliente_dreco.iloc[j]['valor']
                    cliente_dreco.drop(j, inplace=True)
                    
                else:
                    if len(marcacion_dtrnp) > 0:
                        usos_agrupado.loc[index,"marcacion"] = marcacion_dtrnp
                    elif len(marcacion_dreco) > 0:
                        usos_agrupado.loc[index,"marcacion"] = marcacion_dreco
                    else:
                        pendientes = pd.concat([pendientes, row], ignore_index=True)
                        pendientes.loc[index,"marcacion"] = f"PENDIENTE {valor_saldar}"
                        valor_saldar = 0 
        

        usos_marcados = pd.concat([usos_agrupado, pendientes], ignore_index=True)

        self.cdlz.cargar_lz(
            df = usos_marcados,
            nombre_tabla = f"conc_transporte_usos_marcados_{self.params['fecha_num']}",
            zona_r = self.params['zona_r']
        )

        # dtrnp' AS origen,
        # A.DTPSDT AS fecha_proceso, 
        # A.DTDATE AS fecha_trx,
        # 'N/A' AS fecha_contable,
        # D.numero_id AS documento,
        # D.nombre_o_razon_social AS nombre,
        # A.dtacct AS nro_cuenta,
        # A.dttapc AS tipo_cuenta,
        # 'N/A' AS tarjeta_transporte,
        # A.dttxcd AS codigo_trx,
        # CASE WHEN A.dttxcd = 6071 THEN "CR"
        #      WHEN A.dttxcd = 6072 THEN "DB"
        #      WHEN A.dttxcd = 5784 THEN "CR"
        #      WHEN A.dttxcd = 6075 THEN "CR"
        #      WHEN A.dttxcd = 5785 THEN "DB"
        # END AS naturaleza,
        # A.dtpodn AS nro_rastreo,
        # A.dtamt AS valor,
        # CASE WHEN A.dttxcd = 6071 THEN "COBRO VIAJE TRANSPORTE MASIVO"
        #      WHEN A.dttxcd = 6072 THEN "REV COBRO VIAJE TRANSPORTE MASIVO"
        #      WHEN A.dttxcd = 5784 THEN "COBRO VIAJE DE TRANSPORTES"
        #      WHEN A.dttxcd = 6075 THEN "COBRO VIAJE TRANSPORTE MASIVO CX"
        #      WHEN A.dttxcd = 5785 THEN "REV COBRO VIAJE DE TRANSPORTES"
        # END AS descripcion,
        # 'N/A' AS serie_tarjeta       
    
    
    def extract_info_gldytd(self):
        self.log.info("Realizando la consulta al GLDYTD")
        self.hp.ejecutar_archivo(os.path.join(self.getSQLPath(), "sustentacion/contabilidad.sql"), params=self.params)
        self.log.info("GLDYTD ejecutado exitosamente")

    def extract_info_comprobantes(self):
        self.log.info("Realizando la consulta de comprobantes")
        self.hp.ejecutar_archivo(os.path.join(self.getSQLPath(), "sustentacion/comprobantes.sql"), params=self.params)
        self.log.info("Comprobantes ejecutado exitosamente")

    def unificar_archivos(self):
        self.hp.ejecutar_archivo(os.path.join(self.getSQLPath(), "sustentacion/unificar_archivos.sql"), params=self.params)
        self.log.info("Archivos unificados exitosamente")

    def ejecutar(self):
        self.setGlobalConfig(self.initGlobalConfiguration())
        self.params = self.getGlobalConfiguration()["parametros_lz"]
        self.hp = self.getHelper()
        self.executeTasks()