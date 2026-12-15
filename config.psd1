@{
    # Idioma: 'auto' = el de Windows (si no hay traducción, inglés). También: 'es', 'en'...
    # La elección hecha en la interfaz (estado.json) tiene prioridad.
    Idioma = 'auto'

    # Carpetas a escanear, relativas a la raíz de la USB. Vacío = toda la unidad.
    Carpetas = @()

    # Carpetas que se ignoran (comodines permitidos, relativos a la raíz).
    Excluir = @(
        'MediCat*', 'ventoy', 'ventoy-*', '*.vmwarevm', 'ISOUpdater', 'ISOs\_Archivo',
        # Agrega aquí tus propias carpetas que no son imágenes de arranque.
        'System Volume Information', '$RECYCLE.BIN', '.Trashes', '.Spotlight-V100', '.fseventsd'
    )

    # Extensiones de imagen que se inventarían.
    Extensiones = @('.iso', '.img')

    # Dónde van las versiones archivadas. Lleva un .ventoyignore para que Ventoy no las muestre.
    CarpetaArchivo = 'ISOs\_Archivo'

    # Acción por defecto al descargar una versión nueva:
    # 'Archivar anterior', 'Reemplazar' o 'Mantener ambas'
    AccionPorDefecto = 'Archivar anterior'

    # Al reemplazar: 'Papelera' (recuperable) o 'Permanente'
    Borrado = 'Papelera'

    # Horas que se guardan en caché las consultas web.
    CacheHoras = 12

    # Distros rolling / sin versión: días de antigüedad para pasar de Previo a Obsoleto.
    DiasRolling = 180

    # Sin datos de soporte: un ISO de la misma versión mayor sigue como Previo
    # mientras el archivo tenga menos de estos días; después, Obsoleto.
    DiasPrevio = 730

    # Si la última versión publicada tiene más de estos años, se marca como Abandonado.
    AniosAbandono = 3

    # Montar los ISOs de Windows sin versión en el nombre para leer el build real.
    InspeccionarWindows = $true

    DescargasSimultaneas = 2
    VerificacionesParalelas = 4
}
