<div align="center">

**Университет ИТМО**

**Отчёт по лабораторной работе**

**Linux: SSH, пользователи и группы, права доступа, процессы, аудит безопасности**

&nbsp;

Выполнил: Некрасов Сергей Геннадьевич
Группа: К3121
Преподаватель: Береснев А.Д.

&nbsp;

Санкт-Петербург, 2026

</div>

---

## Часть 1. Стенд и подключение по паролю

### Изменённые параметры sshd

В `/etc/ssh/sshd_config` заданы `PermitRootLogin yes`, `MaxAuthTries 2`, `LoginGraceTime 30`.

```bash
sudo sshd -T | grep -Ei 'permitrootlogin|maxauthtries|logingracetime'
```

```
logingracetime 30
maxauthtries 2
permitrootlogin no
```

### Проброс порта VirtualBox

Адаптер 2 (NAT): правило `ssh`, TCP, адрес хоста `127.0.0.1`, порт хоста `2221`, порт гостя `22`.


### Подключения

![alt text](image.png)

### who и ss

```
NSG-1    sshd pts/6   2026-11-17 18:24 (10.0.3.2)
root     sshd pts/4   2026-11-17 18:21 (10.0.3.2)
sergey   seat0        2026-11-17 18:03
sergey   tty2         2026-11-17 18:03
sergey   sshd         2026-11-17 18:13 (10.0.2.2)
```

```
ESTAB 0 0 10.0.2.15:22 10.0.2.2:64250 users:(("sshd-session",pid=3456,fd=7),("sshd-session",pid=3422,fd=7))
ESTAB 0 0 10.0.3.15:22 10.0.3.2:52315 users:(("sshd-session",pid=4622,fd=7),("sshd-session",pid=4583,fd=7))
ESTAB 0 0 10.0.3.15:22 10.0.3.2:58441 users:(("sshd-session",pid=4393,fd=7),("sshd-session",pid=4356,fd=7))
```

| Строка | Адрес ВМ | Клиент (хост) | Комментарий |
|---|---|---|---|
| 1 | `10.0.2.15:22` | `10.0.2.2:64250` | VS Code через Адаптер 1 (`sergey`), к заданию не относится |
| 2 | `10.0.3.15:22` | `10.0.3.2:52315` | SSH-сессия через проброс 2221 |
| 3 | `10.0.3.15:22` | `10.0.3.2:58441` | вторая SSH-сессия через проброс 2221 |

`10.0.3.2` — адрес хоста, каким его видит ВМ в NAT-сети Адаптера 2. Порты клиента (`52315`, `58441`, `64250`) эфемерные. Терминалы: `root` — `pts/4`, `NSG-1` — `pts/6`.

### scp

```powershell
scp -P 2221 C:\Users\user\test.txt NSG-1@127.0.0.1:/home/NSG-1/
scp -P 2221 NSG-1@127.0.0.1:/home/NSG-1/ssh_sessions.txt C:\Users\user\
```

```
NSG-1@127.0.0.1's password:
test.txt            100%   34     5.5KB/s   00:00
NSG-1@127.0.0.1's password:
ssh_sessions.txt    100%  615    75.1KB/s   00:00
```

## Часть 2. Пользователи и группы

### Скрипт script31

```bash
#!/bin/bash
# script31: создаёт пользователей uN с паролями DerParolN
# Использование: ./script31 КОЛИЧЕСТВО НАЧАЛЬНЫЙ_НОМЕР

if [ $# -ne 2 ]; then
    echo "Ошибка: нужно 2 параметра." >&2
    echo "Использование: $0 КОЛИЧЕСТВО НАЧАЛЬНЫЙ_НОМЕР" >&2
    exit 1
fi

if [ "$(id -u)" -ne 0 ]; then
    echo "Ошибка: скрипт нужно запускать от root." >&2
    exit 1
fi

count=$1
start=$2

case "$count$start" in
    ''|*[!0-9]*)
        echo "Ошибка: параметры должны быть целыми неотрицательными числами." >&2
        exit 1
        ;;
esac

for (( i = start; i < start + count; i++ )); do
    name="u$i"
    pass="DerParol$i"
    if id "$name" &>/dev/null; then
        echo "Пользователь $name уже существует, пропускаю."
        continue
    fi
    useradd -m -s /bin/bash "$name"
    echo "$name:$pass" | chpasswd
    echo "Пользователь $name создан."
done
```

Запуски (`./script31`,  `./script31 5 1`, повторный `./script31 5 1`):

![alt text](image-3.png)

![alt text](image-2.png)

![alt text](image-4.png)


### Группа project, id

```bash
groupadd project
usermod -aG project u1
usermod -aG project u2
id u1 u2
```

![alt text](image-5.png)

### Фрагменты /etc/passwd и /etc/group

```bash
getent passwd u1 u2
getent group project
grep -E '^u[12]:' /etc/shadow
```

![alt text](image-6.png)

### Группы и сессии (шаг 6)

![alt text](image-7.png)

Вывод: список групп читается один раз при входе в систему, поэтому в уже открытой сессии u3 группа `project` не появляется до повторного входа.

## Часть 3. Права на файлы и каталоги

Настройка (под root):

```bash
mkdir /DATA && chown root:project /DATA && chmod 2775 /DATA
mkdir /DATA/sec1 && chmod 1777 /DATA/sec1
groupadd sec2ro && usermod -aG sec2ro u4 && usermod -aG sec2ro u5
mkdir /DATA/sec2 && chown u1:sec2ro /DATA/sec2 && chmod 2750 /DATA/sec2
mkdir /DATA/sec3 && cp /usr/bin/nano /DATA/sec3/nano
chown u1:u1 /DATA/sec3/nano && chmod 4755 /DATA/sec3/nano
```

| Каталог | Права | Смысл |
|---|---|---|
| `/DATA` | `2775 root:project` | группа project пишет, остальные читают; setgid наследует группу project |
| `/DATA/sec1` | `1777` | пишут все, удалять и переименовывать может только владелец файла (sticky bit) |
| `/DATA/sec2` | `2750 u1:sec2ro` | u1 — `rwx`, u4 и u5 (группа sec2ro) — `r-x`, остальным доступа нет |
| `/DATA/sec3/nano` | `4755 u1:u1` | suid: nano работает с правами u1, поэтому u3 может править файлы в sec2 |


Вывод для п. 6:

```bash
ls -ld /DATA /DATA/sec1 /DATA/sec2 /DATA/sec3
ls -l /DATA /DATA/sec1 /DATA/sec2 /DATA/sec3
stat /DATA /DATA/sec1 /DATA/sec2 /DATA/sec3 /DATA/sec3/nano
```

```
root@Debian:~# cat /root/part3.txt
=== ls -ld ===
drwxrwsr-x 5 root project 4096 ноя 18 15:30 /DATA
drwxrwsrwt 2 root project 4096 ноя 18 15:20 /DATA/sec1
drwxr-s--- 2 u1   sec2ro  4096 ноя 18 15:31 /DATA/sec2
drwxr-sr-x 2 root project 4096 ноя 18 15:30 /DATA/sec3
=== ls -l ===
/DATA:
итого 16
drwxrwsrwt 2 root   project 4096 ноя 18 15:20 sec1
drwxr-s--- 2 u1     sec2ro  4096 ноя 18 15:31 sec2
drwxr-sr-x 2 root   project 4096 ноя 18 15:30 sec3
-rw-rw-r-- 1 sergey project    5 ноя 18 14:33 test

/DATA/sec1:
итого 4
-rw-rw-r-- 1 u1 project 3 ноя 18 15:19 a1.txt

/DATA/sec2:
итого 4
-rw-rw-r-- 1 u1 sec2ro 4 ноя 18 15:31 s.txt

/DATA/sec3:
итого 300
-rwsr-xr-x 1 u1 u1 303960 ноя 18 15:30 nano
=== stat ===
  Файл: /DATA
  Размер: 4096          Блоков: 8          Блок В/В: 4096   directory
Устройство: 8/1 Инода: 524289      Ссылки: 5
Доступ: (2775/drwxrwsr-x)  Uid: (    0/    root)   Gid: ( 1007/ project)
Доступ:        2026-11-18 15:43:07.071842246 +0300
Модифицирован: 2026-11-18 15:30:22.137780414 +0300
Изменён:       2026-11-18 15:30:22.137780414 +0300
Создан:        2026-11-18 14:20:24.296087969 +0300
  Файл: /DATA/sec1
  Размер: 4096          Блоков: 8          Блок В/В: 4096   directory
Устройство: 8/1 Инода: 524290      Ссылки: 2
Доступ: (3777/drwxrwsrwt)  Uid: (    0/    root)   Gid: ( 1007/ project)
Доступ:        2026-11-18 15:20:11.082977011 +0300
Модифицирован: 2026-11-18 15:20:01.482282351 +0300
Изменён:       2026-11-18 15:20:01.482282351 +0300
Создан:        2026-11-18 15:18:45.897348130 +0300
  Файл: /DATA/sec2
  Размер: 4096          Блоков: 8          Блок В/В: 4096   directory
Устройство: 8/1 Инода: 524293      Ссылки: 2
Доступ: (2750/drwxr-s---)  Uid: ( 1002/      u1)   Gid: ( 1008/  sec2ro)
Доступ:        2026-11-18 15:32:12.819907770 +0300
Модифицирован: 2026-11-18 15:31:50.224858748 +0300
Изменён:       2026-11-18 15:31:50.224858748 +0300
Создан:        2026-11-18 15:20:53.815873379 +0300
  Файл: /DATA/sec3
  Размер: 4096          Блоков: 8          Блок В/В: 4096   directory
Устройство: 8/1 Инода: 524294      Ссылки: 2
Доступ: (2755/drwxr-sr-x)  Uid: (    0/    root)   Gid: ( 1007/ project)
Доступ:        2026-11-18 15:43:07.071842246 +0300
Модифицирован: 2026-11-18 15:30:22.157790201 +0300
Изменён:       2026-11-18 15:30:22.157790201 +0300
Создан:        2026-11-18 15:30:22.137780414 +0300
  Файл: /DATA/sec3/nano
  Размер: 303960        Блоков: 600        Блок В/В: 4096   regular file
Устройство: 8/1 Инода: 524295      Ссылки: 1
Доступ: (4755/-rwsr-xr-x)  Uid: ( 1002/      u1)   Gid: ( 1002/      u1)
Доступ:        2026-11-18 15:31:06.395426046 +0300
Модифицирован: 2026-11-18 15:30:22.161792159 +0300
Изменён:       2026-11-18 15:30:22.173798032 +0300
Создан:        2026-11-18 15:30:22.157790201 +0300
=== группы ===
project:x:1007:u1,u2,u3,sergey
sec2ro:x:1008:u4,u5
=== suid ===
/usr/bin/chfn
/usr/bin/pkexec
/usr/bin/mount
/usr/bin/umount
/usr/bin/ntfs-3g
/usr/bin/sudo
/usr/bin/su
/usr/bin/passwd
/usr/bin/chsh
/usr/bin/newgrp
/usr/bin/fusermount3
/usr/bin/gpasswd
```

## Часть 4. Аутентификация по ключам SSH

Ключ создан на хосте командой `ssh-keygen -t ed25519` (с парольной фразой). Закрытый ключ — `C:\Users\user\.ssh\id_ed25519`, открытый — `id_ed25519.pub`.

```
256 SHA256:IUf3lEZDFDLWvaLMR+Pa+mWvRiDOEBQMSGuMuWRt9s8 sergey@itmo
```

Изменённые параметры sshd:

```
PermitRootLogin no
PubkeyAuthentication yes
AuthorizedKeysFile .ssh/authorized_keys
PasswordAuthentication no
```


Проверки:

```powershell
ssh -p 2221 sergey@127.0.0.1                                # вход по ключу
ssh -p 2221 root@127.0.0.1                                  # отказ
```

![alt text](image-8.png)

![alt text](image-9.png)

## Часть 5. su, sudo, процессы, фоновый запуск

### sudo и su

```bash
usermod -aG sudo sergey
id; sudo -l; sudo id
su   ; pwd; echo $HOME; env | head
su - ; pwd; echo $HOME; env | head
```

![alt text](image-10.png)

`su` даёт оболочку root, но с окружением прежнего пользователя (`pwd`, `HOME`, `PATH` остаются прежними). `su -` — полноценный вход root: каталог `/root`, `HOME=/root`, чистое окружение. `sudo id` выполняет одну команду от root и спрашивает пароль вызывающего пользователя.

### /etc/sudoers.d/u1

```
u1 ALL=(root) /usr/bin/passwd [A-Za-z0-9]*, !/usr/bin/passwd root, !/usr/bin/passwd *root*
```

### Проверка ограничений

![alt text](image-14.png)

![alt text](image-13.png)

 Аргумент `root` в любой позиции блокируется запретом `*root*`, ключи вида `-d` не проходят шаблон `[A-Za-z0-9]*`.

### Цепочка PID–PPID

```bash
p=$$
while [ "$p" -ne 0 ]; do
    ps -o pid=,ppid=,user=,stat=,cmd= -p "$p" | cut -c1-110
    p=$(ps -o ppid= -p "$p" | tr -d ' ')
done
pstree -sp $$
```

```
5732    2863 sergey   Ss   /bin/bash --init-file /home/sergey/.vscode-server/cli/servers/Stable-8a14f0cc1b0
   2863    2846 sergey   Sl   /home/sergey/.vscode-server/cli/servers/Stable-8a14f0cc1b08d531eb83255ea3764ae22
   2846    2842 sergey   Sl   /home/sergey/.vscode-server/cli/servers/Stable-8a14f0cc1b08d531eb83255ea3764ae22
   2842    2789 sergey   S    sh /home/sergey/.vscode-server/cli/servers/Stable-8a14f0cc1b08d531eb83255ea3764a
   2789    2771 sergey   Sl   /home/sergey/.vscode-server/code-8a14f0cc1b08d531eb83255ea3764ae22aa932b5 comman
   2771    2770 sergey   Ss   sh
   2770    2761 sergey   S    sshd-session: sergey@notty
   2761     878 root     Ss   sshd-session: sergey [priv]
    878       1 root     Ss   sshd: /usr/sbin/sshd -D [listener] 0 of 10-100 startups
      1       0 root     Ss   /sbin/init
systemd(1)───sshd(878)───sshd-session(2761)───sshd-session(2770)───sh(2771)───code-8a14f0cc1b(2789)───sh(2842)───MainThread+
```

Цепочка: `bash(5732) → 2863 → 2846 → sh(2842) → code(2789) → sh(2771) → sshd-session sergey@notty(2770) → sshd-session [priv](2761) → sshd(878) → systemd(1)`. 


### Скрипт script32

```bash
#!/bin/bash
while true; do
    echo "$(date '+%F %T') PID=$$ PPID=$PPID" >> ~/script32.log
    sleep 2
done
```

Управление заданиями (`./script32 &`, `jobs`, `echo $!`, `fg`, `Ctrl+Z`, `bg`, `kill %1`):

![alt text](image-15.png)

### Эксперимент с SIGHUP

| Запуск | Действие | Процесс жив? | Файл пишется? |
|---|---|---|---|
| `./script32 &` | `exit` | жив | да |
| `./script32 &` | закрытие окна терминала | не жив | нет |
| `nohup ./script32 &` | `exit` / закрытие окна | жив | да |

SIGHUP посылается заданиям при закрытии или обрыве терминала; `nohup` заставляет процесс игнорировать этот сигнал. При обычном `exit` bash по умолчанию (`shopt huponexit` = off) заданиям SIGHUP не рассылает.

## Часть 6 (в задании — «Часть 7»). Аудит безопасности: script_passport_v3.sh

### Скрипт

```bash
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
OUT_FILE="$PASSPORT_DIR/inventory.txt"    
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

die() {                         
    local code=$1; shift
    echo "Ошибка: $*" >&2
    exit "$code"
}

cleanup() {                     # удаление временных файлов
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
```

### Сгенерированный отчёт (PASSPORT/inventory.txt)

```
===INVENTORY (format v3)===
===KERNEL name===
Linux
===KERNEL RELEASE===
6.12.107+deb13-amd64
===KERNEL ARCHITECTURE===
x86_64
===VERSION OS===
13
===CPU MODEL===
Intel(R) Core(TM) Ultra 7 155H
===CPU MHz===
2995.198
===LOGICAL CORES===
2
===CASH SIZE===
L1d cache:                               96 KiB (2 instances)
L1i cache:                               128 KiB (2 instances)
L2 cache:                                4 MiB (2 instances)
L3 cache:                                48 MiB (2 instances)
===MEMORY SIZE===
3,8Gi
===INFORMATION ABOUT MOTHERBOARD===
Oracle Corporation
VirtualBox
===INFORMATION ABOUT BIOS===
VirtualBox
12/01/2006
===INFORMATION ABOUT PCI===
00:00.0 Host bridge: Intel Corporation 440FX - 82441FX PMC [Natoma] (rev 02)
00:01.0 ISA bridge: Intel Corporation 82371SB PIIX3 ISA [Natoma/Triton II]
00:01.1 IDE interface: Intel Corporation 82371AB/EB/MB PIIX4 IDE (rev 01)
00:02.0 VGA compatible controller: VMware SVGA II Adapter
00:03.0 Ethernet controller: Intel Corporation 82540EM Gigabit Ethernet Controller (rev 02)
00:04.0 System peripheral: InnoTek Systemberatung GmbH VirtualBox Guest Service
00:05.0 Multimedia audio controller: Intel Corporation 82801AA AC'97 Audio Controller (rev 01)
00:06.0 USB controller: Apple Inc. KeyLargo/Intrepid USB
00:07.0 Bridge: Intel Corporation 82371AB/EB/MB PIIX4 ACPI (rev 08)
00:08.0 Ethernet controller: Intel Corporation 82540EM Gigabit Ethernet Controller (rev 02)
00:0b.0 USB controller: Intel Corporation 82801FB/FBM/FR/FW/FRW (ICH6 Family) USB2 EHCI Controller
00:0d.0 SATA controller: Intel Corporation 82801HM/HEM (ICH8M/ICH8M-E) SATA Controller [AHCI mode] (rev 02)
===Пользователи===
Пользователь: root
  UID: 0
  Группы: root
  Последний вход: Последний вход в систему:          12:59                               

Последние входы в систему:
  Смена пароля: Последний раз пароль был изменён				: ноя 17, 2026
Пользователь: sergey
  UID: 1000
  Группы: sergey sudo users project
  Последний вход: Последний вход в систему:          16:46                               

Последние входы в систему:
17:41 sudo[5852]:   sergey : TTY=pts/3 ; PWD=/home/sergey ; USER=root ; COMMAND=/usr/bin/chage -l root
17:41 sudo[5852]: pam_unix(sudo:session): session opened for user root(uid=0) by sergey(uid=1000)
17:41 sudo[5852]: pam_unix(sudo:session): session closed for user root
  Смена пароля: Последний раз пароль был изменён				: сен 14, 2026
Пользователь: NSG-1
  UID: 1001
  Группы: NSG-1 users
  Последний вход: Последний вход в систему:          ноя18/14:35                      

Последние входы в систему:
  Смена пароля: Последний раз пароль был изменён				: ноя 17, 2026
Пользователь: u1
  UID: 1002
  Группы: u1 project
  Последний вход: 
Последние входы в систему:
  Смена пароля: Последний раз пароль был изменён				: ноя 18, 2026
Пользователь: u2
  UID: 1003
  Группы: u2 project
  Последний вход: 
Последние входы в систему:
  Смена пароля: Последний раз пароль был изменён				: ноя 18, 2026
Пользователь: u3
  UID: 1004
  Группы: u3 project
  Последний вход: Последний вход в систему:          ноя18/12:52                      

Последние входы в систему:
  Смена пароля: Последний раз пароль был изменён				: ноя 18, 2026
Пользователь: u4
  UID: 1005
  Группы: u4 sec2ro
  Последний вход: 
Последние входы в систему:
  Смена пароля: Последний раз пароль был изменён				: ноя 18, 2026
Пользователь: u5
  UID: 1006
  Группы: u5 sec2ro
  Последний вход: 
Последние входы в систему:
  Смена пароля: Последний раз пароль был изменён				: ноя 18, 2026
===Параметры sshd===
Эффективные значения (sshd -T):
permitrootlogin no
port 22
logingracetime 30
maxauthtries 2
passwordauthentication no
pubkeyauthentication yes

Источник значений:
  permitrootlogin: задан явно (/etc/ssh/sshd_config:PermitRootLogin no)
  port: по умолчанию
  logingracetime: задан явно (/etc/ssh/sshd_config:LoginGraceTime 30)
  maxauthtries: задан явно (/etc/ssh/sshd_config:MaxAuthTries 2)
  passwordauthentication: задан явно (/etc/ssh/sshd_config:PasswordAuthentication no)
  pubkeyauthentication: задан явно (/etc/ssh/sshd_config:PubkeyAuthentication yes)
===Топ-5 процессов по памяти===
    PID    PPID USER     %MEM COMMAND
   3132    3099 sergey   10.8 /home/sergey/.vscode-server/cli/servers/Stable-8a14f0cc1b08d531eb83255ea3764ae22aa932b5/server/node --dns-result-order=ipv4first /home/sergey/.vscode-server/cli/servers/Stable-8a14f0cc1b08d531eb83255ea3764ae22aa932b5/server/out/bootstrap-fork --type=extensionHost --transformURIs --useHostProxy=false
   2067    1889 sergey    9.8 /usr/bin/gnome-shell
   2176    2032 sergey    4.6 /usr/bin/gnome-software --gapplication-service
   3158    3099 sergey    3.5 /home/sergey/.vscode-server/cli/servers/Stable-8a14f0cc1b08d531eb83255ea3764ae22aa932b5/server/node /home/sergey/.vscode-server/cli/servers/Stable-8a14f0cc1b08d531eb83255ea3764ae22aa932b5/server/out/bootstrap-fork --type=agentHost --logsPath /home/sergey/.vscode-server/data/logs/20261122T165814 --user-data-dir /home/sergey/.vscode-server/data --telemetry-level all
   2549    2067 sergey    3.1 /usr/libexec/mutter-x11-frames
===Подозрительные учётные записи===
Пустой пароль в /etc/shadow:
  не найдено
UID 0, кроме root:
  не найдено
===Файлы с suid===
-rwsr-xr-x root root /usr/bin/chfn
-rwsr-xr-x root root /usr/bin/chsh
-rwsr-xr-x root root /usr/bin/fusermount3
-rwsr-xr-x root root /usr/bin/gpasswd
-rwsr-xr-x root root /usr/bin/mount
-rwsr-xr-x root root /usr/bin/newgrp
-rwsr-xr-x root root /usr/bin/ntfs-3g
-rwsr-xr-x root root /usr/bin/passwd
-rwsr-xr-x root root /usr/bin/pkexec
-rwsr-xr-x root root /usr/bin/su
-rwsr-xr-x root root /usr/bin/sudo
-rwsr-xr-x root root /usr/bin/umount
-rwsr-xr-- root dip /usr/sbin/pppd

```

### Лог (PASSPORT/log/report.log)

```
Script was launched Вс 11 окт 2026 13:22:27 MSK
Script was launched Вс 11 окт 2026 13:27:10 MSK
Script was launched Вс 11 окт 2026 13:27:37 MSK
Script was launched Вс 11 окт 2026 13:47:12 MSK
Script was launched Пн 12 окт 2026 18:50:26 MSK
Script was launched Ср 14 окт 2026 12:20:01 MSK
Script was launched Ср 11 ноя 2026 08:49:16 MSK
Script was launched Вс 22 ноя 2026 17:41:21 MSK by sergey, report format v3

```


## Ответы на вопросы

## 1. Зачем парольная фраза и от чего она защищает

Парольная фраза шифрует **закрытый ключ** на диске. Защищает она от кражи самого файла `id_ed25519`: украденный ноутбук, копия профиля или резервной копии, вредоносная программа, прочитавшая каталог `.ssh`. Без фразы любой, кто получил файл, сразу входит на все серверы, где лежит ваш открытый ключ. С фразой злоумышленнику нужно ещё и подобрать её. Она не помогает, если ключ уже расшифрован и загружен в `ssh-agent`, а компьютер скомпрометирован, или если фразу перехватил кейлоггер.

## 2. Зачем отпечаток сервера при первом подключении

Клиент ещё не знает, действительно ли он подключился к нужному серверу, а не к подставному (атака «человек посередине»). Отпечаток — это хеш открытого ключа сервера, который можно сверить по другому каналу (например, командой `ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub` на самой ВМ). После подтверждения ключ записывается в `known_hosts`.

Если отпечаток потом изменится, ssh выведет большое предупреждение `REMOTE HOST IDENTIFICATION HAS CHANGED` и откажется подключаться. Причины бывают безобидные (переустановка ВМ, пересоздание ключей сервера) и опасные (подмена сервера). Сначала нужно выяснить причину, затем удалить старую запись: `ssh-keygen -R "[127.0.0.1]:2221"`. Так и сделает любой, кто пересоздаст ВМ на том же адресе и порту.

## 3. Одинаковые пароли и `/etc/shadow`

Понять нельзя. Для каждого пароля при хешировании добавляется случайная **соль**, поэтому у одинаковых паролей разные хеши (разные поля после `$y$j9T$`). Сравнением строк не определить, совпадают пароли или нет. Только проверкой самого пароля.

## 4. Атрибуты прав

| Атрибут | Название | Для файла | Для каталога |
|---|---|---|---|
| `r` | read | читать содержимое | просматривать список имён (`ls`) |
| `w` | write | изменять содержимое | создавать, удалять, переименовывать записи в каталоге |
| `x` | execute | запускать как программу | входить в каталог (`cd`), обращаться к файлам внутри по имени |
| suid (`s` у владельца) | set user ID | процесс работает с правами **владельца файла** | не действует (в Linux игнорируется) |
| sgid (`s` у группы) | set group ID | процесс работает с правами **группы файла** | новые файлы и каталоги внутри наследуют группу каталога |
| sticky (`t`) | sticky bit | в современных Linux не используется | удалять и переименовывать файлы может только их владелец, владелец каталога и root |

## 5. Права на каталог и sticky bit

Каталог — это таблица соответствия «имя → файл». Удаление файла меняет **эту таблицу**, а не содержимое файла, поэтому нужны права `w` и `x` на каталог. Права на сам файл не важны (файл можно удалить, даже если он только для чтения).

Sticky bit добавляет ограничение: в каталоге с `t` (`drwxrwxrwt`) удалить или переименовать запись может только владелец файла, владелец каталога или root, даже если у остальных есть `w` на каталог. Так устроен `/tmp`, и так же работает `/DATA/sec1`.

## 6. ACL

Все права пользователю `u4` на файл, без смены владельца и групп:

```bash
setfacl -m u:u4:rwx /путь/к/файлу
getfacl /путь/к/файлу
```

(нужен пакет `acl`). Задание 3 из Части 3 (`/DATA/sec2`: u1 читает и пишет, u4 и u5 только читают, остальные ничего) через ACL, без дополнительной группы:

```bash
mkdir /DATA/sec2
chown u1: /DATA/sec2
chmod 700 /DATA/sec2                                   # остальные: ничего
setfacl -m u:u4:rx,u:u5:rx /DATA/sec2                  # u4 и u5: чтение
setfacl -d -m u:u1:rwx,u:u4:rx,u:u5:rx /DATA/sec2      # то же для новых файлов
getfacl /DATA/sec2
```

Ключ `-d` задаёт ACL по умолчанию для будущих файлов внутри каталога. Преимущество ACL в том, что не нужна группа `sec2ro`. Недостаток в том, что права видны не по `ls -l`, а только по `getfacl` (в `ls -l` у такого каталога появляется `+`).

## 7. `su`, `su -`, `sudo`

- `su` — переключиться на root с вводом **пароля root**, оболочка остаётся с окружением прежнего пользователя.
- `su -` — полный вход root: каталог `/root`, `HOME=/root`, чистое окружение и `PATH` root.
- `sudo команда` — выполнить **одну** команду от root, спросив **пароль вызывающего пользователя**, если он разрешён в sudoers.

Для повседневной работы рекомендуют `sudo`, потому что:
- пароль root не нужно знать и раздавать всем администраторам, а отозвать доступ можно, убрав пользователя из группы `sudo`;
- каждая команда записывается в журнал вместе с именем того, кто её запустил;
- правила можно ограничить конкретными командами (как для u1);
- нет долгой сессии с полными правами, поэтому меньше риск ошибки.

## 8. Обход ограничения sudo (Часть 5, блок А)

[ВСТАВИТЬ: ваш результат под `u1`.] Ожидаемый результат: обойти не удалось. `sudo passwd root` и `sudo ls /root` получают `Sorry, user u1 is not allowed to execute ...`. `sudo passwd u2 root` блокируется запретом `*root*`. `sudo passwd -d u2` не проходит шаблон `[A-Za-z0-9]*`, а `sudo passwd u2 u3` правило пропускает, но `passwd` отвечает `too many arguments`. Проверять нужно именно под `u1`: у `sergey` есть полный sudo.

**Почему подстановочные знаки в sudoers опасны.** Символ `*` в sudoers совпадает с **любой** строкой, включая пробелы и косые черты, поэтому правило с `*` разрешает больше, чем подразумевал автор: лишние аргументы, ключи и пути (`passwd u2 root`, пути вида `/etc/../etc/shadow`). Запреты (`!`) хрупки: их часто обходят другими формами записи. Надёжнее перечислять точные команды или использовать небольшой скрипт-обёртку с проверкой аргументов.

## 9. SIGTERM и SIGKILL

SIGTERM (15) — просьба завершиться: процесс может её **перехватить**, закрыть файлы, удалить временные данные или даже проигнорировать. SIGKILL (9) — принудительное уничтожение ядром, процесс его **перехватить и проигнорировать не может** и не успевает ничего очистить. Сначала посылают TERM, и KILL только если процесс не реагирует.

## 10. `&`, SIGHUP, `nohup` и PPID

Процесс с `&` остаётся привязанным к терминалу. Когда терминал закрывается или обрывается, bash посылает заданиям SIGHUP, и они завершаются. При обычном `exit` bash по умолчанию (`huponexit off`) этого не делает, поэтому результат зависит от способа закрытия сессии.

`nohup` запускает процесс с игнорированием SIGHUP (обработчик «игнорировать» наследуется при запуске программы) и перенаправляет вывод в `nohup.out`, поэтому процесс не реагирует на закрытие терминала.

PPID другой потому, что родитель, то есть `bash` закрытой сессии, завершился. Процесс стал сиротой, и его усыновил `systemd` (PID 1) или `systemd --user`. Значение `$PPID`, записанное скриптом в лог при старте, остаётся прежним, реальный PPID смотрят через `ps`.

## 11. Зомби-процесс

Зомби (состояние `Z`, `defunct`) — это завершившийся процесс, чей родитель ещё не прочитал код возврата (`wait()`). От процесса остаётся только запись в таблице процессов: ни памяти, ни CPU он не использует, но занимает PID.

`kill -9` не поможет: процесс уже мёртв, убивать нечего. Убрать зомби может только родитель, вызвав `wait()`. Если родитель завис, его завершают (`kill` родителя). Тогда осиротевших зомби подбирает `systemd` и сразу убирает из таблицы.

## 12. `sshd -T` и `grep` по `sshd_config`

`sshd -T` показывает **итоговую конфигурацию**, которую применяет sshd: с учётом `Include`, файлов из `sshd_config.d/`, значений по умолчанию и правила «побеждает первое найденное значение». `grep` показывает только то, что написано в файле, включая закомментированные строки.

Пример: параметра `LoginGraceTime` в файле может не быть (или он закомментирован `#LoginGraceTime 2m`), `grep` ничего не найдёт, а `sshd -T` покажет `logingracetime 120`. Другой случай: в `sshd_config` стоит `PasswordAuthentication yes`, а файл в `sshd_config.d/` с этим параметром обрабатывается раньше и задаёт `no`; `sshd -T` покажет `no`. В Debian у `permitrootlogin` по умолчанию `prohibit-password`, хотя в файле стоит закомментированная строка.

## 13. Файл root с suid

Любой пользователь, запустивший такой файл, получает процесс с правами **root**. Если это редактор, интерпретатор или другая программа, умеющая читать, писать файлы или запускать команды (например, копия `nano`, `vim` с `:!sh`), она даёт полный контроль над системой. Можно изменить `/etc/shadow`, `/etc/passwd`, `/etc/sudoers`, создать учётную запись с UID 0 или запустить оболочку root. Поэтому suid-root допустим только у маленьких специальных программ вроде `passwd`, которые строго проверяют, что именно разрешено делать пользователю. В Части 3 владельцем suid-копии `nano` был `u1`, поэтому ущерб ограничен возможностями этого пользователя.
