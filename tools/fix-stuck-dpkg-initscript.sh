sudo install -Dm755 src/rustyrig-fw/packaging/rrserver.rc /etc/init.d/rrserver
sudo update-rc.d rrserver defaults
sudo dpkg --configure -a
