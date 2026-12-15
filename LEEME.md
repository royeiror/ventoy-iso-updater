# Ventoy ISO Updater

App portátil que vive en la USB Ventoy. Hace cuatro cosas:

1. Hace el inventario de los ISOs e IMGs de la USB.
2. Revisa cada uno contra DistroWatch, endoflife.date y los sitios oficiales.
3. Les pone un estado: **Actual**, **Previo**, **Obsoleto** o **Abandonado**.
4. Descarga la versión nueva y decide qué pasa con la anterior.

No requiere instalar nada: usa Windows PowerShell 5.1 y `curl.exe`, que ya vienen con Windows 10 y 11.

## Uso

- **Doble clic en `ISOUpdater.cmd`** abre la interfaz.
- **`ISOUpdater.cmd -Reporte`** hace todo en consola y guarda un reporte HTML/CSV en `reportes\`.

En la interfaz:

1. **Escanear USB** lee los archivos sin internet. También revisa que cada archivo esté sano: firma ISO, tamaño completo y errores de lectura del sistema de archivos.
2. **Verificar en línea** consulta las fuentes. Si marcas casillas, sólo verifica las marcadas.
3. **Canal** elige la serie contra la que se compara: *Última*, *LTS* (Ubuntu) o *LTSC* (Windows). La elección se guarda por archivo.
4. **Al actualizar** decide qué pasa con la versión anterior:
   - *Archivar anterior* (por defecto) la mueve a `ISOs\_Archivo\…`. Esa carpeta lleva un `.ventoyignore`, así que Ventoy no la muestra, pero no se pierde.
   - *Reemplazar* manda la anterior a la papelera de la USB, y sólo cuando la nueva ya está descargada y verificada.
   - *Mantener ambas* deja las dos visibles en Ventoy. Úsala, por ejemplo, para conservar una LTS junto a la última versión.
5. **Marcar desactualizadas** y luego **Descargar marcadas**.
   - Las descargas se reanudan si se cortan; el archivo `.part` queda en la misma carpeta.
   - **Descargas a la vez** (en la barra) fija cuántas corren al mismo tiempo, de 1 a 10. Si dos servidores lentos ocupan los turnos, súbelo y las que estaban en cola arrancan de inmediato. Bajarlo no corta las que ya corren; sólo frena las siguientes. Se guarda en `estado.json`.
   - Se verifica el SHA256 (o el SHA1 de SourceForge) cuando la fuente lo publica.
   - Si el ISO viejo tenía referencias en `ventoy/ventoy.json` (persistencia, alias, autoinstalación), se cambian al archivo nuevo. Antes se guarda un respaldo `ventoy.json.bak-…`.
6. **Quitar marcadas…** retira imágenes sin descargar reemplazo. Muestra la lista y el tamaño total, y deja elegir:
   - *Archivar*: mueve a `ISOs\_Archivo\…`, oculto para Ventoy y recuperable.
   - *Papelera*: se puede restaurar, pero sigue ocupando espacio en la USB hasta vaciarla.
   - *Eliminar definitivamente*: libera el espacio de inmediato. Pide una segunda confirmación.
   Si `ventoy.json` menciona el archivo, el registro lo avisa.
7. **Enlace manual…** (o doble clic en un ISO no identificado) guarda en `enlaces.json` la URL directa de descarga de esa imagen.
   - Opcionalmente también: nombre, versión disponible, versión que tienes, SHA256, página oficial y nombre con que guardar.
   - **Probar enlace** muestra el nombre, tamaño, fecha y tipo que da el servidor, y avisa si el enlace es una página web en vez de un archivo.
   - En un ISO **no catalogado**: si diste ambas versiones, se comparan; si no, se compara la fecha del servidor con la del archivo.
   - En un ISO **catalogado**: tu enlace reemplaza la descarga automática, y el estado sigue saliendo de las fuentes oficiales.
   - Al actualizar, el enlace pasa al archivo nuevo. Las filas con enlace manual llevan `[URL]` delante del nombre.
8. **Idioma**: por defecto, el de Windows; si no hay traducción, inglés. El selector de la barra lo fija y reinicia la app. Para agregar un idioma, copia `lang\en.psd1` como `lang\<código>.psd1` y traduce los textos.
9. **Clic derecho** en una fila ofrece: página oficial, DistroWatch, mostrar en el Explorador, copiar la URL, verificar sólo ésa, enlace manual, quitar sin descargar y cancelar la descarga.

## Qué significa cada estado

| Estado | Criterio |
|---|---|
| **Actual** | Es la última versión del canal elegido. |
| **Previo** | Hay una versión más nueva, pero la tuya sigue con soporte según endoflife.date. Si no hay datos de soporte: es la misma versión mayor y el archivo tiene menos de 2 años. Las rolling cuentan si tienen menos de 180 días. |
| **Obsoleto** | Su ciclo ya no tiene soporte, o es una versión mayor anterior, o es demasiado vieja. |
| **Abandonado** | El catálogo lo marca así, o DistroWatch lo da como *Discontinued*/*Dormant* sin versiones recientes ni soporte vigente, o no hay versiones nuevas en 3 años. |
| Sin verificar | Productos comerciales o sin fuente pública. |
| No identificado | El nombre no coincide con ninguna regla del catálogo. |

**Windows**: la versión sale del nombre del archivo. Si el nombre no la trae, la app monta el ISO en modo de sólo lectura y lee el build del `install.wim`, sin DISM ni permisos de administrador. Microsoft sólo da enlaces de descarga temporales, así que Windows abre la página oficial: *Media Creation*, o *Evaluation Center* para LTSC.

## Archivos

| Archivo | Para qué |
|---|---|
| `catalogo.psd1` | Reglas por distro: regex del nombre, slug de DistroWatch, producto de endoflife.date y fuente de descarga. Viene documentado arriba; agrega aquí lo que salga como *No identificado*. |
| `config.psd1` | Idioma, carpetas excluidas, extensiones, acción por defecto, papelera o borrado permanente, caché, umbrales de días. |
| `estado.json` | Tus elecciones de canal, acción e idioma, y la caché del build de Windows. |
| `enlaces.json` | Enlaces manuales por nombre de archivo. |
| `lang\` | Textos de la interfaz por idioma (`es`, `en`). |
| `cache\` | Respuestas web (12 h). Marca *Ignorar caché* para forzar. |
| `registro.log` | Historial de lo que hizo la app. |

## Limitaciones

- No descarga productos comerciales (Acronis, EaseUS, PCUnlocker, Parted Magic…) ni Windows: sólo informa y abre la página.
- FreeDOS y Memtest86+ se publican en .zip, y Home Assistant OS en .img.xz. Los .zip se descomprimen solos; el .xz necesita 7-Zip instalado.
- DistroWatch y las páginas oficiales cambian. Si una fuente deja de responder, la fila lo dice en *Notas* y se usa DistroWatch como respaldo. La regla se corrige en `catalogo.psd1`.
