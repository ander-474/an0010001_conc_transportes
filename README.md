# Orq 2 an0010001 conc transportes

This is an empty package template for Orchestrator 2

---

[[_TOC_]]

---

## Introducción

El objetivo de este proyecto es tener una base de desarrollo analitico para su posterior puesta en produccion.

## Pasos para la Instalación y Ejecución del Repo

Es necesario para la implementacion de este Repo contar con los siguientes permisos :

* Usuario SAS/LZ
* Permisos VPN ([Solicitud USM](https://usm/usm/wpf?Node=icguinode.catalogitemdetails&Args=12021&ObjectID=12021&NspPath=&searchIn=&searchInstr=)) , Formato A ([Ver Comunidad JOIN](https://bancolombia.sharepoint.com/teams/ComunidadJoin525/WikiJOIN/Inicio.aspx))
* Debe contar con aceso a la Fuentes ([Solicitud USM](https://usm/usm/wpf?Node=icguinode.catalogitemdetails&Args=11291&ObjectID=11291&NspPath=&searchIn=&searchInstr=))
* Debe contar con create external table ([Solicitud USM](https://usm/usm/wpf?Node=icguinode.catalogitemdetails&Args=11291&ObjectID=11291&NspPath=&searchIn=&searchInstr=))
* Software Git Bash ([Solicitud USM](https://usm/usm/wpf?Node=icguinode.catalogitemdetails&Args=11036&ObjectID=11036&NspPath=&searchIn=&searchInstr=))
* Tener Instalado ODBC_Impala ([Solicitud USM](https://usm/usm/wpf?Node=icguinode.catalogitemdetails&Args=10942&ObjectID=10942&NspPath=&searchIn=&searchInstr=))

#### Instalación (Calendarizable / No calendarizable):

* 1. Crear ambiente virtual dentro de la carpeta del proyecto

  > pip install virtualenv (si no lo tiene instalado)
  > virtualenv venv
  >
* 2. Luego debe activar el entorno virtual

  > .\venv\Scripts\activate
  >
* 3. Instalar librerias (Calendarizable )

  > pip install an0010001-conc-transportes
  >

---

## Ejecución

Si se trabaja con un ambiente virtual, se debe activar primero. [**Más información sobre el uso de ambientes virtuales**](https://dev.azure.com/GrupoBancolombia/Vicepresidencia%20de%20Innovaci%C3%B3n%20y%20Transformaci%C3%B3n%20Digital/_wiki/wikis/Vicepresidencia-de-Innovaci%C3%B3n-y-Transformaci%C3%B3n-Digital.wiki/20351/Sobre-el-uso-de-ambientes-virtuales-Python-3.5).

*Se debe ejecutar el siguiente comando:*

```
python -m an0010001_conc_transportes.ejecucion
```

Para efectos de la generación de logs para la calendarización se pueden indicar los parámetros directamente en los siguientes comandos.

*Logs de estabilidad:*

```
python -m an0010001_conc_transportes.ejecucion -lt "est"
```

*Logs de compilación:*

```
python -m an0010001_conc_transportes.ejecucion -lt "cmp" -pl [porcentaje]
```

En estos comandos para la calendarización el parámetro ``lt`` hace referencia al tipo de log, estabilidad ``est`` o compilación ``cmp``. Cabe resaltar que, si se va a generar un log de compilación, se requiere también el parámetro ``pl`` que hace referencia al porcentaje límite de datos que se toma de las tablas insumo para dicha ejecución (valor entero entre 1 y 100). De igual manera, si se habilita tanto el log de estabilidad o el de compilación, la carpeta para almacenar los logs generados será ``logs_calendarizacion`` y para otros casos la carpeta será ``logs``; en ambos casos se creará la carpeta en el directorio de trabajo actual.

Adicionalmente, con el fin de abreviar los comandos de ejecución, se habilitó utilizar el nombre del paquete (con guiones bajos) directamente para reemplazar la sintáxis de módulos de python; lo cuál permite sustituir la expresión ``python -m an0010001_conc_transportes.ejecucion`` por ``an0010001_conc_transportes`` en cada comando de ejecución si así lo desea.

---

## Prerrequisitos

El paquete ha sido generado para la versión de Python
	``   3.9   ``
. Las librerías o paquetes necesarios para la ejecución son:

- `orquestador2>=1.2.2`
- `vspc-config-utils`
- `vspc_respaldo_logs`
- `master-validation`

---

## Varables de configuración en el config.json

tenemos "enmascarado": true (es para que las zonas las tome como proceso enmascardo, si es false las toma como las originales), "input_dev" (toma el input de tablas en excel, si no las toma de la LZ): true, "output_dev": true (las tablas de escritura o las deja en un excel - true o las deja  en la LZ), "debug":true(es un to_excel para los procesos intermedios).
