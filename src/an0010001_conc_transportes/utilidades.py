from datetime import datetime, timedelta,date
import holidays_co
import os



class Scheduler():
    def __init__(self, fecha,**kwargs):
        self.fecha =  date(int(fecha)) if fecha else datetime.now()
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
            "fecha_pereira": fecha_pereira.strftime("%Y%m%d"), 
            "fecha_otras": fecha_otras.strftime("%Y%m%d"), 
            "fecha_ayer": fecha_ayer.strftime("%Y%m%d"), 
            "fecha_contable_pereira": str(fecha_pereira_contable), 
            "fecha_contable_bogota": str(fecha_contable_bogota)
            }
        return fechas

    def fn_scheduler(self):
        print("IniciandoScheduler")
        print("Scheduler finalizado exitosamente")

    def fn_fechas_comprobante(self):
        fecha_bogota = self.fecha
        fecha_otras = self.fecha - timedelta(days=1)

        return {
            "fecha_bogota": fecha_bogota.strftime("%Y%m%d"),
            "fecha_otras": fecha_otras.strftime("%Y%m%d")
        }



class Debug():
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
        