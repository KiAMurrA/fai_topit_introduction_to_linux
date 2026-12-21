#!/bin/bash
# script_passport_v5.sh - расширенная версия script_passport_v4.sh (добавлен раздел Docker)
# Использование: ./script_passport_v5.sh [-o ФАЙЛ] [-h]
# Этапы: 1) сбор сырых данных в PASSPORT/tmp  2) сборка отчётов  3) лог и очистка

set -u
export PATH="$PATH:/usr/sbin:/sbin"

FORMAT_VERSION="v5"
PASSPORT_DIR="PASSPORT"
TMP_DIR="$PASSPORT_DIR/tmp"
LOG_FILE="$PASSPORT_DIR/log/report.log"
PASSPORT_FILE="$PASSPORT_DIR/passport.txt"
OUT_FILE="$PASSPORT_DIR/inventory.txt"      # меняется параметром -o
SUDO=""

# ------------------------------------------------------------------ функции
usage() {
    cat <<USAGE
Использование: $0 [-o ФАЙЛ] [-h]
  -o ФАЙЛ   имя файла отчёта inventory (по умолчанию $PASSPORT_DIR/inventory.txt)
  -h        эта справка
Нужны права root или членство в группе sudo (с рабочим sudo).
USAGE
}

die() {                         # die КОД СООБЩЕНИЕ...
    local code=$1; shift
    echo "Ошибка: $*" >&2
    exit "$code"
}

cleanup() {                     # удаление временных файлов (аналог find ... -delete из v2)
    rm -rf "$TMP_DIR"
}

check_privileges() {
    if [ "$(id -u)" -eq 0 ]; then
        SUDO=""
        return 0
    fi
    if id -nG | tr ' ' '\n' | grep -qx sudo && command -v sudo >/dev/null 2>&1; then
        if sudo -v; then
            SUDO="sudo"
            return 0
        fi
    fi
    echo "Недостаточно прав: запустите от root или от пользователя из группы sudo." >&2
    exit 2
}

run_priv() {                    # sudo только там, где он действительно нужен
    if [ -n "$SUDO" ]; then sudo "$@"; else "$@"; fi
}

check_tool() {                  # check_tool УТИЛИТА ПАКЕТ
    if ! command -v "$1" >/dev/null 2>&1; then
        echo "Утилита '$1' не найдена. Установите пакет: apt install $2" >&2
        return 1
    fi
}

write_to() {                    # write_to ФАЙЛ "Заголовок" команда [аргументы...]
    local file=$1 title=$2; shift 2
    {
        echo "===$title==="
        "$@" 2>&1
    } >> "$file"
}

write_section() {               # раздел в итоговый файл отчёта (OUT_FILE)
    local title=$1; shift
    write_to "$OUT_FILE" "$title" "$@"
}

fmt_table() {                   # stdin: строки с разделителем |, на выходе выровненные колонки
    awk -F'|' '{
            for (i = 1; i <= NF; i++) { if (length($i) > w[i]) w[i] = length($i); c[NR, i] = $i }
            n = NR; if (NF > m) m = NF
        }
        END {
            for (r = 1; r <= n; r++) {
                line = ""
                for (i = 1; i <= m; i++) line = line sprintf("%-*s  ", w[i], c[r, i])
                sub(/ +$/, "", line); print line
            }
        }'
}

first_nonempty() {              # первое непустое значение или "-"
    local v
    for v in "$@"; do
        if [ -n "$v" ]; then echo "$v"; return; fi
    done
    echo "-"
}

log_run() {
    echo "Script was launched $(date) by $(id -un), report format $FORMAT_VERSION" >> "$LOG_FILE"
}

# ------------------------------------------------ параметры и проверки
while getopts ":o:h" opt; do
    case $opt in
        o) OUT_FILE=$OPTARG ;;
        h) usage; exit 0 ;;
        :) usage >&2; die 1 "параметр -$OPTARG требует значение" ;;
        *) usage >&2; die 1 "неизвестный параметр -$OPTARG" ;;
    esac
done

check_privileges

for pair in "ps procps" "free procps" "lscpu util-linux" "chage passwd" \
            "getent libc-bin" "awk mawk" "sshd openssh-server" \
            "lsblk util-linux" "blockdev util-linux" "blkid util-linux" \
            "findmnt util-linux" "df coreutils"; do
    # shellcheck disable=SC2086
    check_tool $pair || exit 3
done

# ======================================================================
# ЭТАП 1. Сбор сырых данных
# ======================================================================
mkdir -p "$PASSPORT_DIR/log" "$TMP_DIR" "$(dirname "$OUT_FILE")" || die 4 "не удалось создать каталоги"
trap cleanup EXIT
trap 'exit 130' INT        # Ctrl+C: выход запускает trap EXIT, то есть cleanup
trap 'exit 143' TERM

# Searching information (как в v2)
date > "$TMP_DIR/date.tmp"
hostname > "$TMP_DIR/host.tmp"
whoami > "$TMP_DIR/whoi.tmp"
who > "$TMP_DIR/who.tmp"
pwd > "$TMP_DIR/directory.tmp"
ls > "$TMP_DIR/files.tmp"

# Searching new information (как в v2)
uname -s > "$TMP_DIR/KERNEL_NAME.tmp"
uname -r > "$TMP_DIR/KERNEL_RELEASE.tmp"
uname -m > "$TMP_DIR/ARCHITECTURE.tmp"
grep -E '^VERSION_ID=' /etc/os-release | cut -d= -f2 | tr -d '"' > "$TMP_DIR/VERSION_OS.tmp"
grep -m1 'model name' /proc/cpuinfo | awk -F': ' '{print $2}' > "$TMP_DIR/CPU_MODEL.tmp"
grep -m1 'cpu MHz' /proc/cpuinfo | awk -F': ' '{print $2}' > "$TMP_DIR/CPU_MHz.tmp"
nproc > "$TMP_DIR/LOGICAL_CORES.tmp"
lscpu | grep -i 'cache' > "$TMP_DIR/CASH_SIZE.tmp"
free -h | awk '/^Mem:/ {print $2}' > "$TMP_DIR/MEMORY_SIZE.tmp"
cat /sys/class/dmi/id/board_vendor 2>/dev/null > "$TMP_DIR/BOARD_VENDOR.tmp"
cat /sys/class/dmi/id/board_name 2>/dev/null > "$TMP_DIR/BOARD_NAME.tmp"
cat /sys/class/dmi/id/bios_version 2>/dev/null > "$TMP_DIR/BIOS_VERSION.tmp"
cat /sys/class/dmi/id/bios_date 2>/dev/null > "$TMP_DIR/BIOS_DATE.tmp"
if check_tool lspci pciutils; then
    lspci > "$TMP_DIR/PCI.tmp"
else
    echo "lspci недоступен" > "$TMP_DIR/PCI.tmp"
fi

# Новые данные (безопасность)
getent passwd | awk -F: '($3>=1000 && $3<65534) || $3==0 {print $1":"$3}' > "$TMP_DIR/users.list"

last_login() {                  # lastlog2, запасной вариант lslogins
    local u=$1 out=""
    if command -v lastlog2 >/dev/null 2>&1; then
        out=$(lastlog2 -u "$u" 2>/dev/null | tail -n +2)
    elif command -v lslogins >/dev/null 2>&1; then
        out=$(lslogins -o USER,LAST-LOGIN "$u" 2>/dev/null | tail -n +2)
    fi
    echo "${out:-нет данных}"
}

while IFS=: read -r name uid; do
    last_login "$name" > "$TMP_DIR/last_$name.tmp"
    run_priv chage -l "$name" 2>/dev/null | sed -n 1p > "$TMP_DIR/chage_$name.tmp"
done < "$TMP_DIR/users.list"

run_priv sshd -T > "$TMP_DIR/sshd_T.tmp" 2>/dev/null || die 5 "sshd -T завершился с ошибкой"
ps -eo pid,ppid,user,%mem,args --sort=-%mem | head -n 6 > "$TMP_DIR/top5.tmp"
run_priv awk -F: '$2=="" {print $1}' /etc/shadow > "$TMP_DIR/empty_pw.tmp"
getent passwd | awk -F: '$3==0 && $1!="root" {print $1}' > "$TMP_DIR/uid0.tmp"

# ---- Дисковая подсистема (v4): сырые данные в таблицы вида поле|поле|... ----
collect_disks() {
    local name size ss sectors model
    echo "NAME|SIZE|SECTOR_BYTES|SECTORS_512|MODEL"
    for name in $(lsblk -dn -e7 -o NAME,TYPE | awk '$2=="disk" {print $1}'); do
        size=$(lsblk -dn -o SIZE "/dev/$name" | head -n1 | tr -d ' ')
        ss=$(run_priv blockdev --getss "/dev/$name" 2>/dev/null)
        sectors=$(run_priv blockdev --getsz "/dev/$name" 2>/dev/null)
        model=$(lsblk -dn -o MODEL "/dev/$name" | head -n1 | sed 's/^ *//;s/ *$//')
        echo "$name|$(first_nonempty "$size")|$(first_nonempty "$ss")|$(first_nonempty "$sectors")|${model:-нет данных}"
    done
}

collect_parts() {
    local p pk size pttype partuuid
    echo "NAME|DISK|SIZE|PTTYPE|PARTUUID"
    for p in $(lsblk -ln -e7 -o NAME,TYPE | awk '$2=="part" {print $1}'); do
        pk=$(lsblk -dn -o PKNAME "/dev/$p" | head -n1 | tr -d ' ')
        size=$(lsblk -dn -o SIZE "/dev/$p" | head -n1 | tr -d ' ')
        pttype=$(lsblk -dn -o PTTYPE "/dev/$p" | head -n1 | tr -d ' ')
        [ -z "$pttype" ] && [ -n "$pk" ] && pttype=$(run_priv blkid -p -s PTTYPE -o value "/dev/$pk" 2>/dev/null)
        partuuid=$(lsblk -dn -o PARTUUID "/dev/$p" | head -n1 | tr -d ' ')
        [ -z "$partuuid" ] && partuuid=$(run_priv blkid -s PARTUUID -o value "/dev/$p" 2>/dev/null)
        echo "$p|$(first_nonempty "$pk")|$(first_nonempty "$size")|$(first_nonempty "$pttype")|$(first_nonempty "$partuuid")"
    done
}

collect_fs() {
    local dev type uuid label size mp used pct
    echo "DEVICE|TYPE|UUID|LABEL|SIZE|USED|USE%|MOUNTPOINT"
    for dev in $(lsblk -lnp -e7 -o NAME,FSTYPE \
                 | awk 'NF>=2 && $2!="LVM2_member" && $2!="linux_raid_member" {print $1}' | sort -u); do
        type=$(lsblk -dn -o FSTYPE "$dev" | head -n1 | tr -d ' ')
        uuid=$(run_priv blkid -s UUID -o value "$dev" 2>/dev/null)
        [ -z "$uuid" ] && uuid=$(lsblk -dn -o UUID "$dev" | head -n1 | tr -d ' ')
        label=$(run_priv blkid -s LABEL -o value "$dev" 2>/dev/null)
        size=$(lsblk -dn -o SIZE "$dev" | head -n1 | tr -d ' ')
        mp=$(findmnt -rn -S "$dev" -o TARGET | head -n1)
        used="-"; pct="-"
        if [ -n "$mp" ]; then
            read -r used pct < <(df -hT "$mp" 2>/dev/null | awk 'NR==2 {print $4, $6}')
        elif [ "$type" = "swap" ]; then
            mp="[SWAP]"
        else
            mp="не смонтирована"
        fi
        echo "$dev|$(first_nonempty "$type")|$(first_nonempty "$uuid")|$(first_nonempty "$label")|$(first_nonempty "$size")|${used:--}|${pct:--}|$mp"
    done
}

collect_mounts() {
    echo "SOURCE|TARGET|FSTYPE|OPTIONS"
    findmnt -rn -o SOURCE,TARGET,FSTYPE,OPTIONS \
        | awk '$1 ~ /^\/dev\// && $1 !~ /^\/dev\/loop/ {print $1"|"$2"|"$3"|"$4}'
}

collect_fstab() {               # сверка /etc/fstab с реально смонтированным
    local spec mp type opts _rest dev status
    echo "FSTAB_SOURCE|MOUNTPOINT|TYPE|OPTIONS|STATUS"
    [ -r /etc/fstab ] || return 0
    while read -r spec mp type opts _rest; do
        case $spec in ''|\#*) continue ;; esac
        mp=$(printf '%b' "$mp")
        dev=$spec
        case $spec in
            UUID=*|LABEL=*|PARTUUID=*|PARTLABEL=*)
                dev=$(run_priv blkid -t "$spec" -o device 2>/dev/null | head -n1) ;;
        esac
        if [ "$type" = "swap" ]; then
            if [ -n "$dev" ] && swapon --noheadings --show=NAME 2>/dev/null | grep -qx "$(readlink -f "$dev")"; then
                status="swap активен"
            else
                status="НЕТ: swap не активен"
            fi
        elif findmnt -rn -M "$mp" >/dev/null 2>&1; then
            status="смонтирована"
        else
            status="НЕТ СМОНТИРОВАННОЙ ФС"
        fi
        case ",$opts," in *,noauto,*) status="$status (noauto)" ;; esac
        case ",$opts," in *,nofail,*) status="$status (nofail)" ;; esac
        echo "$spec|$mp|$type|$opts|$status"
    done < /etc/fstab
}

collect_disks  > "$TMP_DIR/disks.tmp"
collect_parts  > "$TMP_DIR/parts.tmp"
collect_fs     > "$TMP_DIR/fs.tmp"
collect_mounts > "$TMP_DIR/mounts.tmp"
collect_fstab  > "$TMP_DIR/fstab_check.tmp"

# LVM: отсутствие утилит или данных - не ошибка (раздел сам напишет "LVM не используется")
: > "$TMP_DIR/pvs.tmp"; : > "$TMP_DIR/vgs.tmp"; : > "$TMP_DIR/lvs.tmp"
: > "$TMP_DIR/lvs_map.tmp"; : > "$TMP_DIR/lvm_warn.tmp"
if command -v pvs >/dev/null 2>&1 && command -v vgs >/dev/null 2>&1 && command -v lvs >/dev/null 2>&1; then
    run_priv pvs --separator '|' -o pv_name,vg_name,pv_fmt,pv_attr,pv_size,pv_free \
        > "$TMP_DIR/pvs.tmp" 2> "$TMP_DIR/lvm_warn.tmp" || true
    run_priv vgs --separator '|' -o vg_name,pv_count,lv_count,vg_attr,vg_size,vg_free \
        > "$TMP_DIR/vgs.tmp" 2>> "$TMP_DIR/lvm_warn.tmp" || true
    run_priv lvs --separator '|' -o lv_name,vg_name,lv_attr,lv_size \
        > "$TMP_DIR/lvs.tmp" 2>> "$TMP_DIR/lvm_warn.tmp" || true
    run_priv lvs -a --separator '|' -o lv_name,vg_name,segtype,devices \
        > "$TMP_DIR/lvs_map.tmp" 2>> "$TMP_DIR/lvm_warn.tmp" || true
fi

# ---- Docker (v5): сырые данные. Отсутствие Docker или остановленная служба - не ошибка ----
collect_docker() {
    local state
    if ! command -v docker >/dev/null 2>&1; then
        state="absent"
    elif [ "$(systemctl is-active docker 2>/dev/null)" != "active" ]; then
        state="stopped"
    else
        state="running"
    fi
    echo "$state" > "$TMP_DIR/docker_state.tmp"
    [ "$state" = "running" ] || return 0

    run_priv docker version --format '{{.Client.Version}}' 2>/dev/null > "$TMP_DIR/docker_client.tmp"
    run_priv docker version --format '{{.Server.Version}}' 2>/dev/null > "$TMP_DIR/docker_server.tmp"

    {
        echo "REPOSITORY|TAG|ID|SIZE"
        run_priv docker images --format '{{.Repository}}|{{.Tag}}|{{.ID}}|{{.Size}}' 2>/dev/null
    } > "$TMP_DIR/docker_images.tmp"

    {
        echo "ID|NAME|IMAGE|STATUS|PORTS"
        run_priv docker ps --format '{{.ID}}|{{.Names}}|{{.Image}}|{{.Status}}|{{if .Ports}}{{.Ports}}{{else}}-{{end}}' 2>/dev/null
    } > "$TMP_DIR/docker_ps.tmp"
}

collect_docker

# ======================================================================
# ЭТАП 2. Сборка отчётов
# ======================================================================
section_users() {
    while IFS=: read -r name uid; do
        echo "Пользователь: $name"
        echo "  UID: $uid"
        echo "  Группы: $(id -nG "$name")"
        echo "  Последний вход: $(cat "$TMP_DIR/last_$name.tmp")"
        echo "  Смена пароля: $(cat "$TMP_DIR/chage_$name.tmp")"
    done < "$TMP_DIR/users.list"
}

section_sshd() {
    local params="permitrootlogin port logingracetime maxauthtries passwordauthentication pubkeyauthentication"
    local p line
    echo "Эффективные значения (sshd -T):"
    for p in $params; do
        grep -E "^$p " "$TMP_DIR/sshd_T.tmp"
    done
    echo
    echo "Источник значений:"
    for p in $params; do
        line=$(grep -HiE "^[[:space:]]*$p[[:space:]]" /etc/ssh/sshd_config /etc/ssh/sshd_config.d/*.conf 2>/dev/null | head -n 1)
        if [ -n "$line" ]; then
            echo "  $p: задан явно ($line)"
        else
            echo "  $p: по умолчанию"
        fi
    done
}

section_suspicious() {
    echo "Пустой пароль в /etc/shadow:"
    if [ -s "$TMP_DIR/empty_pw.tmp" ]; then sed 's/^/  /' "$TMP_DIR/empty_pw.tmp"; else echo "  не найдено"; fi
    echo "UID 0, кроме root:"
    if [ -s "$TMP_DIR/uid0.tmp" ]; then sed 's/^/  /' "$TMP_DIR/uid0.tmp"; else echo "  не найдено"; fi
}

section_suid() {
    local dirs="/usr/bin"
    if [ "$(readlink -f /usr/sbin)" != "$(readlink -f /usr/bin)" ]; then
        dirs="/usr/bin /usr/sbin"       # merged-usr: /usr/sbin = /usr/bin, не дублируем
    fi
    # shellcheck disable=SC2086
    find -H $dirs -type f -perm -4000 -printf '%M %u %g %p\n' 2>/dev/null | sort -k4
}

table_or_msg() {               # table_or_msg ФАЙЛ "сообщение, если данных нет"
    local f=$1 msg=$2
    if [ ! -s "$f" ] || [ "$(wc -l < "$f")" -lt 2 ]; then
        echo "  $msg"
    else
        sed 's/^ *//' "$f" | fmt_table | sed 's/^/  /'
    fi
}

section_disks() {
    table_or_msg "$TMP_DIR/disks.tmp" "физические диски не найдены"
    echo "  (SECTORS_512 - число 512-байтных секторов по blockdev --getsz)"
}

section_parts() {
    table_or_msg "$TMP_DIR/parts.tmp" "разделы не найдены"
}

section_fs() {
    table_or_msg "$TMP_DIR/fs.tmp" "файловые системы не найдены"
}

section_mounts() {
    echo "Смонтированные дисковые ФС (findmnt):"
    table_or_msg "$TMP_DIR/mounts.tmp" "смонтированных дисковых ФС не найдено"
    echo
    echo "Сверка с /etc/fstab:"
    table_or_msg "$TMP_DIR/fstab_check.tmp" "записей в /etc/fstab нет"
    echo
    echo "Записи fstab без смонтированной ФС:"
    awk -F'|' 'NR>1 && $5 ~ /^НЕТ/ {print "  "$1" -> "$2" ("$3")"; n++} END {if (!n) print "  не найдено"}' \
        "$TMP_DIR/fstab_check.tmp"
}

section_lvm() {
    if [ ! -s "$TMP_DIR/pvs.tmp" ] || [ "$(wc -l < "$TMP_DIR/pvs.tmp")" -lt 2 ]; then
        echo "LVM не используется"
        return 0
    fi
    echo "Физические тома (pvs):"
    table_or_msg "$TMP_DIR/pvs.tmp" "нет данных"
    echo
    echo "Группы томов (vgs):"
    table_or_msg "$TMP_DIR/vgs.tmp" "нет данных"
    echo
    echo "Логические тома (lvs):"
    table_or_msg "$TMP_DIR/lvs.tmp" "нет данных"
    echo
    echo "Тип отображения и устройства (lvs -a -o+devices):"
    table_or_msg "$TMP_DIR/lvs_map.tmp" "нет данных"
    if [ -s "$TMP_DIR/lvm_warn.tmp" ]; then
        echo
        echo "Предупреждения LVM:"
        sed 's/^/  /' "$TMP_DIR/lvm_warn.tmp"
    fi
}

section_docker() {
    case $(cat "$TMP_DIR/docker_state.tmp") in
        absent)
            echo "Docker не установлен"
            return 0 ;;
        stopped)
            echo "Docker установлен, служба не запущена"
            return 0 ;;
    esac
    echo "Версия клиента: $(first_nonempty "$(cat "$TMP_DIR/docker_client.tmp")")"
    echo "Версия сервера: $(first_nonempty "$(cat "$TMP_DIR/docker_server.tmp")")"
    echo
    echo "Образы:"
    table_or_msg "$TMP_DIR/docker_images.tmp" "образов нет"
    echo
    echo "Запущенные контейнеры:"
    table_or_msg "$TMP_DIR/docker_ps.tmp" "Запущенных контейнеров нет"
}

# --- passport.txt (как в v2) ---
: > "$PASSPORT_FILE"
write_to "$PASSPORT_FILE" "date information"           cat "$TMP_DIR/date.tmp"
write_to "$PASSPORT_FILE" "hostname information"       cat "$TMP_DIR/host.tmp"
write_to "$PASSPORT_FILE" "name of user information"   cat "$TMP_DIR/whoi.tmp" "$TMP_DIR/who.tmp"
write_to "$PASSPORT_FILE" "information about directory" cat "$TMP_DIR/directory.tmp"
write_to "$PASSPORT_FILE" "Files"                      cat "$TMP_DIR/files.tmp"
echo "=====================" >> "$PASSPORT_FILE"
cat "$PASSPORT_FILE"

# --- inventory.txt (итоговый файл отчёта) ---
echo "===INVENTORY (format $FORMAT_VERSION)===" > "$OUT_FILE"
write_section "KERNEL name"                 cat "$TMP_DIR/KERNEL_NAME.tmp"
write_section "KERNEL RELEASE"              cat "$TMP_DIR/KERNEL_RELEASE.tmp"
write_section "KERNEL ARCHITECTURE"         cat "$TMP_DIR/ARCHITECTURE.tmp"
write_section "VERSION OS"                  cat "$TMP_DIR/VERSION_OS.tmp"
write_section "CPU MODEL"                   cat "$TMP_DIR/CPU_MODEL.tmp"
write_section "CPU MHz"                     cat "$TMP_DIR/CPU_MHz.tmp"
write_section "LOGICAL CORES"               cat "$TMP_DIR/LOGICAL_CORES.tmp"
write_section "CASH SIZE"                   cat "$TMP_DIR/CASH_SIZE.tmp"
write_section "MEMORY SIZE"                 cat "$TMP_DIR/MEMORY_SIZE.tmp"
write_section "INFORMATION ABOUT MOTHERBOARD" cat "$TMP_DIR/BOARD_VENDOR.tmp" "$TMP_DIR/BOARD_NAME.tmp"
write_section "INFORMATION ABOUT BIOS"      cat "$TMP_DIR/BIOS_VERSION.tmp" "$TMP_DIR/BIOS_DATE.tmp"
write_section "INFORMATION ABOUT PCI"       cat "$TMP_DIR/PCI.tmp"
# --- новые разделы v3 ---
write_section "Пользователи"                section_users
write_section "Параметры sshd"              section_sshd
write_section "Топ-5 процессов по памяти"   cat "$TMP_DIR/top5.tmp"
write_section "Подозрительные учётные записи" section_suspicious
write_section "Файлы с suid"                section_suid
# --- новые разделы v4 ---
write_section "Диски"                       section_disks
write_section "Разделы"                     section_parts
write_section "Файловые системы"            section_fs
write_section "Точки монтирования"          section_mounts
write_section "LVM"                         section_lvm
# --- новые разделы v5 ---
write_section "Docker"                      section_docker
cat "$OUT_FILE"

# ======================================================================
# ЭТАП 3. Лог и очистка (cleanup вызывается по trap при выходе)
# ======================================================================
log_run
cat "$LOG_FILE"
