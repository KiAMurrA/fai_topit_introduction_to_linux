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

# making file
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
cat PASSPORT/passport.txt

# information about usage
echo "Script was launched $(date)" >> PASSPORT/log/report.log
cat PASSPORT/log/report.log

# delete all .tmp files
find PASSPORT -name "*tmp" -delete

