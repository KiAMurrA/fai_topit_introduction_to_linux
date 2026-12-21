# Отчёт по лабораторной работе: дисковая подсистема Linux
 
**Тема:** подключение дисков, файловые системы ext4, LVM, отказоустойчивость, снапшоты, инвентаризация дисков в скрипте

**Подготовил:** Некрасов Сергей Геннадьевич К3121

---

## Часть 1. Подключение диска и монтирование ФС
 
### 1.1 Имя диска, объём, размер сектора, число секторов
```bash
lsblk /dev/sdb
sudo blockdev --getss /dev/sdb
sudo blockdev --getsz /dev/sdb
```
```text
NAME MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sdb    8:16   0  2,7G  0 disk 
512
5662310
```
 
### 1.2 Свободное место на смонтированных ФС
```bash
df -h
```
```text
Файловая система Размер Использовано  Дост Использовано% Cмонтировано в
udev               1,9G            0  1,9G            0% /dev
tmpfs              393M         1,4M  391M            1% /run
/dev/sda1           56G          17G   37G           31% /
tmpfs              2,0G          12K  2,0G            1% /dev/shm
tmpfs              5,0M            0  5,0M            0% /run/lock
tmpfs              1,0M            0  1,0M            0% /run/credentials/systemd-journald.service
tmpfs              2,0G          16K  2,0G            1% /tmp
tmpfs              393M          88K  393M            1% /run/user/1000
/dev/sdb1          974M         284K  906M    
```
 
### 1.3 Дополнительно (по желанию): разметка, ФС, UUID, файл на диске
```text
19:24:23 sergey ~ $ sudo fdisk -l /dev/sdb1
Диск /dev/sdb1: 2,7 GiB, 2897215488 байт, 5658624 секторов
Единицы: секторов по 1 * 512 = 512 байт
Размер сектора (логический/физический): 512 байт / 512 байт
Размер I/O (минимальный/оптимальный): 512 байт / 512 байт
```
 
## Часть 2. Параметры файловой системы
 
### 2.1 Корневая ФС (`tune2fs -l`)
```bash
findmnt -no SOURCE /
sudo tune2fs -l <устройство> | grep -E "Filesystem magic number|Filesystem state|Inode count|Block count|Reserved block count|Free blocks|Free inodes|Last write time|Mount count"
```
```text
Filesystem magic number:  0xEF53
Filesystem state:         clean
Inode count:              3735552
Block count:              14916608
Reserved block count:     745830
Free blocks:              10327784
Free inodes:              3513575
Last write time:          Mon Dec  7 18:43:23 2026
Mount count:              41
```
 
### 2.2 `df -i` и `df -h` для `/`
```text
Файловая система  Iнодов IИспользовано IСвободно IИспользовано% Cмонтировано в
/dev/sda1        3735552        221980   3513572             6% /
Файловая система Размер Использовано  Дост Использовано% Cмонтировано в
/dev/sda1           56G          17G   37G           31% /
```
 
### 2.3 Резерв блоков на /dev/sdb1 до и после `tune2fs -m 1`
До:
```text
Block count:              262144
Reserved block count:     13107
```
Команда и после:
```bash
sudo tune2fs -m 1 /dev/sdb1
```
```text
Block count:              262144
Reserved block count:     2621
```
 
## Часть 3. Изменение размера раздела и ФС
 
### 3.1 `fdisk -l` до и после
До:
```text
Диск /dev/sdb: 2,7 GiB, 2899102720 байт, 5662310 секторов
Disk model: VBOX HARDDISK   
Единицы: секторов по 1 * 512 = 512 байт
Размер сектора (логический/физический): 512 байт / 512 байт
Размер I/O (минимальный/оптимальный): 512 байт / 512 байт
Тип метки диска: gpt
Идентификатор диска: FB6E72D8-9AC6-41FD-B94D-DBF24F7CC399

Устр-во    начало   Конец Секторы Размер Тип
/dev/sdb1    2048 2099199 2097152     1G Файловая система Linux
```
После:
```text
Диск /dev/sdb: 2,7 GiB, 2899102720 байт, 5662310 секторов
Disk model: VBOX HARDDISK   
Единицы: секторов по 1 * 512 = 512 байт
Размер сектора (логический/физический): 512 байт / 512 байт
Размер I/O (минимальный/оптимальный): 512 байт / 512 байт
Тип метки диска: gpt
Идентификатор диска: FB6E72D8-9AC6-41FD-B94D-DBF24F7CC399

Устр-во    начало   Конец Секторы Размер Тип
/dev/sdb1    2048 5660671 5658624   2,7G Файловая система Linux
```
 
### 3.2 Команды
```bash
sudo umount /mnt/disk1
sudo fdisk /dev/sdb          # d, n (тот же Start, конец диска), ответ N на удаление сигнатуры, w
sudo partprobe /dev/sdb      # если ядро не заметило изменений
sudo e2fsck -f /dev/sdb1
sudo resize2fs /dev/sdb1
sudo mount /dev/sdb1 /mnt/disk1
```
Вывод `e2fsck` и `resize2fs`:
```text
/dev/sdb1 is mounted.

Filesystem at /dev/sdb1 is mounted on /mnt/disk1; on-line resizing required
old_desc_blocks = 1, new_desc_blocks = 1
The filesystem on /dev/sdb1 is now 707328 (4k) blocks long.
```
 
### 3.3 Проверка после расширения
```text
<ls -l /mnt/disk1; cat /mnt/disk1/test.txt; df -h /mnt/disk1>
Файловая система Размер Использовано  Дост Использовано% Cмонтировано в
/dev/sdb1          2,7G         284K  2,6G            1% /mnt/disk1
```
 
## Часть 4. Логические тома LVM
 
### 4.1 Физические тома и размер PE
```text
  PV         VG Fmt  Attr PSize  PFree 
  /dev/sdc1     lvm2 ---  <2,00g <2,00g
  /dev/sdd1     lvm2 ---  <2,00g <2,00g
  /dev/sde1     lvm2 ---  <2,00g <2,00g
  /dev/sdf1     lvm2 ---  <2,00g <2,00g
  /dev/sdg1     lvm2 ---  <2,00g <2,00g
  /dev/sdh1     lvm2 ---  <2,00g <2,00g
  /dev/sdi1     lvm2 ---  <2,00g <2,00g

19:28:58 sergey ~ $ sudo vgdisplay gr01 | grep "PE Size"
  PE Size               4,00 MiB
```
 
### 4.2 gr01 / lv_linear (3 ГБ, /mnt/vol1)
```text
<lsblk, vgs + vgdisplay gr01, lvs + lvdisplay gr01, df -hT>

=== gr01 ===
  VG   #PV #LV #SN Attr   VSize VFree   
  gr01   2   1   0 wz--n- 3,99g 1016,00m
  --- Volume group ---
  VG Name               gr01
  System ID             
  Format                lvm2
  Metadata Areas        2
  Metadata Sequence No  2
  VG Access             read/write
  VG Status             resizable
  MAX LV                0
  Cur LV                1
  Open LV               1
  Max PV                0
  Cur PV                2
  Act PV                2
  VG Size               3,99 GiB
  PE Size               4,00 MiB
  Total PE              1022
  Alloc PE / Size       768 / 3,00 GiB
  Free  PE / Size       254 / 1016,00 MiB
  VG UUID               QfxJP9-4wDH-2F0b-j8nh-aFBD-B7pz-zq00EZ
   
  LV        VG   Attr       LSize Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  lv_linear gr01 -wi-ao---- 3,00g                                                    
  --- Logical volume ---
  LV Path                /dev/gr01/lv_linear
  LV Name                lv_linear
  VG Name                gr01
  LV UUID                VxjaDt-1KXS-ecGN-jSQi-6orS-aKc7-1KpItU
  LV Write Access        read/write
  LV Creation host, time Debian, 2026-12-07 19:55:31 +0300
  LV Status              available
  # open                 1
  LV Size                3,00 GiB
  Current LE             768
  Segments               2
  Allocation             inherit
  Read ahead sectors     auto
  - currently set to     256
  Block device           254:0
   
```
 
### 4.3 gr02 / lv_stripe (`-i 2 -I 64`, /mnt/vol2)
```text
<lsblk, vgs + vgdisplay gr02, lvs + lvdisplay gr02, df -hT>

=== gr02 ===
  VG   #PV #LV #SN Attr   VSize VFree
  gr02   2   1   0 wz--n- 3,99g    0 
  --- Volume group ---
  VG Name               gr02
  System ID             
  Format                lvm2
  Metadata Areas        2
  Metadata Sequence No  2
  VG Access             read/write
  VG Status             resizable
  MAX LV                0
  Cur LV                1
  Open LV               1
  Max PV                0
  Cur PV                2
  Act PV                2
  VG Size               3,99 GiB
  PE Size               4,00 MiB
  Total PE              1022
  Alloc PE / Size       1022 / 3,99 GiB
  Free  PE / Size       0 / 0   
  VG UUID               jm0uDX-bjx6-3fGT-63kh-Pgms-pVGW-z4gtiD
   
  LV        VG   Attr       LSize Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  lv_stripe gr02 -wi-ao---- 3,99g                                                    
  --- Logical volume ---
  LV Path                /dev/gr02/lv_stripe
  LV Name                lv_stripe
  VG Name                gr02
  LV UUID                zP1th8-1rz2-caUK-H0um-Zpse-dMvD-i58T87
  LV Write Access        read/write
  LV Creation host, time Debian, 2026-12-07 19:55:43 +0300
  LV Status              available
  # open                 1
  LV Size                3,99 GiB
  Current LE             1022
  Segments               1
  Allocation             inherit
  Read ahead sectors     auto
  - currently set to     512
  Block device           254:1
```
 
### 4.4 gr03 / lv_mirror (`--type raid1 -m 1`, 1 ГБ, /mnt/vol3)
Синхронизация:
```text
<lvs -a -o name,copy_percent,devices gr03 — промежуточное значение и 100.00>
```
```text
<lsblk, vgs + vgdisplay gr03, lvs + lvdisplay gr03, df -hT>

=== gr03 ===
  VG   #PV #LV #SN Attr   VSize VFree
  gr03   2   1   0 wz--n- 3,99g 1,98g
  --- Volume group ---
  VG Name               gr03
  System ID             
  Format                lvm2
  Metadata Areas        2
  Metadata Sequence No  3
  VG Access             read/write
  VG Status             resizable
  MAX LV                0
  Cur LV                1
  Open LV               1
  Max PV                0
  Cur PV                2
  Act PV                2
  VG Size               3,99 GiB
  PE Size               4,00 MiB
  Total PE              1022
  Alloc PE / Size       514 / <2,01 GiB
  Free  PE / Size       508 / 1,98 GiB
  VG UUID               mK3O5w-xhTS-4q3R-Tzy9-WpKr-kVhx-OagqP1
   
  LV        VG   Attr       LSize Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  lv_mirror gr03 rwi-aor--- 1,00g                                    100,00          
  --- Logical volume ---
  LV Path                /dev/gr03/lv_mirror
  LV Name                lv_mirror
  VG Name                gr03
  LV UUID                GI8QU9-RX2q-l9br-zVk0-YEyc-XZ4M-8MsOwc
  LV Write Access        read/write
  LV Creation host, time Debian, 2026-12-07 19:59:57 +0300
  LV Status              available
  # open                 1
  LV Size                1,00 GiB
  Current LE             256
  Mirrored volumes       2
  Segments               1
  Allocation             inherit
  Read ahead sectors     auto
  - currently set to     256
  Block device           254:6
```
 
### 4.5 Расширение lv_linear на 1 ГБ без размонтирования
```bash
sudo vgextend gr01 /dev/sdi1
sudo lvextend -r -L +1G /dev/gr01/lv_linear
```
До:
```text
<lsblk, lvs, df -h /mnt/vol1>

NAME                        MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sda                           8:0    0   60G  0 disk 
├─sda1                        8:1    0 56,9G  0 part /
├─sda2                        8:2    0    1K  0 part 
└─sda5                        8:5    0  3,1G  0 part [SWAP]
sdb                           8:16   0  2,7G  0 disk 
└─sdb1                        8:17   0  2,7G  0 part 
sdc                           8:32   0    2G  0 disk 
└─sdc1                        8:33   0    2G  0 part 
  └─gr01-lv_linear          254:0    0    3G  0 lvm  /mnt/vol1
sdd                           8:48   0    2G  0 disk 
└─sdd1                        8:49   0    2G  0 part 
  └─gr01-lv_linear          254:0    0    3G  0 lvm  /mnt/vol1
sde                           8:64   0    2G  0 disk 
└─sde1                        8:65   0    2G  0 part 
  └─gr02-lv_stripe          254:1    0    4G  0 lvm  /mnt/vol2
sdf                           8:80   0    2G  0 disk 
└─sdf1                        8:81   0    2G  0 part 
  └─gr02-lv_stripe          254:1    0    4G  0 lvm  /mnt/vol2
sdg                           8:96   0    2G  0 disk 
└─sdg1                        8:97   0    2G  0 part 
  ├─gr03-lv_mirror_rmeta_0  254:2    0    4M  0 lvm  
  │ └─gr03-lv_mirror        254:6    0    1G  0 lvm  /mnt/vol3
  └─gr03-lv_mirror_rimage_0 254:3    0    1G  0 lvm  
    └─gr03-lv_mirror        254:6    0    1G  0 lvm  /mnt/vol3
sdh                           8:112  0    2G  0 disk 
└─sdh1                        8:113  0    2G  0 part 
  ├─gr03-lv_mirror_rmeta_1  254:4    0    4M  0 lvm  
  │ └─gr03-lv_mirror        254:6    0    1G  0 lvm  /mnt/vol3
  └─gr03-lv_mirror_rimage_1 254:5    0    1G  0 lvm  
    └─gr03-lv_mirror        254:6    0    1G  0 lvm  /mnt/vol3
sdi                           8:128  0    2G  0 disk 
└─sdi1                        8:129  0    2G  0 part 
sr0                          11:0    1 1024M  1 rom  
  LV        VG   Attr       LSize Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  lv_linear gr01 -wi-ao---- 3,00g                                                    
  lv_stripe gr02 -wi-ao---- 3,99g                                                    
  lv_mirror gr03 rwi-aor--- 1,00g                                    100,00          
Файловая система           Размер Использовано  Дост Использовано% Cмонтировано в
/dev/mapper/gr01-lv_linear   2,9G         792K  2,8G            1% /mnt/vol1
```
После:
```text
<lsblk, lvs, df -h /mnt/vol1>

NAME                        MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sda                           8:0    0   60G  0 disk 
├─sda1                        8:1    0 56,9G  0 part /
├─sda2                        8:2    0    1K  0 part 
└─sda5                        8:5    0  3,1G  0 part [SWAP]
sdb                           8:16   0  2,7G  0 disk 
└─sdb1                        8:17   0  2,7G  0 part 
sdc                           8:32   0    2G  0 disk 
└─sdc1                        8:33   0    2G  0 part 
  └─gr01-lv_linear          254:0    0    4G  0 lvm  /mnt/vol1
sdd                           8:48   0    2G  0 disk 
└─sdd1                        8:49   0    2G  0 part 
  └─gr01-lv_linear          254:0    0    4G  0 lvm  /mnt/vol1
sde                           8:64   0    2G  0 disk 
└─sde1                        8:65   0    2G  0 part 
  └─gr02-lv_stripe          254:1    0    4G  0 lvm  /mnt/vol2
sdf                           8:80   0    2G  0 disk 
└─sdf1                        8:81   0    2G  0 part 
  └─gr02-lv_stripe          254:1    0    4G  0 lvm  /mnt/vol2
sdg                           8:96   0    2G  0 disk 
└─sdg1                        8:97   0    2G  0 part 
  ├─gr03-lv_mirror_rmeta_0  254:2    0    4M  0 lvm  
  │ └─gr03-lv_mirror        254:6    0    1G  0 lvm  /mnt/vol3
  └─gr03-lv_mirror_rimage_0 254:3    0    1G  0 lvm  
    └─gr03-lv_mirror        254:6    0    1G  0 lvm  /mnt/vol3
sdh                           8:112  0    2G  0 disk 
└─sdh1                        8:113  0    2G  0 part 
  ├─gr03-lv_mirror_rmeta_1  254:4    0    4M  0 lvm  
  │ └─gr03-lv_mirror        254:6    0    1G  0 lvm  /mnt/vol3
  └─gr03-lv_mirror_rimage_1 254:5    0    1G  0 lvm  
    └─gr03-lv_mirror        254:6    0    1G  0 lvm  /mnt/vol3
sdi                           8:128  0    2G  0 disk 
└─sdi1                        8:129  0    2G  0 part 
  └─gr01-lv_linear          254:0    0    4G  0 lvm  /mnt/vol1
sr0                          11:0    1 1024M  1 rom  
  LV        VG   Attr       LSize Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  lv_linear gr01 -wi-ao---- 4,00g                                                    
  lv_stripe gr02 -wi-ao---- 3,99g                                                    
  lv_mirror gr03 rwi-aor--- 1,00g                                    100,00          
Файловая система           Размер Использовано  Дост Использовано% Cмонтировано в
/dev/mapper/gr01-lv_linear   3,9G         792K  3,7G            1% /mnt/vol1
```
 
## Часть 5. Автоматическое монтирование
 
### 5.1 /etc/fstab
```text
UUID=cf3ccfc9-64ac-40b7-8350-6d06dba288d2  /mnt/vol1  ext4  defaults,nofail  0  2
UUID=9318440e-8739-4c09-987a-1def2dd00fe4  /mnt/vol2  ext4  defaults,nofail  0  2
UUID=cff1650b-59da-4931-a041-511e09ab59c4  /mnt/vol3  ext4  defaults,nofail  0  2
```
 
### 5.2 Проверка без перезагрузки
```text
<findmnt --verify>


   [W] cannot detect on-disk filesystem type (Отказано в доступе)
none
   [W] cannot detect on-disk filesystem type (Отказано в доступе)
/media/cdrom0
   [W] cannot detect on-disk filesystem type (Носитель не найден)
/mnt/vol1
   [W] cannot detect on-disk filesystem type (Отказано в доступе)
/mnt/vol2
   [W] cannot detect on-disk filesystem type (Отказано в доступе)
/mnt/vol3
   [W] cannot detect on-disk filesystem type (Отказано в доступе)
```
 
### 5.3 После перезагрузки
```text
<findmnt /mnt/vol1; findmnt /mnt/vol2; findmnt /mnt/vol3>
<df -h>

Файловая система           Размер Использовано  Дост Использовано% Cмонтировано в
udev                         1,9G            0  1,9G            0% /dev
tmpfs                        393M         1,5M  391M            1% /run
/dev/sda1                     56G          17G   37G           31% /
tmpfs                        2,0G          12K  2,0G            1% /dev/shm
tmpfs                        5,0M            0  5,0M            0% /run/lock
tmpfs                        1,0M            0  1,0M            0% /run/credentials/systemd-journald.service
tmpfs                        2,0G          16K  2,0G            1% /tmp
/dev/mapper/gr03-lv_mirror   974M         280K  906M            1% /mnt/vol3
/dev/mapper/gr01-lv_linear   3,9G         796K  3,7G            1% /mnt/vol1
/dev/mapper/gr02-lv_stripe   3,9G         1,1M  3,7G            1% /mnt/vol2
tmpfs                        393M          88K  393M            1% /run/user/1000
```
 
## Часть 6. Отказоустойчивость и снапшоты
 
### Сценарий А. Авария диска в зеркале (последовательность команд)
```bash
# 1. файл на зеркале
echo "mirror test $(date)" | sudo tee /mnt/vol3/mirror.txt
19:38:30 sergey ~ $ echo "mirror test $(date)" | sudo tee /mnt/vol3/mirror.txt
mirror test Вт 08 дек 2026 19:43:36 MSK
sudo lvs -a -o name,copy_percent,devices gr03
# 2-3. снимок ВМ, poweroff, удалён диск d6, добавлен d8 (2 ГБ)
# 4. после загрузки: /mnt/vol3 не смонтирован
lsblk; findmnt | grep vol
# 5. сообщения об ошибках
sudo journalctl -b | grep gr03
sudo dmesg | grep -iE "gr03|lvm|device-mapper|raid"
# 6. диагностика
sudo pvs; sudo vgs; sudo lvs -a -o+devices
# 7. аварийная активация
sudo vgchange -ay --activationmode degraded gr03
sudo mount /dev/gr03/lv_mirror /mnt/vol3
cat /mnt/vol3/mirror.txt
# 8. восстановление
printf 'g\nn\n\n\n\nt\nlvm\nw\n' | sudo fdisk /dev/sdh      # раздел на d8 (проверьте имя по lsblk!)
sudo pvcreate /dev/sdh1
sudo vgextend gr03 /dev/sdh1
sudo lvconvert --repair gr03/lv_mirror
sudo vgreduce --removemissing gr03
# 9. проверка
sudo lvs -a -o name,copy_percent,devices gr03
```
Ключевые выводы:
```text
Файловая система           Размер Использовано  Дост Использовано% Cмонтировано в
udev                         1,9G            0  1,9G            0% /dev
tmpfs                        393M         1,5M  391M            1% /run
/dev/sde1                     56G          17G   37G           31% /
tmpfs                        2,0G          12K  2,0G            1% /dev/shm
tmpfs                        5,0M            0  5,0M            0% /run/lock
tmpfs                        1,0M            0  1,0M            0% /run/credentials/systemd-journald.service
tmpfs                        2,0G          16K  2,0G            1% /tmp
/dev/mapper/gr01-lv_linear   3,9G         796K  3,7G            1% /mnt/vol1
/dev/mapper/gr02-lv_stripe   3,9G         1,1M  3,7G            1% /mnt/vol2
tmpfs                        393M          88K  393M            1% /run/user/1000
 
дек 07 20:39:58 Debian systemd[1]: Listening on lvm2-lvmpolld.socket - LVM2 poll daemon socket.
дек 07 20:39:58 Debian systemd[1]: Starting lvm2-monitor.service - Monitoring of LVM2 mirrors, snapshots etc. using dmeventd or progress polling...
дек 07 20:39:58 Debian lvm[338]:   1 logical volume(s) in volume group "gr01" monitored
дек 07 20:39:58 Debian lvm[338]:   1 logical volume(s) in volume group "gr02" monitored
дек 07 20:39:58 Debian lvm[338]:   WARNING: Couldn't find device with uuid 71D47u-Cc4t-Lq3T-EcEz-QlLz-m8m3-fwOST5.
дек 07 20:39:58 Debian lvm[338]:   WARNING: VG gr03 is missing PV 71D47u-Cc4t-Lq3T-EcEz-QlLz-m8m3-fwOST5 (last written to /dev/sdh1).
дек 07 20:39:58 Debian systemd[1]: Finished lvm2-monitor.service - Monitoring of LVM2 mirrors, snapshots etc. using dmeventd or progress polling.
дек 07 20:39:59 Debian lvm[476]: PV /dev/sdi1 online, VG gr02 is complete.
дек 07 20:39:59 Debian lvm[475]: PV /dev/sdf1 online, VG gr02 is complete.
дек 07 20:39:59 Debian lvm[476]: VG gr02 finished
дек 07 20:39:59 Debian lvm[475]: VG gr02 finished
дек 07 20:39:59 Debian lvm[481]: PV /dev/sdd1 online, VG gr01 is complete.
дек 07 20:39:59 Debian lvm[481]: VG gr01 finished
дек 07 20:39:59 Debian lvm[482]: PV /dev/sdb1 online, VG gr01 is complete.
дек 07 20:39:59 Debian lvm[482]: VG gr01 finished
дек 07 20:39:59 Debian lvm[483]: PV /dev/sdh1 online, VG gr03 incomplete (need 1).
дек 07 20:39:59 Debian lvm[484]: PV /dev/sdc1 online, VG gr01 is complete.
дек 07 20:39:59 Debian lvm[484]: VG gr01 finished
дек 07 20:40:05 Debian containerd[950]: time="2026-12-07T20:40:05.241477432+03:00" level=info msg="starting cri plugin" config="{\"containerd\":{\"defaultRuntimeName\":\"runc\",\"runtimes\":{\"runc\":{\"runtimeType\":\"io.containerd.runc.v2\",\"runtimePath\":\"\",\"PodAnnotations\":null,\"ContainerAnnotations\":null,\"options\":{\"BinaryName\":\"\",\"CriuImagePath\":\"\",\"CriuWorkPath\":\"\",\"IoGid\":0,\"IoUid\":0,\"NoNewKeyring\":false,\"Root\":\"\",\"ShimCgroup\":\"\",\"SystemdCgroup\":false},\"privileged_without_host_devices\":false,\"privileged_without_host_devices_all_devices_allowed\":false,\"cgroupWritable\":false,\"baseRuntimeSpec\":\"\",\"cniConfDir\":\"\",\"cniMaxConfNum\":0,\"snapshotter\":\"\",\"sandboxer\":\"podsandbox\",\"disablePauseImagePull\":false,\"io_type\":\"\"}},\"ignoreBlockIONotEnabledErrors\":false,\"ignoreRdtNotEnabledErrors\":false},\"cni\":{\"binDirs\":[\"/opt/cni/bin\"],\"confDir\":\"/etc/cni/net.d\",\"maxConfNum\":1,\"setupSerially\":false,\"confTemplate\":\"\",\"ipPref\":\"\",\"useInternalLoopback\":false},\"enableSelinux\":false,\"selinuxCategoryRange\":1024,\"maxContainerLogLineSize\":16384,\"disableApparmor\":false,\"restrictOOMScoreAdj\":false,\"disableProcMount\":false,\"unsetSeccompProfile\":\"\",\"tolerateMissingHugetlbController\":true,\"disableHugetlbController\":true,\"device_ownership_from_security_context\":false,\"ignoreImageDefinedVolumes\":false,\"netnsMountsUnderStateDir\":false,\"enableUnprivilegedPorts\":true,\"enableUnprivilegedICMP\":true,\"cdiSpecDirs\":[\"/etc/cdi\",\"/var/run/cdi\"],\"drainExecSyncIOTimeout\":\"0s\",\"ignoreDeprecationWarnings\":null,\"statsCollectPeriod\":\"\",\"statsRetentionPeriod\":\"\",\"enableCRIU\":true,\"containerdRootDir\":\"/var/lib/containerd\",\"containerdEndpoint\":\"/run/containerd/containerd.sock\",\"rootDir\":\"/var/lib/containerd/io.containerd.grpc.v1.cri\",\"stateDir\":\"/run/containerd/io.containerd.grpc.v1.cri\"}"
дек 07 20:40:39 Debian gnome-session[2085]: gnome-session-binary[2085]: GnomeDesktop-WARNING: Could not create transient scope for PID 2234: GDBus.Error:org.freedesktop.DBus.Error.UnixProcessIdUnknown: Failed to set unit properties: No such process
дек 07 20:40:39 Debian gnome-session-binary[2085]: GnomeDesktop-WARNING: Could not create transient scope for PID 2234: GDBus.Error:org.freedesktop.DBus.Error.UnixProcessIdUnknown: Failed to set unit properties: No such process
дек 07 20:40:40 Debian gnome-session[2085]: gnome-session-binary[2085]: GnomeDesktop-WARNING: Could not create transient scope for PID 2254: GDBus.Error:org.freedesktop.DBus.Error.UnixProcessIdUnknown: Failed to set unit properties: No such process
дек 07 20:40:40 Debian gnome-session-binary[2085]: GnomeDesktop-WARNING: Could not create transient scope for PID 2254: GDBus.Error:org.freedesktop.DBus.Error.UnixProcessIdUnknown: Failed to set unit properties: No such process
дек 07 20:40:40 Debian gnome-session[2085]: gnome-session-binary[2085]: GnomeDesktop-WARNING: Could not create transient scope for PID 2262: GDBus.Error:org.freedesktop.DBus.Error.UnixProcessIdUnknown: Failed to set unit properties: No such process
дек 07 20:40:40 Debian gnome-session-binary[2085]: GnomeDesktop-WARNING: Could not create transient scope for PID 2262: GDBus.Error:org.freedesktop.DBus.Error.UnixProcessIdUnknown: Failed to set unit properties: No such process
дек 07 20:40:41 Debian gsd-usb-protect[2311]: Failed to fetch USBGuard parameters: GDBus.Error:org.freedesktop.DBus.Error.ServiceUnknown: The name org.usbguard1 was not provided by any .service files
дек 07 20:41:29 Debian systemd[1]: Dependency failed for mnt-vol3.mount - /mnt/vol3.
дек 07 20:41:29 Debian systemd[1]: mnt-vol3.mount: Job mnt-vol3.mount/start failed with result 'dependency'.

дек 07 20:39:58 Debian kernel: mtrr: your CPUs had inconsistent variable MTRR settings
дек 07 20:39:58 Debian kernel: acpi PNP0A03:00: fail to add MMCONFIG information, can't access extended configuration space under this bridge
дек 07 20:39:58 Debian kernel: vmwgfx 0000:00:02.0: [drm] *ERROR* vmwgfx seems to be running on an unsupported hypervisor.
дек 07 20:39:58 Debian kernel: vmwgfx 0000:00:02.0: [drm] *ERROR* This configuration is likely broken.
дек 07 20:39:58 Debian kernel: vmwgfx 0000:00:02.0: [drm] *ERROR* Please switch to a supported graphics device to avoid problems.
дек 07 20:39:58 Debian kernel: ata3.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata3.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata4.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata4.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata5.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata5.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata6.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata6.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata7.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata7.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata8.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata8.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata9.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata9.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata10.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata10.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata11.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: ata11.00: LPM support broken, forcing max_power
дек 07 20:39:58 Debian kernel: device-mapper: core: CONFIG_IMA_DISABLE_HTABLE is disabled. Duplicate IMA measurements will not be recorded in the IMA log.
дек 07 20:39:58 Debian systemd-ssh-generator[323]: Failed to query local AF_VSOCK CID: Cannot assign requested address
дек 07 20:39:58 Debian (sd-exec-[315]: /usr/lib/systemd/system-generators/systemd-ssh-generator failed with exit status 1.
дек 07 20:39:58 Debian systemd-udevd[401]: /usr/lib/udev/rules.d/90-alsa-restore.rules:18 GOTO="alsa_restore_std" has no matching label, ignoring.
дек 07 20:39:58 Debian systemd-udevd[401]: /usr/lib/udev/rules.d/90-alsa-restore.rules:18 The line has no effect any more, dropping.
дек 07 20:39:58 Debian systemd-udevd[401]: /usr/lib/udev/rules.d/90-alsa-restore.rules:22 GOTO="alsa_restore_std" has no matching label, ignoring.
дек 07 20:39:58 Debian systemd-udevd[401]: /usr/lib/udev/rules.d/90-alsa-restore.rules:22 The line has no effect any more, dropping.
дек 07 20:39:59 Debian lvm[476]: PV /dev/sdi1 online, VG gr02 is complete.
дек 07 20:39:59 Debian lvm[475]: PV /dev/sdf1 online, VG gr02 is complete.
дек 07 20:39:59 Debian lvm[476]: VG gr02 finished
дек 07 20:39:59 Debian lvm[475]: VG gr02 finished
дек 07 20:39:59 Debian lvm[481]: PV /dev/sdd1 online, VG gr01 is complete.
дек 07 20:39:59 Debian lvm[481]: VG gr01 finished
дек 07 20:39:59 Debian lvm[482]: PV /dev/sdb1 online, VG gr01 is complete.
дек 07 20:39:59 Debian lvm[482]: VG gr01 finished
дек 07 20:39:59 Debian lvm[483]: PV /dev/sdh1 online, VG gr03 incomplete (need 1).
дек 07 20:39:59 Debian lvm[484]: PV /dev/sdc1 online, VG gr01 is complete.
дек 07 20:39:59 Debian lvm[484]: VG gr01 finished
дек 07 20:40:05 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activating service name='org.freedesktop.systemd1' requested by ':1.2' (uid=110 pid=1034 comm="/usr/libexec/gnome-session-binary --autostart /usr")
дек 07 20:40:05 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activated service 'org.freedesktop.systemd1' failed: Process org.freedesktop.systemd1 exited with status 1
дек 07 20:40:05 Debian gnome-session-binary[1034]: WARNING: Could not check if unit gnome-session-wayland@gnome-login.target is active: Ошибка вызова StartServiceByName для org.freedesktop.systemd1: Process org.freedesktop.systemd1 exited with status 1
дек 07 20:40:05 Debian wireplumber[1022]: default: Failed to get percentage from UPower: org.freedesktop.DBus.Error.NameHasNoOwner
дек 07 20:40:05 Debian pipewire[1018]: spa.alsa: open failed: Нет такого устройства или адреса
дек 07 20:40:05 Debian wireplumber[1022]: spa.bluez5: BlueZ system service is not available
дек 07 20:40:05 Debian kernel: kauditd_printk_skb: 113 callbacks suppressed
дек 07 20:40:07 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activating service name='org.a11y.Bus' requested by ':1.4' (uid=110 pid=1089 comm="/usr/bin/gnome-shell")
дек 07 20:40:07 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Successfully activated service 'org.a11y.Bus'
дек 07 20:40:07 Debian /usr/libexec/gdm-wayland-session[1405]: dbus-daemon[1405]: Activating service name='org.a11y.atspi.Registry' requested by ':1.0' (uid=110 pid=1089 comm="/usr/bin/gnome-shell")
дек 07 20:40:07 Debian /usr/libexec/gdm-wayland-session[1405]: dbus-daemon[1405]: Successfully activated service 'org.a11y.atspi.Registry'
дек 07 20:40:07 Debian colord[1420]: failed to get edid data: EDID length is too small
дек 07 20:40:08 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activating service name='org.gnome.Shell.Screencast' requested by ':1.3' (uid=110 pid=1089 comm="/usr/bin/gnome-shell")
дек 07 20:40:08 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activating service name='org.freedesktop.impl.portal.PermissionStore' requested by ':1.3' (uid=110 pid=1089 comm="/usr/bin/gnome-shell")
дек 07 20:40:08 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Successfully activated service 'org.freedesktop.impl.portal.PermissionStore'
дек 07 20:40:08 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activating service name='org.gnome.Shell.Notifications' requested by ':1.3' (uid=110 pid=1089 comm="/usr/bin/gnome-shell")
дек 07 20:40:08 Debian gnome-shell[1089]: Failed to parse saved session file: Не удалось открыть файл «/var/lib/gdm3/.config/mutter/sessions/104961280636a6f51d179666520580908100000010340000.ms»: Нет такого файла или каталога
дек 07 20:40:08 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Successfully activated service 'org.gnome.Shell.Notifications'
дек 07 20:40:09 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activating service name='org.freedesktop.systemd1' requested by ':1.10' (uid=110 pid=1563 comm="/usr/libexec/gsd-sharing")
дек 07 20:40:09 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activated service 'org.freedesktop.systemd1' failed: Process org.freedesktop.systemd1 exited with status 1
дек 07 20:40:09 Debian gsd-sharing[1563]: Failed to handle service change: GDBus.Error:org.freedesktop.DBus.Error.Spawn.ChildExited: Process org.freedesktop.systemd1 exited with status 1
дек 07 20:40:09 Debian gsd-sharing[1563]: Failed to handle service change: GDBus.Error:org.freedesktop.DBus.Error.Spawn.ChildExited: Process org.freedesktop.systemd1 exited with status 1
дек 07 20:40:09 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activating service name='org.freedesktop.portal.IBus' requested by ':1.25' (uid=110 pid=1606 comm="ibus-daemon --panel disable")
дек 07 20:40:09 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activating service name='org.freedesktop.systemd1' requested by ':1.21' (uid=110 pid=1648 comm="/usr/libexec/gsd-housekeeping")
дек 07 20:40:09 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activated service 'org.freedesktop.systemd1' failed: Process org.freedesktop.systemd1 exited with status 1
дек 07 20:40:09 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Successfully activated service 'org.freedesktop.portal.IBus'
дек 07 20:40:09 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activating service name='org.gnome.ScreenSaver' requested by ':1.20' (uid=110 pid=1652 comm="/usr/libexec/gsd-power")
дек 07 20:40:09 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Successfully activated service 'org.gnome.ScreenSaver'
дек 07 20:40:09 Debian gsd-media-keys[1604]: Failed to grab accelerator for keybinding settings:playback-repeat
дек 07 20:40:09 Debian gsd-media-keys[1604]: Failed to grab accelerator for keybinding settings:hibernate
дек 07 20:40:10 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activating service name='org.freedesktop.portal.IBus' requested by ':1.37' (uid=110 pid=1817 comm="ibus-daemon --panel disable -r --xim")
дек 07 20:40:10 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Successfully activated service 'org.freedesktop.portal.IBus'
дек 07 20:40:10 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Successfully activated service 'org.gnome.Shell.Screencast'
дек 07 20:40:10 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activating service name='org.freedesktop.portal.Desktop' requested by ':1.41' (uid=110 pid=1816 comm="/usr/libexec/mutter-x11-frames")
дек 07 20:40:10 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activating service name='org.freedesktop.portal.Documents' requested by ':1.42' (uid=110 pid=1864 comm="/usr/libexec/xdg-desktop-portal")
дек 07 20:40:10 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Successfully activated service 'org.freedesktop.portal.Documents'
дек 07 20:40:10 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activating service name='org.freedesktop.impl.portal.desktop.gnome' requested by ':1.42' (uid=110 pid=1864 comm="/usr/libexec/xdg-desktop-portal")
дек 07 20:40:10 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activating service name='org.gnome.Settings.GlobalShortcutsProvider' requested by ':1.44' (uid=110 pid=1881 comm="/usr/libexec/xdg-desktop-portal-gnome")
дек 07 20:40:10 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Successfully activated service 'org.gnome.Settings.GlobalShortcutsProvider'
дек 07 20:40:10 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Successfully activated service 'org.freedesktop.impl.portal.desktop.gnome'
дек 07 20:40:10 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activating service name='org.freedesktop.impl.portal.desktop.gtk' requested by ':1.42' (uid=110 pid=1864 comm="/usr/libexec/xdg-desktop-portal")
дек 07 20:40:10 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Successfully activated service 'org.freedesktop.impl.portal.desktop.gtk'
дек 07 20:40:10 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Activating service name='org.freedesktop.secrets' requested by ':1.42' (uid=110 pid=1864 comm="/usr/libexec/xdg-desktop-portal")
дек 07 20:40:10 Debian gnome-keyring-daemon[1914]: discover_other_daemon: 1
дек 07 20:40:17 Debian kernel: clocksource: Long readout interval, skipping watchdog check: cs_nsec: 3377106870 wd_nsec: 3377105465
дек 07 20:40:37 Debian xdg-desktop-por[1864]: Failed to create secret proxy: Ошибка вызова StartServiceByName для org.freedesktop.secrets: Истекло время ожидания
дек 07 20:40:37 Debian xdg-desktop-por[1864]: No skeleton to export
дек 07 20:40:37 Debian /usr/libexec/gdm-wayland-session[1914]: discover_other_daemon: 1
дек 07 20:40:37 Debian /usr/libexec/gdm-wayland-session[1030]: dbus-daemon[1030]: [session uid=110 pid=1030 pidfd=5] Successfully activated service 'org.freedesktop.portal.Desktop'
дек 07 20:40:37 Debian gdm-password][1925]: gkr-pam: unable to locate daemon control file
дек 07 20:40:38 Debian pipewire[1964]: spa.alsa: open failed: Нет такого устройства или адреса
дек 07 20:40:38 Debian wireplumber[1967]: spa.bluez5: BlueZ system service is not available
дек 07 20:40:38 Debian gnome-keyring-daemon[2109]: discover_other_daemon: 1
дек 07 20:40:38 Debian gnome-keyring-daemon[2112]: discover_other_daemon: 1
дек 07 20:40:38 Debian gnome-keyring-daemon[2113]: discover_other_daemon: 1
дек 07 20:40:39 Debian systemd[1941]: Dependency failed for org.gnome.SettingsDaemon.XSettings.service - GNOME XSettings service.
дек 07 20:40:39 Debian at-spi2-registr[2152]: Failed to register client: GDBus.Error:org.gnome.SessionManager.AlreadyRegistered: Unable to register client
дек 07 20:40:39 Debian at-spi2-registr[2152]: Unable to register client with session manager
дек 07 20:40:39 Debian gnome-session-binary[2085]: GnomeDesktop-WARNING: Could not create transient scope for PID 2234: GDBus.Error:org.freedesktop.DBus.Error.UnixProcessIdUnknown: Failed to set unit properties: No such process
дек 07 20:40:40 Debian gnome-session-binary[2085]: GnomeDesktop-WARNING: Could not create transient scope for PID 2254: GDBus.Error:org.freedesktop.DBus.Error.UnixProcessIdUnknown: Failed to set unit properties: No such process
дек 07 20:40:40 Debian gnome-session-binary[2085]: GnomeDesktop-WARNING: Could not create transient scope for PID 2262: GDBus.Error:org.freedesktop.DBus.Error.UnixProcessIdUnknown: Failed to set unit properties: No such process
дек 07 20:40:41 Debian gsd-usb-protect[2311]: Failed to fetch USBGuard parameters: GDBus.Error:org.freedesktop.DBus.Error.ServiceUnknown: The name org.usbguard1 was not provided by any .service files
дек 07 20:40:42 Debian gsd-xsettings[2560]: Failed to get current UI scaling factor: GDBus.Error:org.freedesktop.DBus.Error.NameHasNoOwner: Name "org.gnome.Mutter.X11" does not exist
дек 07 20:40:42 Debian gsd-media-keys[2233]: Failed to grab accelerator for keybinding settings:hibernate
дек 07 20:40:42 Debian gsd-media-keys[2233]: Failed to grab accelerator for keybinding settings:playback-repeat
дек 07 20:40:43 Debian gnome-shell[1089]: Connection to xwayland lost
дек 07 20:40:43 Debian gnome-shell[1089]: Xwayland terminated, exiting since it was mandatory
дек 07 20:40:43 Debian gnome-shell[1089]: JS ERROR: Gio.IOErrorEnum: Xwayland exited unexpectedly
                                             @resource:///org/gnome/shell/ui/init.js:21:20
дек 07 20:40:52 Debian gnome-software[2250]: Only 0 apps for curated list, hiding
дек 07 20:40:53 Debian gnome-software[2250]: Only 0 apps for recent list, hiding
дек 07 20:40:55 Debian gnome-software[2250]: failed to get featured apps: no apps to show
дек 07 20:41:29 Debian systemd[1]: dev-disk-by\x2duuid-cff1650b\x2d59da\x2d4931\x2da041\x2d511e09ab59c4.device: Job dev-disk-by\x2duuid-cff1650b\x2d59da\x2d4931\x2da041\x2d511e09ab59c4.device/start timed out.
дек 07 20:41:29 Debian systemd[1]: Timed out waiting for device dev-disk-by\x2duuid-cff1650b\x2d59da\x2d4931\x2da041\x2d511e09ab59c4.device - /dev/disk/by-uuid/cff1650b-59da-4931-a041-511e09ab59c4.
дек 07 20:41:29 Debian systemd[1]: Dependency failed for mnt-vol3.mount - /mnt/vol3.
дек 07 20:41:29 Debian systemd[1]: Dependency failed for systemd-fsck@dev-disk-by\x2duuid-cff1650b\x2d59da\x2d4931\x2da041\x2d511e09ab59c4.service - File System Check on /dev/disk/by-uuid/cff1650b-59da-4931-a041-511e09ab59c4.
дек 07 20:45:45 Debian gnome-shell[2118]: Cursor update failed: drmModeAtomicCommit: Недопустимый аргумент
                         
```
> Примечание: после перезагрузки VG без второго диска сам не активируется, активацию `--activationmode degraded` нужно повторять.
> Имена дисков смещались (живая половина зеркала была `sdh1`, затем `sdg1`), поэтому перед `fdisk` нового диска имя сверялось по `lsblk`.
 
### Сценарий Б. Снапшот при активной записи (команды)
```bash
# консоль 2 (root)
while true; do date >> /mnt/vol1/live.txt; sleep 3; done
# консоль 1
tail -f /mnt/vol1/live.txt
sudo vgs gr01                                           # свободное место в VG
sudo lvcreate -s -n snap1 -L 1G /dev/gr01/lv_linear
sudo lvs gr01
sudo mkdir -p /mnt/snap
sudo mount -o ro /dev/gr01/snap1 /mnt/snap
# Ctrl+C во второй консоли
wc -l /mnt/snap/live.txt /mnt/vol1/live.txt
diff /mnt/snap/live.txt /mnt/vol1/live.txt
sudo umount /mnt/snap
sudo lvremove gr01/snap1
```
 
## Часть 7. Скрипт инвентаризации script_passport_v4.sh
 
### 7.1 Текст скрипта
```bash
#!/bin/bash
# script_passport_v4.sh - расширенная версия script_passport_v3.sh (добавлена дисковая подсистема)
# Использование: ./script_passport_v3.sh [-o ФАЙЛ] [-h]
# Этапы: 1) сбор сырых данных в PASSPORT/tmp  2) сборка отчётов  3) лог и очистка

set -u
export PATH="$PATH:/usr/sbin:/sbin"

FORMAT_VERSION="v4"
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
cat "$OUT_FILE"

# ======================================================================
# ЭТАП 3. Лог и очистка (cleanup вызывается по trap при выходе)
# ======================================================================
log_run
cat "$LOG_FILE"
```
 
### 7.2 Отчёт на ВМ с LVM (PASSPORT/inventory.txt, разделы «Диски» ... «LVM»)
```text
===INVENTORY (format v4)===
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
2995.194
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
  Последний вход: Последний вход в систему:          ноя22/12:59                      

Последние входы в систему:
  Смена пароля: Последний раз пароль был изменён				: ноя 23, 2026
Пользователь: sergey
  UID: 1000
  Группы: sergey sudo users project
  Последний вход: Последний вход в систему:          18:17                               

Последние входы в систему:
19:38 sudo[10170]:   sergey : TTY=pts/0 ; PWD=/home/sergey ; USER=root ; COMMAND=/usr/bin/chage -l root
19:38 sudo[10170]: pam_unix(sudo:session): session opened for user root(uid=0) by sergey(uid=1000)
19:38 sudo[10170]: pam_unix(sudo:session): session closed for user root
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
  Смена пароля: Последний раз пароль был изменён				: ноя 23, 2026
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
   3067    3003 sergey   11.1 /home/sergey/.vscode-server/cli/servers/Stable-fd90a6deb021003d28f232fd2199a70348aa3d28/server/node --dns-result-order=ipv4first /home/sergey/.vscode-server/cli/servers/Stable-fd90a6deb021003d28f232fd2199a70348aa3d28/server/out/bootstrap-fork --type=extensionHost --transformURIs --useHostProxy=false
   2233    2046 sergey    9.9 /usr/bin/gnome-shell
   2324    2190 sergey    5.6 /usr/bin/gnome-software --gapplication-service
   3079    3003 sergey    4.1 /home/sergey/.vscode-server/cli/servers/Stable-fd90a6deb021003d28f232fd2199a70348aa3d28/server/node /home/sergey/.vscode-server/cli/servers/Stable-fd90a6deb021003d28f232fd2199a70348aa3d28/server/out/bootstrap-fork --type=agentHost --logsPath /home/sergey/.vscode-server/data/logs/20261208T181824 --user-data-dir /home/sergey/.vscode-server/data --telemetry-level all
   2709    2233 sergey    3.1 /usr/libexec/mutter-x11-frames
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
===Диски===
  NAME  SIZE  SECTOR_BYTES  SECTORS_512  MODEL
  sda   60G   512           125829120    VBOX HARDDISK
  sdb   2,7G  512           5662310      VBOX HARDDISK
  sdc   2G    512           4194304      VBOX HARDDISK
  sdd   2G    512           4194304      VBOX HARDDISK
  sde   2G    512           4194304      VBOX HARDDISK
  sdf   2G    512           4194304      VBOX HARDDISK
  sdg   2G    512           4194304      VBOX HARDDISK
  sdh   2G    512           4194304      VBOX HARDDISK
  sdi   2G    512           4194304      VBOX HARDDISK
  (SECTORS_512 - число 512-байтных секторов по blockdev --getsz)
===Разделы===
  NAME  DISK  SIZE   PTTYPE  PARTUUID
  sda1  sda   56,9G  dos     d6ebd47c-01
  sda2  sda   1K     dos     d6ebd47c-02
  sda5  sda   3,1G   dos     d6ebd47c-05
  sdb1  sdb   2,7G   gpt     5f6ff95d-4bd9-442f-9cf8-0edb4933f2f4
  sdc1  sdc   2G     gpt     79d32a20-19c4-4b78-bbbc-27b834dc3e10
  sdd1  sdd   2G     gpt     e6865e49-8a5d-4f4c-8680-aaa4c3119fb6
  sde1  sde   2G     gpt     e5dc716d-2466-4144-898c-3a93c1410985
  sdf1  sdf   2G     gpt     088afc3e-9b08-4481-b374-29d676959c17
  sdg1  sdg   2G     gpt     a5269662-5efb-464b-b010-898bebc075c9
  sdh1  sdh   2G     gpt     f6c4e291-7c25-452d-bb8b-e813181e6e39
  sdi1  sdi   2G     gpt     e2e12ef7-eb68-468f-b9f2-412716aecd95
===Файловые системы===
  DEVICE                      TYPE  UUID                                  LABEL  SIZE   USED  USE%  MOUNTPOINT
  /dev/mapper/gr01-lv_linear  ext4  cf3ccfc9-64ac-40b7-8350-6d06dba288d2  -      4G     800K  1%    /mnt/vol1
  /dev/mapper/gr02-lv_stripe  ext4  9318440e-8739-4c09-987a-1def2dd00fe4  -      4G     1,1M  1%    /mnt/vol2
  /dev/mapper/gr03-lv_mirror  ext4  cff1650b-59da-4931-a041-511e09ab59c4  -      1G     284K  1%    /mnt/vol3
  /dev/sda1                   ext4  1ae39326-3828-4bbd-8958-c7ede9b1f7bf  -      56,9G  17G   31%   /
  /dev/sda5                   swap  df12a356-3c68-412f-8e51-866488c7dc08  -      3,1G   -     -     [SWAP]
  /dev/sdb1                   ext4  9541b6fe-5233-4753-89ac-059c4ee646b3  -      2,7G   -     -     не смонтирована
===Точки монтирования===
Смонтированные дисковые ФС (findmnt):
  SOURCE                      TARGET     FSTYPE  OPTIONS
  /dev/sda1                   /          ext4    rw,relatime,errors=remount-ro
  /dev/mapper/gr02-lv_stripe  /mnt/vol2  ext4    rw,relatime,stripe=32
  /dev/mapper/gr01-lv_linear  /mnt/vol1  ext4    rw,relatime
  /dev/mapper/gr03-lv_mirror  /mnt/vol3  ext4    rw,relatime

Сверка с /etc/fstab:
  FSTAB_SOURCE                               MOUNTPOINT     TYPE         OPTIONS            STATUS
  UUID=1ae39326-3828-4bbd-8958-c7ede9b1f7bf  /              ext4         errors=remount-ro  смонтирована
  UUID=df12a356-3c68-412f-8e51-866488c7dc08  none           swap         sw                 swap активен
  /dev/sr0                                   /media/cdrom0  udf,iso9660  user,noauto        НЕТ СМОНТИРОВАННОЙ ФС (noauto)
  UUID=cf3ccfc9-64ac-40b7-8350-6d06dba288d2  /mnt/vol1      ext4         defaults,nofail    смонтирована (nofail)
  UUID=9318440e-8739-4c09-987a-1def2dd00fe4  /mnt/vol2      ext4         defaults,nofail    смонтирована (nofail)
  UUID=cff1650b-59da-4931-a041-511e09ab59c4  /mnt/vol3      ext4         defaults,nofail    смонтирована (nofail)

Записи fstab без смонтированной ФС:
  /dev/sr0 -> /media/cdrom0 (udf,iso9660)
===LVM===
Физические тома (pvs):
  PV         VG    Fmt   Attr  PSize   PFree
  /dev/sdc1  gr01  lvm2  a--   <2,00g  0
  /dev/sdd1  gr01  lvm2  a--   <2,00g  0
  /dev/sde1  gr02  lvm2  a--   <2,00g  0
  /dev/sdf1  gr02  lvm2  a--   <2,00g  0
  /dev/sdg1  gr03  lvm2  a--   <2,00g  1016,00m
  /dev/sdh1  gr03  lvm2  a--   <2,00g  1016,00m
  /dev/sdi1  gr01  lvm2  a--   <2,00g  <1,99g

Группы томов (vgs):
  VG    #PV  #LV  Attr    VSize   VFree
  gr01  3    1    wz--n-  <5,99g  <1,99g
  gr02  2    1    wz--n-  3,99g   0
  gr03  2    1    wz--n-  3,99g   1,98g

Логические тома (lvs):
  LV         VG    Attr        LSize
  lv_linear  gr01  -wi-ao----  4,00g
  lv_stripe  gr02  -wi-ao----  3,99g
  lv_mirror  gr03  rwi-aor---  1,00g

Тип отображения и устройства (lvs -a -o+devices):
  LV                    VG    Type     Devices
  lv_linear             gr01  linear   /dev/sdd1(0)
  lv_linear             gr01  linear   /dev/sdc1(0)
  lv_linear             gr01  linear   /dev/sdi1(0)
  lv_stripe             gr02  striped  /dev/sde1(0),/dev/sdf1(0)
  lv_mirror             gr03  raid1    lv_mirror_rimage_0(0),lv_mirror_rimage_1(0)
  [lv_mirror_rimage_0]  gr03  linear   /dev/sdg1(1)
  [lv_mirror_rimage_1]  gr03  linear   /dev/sdh1(1)
  [lv_mirror_rmeta_0]   gr03  linear   /dev/sdg1(0)
  [lv_mirror_rmeta_1]   gr03  linear   /dev/sdh1(0)
```
 
### 7.3 Отчёт на ВМ без LVM 
```text
===LVM===
Физические тома (pvs):
  PV         VG    Fmt   Attr  PSize   PFree
  /dev/sdc1  gr01  lvm2  a--   <2,00g  0
  /dev/sdd1  gr01  lvm2  a--   <2,00g  0
  /dev/sde1  gr02  lvm2  a--   <2,00g  0
  /dev/sdf1  gr02  lvm2  a--   <2,00g  0
  /dev/sdg1  gr03  lvm2  a--   <2,00g  1016,00m
  /dev/sdh1  gr03  lvm2  a--   <2,00g  1016,00m
  /dev/sdi1  gr01  lvm2  a--   <2,00g  <1,99g

Группы томов (vgs):
  VG    #PV  #LV  Attr    VSize   VFree
  gr01  3    1    wz--n-  <5,99g  <1,99g
  gr02  2    1    wz--n-  3,99g   0
  gr03  2    1    wz--n-  3,99g   1,98g

Логические тома (lvs):
  LV         VG    Attr        LSize
  lv_linear  gr01  -wi-ao----  4,00g
  lv_stripe  gr02  -wi-ao----  3,99g
  lv_mirror  gr03  rwi-aor---  1,00g

Тип отображения и устройства (lvs -a -o+devices):
  LV                    VG    Type     Devices
  lv_linear             gr01  linear   /dev/sdd1(0)
  lv_linear             gr01  linear   /dev/sdc1(0)
  lv_linear             gr01  linear   /dev/sdi1(0)
  lv_stripe             gr02  striped  /dev/sde1(0),/dev/sdf1(0)
  lv_mirror             gr03  raid1    lv_mirror_rimage_0(0),lv_mirror_rimage_1(0)
  [lv_mirror_rimage_0]  gr03  linear   /dev/sdg1(1)
  [lv_mirror_rimage_1]  gr03  linear   /dev/sdh1(1)
  [lv_mirror_rmeta_0]   gr03  linear   /dev/sdg1(0)
  [lv_mirror_rmeta_1]   gr03  linear   /dev/sdh1(0)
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
```
 
### 7.4 Содержимое лога (PASSPORT/log/report.log)
```text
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
```

# Ответы на вопросы и задания
 
## 1. Что такое inode? Какие поля он содержит в ext4?
 
Inode (index node) — структура файловой системы, в которой хранятся **метаданные файла**: всё, кроме имени и самих данных. Имя файла хранится в записи каталога, которая ссылается на номер inode; поэтому у одного inode может быть несколько имён (жёсткие ссылки). Число inode задаётся при `mkfs` и потом не меняется: можно исчерпать inode при свободных блоках (смотрится `df -i`).
 
Основные поля inode в ext4 (размер inode по умолчанию 256 байт):
 
- тип файла и права доступа (`i_mode`);
- владелец и группа (UID, GID);
- размер файла;
- временные метки: доступа (atime), изменения содержимого (mtime), изменения inode (ctime), создания (crtime), с наносекундной точностью;
- счётчик жёстких ссылок;
- число занятых блоков;
- флаги (например, использование extents, immutable и др.);
- массив `i_block` (60 байт): корень дерева **extents** (в ext4 вместо прямых/косвенных указателей ext3), описывающего, где лежат данные;
- версия (generation), ссылка на блок ACL, контрольная сумма inode, дополнительные поля (`extra_isize`) и место под расширенные атрибуты.
 
## 2. Что такое блок в Части 2 и чем он отличается от сектора диска?
 
**Блок** файловой системы — минимальная единица выделения места, на уровне ФС; для ext4 обычно 4096 байт (`Block size` в `tune2fs -l`). Именно блоками считаются `Block count`, `Free blocks`, `Reserved block count`.
 
**Сектор** — минимальная единица, которую читает и пишет само устройство: 512 байт или 4096 (см. `blockdev --getss`). Уровень сектора — аппаратный/драйверный.
 
Различия: блок задаётся при создании ФС и привязан к ней, сектор — свойство диска; блок кратен сектору (4096 = 8 секторов по 512 байт); `blockdev --getsz` всегда считает в 512-байтных единицах. Блок не может быть меньше сектора.
 
## 3. Как увеличен раздел в Части 3? Команды, суть действий, почему важен порядок
 
Команды: `umount /mnt/disk1` → `fdisk -l` (запомнить `Start`) → `fdisk /dev/sdb`: `d` (удалить раздел), `n` (создать с **тем же начальным сектором** и до конца диска), на вопрос об удалении сигнатуры ext4 ответить **N**, `w` → при необходимости `partprobe` → `e2fsck -f /dev/sdb1` → `resize2fs /dev/sdb1` → `mount` и проверка файла и `df -h`.
 
Суть: в таблице разделов запись о разделе пересоздаётся с большей границей конца; данные при этом не трогаются, потому что начало раздела то же, а сигнатура ФС сохранена. После этого ФС «не знает» о новом месте, и `resize2fs` растягивает её до конца раздела.
 
Порядок важен:
1. Сначала увеличивается **контейнер** (раздел), потом **содержимое** (ФС). ФС нельзя растянуть за границы раздела.
2. Начальный сектор должен совпасть, иначе ФС окажется смещённой и данные станут нечитаемыми; отказ от удаления сигнатуры сохраняет суперблок.
3. ФС размонтирована на время изменения таблицы разделов, чтобы не писать в раздел, который пересоздаётся.
4. `e2fsck -f` перед `resize2fs` обязателен: утилита требует заведомо целой ФС.
 
## 4. Почему в fstab лучше UUID или имя LVM-тома, а не /dev/sdX? Зачем `nofail`?
 
Имена `/dev/sdX` присваиваются при обнаружении дисков и зависят от порядка, добавления/удаления дисков и контроллеров. В этой работе это проявилось: после удаления диска d6 живая половина зеркала переехала с `/dev/sdh1` на `/dev/sdg1`. Запись с `/dev/sdX` в fstab могла бы смонтировать не то устройство или не найти его. UUID прописан в самой ФС и не зависит от порядка. Для LVM имя `/dev/mapper/VG-LV` (или `/dev/VG/LV`) стабильно, определяется метаданными LVM.
 
Опция `nofail` означает, что отсутствие устройства или ошибка монтирования **не считается критической**: загрузка продолжается. Без неё при отсутствии диска systemd ждёт и падает в аварийный режим (emergency mode), как при недоступной ФС из `local-fs.target`. В сценарии А именно благодаря `nofail` ВМ загрузилась без `/mnt/vol3`.
 
## 5. Чем различаются линейный, чередующийся и зеркальный тома? Что при отказе одного диска?
 
| Тип | Как хранятся данные | Свойства | Отказ одного диска |
|---|---|---|---|
| Линейный (`lv_linear`) | Экстенты последовательно занимают сначала один PV, потом следующий | Объём = сумма, простое наращивание, без избыточности | Теряется часть тома, ФС повреждена; практически том ненадёжен, нужен восстановление из копии |
| Чередующийся (`lv_stripe`, `-i 2 -I 64`) | Данные делятся на куски по 64 КБ, которые по кругу пишутся на 2 диска | Выше скорость при параллельном доступе, избыточности нет | Теряется каждый второй кусок всех больших файлов; **том утрачен целиком** |
| Зеркальный (`lv_mirror`, raid1, `-m 1`) | Каждый блок пишется на оба диска | Полезный объём = один диск, чтение быстрее, избыточность | Том работает в деградированном режиме без потери данных; нужно заменить диск и пересинхронизировать (`lvconvert --repair`) |
 
## 6. Можно ли расширить lv_stripe ещё одним диском с единственным разделом?
 
Нет, по умолчанию не получится. `lv_stripe` создан с `-i 2` (2 полосы) и занял всё свободное место `gr02`. Для расширения чередующегося тома LVM должен выделить новые экстенты **с тем же числом полос**, то есть на двух разных PV одновременно. Один дополнительный PV даёт место только на одном устройстве, и `lvextend` завершится ошибкой вроде `Insufficient suitable allocatable extents for logical volume`.
 
Что нужно: добавить в VG **два** новых PV (два диска/раздела) через `vgextend gr02 ...` и выполнить `lvextend -r -L +<размер> /dev/gr02/lv_stripe`. Альтернатива: расширить с `-i 1` (добавится нелинейный по полосам сегмент без чередования), но тогда новая часть тома теряет преимущество striping, поэтому так делают редко.
 
## 7. Почему расширение тома не потребовало размонтирования, а изменение раздела в Части 3 потребовало?
 
В Части 4 расширяется логический том LVM: `lvextend` добавляет экстенты через device-mapper «на лету», ядро сразу видит новый размер устройства, а ext4 умеет **онлайн-увеличение** (`resize2fs` на смонтированной ФС, вызывается ключом `-r`). Адреса существующих данных при этом не меняются.
 
В Части 3 меняется **таблица разделов** диска. Пока раздел используется (ФС смонтирована), ядро держит старую геометрию, и перечитать таблицу (`partprobe`/`BLKRRPART`) для занятого раздела нельзя. К тому же удаление и пересоздание раздела под работающей ФС рискованно: любая запись в этот момент может привести к порче данных. Кроме того, `e2fsck -f` можно выполнять только на размонтированной ФС. Поэтому в Части 3 безопасно только с `umount`.
 
## 8. Почему снапшота в 1 ГБ хватило для большего тома? Что будет при заполнении?
 
Классический LVM-снапшот хранит не копию тома, а **только изменённые блоки оригинала** (copy-on-write): при первой записи в блок оригинала старое содержимое копируется в область снапшота, после чего блок перезаписывается. Неизменённые данные читаются из оригинала. Поэтому размер снапшота определяется **объёмом изменений** за время его существования, а не размером тома. В нашем сценарии записывался только небольшой файл `live.txt` (одна строка раз в 3 секунды), поэтому 1 ГБ хватило с большим запасом (`Data%` в `lvs` показывает занятость).
 
Если снапшот заполнится, он становится **недействительным (invalid)**: LVM не может сохранить старые блоки, снапшот перестаёт быть согласованным и его нельзя использовать (монтирование и чтение завершаются ошибкой), остаётся только удалить. Оригинальный том при этом **не страдает**. Чтобы избежать этого, снапшот можно расширить (`lvextend`), либо включить автоматическое расширение (`snapshot_autoextend_threshold` в `lvm.conf`).
 
## 9. Отличались ли файлы в снапшоте и в оригинале? Почему?
 
Да, отличались (подставьте свои числа: `<N>` строк в снапшоте против `<M>` в оригинале). Снапшот фиксирует состояние тома **на момент своего создания**, а цикл `while true; do date >> ...` продолжал дописывать строки в оригинал, пока я монтировал снапшот и останавливал запись. `diff` показывает только строки, добавленные после создания снапшота (отмечены `>`); начало файла совпадает. Так как снапшот «замороженный», файл в нём не растёт, а в оригинале продолжал расти до остановки цикла.
 
Замечание: снапшот смонтированной ext4 делается без остановки записи, поэтому он «аварийно согласован» (как после внезапного отключения питания). Последняя строка в снапшоте теоретически могла оказаться неполной; для строго согласованной копии нужно перед снапшотом заморозить ФС (`fsfreeze`) или остановить запись.
 
## 10. Почему зеркало (raid1) не заменяет резервное копирование?
 
Зеркало защищает только от **отказа одного носителя** (непрерывность работы). Оно мгновенно реплицирует любое изменение на обе копии, поэтому не защищает от:
- случайного удаления или перезаписи файлов, ошибок пользователя и администратора;
- повреждения данных на уровне ФС или ПО, вирусов и шифровальщиков;
- потери всего сервера (пожар, кража, сбой контроллера, ошибка питания), так как оба диска находятся в одном месте;
- отказа второго диска во время пересинхронизации после замены первого.
 
Резервная копия — это отдельная копия на другом носителе или в другом месте, с историей версий. Снапшот тоже не бэкап, так как лежит в той же VG и зависит от оригинала.
 
## 11. Как скрипт определяет отсутствие LVM? Как он поведёт себя без прав root?
 
Определение: в этапе 1 проверяется наличие утилит `pvs`, `vgs`, `lvs` (`command -v`). Если они есть, выполняются `pvs`, `vgs`, `lvs` с разделителем `|`, вывод пишется во временные файлы. В разделе «LVM» (`section_lvm`) проверяется, что `pvs.tmp` содержит хотя бы заголовок и одну строку с данными. Если утилит нет, команды вернули ошибку или физических томов нет, файл пуст, и в отчёт пишется «LVM не используется», без ошибки и без остановки скрипта (ошибки `|| true`, предупреждения LVM уходят в отдельный блок).
 
Без root: `check_privileges` в начале проверяет `id -u`. Если пользователь не root, он должен быть в группе `sudo` с рабочим `sudo -v`; тогда привилегированные команды (`blockdev`, `blkid`, `pvs/vgs/lvs`, `sshd -T`, чтение `/etc/shadow`) запускаются через `run_priv` с `sudo`. Если прав нет, скрипт сообщает «Недостаточно прав...» и завершается с кодом 2 **до сбора данных**: частичный отчёт без root не формируется. (Если бы привилегированные команды всё же запустились без прав, `blockdev` и `pvs` дали бы ошибку, поля были бы «-» и «LVM не используется».)
 
## 12. (Для желающих) Чем LVM отличается от программного RAID mdadm? Когда что выбрать?
 
**mdadm (md)** — программный RAID на уровне блочных устройств (RAID 0/1/5/6/10 и др.): объединяет диски в один массив с избыточностью и нужной производительностью. Это зрелое решение, поддерживает загрузку с массива, имеет удобный мониторинг и управление сбойными дисками. Гибкости по разметке внутри массива у него нет.
 
**LVM** — менеджер логических томов: абстракция над дисками, позволяющая нарезать, объединять, изменять размер томов на лету, делать снапшоты, thin-provisioning, переносить данные между дисками (`pvmove`). Избыточность в LVM тоже есть (raid1, raid5 и др.), но реализована поверх того же модуля ядра MD (dm-raid); как RAID-решение он менее «заточен», чем mdadm.
 
Выбор:
- нужна **простая надёжная избыточность** для дисков, корня системы, RAID 5/6/10 и привычное администрирование → **mdadm**;
- нужны **гибкие тома**: расширение, снапшоты, перенос между дисками, несколько ФС на общем пуле → **LVM**;
- часто комбинируют: LVM поверх md-массива (RAID даёт надёжность, LVM — гибкость).
 