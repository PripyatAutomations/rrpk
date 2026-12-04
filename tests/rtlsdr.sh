sudo modprobe -r rtl2832_sdr
sudo modprobe -r dvb_usb_rtl28xxu
sudo modprobe -r rtl2832

# and set it up for us
#sudo usermod -aG plugdev "$USER"
#sudo udevadm control --reload-rules

sudo usermod -aG plugdev rustyrig
sudo -u rustyrig /usr/libexec/rustyrig/rrsdr --list

