# Making catalog
mkdir -p PASSPORT/log
mkdir -p PASSPORT/tmp

# Searching iformation
date > PASSPORT/tmp/date.tmp
hostname > PASSPORT/tmp/host.tmp
whoami > PASSPORT/tmp/whoi.tmp
who > PASSPORT/tmp/who.tmp
pwd > PASSPORT/tmp/directory.tmp
ls > PASSPORT/tmp/files.tmp

# Searching new information
uname -s > PASSPORT/tmp/KERNEL_NAME.tmp 
uname -r > PASSPORT/tmp/KERNEL_RELEASE.tmp 
uname -m > PASSPORT/tmp/ARCHITECTURE.tmp 
grep -E '^VERSION_ID=' /etc/os-release | cut -d= -f2 | tr -d '"' > PASSPORT/tmp/VERSION_OS.tmp
grep -m1 'model name' /proc/cpuinfo | awk -F': ' '{print $2}' > PASSPORT/tmp/CPU_MODEL.tmp
grep -m1 'cpu MHz' /proc/cpuinfo | awk -F': ' '{print $2}' > PASSPORT/tmp/CPU_MHz.tmp
nproc > PASSPORT/tmp/LOGICAL_CORES.tmp
lscpu | grep -i 'cache' > PASSPORT/tmp/CASH_SIZE.tmp
free -h | awk '/^Mem:/ {print $2}' > PASSPORT/tmp/MEMORY_SIZE.tmp
cat /sys/class/dmi/id/board_vendor 2>/dev/null > PASSPORT/tmp/BOARD_VENDOR.tmp
cat /sys/class/dmi/id/board_name 2>/dev/null > PASSPORT/tmp/BOARD_NAME.tmp
cat /sys/class/dmi/id/bios_version 2>/dev/null > PASSPORT/tmp/BIOS_VERSION.tmp
cat /sys/class/dmi/id/bios_date 2>/dev/null > PASSPORT/tmp/BIOS_DATE.tmp
lspci > PASSPORT/tmp/PCI.tmp
       
# making file passport.txt
echo "===date information===" > PASSPORT/passport.txt
cat PASSPORT/tmp/date.tmp >> PASSPORT/passport.txt
echo "===hostname information===" >> PASSPORT/passport.txt
cat PASSPORT/tmp/host.tmp >> PASSPORT/passport.txt
echo "===name of user information===" >> PASSPORT/passport.txt
cat PASSPORT/tmp/whoi.tmp >> PASSPORT/passport.txt
cat PASSPORT/tmp/who.tmp >> PASSPORT/passport.txt
echo "===information about directory===" >> PASSPORT/passport.txt
cat PASSPORT/tmp/directory.tmp >> PASSPORT/passport.txt
echo "===Files===" >> PASSPORT/passport.txt
cat PASSPORT/tmp/files.tmp >> PASSPORT/passport.txt
echo "=====================" >> PASSPORT/passport.txt
cat PASSPORT/passport.txt

# information about usage
echo "Script was launched $(date)" >> PASSPORT/log/report.log
cat PASSPORT/log/report.log

# making file inventory.txt
echo "===INVENTORY===" > PASSPORT/inventory.txt
echo "===KERNEL name===" >> PASSPORT/inventory.txt
cat PASSPORT/tmp/KERNEL_NAME.tmp  >> PASSPORT/inventory.txt
echo "===KERNEL RELEASE===" >> PASSPORT/inventory.txt
cat PASSPORT/tmp/KERNEL_RELEASE.tmp  >> PASSPORT/inventory.txt
echo "===KERNEL ARCHITECTURE===" >> PASSPORT/inventory.txt
cat PASSPORT/tmp/ARCHITECTURE.tmp  >> PASSPORT/inventory.txt
echo "===VERSION OS===" >> PASSPORT/inventory.txt
cat PASSPORT/tmp/VERSION_OS.tmp  >> PASSPORT/inventory.txt
echo "===CPU MODEL===" >> PASSPORT/inventory.txt
cat PASSPORT/tmp/CPU_MODEL.tmp  >> PASSPORT/inventory.txt
echo "===CPU MHz===" >> PASSPORT/inventory.txt
cat PASSPORT/tmp/CPU_MHz.tmp  >> PASSPORT/inventory.txt
echo "===LOGICAL CORES===" >> PASSPORT/inventory.txt
cat PASSPORT/tmp/LOGICAL_CORES.tmp  >> PASSPORT/inventory.txt
echo "===CASH SIZE===" >> PASSPORT/inventory.txt
cat PASSPORT/tmp/CASH_SIZE.tmp  >> PASSPORT/inventory.txt
echo "===MEMORY SIZE===" >> PASSPORT/inventory.txt
cat PASSPORT/tmp/MEMORY_SIZE.tmp  >> PASSPORT/inventory.txt
echo "===INFORMATION ABOUT MOTHERBOARD===" >> PASSPORT/inventory.txt
cat PASSPORT/tmp/BOARD_VENDOR.tmp  >> PASSPORT/inventory.txt
cat PASSPORT/tmp/BOARD_NAME.tmp  >> PASSPORT/inventory.txt
echo "===INFORMATION ABOUT BIOS===" >> PASSPORT/inventory.txt
cat PASSPORT/tmp/BIOS_VERSION.tmp  >> PASSPORT/inventory.txt
cat PASSPORT/tmp/BIOS_DATE.tmp  >> PASSPORT/inventory.txt
echo "===INFORMATION ABOUT PCI===" >> PASSPORT/inventory.txt
cat PASSPORT/tmp/PCI.tmp  >> PASSPORT/inventory.txt
cat PASSPORT/inventory.txt

# delete all .tmp files
find PASSPORT -name "*tmp" -delete