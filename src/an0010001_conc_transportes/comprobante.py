from orquestador2.step import Step


class Comprobante(Step):
    def __init__(self, **kwargs):
        super().__init__(**kwargs)
    
    def extract_info_comprobantes(self):
        self.log.info("Extrayendo información de los archivos de usos")
    
    def Depurar_informacion(self):
        #TODO: Eliminar mas de un archivo en carpeta debug
        self.log.info("Depurando la información")

    def ejecutar(self):
        self.executeTasks()
        