# ПРАКТИЧЕСКАЯ РАБОТА №5

## Основы контейнеризации в Linux: Docker

|                    |                                                                    |
|--------------------|--------------------------------------------------------------------|
| **Выполнил**       | `Некрасов Сергей Геннадьевич`                                      |
| **Группа**         | `К3121`                                                            |
| **Проверил**       | `Береснев А.Д.`                                                    |

**Цель работы.** Получить практические навыки работы с Docker: установить Docker Engine, запускать контейнеры и управлять ими, понять различие образа и контейнера, собрать собственный образ из Dockerfile, подключить к контейнерам хранилище и сеть, развернуть связку WordPress + MySQL, доработать скрипт инвентаризации до версии v5.

---

# Артефакты выполнения

## Часть 1. Установка и проверка Docker

### 1.1. Проверка пакетов и службы

```bash
apt policy docker-ce | head -5
dpkg -l | grep -E 'docker|containerd'
systemctl status docker --no-pager | head -5
```

Установлены пакеты из официального репозитория Docker (суффикс версии `~debian.13~trixie`):

| Пакет | Версия |
|---|---|
| docker-ce | 5:29.9.1-1~debian.13~trixie |
| docker-ce-cli | 5:29.9.1-1~debian.13~trixie |
| containerd.io | 2.4.2-2~debian.13~trixie |
| docker-buildx-plugin | 0.38.0-1~debian.13~trixie |
| docker-compose-plugin | 5.6.0-1~debian.13~trixie |

Служба `docker` активна (`Active: active (running)`).

```text
● docker.service - Docker Application Container Engine
     Loaded: loaded (/usr/lib/systemd/system/docker.service; enabled; preset: enabled)
     Active: active (running) since Sun 2026-12-20 14:13:39 MSK; 2min 1s ago
 Invocation: 89fb6f0d85be45a7a98d114c2b231cab
TriggeredBy: ● docker.socket
```

### 1.2. Тестовый контейнер hello-world

```bash
docker run hello-world
```

```text
Unable to find image 'hello-world:latest' locally
latest: Pulling from library/hello-world
4f55086f7dd0: Pull complete
d5e71e642bf5: Download complete
Digest: sha256:8c1bdbe92e92a6c632bd8ece95b3547a40c7607df1e44fd91f649a030a4abdd1
Status: Downloaded newer image for hello-world:latest

Hello from Docker!
This message shows that your installation appears to be working correctly.
...
```

**Какие шаги выполнил Docker:**

1. Клиент `docker` связался с демоном `dockerd` через сокет `/var/run/docker.sock`.
2. Демон не нашёл образ `hello-world` локально и скачал его из Docker Hub.
3. Демон создал из образа контейнер и запустил в нём исполняемый файл, который выводит приветствие.
4. Демон передал вывод клиенту, а клиент показал его в терминале. После этого контейнер завершился (состояние `Exited`).

### 1.3. Версия и сводная информация

```bash
docker version
docker system info | grep -E 'Server Version|Storage Driver|Containers:|Images:'
```

```text
Version:           29.9.1
```

```text
 Containers: 2
 Images: 20
 Server Version: 29.9.1
 Storage Driver: overlayfs
```

---

## Часть 2. Первые контейнеры

### 2.1. Образы

```bash
docker pull nginx
docker pull ubuntu
docker images
```

```text
IMAGE                                   ID             DISK USAGE   CONTENT SIZE   EXTRA
club-demo:1.0                           74e9028f34e7        189MB         45.7MB        
goharbor/harbor-core:v2.14.0            0ce3d295ff74        274MB         65.2MB        
goharbor/harbor-db:v2.14.0              1d49b4b5c8c0        396MB          108MB        
goharbor/harbor-jobservice:v2.14.0      c31385fbb17c        259MB         74.8MB        
goharbor/harbor-log:v2.14.0             b65eb5e9d361        227MB         56.1MB        
goharbor/harbor-portal:v2.14.0          acfd27abbe0a        220MB         53.5MB        
goharbor/harbor-registryctl:v2.14.0     c5280fadd198        237MB         69.2MB        
goharbor/nginx-photon:v2.14.0           577d0bf214d8        209MB         51.3MB        
goharbor/prepare:v2.14.0                23f9bcbc86e6        313MB          100MB        
goharbor/redis-photon:v2.14.0           f4fd0341c992        233MB         60.7MB        
goharbor/registry-photon:v2.14.0        b20f12d92b0f        124MB         33.5MB        
goharbor/trivy-adapter-photon:v2.14.0   ac04556fe3c2        526MB          130MB        
hello-world:latest                      8c1bdbe92e92       25.9kB         9.49kB        
my-ubuntu:1.0                           9ac551bde0a4        121MB         30.4MB        
mysql:8.0                               7dcddc01f13b        1.1GB          249MB    U   
nginx:latest                            d7651a0bea49        244MB         66.9MB        
redis:7.4-alpine                        858f009f9709       57.8MB         16.7MB        
ubuntu:latest                           a8417def3fc3        163MB         45.9MB        
wordpress:6.8-php8.3-apache             30bff39330d1       1.06GB          272MB    U 
```

Оба образа имеют тег `latest`. Образ `ubuntu` намного меньше `nginx`: это почти чистая система без приложения, а в `nginx` входят веб-сервер и его зависимости.

### 2.2. Жизненный цикл контейнера: created → running → exited

```bash
docker create --name web1 nginx
docker ps
docker ps -a
docker start web1
docker ps
docker stop web1
docker ps -a
```

```text
root@Debian:~# docker ps
CONTAINER ID   IMAGE     COMMAND   CREATED   STATUS    PORTS     NAMES

root@Debian:~# docker ps -a
CONTAINER ID   IMAGE                         COMMAND                  CREATED          STATUS                       PORTS                                     NAMES
96388581805a   nginx                         "/docker-entrypoint.…"   25 seconds ago   Created                                                                web1
6b2150699256   wordpress:6.8-php8.3-apache   "docker-entrypoint.s…"   22 hours ago     Exited (255) 5 minutes ago   0.0.0.0:8080->80/tcp, [::]:8080->80/tcp   wp_web
97e70d723f3d   mysql:8.0                     "docker-entrypoint.s…"   22 hours ago     Exited (255) 5 minutes ago   3306/tcp, 33060/tcp                       wp_db
```

```text
root@Debian:~# docker ps
CONTAINER ID   IMAGE     COMMAND                  CREATED              STATUS         PORTS     NAMES
96388581805a   nginx     "/docker-entrypoint.…"   About a minute ago   Up 5 seconds   80/tcp    web1
```

```text
root@Debian:~# docker ps -a
CONTAINER ID   IMAGE                         COMMAND                  CREATED         STATUS                       PORTS                                     NAMES
96388581805a   nginx                         "/docker-entrypoint.…"   2 minutes ago   Exited (0) 49 seconds ago                                              web1
6b2150699256   wordpress:6.8-php8.3-apache   "docker-entrypoint.s…"   22 hours ago    Exited (255) 7 minutes ago   0.0.0.0:8080->80/tcp, [::]:8080->80/tcp   wp_web
97e70d723f3d   mysql:8.0                     "docker-entrypoint.s…"   22 hours ago    Exited (255) 7 minutes ago   3306/tcp, 33060/tcp                       wp_db
```

**Чем `docker create` отличается от `docker run`.** `create` только создаёт контейнер из образа (добавляет изменяемый слой и настройки) и не запускает процесс. `run` выполняет всё сразу: при необходимости скачивает образ, создаёт контейнер и запускает его.

### 2.3. Разные способы запуска

```bash
docker run -d --name web2 nginx
docker run -it --name u1 ubuntu bash
docker run --rm ubuntu echo "Hello, Docker!"
docker run -d --name web3 --memory=256m --cpus=0.5 nginx
docker ps -a
```

| Ключ | Смысл |
|---|---|
| `-d` | запуск в фоне (detached) |
| `-i` | держать стандартный ввод открытым |
| `-t` | выделить псевдотерминал |
| `--name` | задать имя контейнера |
| `--rm` | удалить контейнер после завершения |
| `--memory=256m` | ограничение оперативной памяти |
| `--cpus=0.5` | ограничение процессорного времени (полядра) |

```text
root@Debian:~# docker ps -a
CONTAINER ID   IMAGE                         COMMAND                  CREATED          STATUS                        PORTS                                     NAMES
df4484f6b9b8   nginx                         "/docker-entrypoint.…"   16 seconds ago   Up 13 seconds                 80/tcp                                    web3
b6f7eb62378c   ubuntu                        "bash"                   50 seconds ago   Exited (127) 15 seconds ago                                             u1
4f957e2c1773   nginx                         "/docker-entrypoint.…"   50 seconds ago   Up 48 seconds                 80/tcp                                    web2
96388581805a   nginx                         "/docker-entrypoint.…"   5 minutes ago    Exited (0) 4 minutes ago                                                web1
6b2150699256   wordpress:6.8-php8.3-apache   "docker-entrypoint.s…"   22 hours ago     Exited (255) 11 minutes ago   0.0.0.0:8080->80/tcp, [::]:8080->80/tcp   wp_web
97e70d723f3d   mysql:8.0                     "docker-entrypoint.s…"   22 hours ago     Exited (255) 11 minutes ago   3306/tcp, 33060/tcp                       wp_db

```

Контейнер `u1` после `exit` остановился, потому что контейнер живёт, пока жив его главный процесс (`bash`). Контейнеры `web2` и `web3` продолжают работать, так как главный процесс `nginx` не завершается.

### 2.4. Процесс контейнера на хосте: два PID

```bash
docker logs web2
docker top web2
ps -ef | grep '[n]ginx'
docker inspect -f '{{.State.Pid}}' web2
grep NSpid /proc/<PID>/status
pstree -sp <PID>
```

```text
root@Debian:~# docker top web2
UID                 PID                 PPID                C                   STIME               TTY                 TIME                CMD
root                4130                4106                0                   14:23               ?                   00:00:00            nginx: master process nginx -g daemon off;
tss                 4186                4130                0                   14:23               ?                   00:00:00            nginx: worker process
tss                 4187                4130                0                   14:23               ?                   00:00:00            nginx: worker process
```

```text
root@Debian:~# ps -ef | grep '[n]ginx'
root        4130    4106  0 14:23 ?        00:00:00 nginx: master process nginx -g daemon off;
tss         4186    4130  0 14:23 ?        00:00:00 nginx: worker process
tss         4187    4130  0 14:23 ?        00:00:00 nginx: worker process
root        4514    4491  0 14:24 ?        00:00:00 nginx: master process nginx -g daemon off;
tss         4564    4514  0 14:24 ?        00:00:00 nginx: worker process
tss         4565    4514  0 14:24 ?        00:00:00 nginx: worker process
```

```text
root@Debian:~# docker inspect -f '{{.State.Pid}}' web2
4130
```

```text
root@Debian:~# grep NSpid /proc/4130/status
NSpid:  4130    1
```

```text
root@Debian:~# pstree -sp 4130
systemd(1)───containerd-shim(4106)───nginx(4130)─┬─nginx(4186)
                                                 └─nginx(4187)
```

**Объяснение.** Процесс контейнера — обычный процесс общего ядра хоста, запущенный в собственном пространстве имён PID. Внутри этого пространства он считает себя первым (PID 1), потому что видит только свои процессы. Хост находится в корневом пространстве имён и видит все процессы, поэтому он видит и этот, но под своим номером. Значения PID в `docker top`, `ps -ef` и `docker inspect` совпадают, так как все они показывают номер в пространстве имён хоста.

### 2.5. Выполнение команд внутри контейнера

```bash
docker exec web2 ls /
docker exec -it web2 bash
```

```text
root@Debian:~# docker exec web2 ls /
bin
boot
dev
docker-entrypoint.d
docker-entrypoint.sh
etc
home
lib
lib64
media
mnt
opt
proc
root
run
sbin
srv
sys
tmp
usr
var
```

`docker exec` выполняет команду в уже работающем контейнере. Выход из `exec -it ... bash` через `exit` завершает только эту оболочку, а контейнер продолжает работать.

### 2.6. Статистика и свойства контейнера

```bash
docker stats --no-stream
docker inspect -f '{{.NetworkSettings.Networks.bridge.IPAddress}}' web3
docker inspect -f '{{.HostConfig.Memory}}' web3
docker inspect -f '{{.HostConfig.NanoCpus}}' web3
docker inspect web3 | grep -E '"Memory"|"NanoCpus"|"IPAddress"'
```

> В Docker 29 поле `NetworkSettings.IPAddress` отсутствует, поэтому IP-адрес берётся из раздела конкретной сети (`Networks.bridge.IPAddress`).

```text
root@Debian:~# docker stats --no-stream
CONTAINER ID   NAME      CPU %     MEM USAGE / LIMIT    MEM %     NET I/O         BLOCK I/O        PIDS
df4484f6b9b8   web3      0.00%     3.348MiB / 256MiB    1.31%     3.44kB / 126B   0B / 12.3kB      3
4f957e2c1773   web2      0.00%     4.945MiB / 3.83GiB   0.13%     4.1kB / 126B    1.7MB / 16.4kB   3
```

```text
root@Debian:~# docker inspect -f '{{.HostConfig.Memory}}' web3
docker inspect -f '{{.HostConfig.NanoCpus}}' web3
268435456
500000000
```

### 2.7. Уборка

```bash
hostname
docker ps -a
docker rm -f $(docker ps -aq)
docker ps -a
```

Перед очисткой проверено, что команда выполняется на своей учебной ВМ (`hostname`) и что в `docker ps -a` только собственные контейнеры.

```text
root@Debian:~# docker ps -a
CONTAINER ID   IMAGE                         COMMAND                  CREATED          STATUS                        PORTS                                     NAMES
df4484f6b9b8   nginx                         "/docker-entrypoint.…"   6 minutes ago    Up 6 minutes                  80/tcp                                    web3
b6f7eb62378c   ubuntu                        "bash"                   6 minutes ago    Exited (127) 6 minutes ago                                              u1
4f957e2c1773   nginx                         "/docker-entrypoint.…"   6 minutes ago    Up 6 minutes                  80/tcp                                    web2
96388581805a   nginx                         "/docker-entrypoint.…"   11 minutes ago   Exited (0) 9 minutes ago                                                web1
6b2150699256   wordpress:6.8-php8.3-apache   "docker-entrypoint.s…"   22 hours ago     Exited (255) 16 minutes ago   0.0.0.0:8080->80/tcp, [::]:8080->80/tcp   wp_web
97e70d723f3d   mysql:8.0                     "docker-entrypoint.s…"   22 hours ago     Exited (255) 16 minutes ago   3306/tcp, 33060/tcp                       wp_db

root@Debian:~# docker ps -a
CONTAINER ID   IMAGE     COMMAND   CREATED   STATUS    PORTS     NAMES
```

### 2.8. Однострочник с подтверждением

```bash
read -rp "Type I AM SURE to delete ALL containers: " a; if [ "$a" = "I AM SURE" ]; then docker ps -aq | xargs -r docker rm -f; else echo "CANCELED"; fi
```

Разбор: `read -rp` выводит приглашение и сохраняет ввод в переменную `a`; `[ "$a" = "I AM SURE" ]` сравнивает строку точно (кавычки нужны, чтобы пробелы во вводе не ломали проверку); `xargs -r` не запускает `docker rm -f`, если список ID пуст, поэтому при отсутствии контейнеров ошибки нет.

---

## Часть 3. Образ и контейнер: commit и Dockerfile

### 3.1. Изменение контейнера и docker diff

```bash
docker run -dit --name base ubuntu
docker exec -it base bash
# внутри контейнера:
apt-get update && apt-get install -y nano
exit

docker diff base | head -20
docker diff base | grep /usr/bin/nano
```

```text
root@Debian:~# docker diff base | head -20
C /usr
C /usr/share
C /usr/share/doc-base
A /usr/share/doc-base/nano.nano
A /usr/share/doc-base/nano.nano-faq
C /usr/share/doc
A /usr/share/doc/nano
A /usr/share/doc/nano/changelog.Debian.gz
A /usr/share/doc/nano/copyright
A /usr/share/doc/nano/examples
C /usr/share/lintian
C /usr/share/lintian/overrides
A /usr/share/lintian/overrides/nano
C /usr/share/info
A /usr/share/info/nano.info.gz
A /usr/share/nano
A /usr/share/nano/patch.nanorc
A /usr/share/nano/xml.nanorc
A /usr/share/nano/email.nanorc
A /usr/share/nano/html.nanorc
```

Значение букв: `A` (added) — файл или каталог добавлен, `C` (changed) — изменён, `D` (deleted) — удалён. Строка `A /usr/bin/nano` показывает, что файл `nano` добавлен в контейнер.

### 3.2. Проверка nano в исходном образе

```bash
docker run --rm ubuntu which nano
echo $?
```

```text
root@Debian:~# docker run --rm ubuntu which nano
root@Debian:~# echo $?
1
```

Образ `ubuntu` не изменился: он состоит из слоёв только для чтения, а установка записана в изменяемый слой контейнера `base`.

### 3.3. Образ через commit

```bash
docker commit base my_ubuntu_nano
docker images
docker image history my_ubuntu_nano
docker run --rm my_ubuntu_nano which nano
docker rm -f base
docker run --rm my_ubuntu_nano which nano
```

```text
root@Debian:~# docker images
                                                                                                                        i Info →   U  In Use
IMAGE                                   ID             DISK USAGE   CONTENT SIZE   EXTRA
club-demo:1.0                           74e9028f34e7        189MB         45.7MB        
goharbor/harbor-core:v2.14.0            0ce3d295ff74        274MB         65.2MB        
goharbor/harbor-db:v2.14.0              1d49b4b5c8c0        396MB          108MB        
goharbor/harbor-jobservice:v2.14.0      c31385fbb17c        259MB         74.8MB        
goharbor/harbor-log:v2.14.0             b65eb5e9d361        227MB         56.1MB        
goharbor/harbor-portal:v2.14.0          acfd27abbe0a        220MB         53.5MB        
goharbor/harbor-registryctl:v2.14.0     c5280fadd198        237MB         69.2MB        
goharbor/nginx-photon:v2.14.0           577d0bf214d8        209MB         51.3MB        
goharbor/prepare:v2.14.0                23f9bcbc86e6        313MB          100MB        
goharbor/redis-photon:v2.14.0           f4fd0341c992        233MB         60.7MB        
goharbor/registry-photon:v2.14.0        b20f12d92b0f        124MB         33.5MB        
goharbor/trivy-adapter-photon:v2.14.0   ac04556fe3c2        526MB          130MB        
hello-world:latest                      8c1bdbe92e92       25.9kB         9.49kB        
my-ubuntu:1.0                           9ac551bde0a4        121MB         30.4MB        
my_ubuntu_nano:latest                   3c3cbbb91d12        242MB         76.2MB        
mysql:8.0                               7dcddc01f13b        1.1GB          249MB        
nginx:latest                            d7651a0bea49        244MB         66.9MB        
redis:7.4-alpine                        858f009f9709       57.8MB         16.7MB        
ubuntu:latest                           a8417def3fc3        163MB         45.9MB    U   
wordpress:6.8-php8.3-apache             30bff39330d1       1.06GB          272MB   
```

```text
root@Debian:~# docker image history my_ubuntu_nano
IMAGE          CREATED          CREATED BY                                      SIZE      COMMENT
3c3cbbb91d12   41 seconds ago   /bin/bash                                       48.5MB    
a8417def3fc3   3 weeks ago      umoci raw add-layer --image /home/buildd/roc…   12.3kB    Add rock control metadata
<missing>      3 weeks ago      umoci config --image /home/buildd/rockcraft-…   0B        Set annotations
<missing>      3 weeks ago      umoci config --image /home/buildd/rockcraft-…   0B        Set labels
<missing>      3 weeks ago      umoci config --image /home/buildd/rockcraft-…   0B        Set default PATH for bare-based rock
<missing>      3 weeks ago      umoci config --image /home/buildd/rockcraft-…   0B        Set default commands
<missing>      3 weeks ago      umoci config --image /home/buildd/rockcraft-…   0B        Set entrypoint
<missing>      3 weeks ago      umoci raw add-layer --image /home/buildd/roc…   117MB  
```

```text
root@Debian:~# docker run --rm my_ubuntu_nano which nano
/usr/bin/nano
root@Debian:~# docker rm -f base
base
root@Debian:~# docker run --rm my_ubuntu_nano which nano
/usr/bin/nano
```

`nano` остался после удаления `base`, потому что слой с ним стал частью образа `my_ubuntu_nano`. Удаление контейнера стирает только его изменяемый слой.

### 3.4. Dockerfile

Файл `~/my-ubuntu/Dockerfile`:

```dockerfile
FROM ubuntu:24.04
RUN apt-get update && apt-get install -y nano iputils-ping && rm -rf /var/lib/apt/lists/*
CMD ["/bin/bash"]
```

| Инструкция | Назначение |
|---|---|
| `FROM ubuntu:24.04` | базовый образ с закреплённой версией (не `latest`) |
| `RUN ...` | все шаги в одной инструкции, чтобы создать один слой; кеш apt удаляется в том же слое |
| `CMD ["/bin/bash"]` | команда по умолчанию |

```bash
cd ~/my-ubuntu
docker build -t my-ubuntu:1.0 .
docker run --rm my-ubuntu:1.0 which nano
docker run --rm my-ubuntu:1.0 ping -c 2 127.0.0.1
```

```text
root@Debian:~/my-ubuntu# docker build -t my-ubuntu:1.0 .
[+] Building 1.6s (6/6) FINISHED                                                                                             docker:default
 => [internal] load build definition from Dockerfile                                                                                   0.0s
 => => transferring dockerfile: 163B                                                                                                   0.0s
 => [internal] load metadata for docker.io/library/ubuntu:24.04                                                                        0.9s
 => [internal] load .dockerignore                                                                                                      0.0s
 => => transferring context: 2B                                                                                                        0.0s
 => [1/2] FROM docker.io/library/ubuntu:24.04@sha256:b70dd3c4c01054b2d52f59986b17a9b070612a0a8eee1bc8a8dde885bd120e18                  0.1s
 => => resolve docker.io/library/ubuntu:24.04@sha256:b70dd3c4c01054b2d52f59986b17a9b070612a0a8eee1bc8a8dde885bd120e18                  0.1s
 => CACHED [2/2] RUN apt-get update && apt-get install -y nano iputils-ping && rm -rf /var/lib/apt/lists/*                             0.0s
 => exporting to image                                                                                                                 0.3s
 => => exporting layers                                                                                                                0.0s
 => => exporting manifest sha256:9ba03664ec0f94bcee0d51f7bee314dea15dadc9bd5457d8c06870c12ef4bcf8                                      0.0s
 => => exporting config sha256:371789cec9b9a5960ee377902dea1883908a5ca668c0c121a6e298a4839a132a                                        0.0s
 => => exporting attestation manifest sha256:86efad6ddca65adba5460221dd40152661929132a958c3ccab0d97db591a6b9c                          0.1s
 => => exporting manifest list sha256:de1c59e2ce04cf19339b65dd31bfd966880b0450844c25c38410ffebfa3a318a                                 0.0s
 => => naming to docker.io/library/my-ubuntu:1.0                                                                                       0.0s
 => => unpacking to docker.io/library/my-ubuntu:1.0                                                                                    0.0s
```

```text
root@Debian:~/my-ubuntu# docker run --rm my-ubuntu:1.0 which nano
/usr/bin/nano

root@Debian:~/my-ubuntu# docker run --rm my-ubuntu:1.0 ping -c 2 127.0.0.1
PING 127.0.0.1 (127.0.0.1) 56(84) bytes of data.
64 bytes from 127.0.0.1: icmp_seq=1 ttl=64 time=0.028 ms
64 bytes from 127.0.0.1: icmp_seq=2 ttl=64 time=0.136 ms

--- 127.0.0.1 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1021ms
rtt min/avg/max/mdev = 0.028/0.082/0.136/0.054 ms
```

### 3.5. Сравнение образов

```bash
docker images
docker image history my_ubuntu_nano
docker image history my-ubuntu:1.0
docker run --rm ubuntu cat /etc/os-release | head -3
docker run --rm my-ubuntu:1.0 cat /etc/os-release | head -3
```

```text
my-ubuntu:1.0                           de1c59e2ce04        121MB         30.4MB        
my_ubuntu_nano:latest                   3c3cbbb91d12        242MB         76.2MB
```

```text
root@Debian:~# docker image history my_ubuntu_nano
IMAGE          CREATED         CREATED BY                                      SIZE      COMMENT
3c3cbbb91d12   5 minutes ago   /bin/bash                                       48.5MB    
a8417def3fc3   3 weeks ago     umoci raw add-layer --image /home/buildd/roc…   12.3kB    Add rock control metadata
<missing>      3 weeks ago     umoci config --image /home/buildd/rockcraft-…   0B        Set annotations
<missing>      3 weeks ago     umoci config --image /home/buildd/rockcraft-…   0B        Set labels
<missing>      3 weeks ago     umoci config --image /home/buildd/rockcraft-…   0B        Set default PATH for bare-based rock
<missing>      3 weeks ago     umoci config --image /home/buildd/rockcraft-…   0B        Set default commands
<missing>      3 weeks ago     umoci config --image /home/buildd/rockcraft-…   0B        Set entrypoint
<missing>      3 weeks ago     umoci raw add-layer --image /home/buildd/roc…   117MB
```

```text
root@Debian:~# docker image history my-ubuntu:1.0
IMAGE          CREATED        CREATED BY                                      SIZE      COMMENT
de1c59e2ce04   23 hours ago   CMD ["/bin/bash"]                               0B        buildkit.dockerfile.v0
<missing>      23 hours ago   RUN /bin/sh -c apt-get update && apt-get ins…   2.45MB    buildkit.dockerfile.v0
<missing>      5 days ago     /bin/sh -c #(nop)  CMD ["/bin/bash"]            0B        
<missing>      5 days ago     /bin/sh -c #(nop) ADD file:386e8095830c34a79…   87.7MB    
<missing>      5 days ago     /bin/sh -c #(nop)  LABEL org.opencontainers.…   0B        
<missing>      5 days ago     /bin/sh -c #(nop)  ARG LAUNCHPAD_BUILD_ARCH     0B        
<missing>      5 days ago     /bin/sh -c #(nop)  ARG RELEASE                  0B 
```

| | `my_ubuntu_nano` (commit) | `my-ubuntu:1.0` (Dockerfile) |
|---|---|---|
| Размер | `242MB` | `121MB` |
| Слои | верхний слой от `commit`, шаги не видны | в колонке `CREATED BY` видны инструкции `RUN ...`, `CMD ...` |
| Кеш apt | остаётся в образе | удалён в том же слое |
| Воспроизводимость | нет | да, пересборка из того же файла |
| База | `ubuntu:latest` на момент запуска | `ubuntu:24.04` |

Как понять, как образ был получен: в образе из Dockerfile история слоёв содержит исходные инструкции, а в образе из `commit` нет понятных шагов, только факт фиксации контейнера. Часть разницы в размерах может объясняться разными базовыми версиями Ubuntu (`latest` и `24.04`).

### 3.6. Уборка

```bash
docker rmi my_ubuntu_nano
docker images
```

```text
root@Debian:~# docker images
                                                                                                                        i Info →   U  In Use
IMAGE                                   ID             DISK USAGE   CONTENT SIZE   EXTRA
club-demo:1.0                           74e9028f34e7        189MB         45.7MB        
goharbor/harbor-core:v2.14.0            0ce3d295ff74        274MB         65.2MB        
goharbor/harbor-db:v2.14.0              1d49b4b5c8c0        396MB          108MB        
goharbor/harbor-jobservice:v2.14.0      c31385fbb17c        259MB         74.8MB        
goharbor/harbor-log:v2.14.0             b65eb5e9d361        227MB         56.1MB        
goharbor/harbor-portal:v2.14.0          acfd27abbe0a        220MB         53.5MB        
goharbor/harbor-registryctl:v2.14.0     c5280fadd198        237MB         69.2MB        
goharbor/nginx-photon:v2.14.0           577d0bf214d8        209MB         51.3MB        
goharbor/prepare:v2.14.0                23f9bcbc86e6        313MB          100MB        
goharbor/redis-photon:v2.14.0           f4fd0341c992        233MB         60.7MB        
goharbor/registry-photon:v2.14.0        b20f12d92b0f        124MB         33.5MB        
goharbor/trivy-adapter-photon:v2.14.0   ac04556fe3c2        526MB          130MB        
hello-world:latest                      8c1bdbe92e92       25.9kB         9.49kB        
my-ubuntu:1.0                           de1c59e2ce04        121MB         30.4MB        
mysql:8.0                               7dcddc01f13b        1.1GB          249MB        
nginx:latest                            d7651a0bea49        244MB         66.9MB        
redis:7.4-alpine                        858f009f9709       57.8MB         16.7MB        
ubuntu:latest                           a8417def3fc3        163MB         45.9MB        
wordpress:6.8-php8.3-apache             30bff39330d1       1.06GB          272MB      
```

---

## Часть 4. Данные и сеть

### 4.1. Bind mount

```bash
mkdir /tmp/realdir
echo "file from host" > /tmp/realdir/host.txt
docker run -d --name d1 -v /tmp/realdir:/app ubuntu sleep infinity
docker exec d1 ls /app
docker exec d1 touch /app/from_container.txt
ls /tmp/realdir
```

```text
root@Debian:~# docker exec d1 ls /app
host.txt

root@Debian:~# ls /tmp/realdir
from_container.txt  host.txt
```

### 4.2. Именованный том

```bash
docker volume create my_data
docker run -d --name d2 -v my_data:/data ubuntu sleep infinity
docker exec d2 sh -c 'echo "saved in volume" > /data/test.txt'
docker rm -f d2
docker run -d --name d3 -v my_data:/data ubuntu sleep infinity
docker exec d3 cat /data/test.txt
docker volume ls
docker volume inspect my_data
```

```text
root@Debian:~# docker volume ls
DRIVER    VOLUME NAME
local     2aad6c76b50907f5adb9cf8a4e7916f5109d2a0e73364fb062438aa66bd1fa29
local     2cb3bdec18c0dbb58111b1e006335860f1143d98423691e319a6593632425f02
local     3dca43568f4b817dab8b8302b1657c27fa69d013390e979adff6aab307897678
local     4b6a176fd65f32ff1f0de387ddccb27ee5f10c796f828271f112933822faf895
local     40ddcab63a5c38f62340b2e3e6faa05bfee7af3c867692e27c03d166ca470835
local     53b29da4d9165db2d30178a39ad78bfa43d6ff42dd79d50ec55314d61e3871f3
local     15677aeb442bfaa257089d49618f5d3e0998a93bedcd6e0d90ae93a049772a1a
local     app_redis-data
local     b94a1ccde0fa199d1a9a1fffdd2c20818486a87aa9e5692a9b31e1915b5bd96b
local     d2881aec4d44c84ad686cec37e69704e86578764bc1aa62c3959b9c2a8afd225
local     e7eefea702fd40e44963dd49b4a982d2eb5ac91237f5321adaeada058b31e539
local     fca29652b4b3761376ecf6bbbc5243dbc1f895fc3c80388b95536b237854cfcd
local     my_data

root@Debian:~# docker volume inspect my_data
[
    {
        "CreatedAt": "2026-12-20T14:46:47+03:00",
        "Driver": "local",
        "Labels": null,
        "Mountpoint": "/var/lib/docker/volumes/my_data/_data",
        "Name": "my_data",
        "Options": null,
        "Scope": "local"
    }
]
```

### 4.3. Копирование docker cp

```bash
echo "hello" > /tmp/hostfile.txt
docker cp /tmp/hostfile.txt d1:/root/hostfile.txt
docker exec d1 cat /root/hostfile.txt
docker cp d1:/root/hostfile.txt /tmp/copied_back.txt
cat /tmp/copied_back.txt
```

```text
root@Debian:~# echo "hello" > /tmp/hostfile.txt
root@Debian:~# docker cp /tmp/hostfile.txt d1:/root/hostfile.txt
Successfully copied 6B (transferred 2.05kB) to d1:/root/hostfile.txt
root@Debian:~# docker exec d1 cat /root/hostfile.txt
hello

root@Debian:~# docker cp d1:/root/hostfile.txt /tmp/copied_back.txt
cat /tmp/copied_back.txt
Successfully copied 6B (transferred 2.05kB) to /tmp/copied_back.txt
hello
```

### 4.4. Публикация порта

```bash
ss -ltnp | grep 8080
docker run -d --name web -p 8080:80 nginx
curl http://localhost:8080
ss -ltnp | grep 8080
docker rm -f web
```

```text
root@Debian:~# curl http://localhost:8080
<!DOCTYPE html>
<html>
<head>
<title>Welcome to nginx!</title>
<style>
html { color-scheme: light dark; }
body { width: 35em; margin: 0 auto;
font-family: Tahoma, Verdana, Arial, sans-serif; }
</style>
</head>
<body>
<h1>Welcome to nginx!</h1>
<p>If you see this page, nginx is successfully installed and working.
Further configuration is required for the web server, reverse proxy, 
API gateway, load balancer, content cache, or other features.</p>

<p>For online documentation and support please refer to
<a href="https://nginx.org/">nginx.org</a>.<br/>
To engage with the community please visit
<a href="https://community.nginx.org/">community.nginx.org</a>.<br/>
For enterprise grade support, professional services, additional 
security features and capabilities please refer to
<a href="https://f5.com/nginx">f5.com/nginx</a>.</p>

<p><em>Thank you for using nginx.</em></p>
</body>
</html>


root@Debian:~# ss -ltnp | grep 8080
LISTEN 0      4096         0.0.0.0:8080       0.0.0.0:*    users:(("docker-proxy",pid=8704,fd=8))    
LISTEN 0      4096            [::]:8080          [::]:*    users:(("docker-proxy",pid=8710,fd=8))
```

Ключ `-p 8080:80` связывает порт 8080 хоста с портом 80 контейнера.

### 4.5. Пользовательская сеть

```bash
docker network create my_network
docker run -dit --name u1 --network my_network my-ubuntu:1.0
docker run -dit --name u2 --network my_network my-ubuntu:1.0
docker exec u1 ping -c 2 u2
docker network ls
docker network inspect my_network
```

```text
root@Debian:~# docker exec u1 ping -c 2 u2
PING u2 (172.21.0.3) 56(84) bytes of data.
64 bytes from u2.my_network (172.21.0.3): icmp_seq=1 ttl=64 time=0.067 ms
64 bytes from u2.my_network (172.21.0.3): icmp_seq=2 ttl=64 time=0.106 ms

--- u2 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1002ms
rtt min/avg/max/mdev = 0.067/0.086/0.106/0.019 ms
```

```text
root@Debian:~# docker network ls
NETWORK ID     NAME                         DRIVER    SCOPE
88a4f495f25e   bridge                       bridge    local
bf474f113f4c   harbor-lab-prepare_default   bridge    local
e6bc71708e98   harbor-lab_harbor            bridge    local
b3385f633100   host                         host      local
dee4933178bf   my_network                   bridge    local
07dd5d665aeb   none                         null      local
7bcefb8cd5bc   wp_net                       bridge    local
```

В пользовательской сети работает встроенный DNS Docker, поэтому контейнеры обращаются друг к другу по имени.

### 4.6. Уборка (по именам)

```bash
docker rm -f d1 d3 u1 u2
docker volume rm my_data
docker network rm my_network
docker ps -a
docker volume ls
docker network ls
```

```text
root@Debian:~# docker ps -a
CONTAINER ID   IMAGE     COMMAND   CREATED   STATUS    PORTS     NAMES


root@Debian:~# docker volume ls
DRIVER    VOLUME NAME
local     2aad6c76b50907f5adb9cf8a4e7916f5109d2a0e73364fb062438aa66bd1fa29
local     2cb3bdec18c0dbb58111b1e006335860f1143d98423691e319a6593632425f02
local     3dca43568f4b817dab8b8302b1657c27fa69d013390e979adff6aab307897678
local     4b6a176fd65f32ff1f0de387ddccb27ee5f10c796f828271f112933822faf895
local     40ddcab63a5c38f62340b2e3e6faa05bfee7af3c867692e27c03d166ca470835
local     53b29da4d9165db2d30178a39ad78bfa43d6ff42dd79d50ec55314d61e3871f3
local     15677aeb442bfaa257089d49618f5d3e0998a93bedcd6e0d90ae93a049772a1a
local     app_redis-data
local     b94a1ccde0fa199d1a9a1fffdd2c20818486a87aa9e5692a9b31e1915b5bd96b
local     d2881aec4d44c84ad686cec37e69704e86578764bc1aa62c3959b9c2a8afd225
local     e7eefea702fd40e44963dd49b4a982d2eb5ac91237f5321adaeada058b31e539
local     fca29652b4b3761376ecf6bbbc5243dbc1f895fc3c80388b95536b237854cfcd


root@Debian:~# docker network ls
NETWORK ID     NAME                         DRIVER    SCOPE
88a4f495f25e   bridge                       bridge    local
bf474f113f4c   harbor-lab-prepare_default   bridge    local
e6bc71708e98   harbor-lab_harbor            bridge    local
b3385f633100   host                         host      local
07dd5d665aeb   none                         null      local
7bcefb8cd5bc   wp_net                       bridge    local
```

**Разница между bind mount и именованным томом:**

| | Bind mount | Именованный том |
|---|---|---|
| Путь на хосте | выбирает пользователь | выбирает Docker (`/var/lib/docker/volumes/`) |
| Создание | вручную (`mkdir`) | `docker volume create` |
| Зависимость от структуры хоста | есть | нет, поэтому переносимее |
| Типичное применение | удобный доступ и резервные копии | данные, управляемые Docker |

---

## Часть 5. WordPress и MySQL

### 5.1. Блок А. Параметры в командной строке

```bash
docker pull mysql:8.0
docker pull wordpress:6.8-php8.3-apache
docker network create wp_net
mkdir -p /wp/db_data /wp/wp_data
```

**Контейнер БД:**

```bash
docker run -d --name wp_db \
  --network wp_net \
  -v /wp/db_data:/var/lib/mysql \
  -e MYSQL_ROOT_PASSWORD=rootpass123 \
  -e MYSQL_DATABASE=wordpress \
  -e MYSQL_USER=wpuser \
  -e MYSQL_PASSWORD=wppass123 \
  mysql:8.0
```

| Ключ | Смысл |
|---|---|
| `--network wp_net` | подключение к пользовательской сети (имена разрешаются через DNS Docker) |
| `-v /wp/db_data:/var/lib/mysql` | данные БД хранятся на хосте и переживают удаление контейнера |
| `-e MYSQL_ROOT_PASSWORD` | пароль root в MySQL |
| `-e MYSQL_DATABASE` | БД, создаваемая при первом запуске |
| `-e MYSQL_USER`, `-e MYSQL_PASSWORD` | пользователь БД и его пароль |

Порт `3306` не публикуется (ключа `-p` нет).

**Контейнер WordPress:**

```bash
docker run -d --name wp_web \
  --network wp_net \
  -p 8080:80 \
  -v /wp/wp_data:/var/www/html/wp-content \
  -e WORDPRESS_DB_HOST=wp_db \
  -e WORDPRESS_DB_NAME=wordpress \
  -e WORDPRESS_DB_USER=wpuser \
  -e WORDPRESS_DB_PASSWORD=wppass123 \
  wordpress:6.8-php8.3-apache
```

| Ключ | Смысл |
|---|---|
| `--network wp_net` | та же сеть, что и у БД |
| `-p 8080:80` | порт 8080 хоста направляется на порт 80 контейнера |
| `-v /wp/wp_data:/var/www/html/wp-content` | загрузки, темы и плагины хранятся на хосте |
| `WORDPRESS_DB_HOST=wp_db` | адрес БД — имя контейнера, Docker преобразует его в IP |
| `WORDPRESS_DB_NAME/USER/PASSWORD` | совпадают с `MYSQL_DATABASE/USER/PASSWORD` |

```bash
docker ps
docker stats --no-stream
curl -I http://localhost:8080
```

```text
root@Debian:~# docker ps
CONTAINER ID   IMAGE                         COMMAND                  CREATED          STATUS          PORTS                                     NAMES
5458e20feec1   wordpress:6.8-php8.3-apache   "docker-entrypoint.s…"   11 seconds ago   Up 10 seconds   0.0.0.0:8080->80/tcp, [::]:8080->80/tcp   wp_web
2fffd00944d4   mysql:8.0                     "docker-entrypoint.s…"   27 seconds ago   Up 25 seconds   3306/tcp, 33060/tcp                       wp_db
```

```text
root@Debian:~# curl -I http://localhost:8080
HTTP/1.1 200 OK
Date: Sun, 20 Dec 2026 11:58:20 GMT
Server: Apache/2.4.65 (Debian)
X-Powered-By: PHP/8.3.28
Link: <http://localhost:8080/index.php?rest_route=/>; rel="https://api.w.org/"
Content-Type: text/html; charset=UTF-8
```

Первоначальная настройка WordPress выполнена через браузер (http://127.0.0.1:8080), создана одна запись: `TEST`.

### 5.2. Блок Б. Пересоздание с ограничениями и env-файлами

```bash
docker rm -f wp_db wp_web
ls /wp/db_data /wp/wp_data
```

Контейнеры удалены, каталоги `/wp/...` с данными остались.

**Файл `db.env`:**

```text
MYSQL_ROOT_PASSWORD=rootpass123
MYSQL_DATABASE=wordpress
MYSQL_USER=wpuser
MYSQL_PASSWORD=wppass123
```

**Файл `wp.env`:**

```text
WORDPRESS_DB_HOST=wp_db
WORDPRESS_DB_NAME=wordpress
WORDPRESS_DB_USER=wpuser
WORDPRESS_DB_PASSWORD=wppass123
```

```bash
chmod 600 db.env wp.env
ls -l db.env wp.env
```

```text
root@Debian:~# ls -l db.env wp.env
-rw------- 1 root root 100 дек 19 16:34 db.env
-rw------- 1 root root 109 дек 19 16:34 wp.env
```

**Запуск с `--env-file` и ограничениями ресурсов:**

```bash
docker run -d --name wp_db \
  --network wp_net \
  --memory=512m --cpus=0.5 \
  -v /wp/db_data:/var/lib/mysql \
  --env-file db.env \
  mysql:8.0

docker run -d --name wp_web \
  --network wp_net \
  --memory=512m --cpus=0.5 \
  -p 8080:80 \
  -v /wp/wp_data:/var/www/html/wp-content \
  --env-file wp.env \
  wordpress:6.8-php8.3-apache
```

| Ключ | Смысл |
|---|---|
| `--env-file файл` | переменные окружения читаются из файла, а не из командной строки |
| `--memory=512m` | предел памяти контейнера (при превышении ядро завершит процесс, `OOMKilled`) |
| `--cpus=0.5` | предел процессорного времени (полядра) |

Остальные ключи те же, что в Блоке А.

```bash
docker ps
curl -I http://localhost:8080
docker stats --no-stream
docker inspect -f '{{.HostConfig.Memory}}' wp_db
docker inspect -f '{{.HostConfig.NanoCpus}}' wp_db
```

```text
root@Debian:~# docker ps
CONTAINER ID   IMAGE                         COMMAND                  CREATED          STATUS          PORTS                                     NAMES
83cdfd2b5fea   wordpress:6.8-php8.3-apache   "docker-entrypoint.s…"   15 seconds ago   Up 12 seconds   0.0.0.0:8080->80/tcp, [::]:8080->80/tcp   wp_web
3543f5e371eb   mysql:8.0                     "docker-entrypoint.s…"   15 seconds ago   Up 13 seconds   3306/tcp, 33060/tcp                       wp_db
```

```text
root@Debian:~# curl -I http://localhost:8080
HTTP/1.1 200 OK
Date: Sun, 20 Dec 2026 12:01:56 GMT
Server: Apache/2.4.65 (Debian)
X-Powered-By: PHP/8.3.28
Link: <http://localhost:8080/index.php?rest_route=/>; rel="https://api.w.org/"
Content-Type: text/html; charset=UTF-8

```

```text
root@Debian:~# docker stats --no-stream
CONTAINER ID   NAME      CPU %     MEM USAGE / LIMIT   MEM %     NET I/O          BLOCK I/O         PIDS
83cdfd2b5fea   wp_web    0.01%     58.6MiB / 512MiB    11.45%    175kB / 25.1kB   7.64MB / 68.1MB   7
3543f5e371eb   wp_db     1.41%     370.1MiB / 512MiB   72.28%    15.9kB / 170kB   3.85MB / 15.1MB   38

root@Debian:~# docker inspect -f '{{.HostConfig.Memory}}' wp_db
docker inspect -f '{{.HostConfig.NanoCpus}}' wp_db
536870912
500000000
```

Запись, созданная в Блоке А, на сайте сохранилась.

---

## Часть 6. Раздел «Docker» в скрипте инвентаризации

Полный файл `script_passport_v5.sh` приложен к отчёту. Он создан из `script_passport_v4.sh` с сохранением архитектуры (сбор сырых данных, отчёт, лог) и функций `check_privileges`, `check_tool`, `write_section`, `log_run`, `usage`, `die`, `cleanup`.

**Что изменено относительно v4:**

- `FORMAT_VERSION="v5"` (версия попадает в заголовок отчёта и в строку лога);
- в этап 1 добавлена функция `collect_docker`;
- в этап 2 добавлена функция `section_docker` и вызов `write_section "Docker" section_docker`;
- добавлены `trap 'exit 130' INT` и `trap 'exit 143' TERM`, чтобы временные файлы удалялись и при Ctrl+C (через уже существующий `trap cleanup EXIT`);
- Docker не добавлен в список обязательных утилит: без него скрипт обязан продолжить работу.

**Фрагмент сбора данных:**

```bash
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
```

**Фрагмент формирования раздела отчёта:**

```bash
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
```

### 6.1. Отчёт: Docker работает

```bash
./script_passport_v5.sh
```

```text
===Docker===
Версия клиента: 29.9.1
Версия сервера: 29.9.1

Образы:
  REPOSITORY                     TAG                ID            SIZE
  my-ubuntu                      1.0                de1c59e2ce04  121MB
  nginx                          latest             d7651a0bea49  244MB
  club-demo                      1.0                74e9028f34e7  189MB
  redis                          7.4-alpine         858f009f9709  57.8MB
  mysql                          8.0                7dcddc01f13b  1.1GB
  hello-world                    latest             8c1bdbe92e92  25.9kB
  wordpress                      6.8-php8.3-apache  30bff39330d1  1.06GB
  goharbor/redis-photon          v2.14.0            f4fd0341c992  233MB
  goharbor/trivy-adapter-photon  v2.14.0            ac04556fe3c2  526MB
  goharbor/harbor-registryctl    v2.14.0            c5280fadd198  237MB
  goharbor/registry-photon       v2.14.0            b20f12d92b0f  124MB
  goharbor/nginx-photon          v2.14.0            577d0bf214d8  209MB
  goharbor/harbor-log            v2.14.0            b65eb5e9d361  227MB
  goharbor/harbor-jobservice     v2.14.0            c31385fbb17c  259MB
  goharbor/harbor-core           v2.14.0            0ce3d295ff74  274MB
  goharbor/harbor-portal         v2.14.0            acfd27abbe0a  220MB
  goharbor/harbor-db             v2.14.0            1d49b4b5c8c0  396MB
  goharbor/prepare               v2.14.0            23f9bcbc86e6  313MB
  ubuntu                         latest             a8417def3fc3  163MB

Запущенные контейнеры:
  ID            NAME    IMAGE                        STATUS        PORTS
  83cdfd2b5fea  wp_web  wordpress:6.8-php8.3-apache  Up 3 minutes  0.0.0.0:8080->80/tcp, [::]:8080->80/tcp
  3543f5e371eb  wp_db   mysql:8.0                    Up 3 minutes  3306/tcp, 33060/tcp
Script was launched Вс 11 окт 2026 13:22:27 MSK
Script was launched Вс 11 окт 2026 13:27:10 MSK
Script was launched Вс 11 окт 2026 13:27:37 MSK
Script was launched Вс 11 окт 2026 13:47:12 MSK
Script was launched Пн 12 окт 2026 18:50:26 MSK
Script was launched Ср 14 окт 2026 12:20:01 MSK
Script was launched Ср 11 ноя 2026 08:49:16 MSK
Script was launched Вс 22 ноя 2026 17:41:21 MSK by sergey, report format v3
Script was launched Ср 25 ноя 2026 09:53:39 MSK by sergey, report format v3
Script was launched Ср 25 ноя 2026 11:01:20 MSK by sergey, report format v3
Script was launched Вт 08 дек 2026 19:07:15 MSK by sergey, report format v4
Script was launched Вт 08 дек 2026 19:38:30 MSK by sergey, report format v4
Script was launched Сб 19 дек 2026 16:48:03 MSK by sergey, report format v5
Script was launched Вс 20 дек 2026 15:04:38 MSK by sergey, report format v5
```
---

# Ответы на вопросы и задания

**1. Чем контейнер отличается от виртуальной машины? Какие механизмы ядра Linux обеспечивают изоляцию контейнера?**

Виртуальная машина содержит собственную операционную систему с ядром и работает поверх гипервизора, поэтому запускается долго и занимает много места. Контейнер не содержит собственного ядра: он использует ядро хоста, поэтому запускается за секунды и занимает мало места. Платой за это служит более слабая изоляция и привязка к ядру и архитектуре хоста. С точки зрения хоста контейнер — обычный процесс, который виден в `ps`.

Изоляцию обеспечивают механизмы ядра Linux:
- **пространства имён (namespaces)** ограничивают то, что процесс «видит»: процессы (PID), сеть, точки монтирования, имена хостов;
- **контрольные группы (cgroups)** ограничивают ресурсы (процессор, память);
- **слоистая файловая система (OverlayFS)** позволяет собирать образ из слоёв.

**2. Чем образ отличается от контейнера? Что происходит с данными в контейнере при его удалении? Почему nano не появился в исходном образе ubuntu, когда вы установили его в контейнере?**

Образ — неизменяемый шаблон: файловая система приложения и зависимости в виде слоёв только для чтения. Контейнер — запущенный или остановленный экземпляр образа: слои образа плюс собственный тонкий изменяемый слой для записи. Из одного образа можно запустить сколько угодно независимых контейнеров (отношение как у класса и объекта).

При удалении контейнера его изменяемый слой, а с ним все изменения, теряются. Сохраняются только данные во внешних хранилищах (bind mount, тома).

`nano` не появился в образе `ubuntu`, потому что установка записывалась в изменяемый слой контейнера `base`, а слои образа доступны только для чтения. Новый контейнер из `ubuntu` получает чистый изменяемый слой, и `which nano` ничего не находит.

**3. Что делает docker commit и что показывает docker diff? Какой слой контейнера попадает в новый образ, а что в образ не попадает?**

`docker commit` фиксирует изменяемый слой работающего или остановленного контейнера как новый слой образа (это «фотография» состояния). `docker diff` показывает, какие файлы контейнер добавил (`A`), изменил (`C`) или удалил (`D`) относительно образа.

В новый образ попадает изменяемый слой контейнера. Содержимое смонтированных томов и каталогов (bind mount) в образ не попадает.

**4. Чем образ, созданный через commit, хуже образа из Dockerfile? Назовите не менее трёх причин и скажите, в каких случаях commit всё же уместен.**

1. Неизвестно, из каких шагов получился образ, и их нельзя повторить (нет воспроизводимости).
2. В образ попадает всё лишнее: кеши пакетного менеджера, история оболочки, пароли, введённые в контейнере.
3. Размер получается больше необходимого.
4. Dockerfile можно хранить в системе контроля версий, проверять и пересобирать на любой машине; образ из `commit` так проверить нельзя.

`commit` уместен для эксперимента и отладки: быстро зафиксировать состояние контейнера, чтобы изучить его или временно сохранить.

**5. Был ли контейнер MySQL доступен из внешней сети? Почему?**

Нет. При запуске `wp_db` не использовался ключ `-p`, поэтому порт 3306 не был опубликован на хосте. Без `-p` приложение в контейнере доступно только из сетей Docker, то есть из контейнеров сети `wp_net` (в данном случае из `wp_web`). Внешний доступ был только к WordPress через опубликованный порт 8080.

**6. Почему сайт после пересоздания контейнеров в Блоке Б остался доступным и с теми же данными?**

Данные хранятся не внутри контейнеров, а на хосте: база — в `/wp/db_data` (смонтирован в `/var/lib/mysql`), содержимое WordPress — в `/wp/wp_data` (смонтирован в `/var/www/html/wp-content`). Команда `docker rm -f` удалила только контейнеры вместе с их изменяемыми слоями, а каталоги bind mount остались. Новые контейнеры подключили те же каталоги и увидели прежние данные.

**7. Как в Docker автоматически запускать контейнеры при старте системы без docker-compose?**

С помощью политики перезапуска: ключ `--restart unless-stopped` (например, `docker run -d --restart unless-stopped --name web nginx`). Такой контейнер запускается после перезагрузки хоста и при сбоях, кроме случая ручной остановки. Для этого служба `docker` тоже должна запускаться при старте системы (`systemctl enable docker`, в Debian это включено после установки).

**8. Как поставить конкретную версию образа и почему тег latest нежелателен в учебных и производственных конфигурациях?**

Версия указывается тегом после имени образа: `docker pull mysql:8.0`, `docker run ... wordpress:6.8-php8.3-apache`. Для максимальной точности можно закрепить образ по дайджесту (`имя@sha256:...`).

Тег `latest` означает «последняя версия» и со временем меняется, поэтому одна и та же команда в разное время даёт разные образы. Это ломает воспроизводимость: конфигурация, работавшая вчера, может не заработать сегодня после обновления. В работе это проявилось так: `ubuntu:latest` и `ubuntu:24.04` оказались образами разного размера.

**9. Как в Linux посмотреть строку запуска процесса (команду и её ключи), в том числе процесса контейнера?**

- `ps -ef` или `ps -o pid,args -p <PID>`: колонка с командой и ключами;
- `cat /proc/<PID>/cmdline | tr '\0' ' '`: полная строка запуска (аргументы в файле разделены нулевыми байтами);
- для процесса контейнера PID на хосте можно получить так: `docker inspect -f '{{.State.Pid}}' <контейнер>` или `docker top <контейнер>`, после чего применить любую из команд выше. Поскольку процесс контейнера виден на хосте как обычный процесс, строка запуска доступна так же, как для любого другого.

**10. В чём преимущество передачи параметров через файл (--env-file) по сравнению с ключами -e в командной строке?**

Пароли не попадают в историю команд оболочки и в список процессов (`ps` показывает аргументы командной строки). Файл можно хранить отдельно и защитить правами (`chmod 600`), а команда запуска становится короче и читается проще. Файл всё равно остаётся секретом: его нельзя публиковать.

**11. Чем опасна команда docker rm -f $(docker ps -aq)? Зачем в однострочнике нужен запрос подтверждения и что происходит с данными в bind mount после такой очистки?**

Команда не спрашивает подтверждения и не различает контейнеры: удаляются **все** контейнеры на машине, в том числе чужие и «боевые» службы, а работающие принудительно останавливаются сигналом SIGKILL без корректного завершения. Изменения внутри контейнеров теряются безвозвратно.

Запрос подтверждения (`I AM SURE`) защищает от случайного запуска, например на не той машине или по ошибке в истории команд: без точного ввода выводится `CANCELED` и ничего не удаляется.

Данные в bind mount (например, `/wp/db_data`) и именованные тома остаются, потому что удаляются только контейнеры. Но контейнеры, которые их использовали, придётся создавать заново. Анонимные тома удаляются только с ключом `-v`, который здесь не используется.

**12. Как ваш скрипт определяет, что Docker установлен и работает? Что покажет скрипт, если служба остановлена?**

Установленный Docker определяется проверкой наличия команды: `command -v docker`. То, что он работает, проверяется командой `systemctl is-active docker`: она выводит `active` для работающей службы. Если команды нет, в разделе выводится «Docker не установлен». Если команда есть, но служба не активна, выводится «Docker установлен, служба не запущена», а остальные пункты (версии, образы, контейнеры) пропускаются.

При остановленной службе скрипт не завершается с ошибкой: функция возвращает код 0, скрипт продолжает работу, и отчёт формируется полностью. Для воспроизведения этого состояния нужно остановить оба юнита: `systemctl stop docker docker.socket` (иначе сокет снова запустит службу при первом обращении).

---

# Выводы

В ходе работы установлен и проверен Docker Engine из официального репозитория, изучены жизненный цикл контейнера и связь процессов контейнера с процессами хоста (два PID одного процесса). Показано, что изменения в контейнере не меняют образ, и сравнены два способа получения образа: `commit` и Dockerfile (воспроизводимость, размер, прозрачность истории слоёв). Освоены способы хранения данных (bind mount, именованный том), публикация портов и пользовательские сети с DNS по имени. На практике развёрнута связка WordPress + MySQL с передачей параметров через env-файлы, ограничением ресурсов и сохранением данных при пересоздании контейнеров. Скрипт инвентаризации доработан до версии v5: раздел «Docker» корректно работает в трёх состояниях (не установлен, служба остановлена, работает).
