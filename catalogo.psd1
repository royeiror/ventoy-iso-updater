@{
    # ================================================================
    #  Catálogo de ISOs conocidos para Ventoy ISO Updater
    # ================================================================
    #  Cada entrada:
    #   Id        identificador único
    #   Nombre    nombre visible
    #   Match     regex (o lista) contra el NOMBRE de archivo. Los grupos con
    #             nombre se vuelven variables: (?<v>...) = versión.
    #   Ver       plantilla de versión para comparar (por defecto '{v}')
    #   Dw        slug de DistroWatch (distrowatch.com/table.php?distribution=<slug>)
    #   DwFiltro  regex para quedarse sólo con versiones estables de DistroWatch
    #   Eol       producto en endoflife.date (fechas de soporte y LTS)
    #   Canales   'ultima', 'lts' (Ubuntu), 'ltsc' (Windows)
    #   Fuente    de dónde sale la última versión y la URL de descarga:
    #               scrape      Pasos = lista de @{Url; Re}; el último paso captura (?<file>)
    #               sourceforge Proyecto, Ruta, Re
    #               github      Repo, Asset (regex), Tag (regex con (?<v>))
    #               fedora      archivo releases.json oficial
    #               popos       API oficial de System76
    #               fcos        stream estable de Fedora CoreOS
    #               static      URL fija; se compara por fecha (Last-Modified)
    #               eol         sólo versión (endoflife.date), descarga manual
    #             Hash = nombre del archivo de sumas (relativo a la carpeta)
    #             Descarga / GuardarComo = plantillas opcionales
    #   Rolling   $true = sin versiones fijas; se evalúa por antigüedad
    #   Abandonado  texto: el proyecto se considera abandonado
    #   SinSoporte  texto: la versión del archivo ya no tiene soporte
    #   Comercial $true = de pago / sin descarga directa
    #   Pagina    página oficial de descarga
    #   Nota      texto informativo
#   Los textos pueden ser '...' o @{ es = '...'; en = '...' } (uno por idioma)
    #  Las comillas simples dentro de un texto se escriben dobles ('').
    # ================================================================
    Distros = @(

        # ------------------------------------------------ Windows
        @{
            Id = 'windows'; Nombre = 'Windows'; Tipo = 'windows'; Canales = @('ultima', 'ltsc')
            Match = @(
                '^(?<lang>[a-z]{2}-[a-z]{2})_windows_(?<maj>10|11)_(?<iot>iot_)?enterprise_ltsc_(?<ltsc>\d{4})_.*\.iso$'
                '^(?<lang>[a-z]{2}-[a-z]{2})_windows_(?<maj>10|11)_(?<kind>business|consumer)_editions(?:_version_(?<rel>\d\d[hH]\d|\d{4}))?.*\.iso$'
                '^Win(?<maj>10|11)_(?<rel>\d\d[hH]\d|\d{4})_(?<lang>.+?)_x(?:64|32)v?\d*\.iso$'
                '^Win(?<maj>10|11)_(?<lang>[A-Za-z]+(?:_[A-Za-z]+)?)_x(?:64|32)v?\d*\.iso$'
                '^.*\bWin(?:dows)?[\s_-]*(?<maj>10|11)\b(?:.*?(?<rel>\d\d[hH]\d))?.*\.iso$'
            )
            Pagina = 'https://www.microsoft.com/software-download/windows11'
            Nota = @{ es = 'Microsoft sólo da enlaces temporales: descarga manual'; en = 'Microsoft only provides temporary links: manual download' }
        }

        # ------------------------------------------------ Linux de escritorio
        @{
            Id = 'linuxmint'; Nombre = 'Linux Mint'
            Match = '^linuxmint-(?<v>\d+(?:\.\d+)?)-(?<ed>cinnamon|mate|xfce)-64bit\.iso$'
            Dw = 'mint'; DwFiltro = '^\d+(\.\d+)?$'; Eol = 'linuxmint'
            Pagina = 'https://linuxmint.com/download.php'
            Fuente = @{ Tipo = 'scrape'; Hash = 'sha256sum.txt'; Pasos = @(
                    @{ Url = 'https://mirrors.kernel.org/linuxmint/stable/'; Re = 'href="(?<v>\d+(?:\.\d+)?)/"' }
                    @{ Url = 'https://mirrors.kernel.org/linuxmint/stable/{v}/'; Re = 'href="(?<file>linuxmint-{v}-{ed}-64bit\.iso)"' }
                ) }
        }
        @{
            Id = 'lmde'; Nombre = 'LMDE (Linux Mint Debian Edition)'
            Match = '^lmde-(?<v>\d+)-(?<ed>cinnamon)-64bit\.iso$'
            Dw = 'mint'; DwFiltro = '^\d+-LMDE$'
            Pagina = 'https://linuxmint.com/download_lmde.php'
            Fuente = @{ Tipo = 'scrape'; Hash = 'sha256sum.txt'; Pasos = @(
                    @{ Url = 'https://mirrors.kernel.org/linuxmint/debian/'; Re = 'href="(?<file>lmde-(?<v>\d+)-{ed}-64bit\.iso)"' }
                ) }
        }
        @{
            Id = 'ubuntu'; Nombre = 'Ubuntu'; Canales = @('ultima', 'lts')
            Match = '^ubuntu-(?<v>\d\d\.\d\d(?:\.\d+)?)-(?<kind>desktop|live-server)-amd64\.iso$'
            Dw = 'ubuntu'; Eol = 'ubuntu'
            Pagina = 'https://ubuntu.com/download'
            Fuente = @{ Tipo = 'scrape'; Hash = 'SHA256SUMS'; Pasos = @(
                    @{ Url = 'https://releases.ubuntu.com/'; Re = 'href="(?<v>\d\d\.\d\d)/"' }
                    @{ Url = 'https://releases.ubuntu.com/{v}/'; Re = 'href="(?<file>ubuntu-(?<v>\d\d\.\d\d(?:\.\d+)?)-{kind}-amd64\.iso)"' }
                ) }
        }
        @{
            Id = 'debian-dvd'; Nombre = 'Debian (DVD)'
            Match = '^debian-(?<v>\d+\.\d+(?:\.\d+)?)-amd64-DVD-1\.iso$'
            Dw = 'debian'; Eol = 'debian'
            Pagina = 'https://www.debian.org/CD/http-ftp/'
            Fuente = @{ Tipo = 'scrape'; Hash = 'SHA256SUMS'; Pasos = @(
                    @{ Url = 'https://cdimage.debian.org/debian-cd/current/amd64/iso-dvd/'; Re = 'href="(?<file>debian-(?<v>[\d.]+)-amd64-DVD-1\.iso)"' }
                ) }
        }
        @{
            Id = 'debian-netinst'; Nombre = 'Debian (netinst)'
            Match = '^debian-(?<v>\d+\.\d+(?:\.\d+)?)-amd64-netinst\.iso$'
            Dw = 'debian'; Eol = 'debian'
            Pagina = 'https://www.debian.org/distrib/netinst'
            Fuente = @{ Tipo = 'scrape'; Hash = 'SHA256SUMS'; Pasos = @(
                    @{ Url = 'https://cdimage.debian.org/debian-cd/current/amd64/iso-cd/'; Re = 'href="(?<file>debian-(?<v>[\d.]+)-amd64-netinst\.iso)"' }
                ) }
        }
        @{
            Id = 'archlinux'; Nombre = 'Arch Linux'; Rolling = $true
            Match = '^archlinux-(?<v>\d{4}\.\d\d\.\d\d)-x86_64\.iso$'
            Dw = 'arch'; DwFiltro = '^$'
            Pagina = 'https://archlinux.org/download/'
            Fuente = @{ Tipo = 'scrape'; Hash = 'sha256sums.txt'; Pasos = @(
                    @{ Url = 'https://geo.mirror.pkgbuild.com/iso/latest/'; Re = 'href="(?<file>archlinux-(?<v>\d{4}\.\d\d\.\d\d)-x86_64\.iso)"' }
                ) }
        }
        @{
            Id = 'fedora'; Nombre = 'Fedora'
            Match = @(
                '^Fedora-(?<kind>Workstation-Live|Server-netinst|Server-dvd|KDE-Live|KDE-Desktop-Live|Everything-netinst)-x86_64-(?<v>\d+)-(?<build>[\d.]+)\.iso$'
                '^Fedora-(?<kind>Workstation-Live|Server-netinst|Server-dvd|KDE-Live|KDE-Desktop-Live|Everything-netinst)-(?<v>\d+)-(?<build>[\d.]+)\.x86_64\.iso$'
            )
            Dw = 'fedora'; DwFiltro = '^\d+$'; Eol = 'fedora'
            Pagina = 'https://fedoraproject.org/'
            Fuente = @{ Tipo = 'fedora' }
        }
        @{
            Id = 'elementary'; Nombre = 'elementary OS'
            Match = '^elementaryos-(?<v>\d+(?:\.\d+)*)-stable-amd64\.(?<build>\d+)\.iso$'
            Dw = 'elementary'; DwFiltro = '^[\d.]+$'
            Pagina = 'https://elementary.io/'
            Nota = @{ es = 'Descarga desde la web oficial (pago opcional)'; en = 'Download from the official site (optional payment)' }
        }
        @{
            Id = 'popos'; Nombre = 'Pop!_OS'
            Match = '^pop-os_(?<v>\d\d\.\d\d)_amd64_(?<gpu>intel|nvidia|generic)_(?<build>\d+)\.iso$'
            Ver = '{v}.{build}'
            Dw = 'popos'; DwFiltro = '^\d\d\.\d\d$'; Eol = 'pop-os'
            Pagina = 'https://system76.com/pop/download/'
            Fuente = @{ Tipo = 'popos' }
        }
        @{
            Id = 'zorin'; Nombre = 'Zorin OS'
            Match = '^Zorin-OS-(?<v>\d+(?:\.\d+)?)-(?<ed>Core|Lite|Education|Pro)-64-bit(?:-r\d+)?\.iso$'
            Dw = 'zorin'; DwFiltro = '^[\d.]+$'
            Pagina = 'https://zorin.com/os/download/'
        }
        @{
            Id = 'linuxlite'; Nombre = 'Linux Lite'
            Match = '^linux-lite-(?<v>[\d.]+)-64bit\.iso$'
            Dw = 'lite'; DwFiltro = '^[\d.]+$'
            Pagina = 'https://www.linuxliteos.com/download.php'
            Fuente = @{ Tipo = 'sourceforge'; Proyecto = 'linux-lite'; Re = 'linux-lite-(?<v>[\d.]+)-64bit\.iso' }
        }
        @{
            Id = 'kdeneon'; Nombre = 'KDE neon'; Rolling = $true
            Match = '^neon-(?<ed>user|testing|unstable)(?:-desk)?-(?<v>\d{8}-\d{4})\.iso$'
            Dw = 'kdeneon'; DwFiltro = '^\d{8}$'
            Pagina = 'https://neon.kde.org/download'
            Fuente = @{ Tipo = 'scrape'; Pasos = @(
                    @{ Url = 'https://files.kde.org/neon/images/desktop/{ed}/current/'; Re = 'href="(?<file>neon-{ed}-desk-(?<v>\d{8}-\d{4})\.iso)"' }
                ) }
        }
        @{
            Id = 'bazzite'; Nombre = 'Bazzite'; Rolling = $true
            Match = '^bazzite-(?<ed>[\w-]+?)(?:-live)?-amd64\.iso$'
            Dw = 'bazzite'; DwFiltro = '^$'
            Pagina = 'https://bazzite.gg/'
            Nota = @{ es = 'Sin versión en el nombre: se evalúa por antigüedad'; en = 'No version in the file name: judged by age' }
        }
        @{
            Id = 'kali'; Nombre = 'Kali Linux'
            Match = '^kali-linux-(?<v>\d{4}\.\d)[a-z]?-(?<kind>installer|live|installer-netinst|installer-everything)-amd64\.iso$'
            Dw = 'kali'; DwFiltro = '^[\d.]+$'
            Pagina = 'https://www.kali.org/get-kali/'
            Fuente = @{ Tipo = 'scrape'; Hash = 'SHA256SUMS'; Pasos = @(
                    @{ Url = 'https://cdimage.kali.org/current/'; Re = 'href="(?<file>kali-linux-(?<v>\d{4}\.\d)[a-z]?-{kind}-amd64\.iso)"' }
                ) }
        }
        @{
            Id = 'alpine'; Nombre = 'Alpine Linux'
            Match = '^alpine-(?<kind>standard|extended|virt)-(?<v>[\d.]+)-x86_64\.iso$'
            Dw = 'alpine'; DwFiltro = '^[\d.]+$'; Eol = 'alpine-linux'
            Pagina = 'https://alpinelinux.org/downloads/'
            Fuente = @{ Tipo = 'scrape'; Pasos = @(
                    @{ Url = 'https://dl-cdn.alpinelinux.org/alpine/latest-stable/releases/x86_64/'; Re = 'href="(?<file>alpine-{kind}-(?<v>[\d.]+)-x86_64\.iso)"' }
                ) }
        }
        @{
            Id = 'tails'; Nombre = 'Tails'
            Match = '^tails-amd64-(?<v>[\d.]+)\.(?:iso|img)$'
            Dw = 'tails'; DwFiltro = '^[\d.]+$'; Eol = 'tails'
            Pagina = 'https://tails.net/install/'
        }
        @{
            Id = 'almalinux'; Nombre = 'AlmaLinux'
            Match = '^AlmaLinux-(?<v>[\d.]+)-(?:latest-)?x86_64-(?<kind>dvd|minimal|boot)\.iso$'
            Dw = 'almalinux'; DwFiltro = '^[\d.]+$'; Eol = 'almalinux'
            Pagina = 'https://almalinux.org/get-almalinux/'
        }
        @{
            Id = 'rocky'; Nombre = 'Rocky Linux'
            Match = '^Rocky-(?<v>[\d.]+)-x86_64-(?<kind>dvd\d?|minimal|boot)\.iso$'
            Dw = 'rocky'; DwFiltro = '^[\d.]+$'; Eol = 'rocky-linux'
            Pagina = 'https://rockylinux.org/download'
        }
        @{
            Id = 'mx'; Nombre = 'MX Linux'
            Match = '^MX-(?<v>[\d.]+)_(?:\w+_)?x64\.iso$'
            Dw = 'mx'; DwFiltro = '^[\d.]+$'
            Pagina = 'https://mxlinux.org/download-links/'
        }
        @{
            Id = 'endeavouros'; Nombre = 'EndeavourOS'; Rolling = $true
            Match = '^EndeavourOS_(?<name>\w+?)-(?<v>\d{4}\.\d\d\.\d\d)\.iso$'
            Dw = 'endeavour'; DwFiltro = '^\d{4}\.\d\d\.\d\d$'
            Pagina = 'https://endeavouros.com/'
        }
        @{
            Id = 'raspidesktop'; Nombre = 'Raspberry Pi Desktop (PC)'
            Match = '^\d{4}-\d\d-\d\d-raspios-(?<code>\w+)-i386\.iso$'
            Abandonado = @{ es = 'Raspberry Pi Desktop para PC dejó de publicarse (la última fue Bullseye, 2022). Alternativa: Debian con escritorio LXDE/PIXEL.'; en = 'Raspberry Pi Desktop for PC is no longer released (last one was Bullseye, 2022). Alternative: Debian with LXDE/PIXEL.' }
            Pagina = 'https://www.raspberrypi.com/software/'
        }
        @{
            Id = 'freedos'; Nombre = 'FreeDOS'
            Match = '^FD(?<a>\d)(?<b>\d)(?<kind>LIVE|BOOT|FULL|LEGACY|FLOPPY)\.(?:iso|img)$'
            Ver = '{a}.{b}'
            Pagina = 'https://www.freedos.org/download/'
            Fuente = @{ Tipo = 'scrape'; Pasos = @(
                    @{ Url = 'https://www.freedos.org/download/'; Re = 'FreeDOS (?<a>\d)\.(?<b>\d)\b' }
                ) }
            Nota = @{ es = 'FreeDOS se distribuye en .zip: descarga manual'; en = 'FreeDOS ships as .zip: manual download' }
        }
        @{
            Id = 'msdos'; Nombre = 'MS-DOS'
            Match = '^(?:ms-?)?dos[\s_-]?6\.22.*\.(?:iso|img)$'
            Abandonado = @{ es = 'MS-DOS 6.22 (1994) no tiene soporte desde hace décadas. Alternativa: FreeDOS.'; en = 'MS-DOS 6.22 (1994) has been unsupported for decades. Alternative: FreeDOS.' }
        }

        # ------------------------------------------------ Hipervisores / servidores
        @{
            Id = 'proxmox-ve'; Nombre = 'Proxmox VE'
            Match = '^proxmox-ve_(?<v>\d+\.\d+-\d+)\.iso$'
            Dw = 'proxmox'; DwFiltro = '^[\d.]+$'; Eol = 'proxmox-ve'
            Pagina = 'https://www.proxmox.com/en/downloads'
            Fuente = @{ Tipo = 'scrape'; Hash = 'SHA256SUMS'; Pasos = @(
                    @{ Url = 'https://enterprise.proxmox.com/iso/'; Re = 'href="(?:\./)?(?<file>proxmox-ve_(?<v>\d+\.\d+-\d+)\.iso)"' }
                ) }
        }
        @{
            Id = 'proxmox-bs'; Nombre = 'Proxmox Backup Server'
            Match = '^proxmox-backup-server_(?<v>\d+\.\d+-\d+)\.iso$'
            Eol = 'proxmox-backup-server'
            Pagina = 'https://www.proxmox.com/en/downloads'
            Fuente = @{ Tipo = 'scrape'; Hash = 'SHA256SUMS'; Pasos = @(
                    @{ Url = 'https://enterprise.proxmox.com/iso/'; Re = 'href="(?:\./)?(?<file>proxmox-backup-server_(?<v>\d+\.\d+-\d+)\.iso)"' }
                ) }
        }
        @{
            Id = 'haos'; Nombre = 'Home Assistant OS'
            Match = '^haos_(?<board>generic-x86-64|ova)-(?<v>\d+\.\d+)\.(?:img|qcow2|vmdk)$'
            Pagina = 'https://www.home-assistant.io/installation/generic-x86-64'
            Fuente = @{ Tipo = 'github'; Repo = 'home-assistant/operating-system'; Asset = 'haos_{board}-(?<v>[\d.]+)\.img\.xz' }
            Nota = @{ es = 'Se descarga comprimida (.img.xz); se descomprime con 7-Zip si está instalado'; en = 'Downloads compressed (.img.xz); extracted with 7-Zip if installed' }
        }
        @{
            Id = 'photon'; Nombre = 'VMware Photon OS'
            Match = '^photon-(?<kind>minimal|full)-(?<v>\d+\.\d+)-(?<build>[0-9a-f]+)(?:\.x86_64)?\.iso$'
            Dw = 'photon'; DwFiltro = '^[\d.]+$'; Eol = 'photon'
            Pagina = 'https://github.com/vmware/photon/wiki/Downloading-Photon-OS'
        }
        @{
            Id = 'fcos'; Nombre = 'Fedora CoreOS'
            Match = '^fedora-coreos-(?<v>\d+\.\d{8}\.\d+\.\d+)-live(?:-iso)?\.x86_64\.iso$'
            Eol = 'fedora'
            Pagina = 'https://fedoraproject.org/coreos/download'
            Fuente = @{ Tipo = 'fcos' }
            Nota = @{ es = 'CoreOS se actualiza solo tras instalar; el ISO sólo importa para instalar'; en = 'CoreOS updates itself after install; the ISO only matters for installing' }
        }

        # ------------------------------------------------ NAS
        @{
            Id = 'omv'; Nombre = 'openmediavault'
            Match = '^openmediavault_(?<v>[\d.]+)-amd64\.iso$'
            Dw = 'openmediavault'; DwFiltro = '^[\d.]+$'
            Pagina = 'https://www.openmediavault.org/download.html'
            Fuente = @{ Tipo = 'sourceforge'; Proyecto = 'openmediavault'; Ruta = '/iso'; Re = 'openmediavault_(?<v>[\d.]+)-amd64\.iso' }
        }
        @{
            Id = 'truenas-core'; Nombre = 'TrueNAS CORE'
            Match = '^TrueNAS-(?<v>1[23]\.\d+(?:-U\d+(?:\.\d+)?)?)\.iso$'
            Abandonado = @{ es = 'TrueNAS CORE (FreeBSD) ya no se desarrolla; 13.3 es la última. Migrar a TrueNAS Community Edition (Linux).'; en = 'TrueNAS CORE (FreeBSD) is no longer developed; 13.3 is the last. Migrate to TrueNAS Community Edition (Linux).' }
            Pagina = 'https://www.truenas.com/download-truenas-community-edition/'
        }
        @{
            Id = 'truenas'; Nombre = 'TrueNAS Community Edition'
            Match = '^TrueNAS-(?:SCALE-)?(?<v>2\d\.\d+(?:\.\d+)*)\.iso$'
            Dw = 'truenas'; DwFiltro = '^[\d.]+$'; Eol = 'truenas'
            Pagina = 'https://www.truenas.com/download-truenas-community-edition/'
            Fuente = @{ Tipo = 'eol' }
        }
        @{
            Id = 'xigmanas'; Nombre = 'XigmaNAS'
            Match = '^XigmaNAS-x64-LiveCD-(?<v>[\d.]+)\.iso$'
            Dw = 'xigmanas'; DwFiltro = '^[\d.]+$'
            Pagina = 'https://xigmanas.com/'
            Fuente = @{ Tipo = 'sourceforge'; Proyecto = 'xigmanas'; Re = 'XigmaNAS-x64-LiveCD-(?<v>[\d.]+)\.iso' }
        }
        @{
            Id = 'easynas'; Nombre = 'EasyNAS'
            Match = '^EasyNAS\.x86_64-(?<v>[\d.]+)(?:-\d+)?\.install\.iso$'
            Dw = 'easynas'; DwFiltro = '^[\d.]+$'
            Pagina = 'https://easynas.org/'
        }
        @{
            Id = 'rockstor'; Nombre = 'Rockstor'
            Match = '^Rockstor-(?<base>[\w.]+)-generic\.x86_64-(?<v>[\d.]+-\d+)\.install\.iso$'
            Dw = 'rockstor'; DwFiltro = '^[\d.]+-\d+$'
            Pagina = 'https://rockstor.com/dls.html'
        }
        @{
            Id = 'arpl'; Nombre = 'ARPL (Xpenology)'
            Match = '^arpl(?:[-_](?<v>[\w.]+))?\.(?:img|zip)$'
            Abandonado = @{ es = 'ARPL (fbelavenuto/arpl) quedó sin desarrollo en 2023. Sucesor recomendado: RR (github.com/RROrg/rr).'; en = 'ARPL (fbelavenuto/arpl) stopped development in 2023. Recommended successor: RR (github.com/RROrg/rr).' }
            Pagina = 'https://github.com/RROrg/rr/releases'
        }

        # ------------------------------------------------ PBX
        @{
            Id = 'vitalpbx'; Nombre = 'VitalPBX'
            Match = '^vitalpbx-(?<v>[\d.]+-\d+)\.iso$'
            SinSoporte = @{ es = 'VitalPBX 3 está basado en CentOS 7 (sin soporte desde 2024-06-30). VitalPBX 4 se instala sobre Debian con script.'; en = 'VitalPBX 3 is based on CentOS 7 (unsupported since 2024-06-30). VitalPBX 4 installs on Debian via script.' }
            Pagina = 'https://vitalpbx.com/'
        }
        @{
            Id = 'sng7'; Nombre = 'FreePBX Distro (SNG7)'
            Match = '^SNG7-FPBX-64bit-(?<v>\d+-\d+)\.iso$'
            Abandonado = @{ es = 'SNG7 (CentOS 7) fue descontinuado. FreePBX 17 se instala sobre Debian 12 con el script oficial.'; en = 'SNG7 (CentOS 7) was discontinued. FreePBX 17 installs on Debian 12 with the official script.' }
            Pagina = 'https://www.freepbx.org/downloads/'
        }
        @{
            Id = 'freepbx-old'; Nombre = 'FreePBX Distro (CentOS 6)'
            Match = '^FreePBX-(?:32|64)bit-(?<v>[\d.]+)\.iso$'
            Abandonado = @{ es = 'FreePBX Distro 10.13 (CentOS 6) descontinuado hace años.'; en = 'FreePBX Distro 10.13 (CentOS 6) was discontinued years ago.' }
            Pagina = 'https://www.freepbx.org/downloads/'
        }
        @{
            Id = '3cx'; Nombre = '3CX (Debian)'; Rolling = $true
            Match = '^debian-amd64-netinst-3cx\.iso$'
            Pagina = 'https://www.3cx.com/docs/installation-guide/'
            Nota = @{ es = 'Sin versión en el nombre: se evalúa por antigüedad'; en = 'No version in the file name: judged by age' }
        }

        # ------------------------------------------------ Particiones / respaldo
        @{
            Id = 'clonezilla'; Nombre = 'Clonezilla Live'
            Match = '^clonezilla-live-(?<v>[\d.]+-\d+)-amd64\.iso$'
            Dw = 'clonezilla'; DwFiltro = '^[\d.]+-\d+$'
            Pagina = 'https://clonezilla.org/downloads.php'
            Fuente = @{ Tipo = 'sourceforge'; Proyecto = 'clonezilla'; Ruta = '/clonezilla_live_stable'; Re = 'clonezilla-live-(?<v>[\d.]+-\d+)-amd64\.iso' }
        }
        @{
            Id = 'gparted'; Nombre = 'GParted Live'
            Match = '^gparted-live-(?<v>[\d.]+-\d+)-amd64\.iso$'
            Dw = 'gparted'; DwFiltro = '^[\d.]+-\d+$'
            Pagina = 'https://gparted.org/download.php'
            Fuente = @{ Tipo = 'sourceforge'; Proyecto = 'gparted'; Ruta = '/gparted-live-stable'; Re = 'gparted-live-(?<v>[\d.]+-\d+)-amd64\.iso' }
        }
        @{
            Id = 'rescuezilla'; Nombre = 'Rescuezilla'
            Match = '^rescuezilla-(?<v>[\d.]+)-64bit\.(?<base>\w+)\.iso$'
            Dw = 'rescuezilla'; DwFiltro = '^[\d.]+$'
            Pagina = 'https://rescuezilla.com/download'
            Fuente = @{ Tipo = 'github'; Repo = 'rescuezilla/rescuezilla'; Asset = 'rescuezilla-(?<v>[\d.]+)-64bit\.(?<base>\w+)\.iso'; Preferir = 'base' }
        }
        @{
            Id = 'pmagic'; Nombre = 'Parted Magic'; Comercial = $true; Rolling = $true; DwFiltro = '^\d{4}_\d\d_\d\d$'
            Match = '^pmagic_(?<v>\d{4}_\d\d_\d\d)\.iso$'
            Dw = 'partedmagic'
            Pagina = 'https://partedmagic.com/store/'
            Nota = @{ es = 'De pago'; en = 'Paid product' }
        }
        @{
            Id = 'systemrescue'; Nombre = 'SystemRescue'
            Match = '^systemrescue-(?<v>[\d.]+)-amd64\.iso$'
            Dw = 'systemrescue'; DwFiltro = '^[\d.]+$'
            Pagina = 'https://www.system-rescue.org/Download/'
            Fuente = @{ Tipo = 'sourceforge'; Proyecto = 'systemrescuecd'; Re = 'systemrescue-(?<v>[\d.]+)-amd64\.iso' }
        }
        @{
            Id = 'acronis'; Nombre = 'Acronis (medio de arranque)'; Comercial = $true
            Match = @('^Acronis.*\.iso$')
            Pagina = 'https://www.acronis.com/'
            Nota = @{ es = 'Comercial: el medio de arranque se genera desde la app instalada'; en = 'Commercial: the boot media is created from the installed app' }
        }
        @{
            Id = 'easeus-pm'; Nombre = 'EaseUS Partition Master WinPE'; Comercial = $true
            Match = '^EaseUS Partition Master (?<v>[\d.]+).*\.iso$'
            Pagina = 'https://www.easeus.com/partition-manager/'
        }

        # ------------------------------------------------ Recuperación / diagnóstico
        @{
            Id = 'hirens'; Nombre = 'Hiren''s BootCD PE'
            Match = '^HBCD_PE_x64(?:_v(?<v>[\d.]+))?\.iso$'
            Pagina = 'https://www.hirensbootcd.org/download/'
            Fuente = @{ Tipo = 'scrape'; Descarga = 'https://www.hirensbootcd.org/files/HBCD_PE_x64.iso'; GuardarComo = 'HBCD_PE_x64_v{v}.iso'; Pasos = @(
                    @{ Url = 'https://www.hirensbootcd.org/download/'; Re = 'BootCD PE x64 v(?<v>\d+\.\d+\.\d+)' }
                ) }
        }
        @{
            Id = 'strelec'; Nombre = 'WinPE Sergei Strelec'; Rolling = $true
            Match = '^WinPE(?<w>\d+)_.*Sergei_Strelec_x\d+(?:_x64)?_(?<v>\d{4}\.\d\d\.\d\d)_\w+\.iso$'
            Nota = @{ es = 'Sin fuente oficial verificable: evaluado sólo por antigüedad'; en = 'No verifiable official source: judged by age only' }
        }
        @{
            Id = 'ubcd'; Nombre = 'Ultimate Boot CD'
            Match = '^ubcd(?<a>\d)(?<b>\d)(?<c>\d)\.iso$'
            Ver = '{a}.{b}.{c}'
            Pagina = 'https://www.ultimatebootcd.com/download.html'
            Abandonado = @{ es = 'Ultimate Boot CD no publica versiones desde la 5.3.9 (2020).'; en = 'Ultimate Boot CD has not released since 5.3.9 (2020).' }
        }
        @{
            Id = 'rescatux'; Nombre = 'Rescatux'
            Match = '^rescatux[-_](?<v>[\d.]+)\.iso$'
            Dw = 'rescatux'
            Pagina = 'https://www.supergrubdisk.org/rescatux/'
        }
        @{
            Id = 'bootrepair'; Nombre = 'Boot-Repair-Disk'; Rolling = $true
            Match = '^boot-repair-disk-(?<arch>64bit|32bit)\.iso$'
            Pagina = 'https://sourceforge.net/p/boot-repair-cd/home/Home/'
            Fuente = @{ Tipo = 'sourceforge'; Proyecto = 'boot-repair-cd'; Re = 'boot-repair-disk-{arch}\.iso'; PorFecha = $true }
        }
        @{
            Id = 'dart'; Nombre = 'Microsoft DaRT / MDOP'
            Match = '^.*microsoft_desktop_optimization_pack.*\.iso$'
            Abandonado = @{ es = 'MDOP 2015 fue la última versión; Microsoft ya no lo actualiza.'; en = 'MDOP 2015 was the last release; Microsoft no longer updates it.' }
        }
        @{
            Id = 'pcunlocker'; Nombre = 'PCUnlocker'; Comercial = $true
            Match = '^pcunlocker.*\.iso$'
            Pagina = 'https://www.top-password.com/reset-windows-password.html'
        }
        @{
            Id = 'activepwd'; Nombre = 'Active@ Password Changer / Boot Disk'; Comercial = $true
            Match = @('^Active Password Changer.*\.iso$', '^active\d+\.iso$')
            Pagina = 'https://www.lsoft.net/'
        }
        @{
            Id = 'memtest86plus'; Nombre = 'Memtest86+'
            Match = '^mt86plus_(?<v>[\d.]+)_(?:x86_)?64\.(?:iso|img)$'
            Pagina = 'https://www.memtest.org/'
            Fuente = @{ Tipo = 'github'; Repo = 'memtest86plus/memtest86plus' }
            Nota = @{ es = 'Se distribuye en .zip: descarga manual'; en = 'Ships as .zip: manual download' }
        }

        # ------------------------------------------------ Forense
        @{
            Id = 'caine'; Nombre = 'CAINE'
            Match = '^caine(?<v>[\d.]+)\.iso$'
            Dw = 'caine'; DwFiltro = '^[\d.]+$'
            Pagina = 'https://www.caine-live.net/'
        }
        @{
            Id = 'paladin'; Nombre = 'PALADIN (Sumuri)'; Comercial = $true
            Match = '^(?:carbon-)?paladin.*\.iso$'
            Pagina = 'https://sumuri.com/software/paladin/'
        }

        # ------------------------------------------------ Antivirus de rescate
        @{
            Id = 'wdo'; Nombre = 'Microsoft Defender Offline'; Rolling = $true
            Match = '^WDO_Media(?:64|32)?\.iso$'
            Pagina = 'https://go.microsoft.com/fwlink/?LinkID=234124'
            Nota = @{ es = 'Se genera con la herramienta de Microsoft; las firmas envejecen rápido'; en = 'Built with Microsoft''s tool; signatures age quickly' }
        }
        @{
            Id = 'krd'; Nombre = 'Kaspersky Rescue Disk'; Rolling = $true
            Match = '^(?:krd|Kaspersky Rescue Disk)\.iso$'
            Pagina = 'https://www.kaspersky.com/downloads/free-rescue-disk'
            Fuente = @{ Tipo = 'static'; Url = 'https://rescuedisk.s.kaspersky-labs.com/updatable/2018/krd.iso'; GuardarComo = 'krd.iso' }
        }
        @{
            Id = 'drweb'; Nombre = 'Dr.Web LiveDisk'; Rolling = $true
            Match = '^drweb-livedisk-(?<n>\d+)-cd\.iso$'
            Pagina = 'https://free.drweb.com/aid_admin/'
            Fuente = @{ Tipo = 'static'; Url = 'https://download.geo.drweb.com/pub/drweb/livedisk/drweb-livedisk-{n}-cd.iso'; GuardarComo = 'drweb-livedisk-{n}-cd.iso' }
        }
    )
}
