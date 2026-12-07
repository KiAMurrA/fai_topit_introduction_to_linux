#!/bin/bash
# script_passport_v3.sh - расширенная версия script_passport_v2.sh
# Использование: ./script_passport_v3.sh [-o ФАЙЛ] [-h]
# Этапы: 1) сбор сырых данных в PASSPORT/tmp  2) сборка отчётов  3) лог и очистка

set -u
export PATH="$PATH:/usr/sbin:/sbin"

FORMAT_VERSION="v3"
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
            "getent libc-bin" "awk mawk" "sshd openssh-server"; do
    # shellcheck disable=SC2086
    check_tool $pair || exit 3
done

# ======================================================================
# ЭТАП 1. Сбор сырых данных
# ======================================================================
mkdir -p "$PASSPORT_DIR/log" "$TMP_DIR" "$(dirname "$OUT_FILE")" || die 4 "не удалось создать каталоги"
trap cleanup EXIT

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
cat "$OUT_FILE"

# ======================================================================
# ЭТАП 3. Лог и очистка (cleanup вызывается по trap при выходе)
# ======================================================================
log_run
cat "$LOG_FILE"
