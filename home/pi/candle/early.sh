#!/bin/bash
set +e

# This runs before rc.local

BOOT_DIR="/boot"
if lsblk | grep -q $BOOT_DIR/firmware; then
    BOOT_DIR="$BOOT_DIR/firmware"
fi

echo "in Candle early"

if [ -f $BOOT_DIR/developer.txt ]; 
then
  chvt 3
fi

if [ ! -f $BOOT_DIR/candle_log.txt ]; then
	echo "$(date) - Candle early.sh: created missing candle_log.txt file" > $BOOT_DIR/candle_log.txt
fi

# NOT CURRENTLY USED, BUT COULD BE USEFUL FOR A FUTURE FIREWALL THAT BLOCKS BY DEFAULT

# Allow mDNS (avahi)
# iptables -I INPUT -p udp --dport 5353 -j ACCEPT

# Allow Ping
# iptables -I INPUT -p icmp --icmp-type echo-request -j ACCEPT

# Allow MQTT. Could be made to depend on external MQTT being allowed in the first place.
# iptables -A INPUT -p tcp -m multiport --dports 1883,1884,1885 -j ACCEPT

# Allow localsend
# iptables -I INPUT --dport 53317 -j ACCEPT

# SAFE MODE
# This mounts the safe_mode directory over the addons directory, so it seems like only the essential three addons are installed
# The user could then, for example, create a backup, fiddle with that backup, and restore it to solve any issues related to settings in persistent data

if [ -d /run ]; then
	touch /run/ble_advertisements.json
	chown pi:pi /run/ble_advertisements.json
fi

if [ -f $BOOT_DIR/candle_safe_mode.txt ]; then
	echo "candle: early.sh: detected candle_safe_mode.txt" >> /dev/kmsg
	if [ ! -d /home/pi/.webthings/addons ]; then
		mkdir -p /home/pi/.webthings/addons
	fi
	if [ -d /home/pi/.webthings/addons ] && [ -d /home/pi/safe_mode/addons ]; then
		chown pi:pi /home/pi/.webthings/addons
		sudo mount --bind /home/pi/safe_mode/addons /home/pi/.webthings/addons
		echo "candle: early.sh: safe_mode enabled" >> /dev/kmsg
	fi
fi

if [ -f $BOOT_DIR/candle_reset_database.txt ]; then
	if [ -f /home/pi/safe_mode/config/db.sqlite3 ]; then
		mkdir -p /home/pi/.webthings/config
		cp /home/pi/safe_mode/config/db.sqlite3 /home/pi/.webthings/config/db.sqlite3
		chown -R pi:pi /home/pi/.webthings/config
	fi
	rm $BOOT_DIR/candle_reset_database.txt
fi

if [ -f $BOOT_DIR/candle_wifi_country_code.txt ]; then
	SPOTTED_WIFI_COUNTRY=$(cat $BOOT_DIR/candle_wifi_country_code.txt | tr -d '\n')
	if [ "${#SPOTTED_WIFI_COUNTRY}" -eq 2 ]; then 

		echo "candle: early.sh: spotted a country code in candle_wifi_country_code.txt: -->$SPOTTED_WIFI_COUNTRY<--"

		if iw reg get | grep -q "country $SPOTTED_WIFI_COUNTRY:"; then
			echo "candle: early.sh: OK, wifi regulatory country is already set to: $SPOTTED_WIFI_COUNTRY"
		else
			echo "candle: early.sh: WARNING, changing WiFi regulatory country to: $SPOTTED_WIFI_COUNTRY"
			echo "candle: early.sh: WARNING, changing WiFi regulatory country to: $SPOTTED_WIFI_COUNTRY" >> /dev/kmsg
			iw reg set "$SPOTTED_WIFI_COUNTRY"
			sleep 1
		fi

		rm $BOOT_DIR/candle_wifi_country_code.txt
	else
		echo "candle: early.sh: ERROR, provided country code in candle_wifi_country_code.txt was of invalid length: $SPOTTED_WIFI_COUNTRY"
		echo "candle: early.sh: ERROR, provided country code in candle_wifi_country_code.txt was of invalid length: $SPOTTED_WIFI_COUNTRY" >> /dev/kmsg
		echo "$(date) - Candle early.sh: ERROR, provided country code in candle_wifi_country_code.txt was of invalid length (should be two letters): -->$SPOTTED_WIFI_COUNTRY<--" >> $BOOT_DIR/candle_log.txt
		echo "Invalid country code provided. It should be two capital letters, such as NL, GB or US." > $BOOT_DIR/candle_wifi_country_code.txt
	fi
fi

# if wifi country is not set, use NL
if iw reg get | grep -q 'country 00'; then
	echo "Candle: early.sh: wifi regulatory country was invalid (00). It should now be back to the default, NL" >> /dev/kmsg
	if grep -q "country=NL" /home/pi/.webthings/etc/wpa_supplicant/wpa_supplicant.conf; then
		echo "wpa-supplicant country code is already NL"
	else
		sed -i 's/country=.*/country=NL/g' /home/pi/.webthings/etc/wpa_supplicant/wpa_supplicant.conf
	fi
	raspi-config nonint do_wifi_country NL
	iw reg set NL
	echo "Candle: early.sh: Country code check: $(iw reg get)" >> /dev/kmsg
fi
sleep 1
if iw reg get | grep -q 'country 98'; then
	echo "Candle: early.sh: wifi regulatory country was invalid (98). It should now be back to the default, NL" >> /dev/kmsg
	if grep -q "country=NL" /home/pi/.webthings/etc/wpa_supplicant/wpa_supplicant.conf; then
		echo "wpa-supplicant country code is already NL"
	else
		sed -i 's/country=.*/country=NL/g' /home/pi/.webthings/etc/wpa_supplicant/wpa_supplicant.conf
	fi
	raspi-config nonint do_wifi_country NL
	iw reg set NL
	echo "Candle: early.sh: Country code check: $(iw reg get)" >> /dev/kmsg
fi

if iw reg get | grep -q "country 00" ; then
	iw reg set NL
	echo "$(date) - Candle early.sh: wifi regulatory country was invalid, it has been set back to the default, NL" >> $BOOT_DIR/candle_log.txt
fi

if [ -d /home/pi/.cipd-cache-dir ]; then
	echo "candle: early.sh: WARNING, changing WiFi regulatory country to: $SPOTTED_WIFI_COUNTRY" >> /dev/kmsg
	rm -rf /home/pi/.cipd-cache-dir
fi

if [ -f /usr/sbin/rfkill ]; then
	/usr/sbin/rfkill unblock wifi
fi
#if ip link show | grep -q "virbr:" ; then
#	echo "OK, virbr exists"
#else
#	if [ -f $BOOT_DIR/candle_skip_virbr_check.txt ]; then
#		echo "Warning, virbr was missing, but will not create it because candle_skip_virbr_check.txt was spotted"
#		echo "candle: early.sh: Warning, virbr was missing, but will not create it because candle_skip_virbr_check.txt was spotted" >> /dev/kmsg
#	else
#		echo "Warning, virbr was missing, creating it now"
#		echo "candle: early.sh: Warning, virbr was missing, creating it now" >> /dev/kmsg
#		nmcli connection add type bridge ifname virbr con-name CandleBridge -- ipv4.method disabled ipv6.method disabled
#	fi
#fi



#nmcli device wifi rescan ifname wlan0
#nmcli device wifi rescan

if ip link show | grep -q "mlan0:" ; then
	echo "early.sh: spotted mlan0"
	#nmcli device wifi rescan ifname mlan0
	if ip link show | grep -q "uap0:" ; then
		echo "mlan0 and uap0 exist"
	else
		if iwconfig mlan1 | grep -q "Access Point: Not-Associated"  && [ ! -f $BOOT_DIR/candle_hotspot_force_uap0.txt ]; then
			echo "It seems there is a second wireless interface with access point capability. Hotspot should use that instead of creating uap0."
		else
			echo "uap0 does not exist yet, and neither does mlan0. Creating uap0."
			echo "candle: early.sh: creating uap0" >> /dev/kmsg
			/sbin/iw dev mlan0 interface add uap0 type __ap
			nmcli device set uap0 managed true
			#ip address add 192.168.12.1/24 dev uap0
			#ifconfig uap0 192.168.12.1 netmask 255.255.255.0
			#iw dev uap0 set power_save off
			#sleep 1
		fi
		
	fi
        
elif ip link show | grep -q "wlan0:" ; then
    echo "wlan0 exists"
	#nmcli device wifi rescan ifname wlan0
	if ip link show | grep -q "uap0:"; then
		echo "wlan0 and uap0 exist"
	else
		if iwconfig wlan1 | grep -q "Access Point: Not-Associated" && [ ! -f $BOOT_DIR/candle_hotspot_force_uap0.txt ]; then
			echo "It seems there is a second wireless interface with access point capability. Hotspot should use that instead of creating uap0."
		else
			echo "uap0 does not exist yet"
			echo "candle: early.sh: creating uap0" >> /dev/kmsg
			/sbin/iw dev wlan0 interface add uap0 type __ap
			nmcli device set uap0 managed true
			#ip address add 192.168.12.1/24 dev uap0
			#ifconfig uap0 192.168.12.1 netmask 255.255.255.0
			#iw dev uap0 set power_save off
			#sleep 1
		fi
	fi
fi


#if [ -f /usr/sbin/wpa_cli ]; then
#	wpa_cli -i uap0 terminate | cat
#fi


if [ ! -f "$BOOT_DIR/candle_hotspot.txt" ] && nmcli c show --active | grep 'uap0' | grep -q 'Candle_hotspot' ; then
	#nmcli connection delete candle_hotspot
	nmcli connection modify Candle_hotspot connection.autoconnect no
	nmcli connection down Candle_hotspot
	echo "$(date) - Candle early. Disabled candle_hotspot because candle_hotspot.txt was missing from boot partition" >> /dev/kmsg
fi

if [ ! -f "$BOOT_DIR/candle_hotspot.txt" ] && nmcli c show --active | grep 'mlan1' | grep -q 'Candle_hotspot' ; then
	#nmcli connection delete candle_hotspot
	nmcli connection modify Candle_hotspot connection.autoconnect no
	nmcli connection down Candle_hotspot
	echo "$(date) - Candle early. Disabled candle_hotspot because candle_hotspot.txt was missing from boot partition" >> /dev/kmsg
fi

if [ ! -f "$BOOT_DIR/candle_hotspot.txt" ] && nmcli c show --active | grep 'wlan1' | grep -q 'Candle_hotspot' ; then
	#nmcli connection delete candle_hotspot
	nmcli connection modify Candle_hotspot connection.autoconnect no
	nmcli connection down Candle_hotspot
	echo "$(date) - Candle early. Disabled candle_hotspot because candle_hotspot.txt was missing from boot partition" >> /dev/kmsg
fi



#if [ -f /home/pi/dnsmasq_log.txt ]; then
#	rm /home/pi/dnsmasq_log.txt
#fi



# Create an alias for 'mlan0' wifi to 'wlan0' if needed
if ip link show | grep -q "mlan0:" ; then
	echo "Candle: early.sh: spotted mlan0"
	if ! ip link show | grep -q "wlan0:" ; then
		echo "Candle: early.sh: adding wifi wlan0 alias for mlan0" >> /dev/kmsg
		ip link property add dev mlan0 altname wlan0
	fi
fi

# Create an alias for 'mlan1' wifi to 'wlan1' if needed
if ip link show | grep -q "mlan1:" ; then
	echo "Candle: early.sh: spotted mlan1"
	if ! ip link show | grep -q "wlan1:" ; then
		echo "Candle: early.sh: adding wifi wlan1 alias for mlan1" >> /dev/kmsg
		ip link property add dev mlan1 altname wlan1
	fi
fi


# Ensure that any wireless connection will always attempt to reconnect
WLAN0_CONNECTION=$(nmcli -g DEVICE,NAME con | grep 'wlan0:' | sed  's/wlan0://' | tr -d '\n')
if [ -n "$WLAN0_CONNECTION" ]; then
	nmcli connection modify "$WLAN0_CONNECTION" connection.autoconnect-retries 0
fi

# Ensure that any wireless connection will always attempt to reconnect
#WLAN1_CONNECTION=$(nmcli -g DEVICE,NAME con | grep 'wlan1:' | sed  's/wlan1://' | tr -d '\n')
#if [ -n "$WLAN1_CONNECTION"]; then
#	nmcli connection modify "$WLAN1_CONNECTION" connection.autoconnect.retries 0
#fi




# If a hostname.txt file exists, use its contents to set the hostname, then remove the file
if [ -s $BOOT_DIR/hostname.txt ] && [ -s /home/pi/.webthings/etc/hostname ] && [ -s /home/pi/.webthings/etc/hosts ]; 
then
    OLD_HOSTNAME=$(head -1 /home/pi/.webthings/etc/hostname)
    NEW_HOSTNAME=$(head -1 $BOOT_DIR/hostname.txt)
    
    if [ "$OLD_HOSTNAME" == "$NEW_HOSTNAME" ]; then
        echo "candle: early.sh: OK, hostname.txt is the same as in the current hostname file ($OLD_HOSTNAME)" >> /dev/kmsg
    else
        echo "candle: early.sh: spotted different hostname from hostname.txt: $OLD_HOSTNAME to $NEW_HOSTNAME" >> /dev/kmsg
        if [ -f $BOOT_DIR/candle_first_run_complete.txt ]; then
            echo "new hostname from hostname.txt: $OLD_HOSTNAME to $NEW_HOSTNAME" >> $BOOT_DIR/candle_log.txt
        fi
        #sed -i -E -e "s/127\\.0\\.1\\.1[ \\t]+.*/127\\.0\\.1\\.1 \\t$NEW_HOSTNAME/g" /home/pi/.webthings/etc/hosts
		HOSTS=/home/pi/.webthings/etc/hosts
		NEW_HOSTS=$(sed -E "s/127\.0\.1\.1[[:space:]]+.*/127.0.1.1 $NEW_HOSTNAME/g" "$HOSTS") && printf '%s\n' "$NEW_HOSTS" > "$HOSTS"
        echo "$NEW_HOSTNAME" > /home/pi/.webthings/etc/hostname
        #rm $BOOT_DIR/hostname.txt
    fi
    
fi

# Fix hostname
/usr/bin/hostname -F /home/pi/.webthings/etc/hostname
systemctl restart avahi-daemon.service

# Timezone fix suggested by Claude
TZ_NAME=$(head -1 /home/pi/.webthings/etc/timezone)
if [ -n "$TZ_NAME" ] && [ -f "/usr/share/zoneinfo/$TZ_NAME" ]; then
	ln -nsf "/usr/share/zoneinfo/$TZ_NAME" /etc/localtime
fi


if [ -e /usr/sbin/resolvconf ]; then
    echo "Candle: early: manually calling resolvconf -u" >> /dev/kmsg
	/usr/sbin/resolvconf -u
fi

# remove Chromium singleton lock if it exists
if [ -e /home/pi/.webthings/chromium/SingletonLock ]; then
    echo "Candle: early: removing Chromium singletonLock"
    echo "Candle: early: removing Chromium singletonLock" >> /dev/kmsg
	rm /home/pi/.webthings/chromium/Singleton*
fi
if [ -L /home/pi/.webthings/chromium/SingletonLock ]; then
    echo "Candle: early: removing Chromium singletonLock"
    echo "Candle: early: removing Chromium singletonLock" >> /dev/kmsg
	rm /home/pi/.webthings/chromium/Singleton*
fi

# TODO! It seems the swap can survive the disabling during the installation process
TOTAL_MEMORY=$(grep MemTotal /proc/meminfo | awk '{print $2}')
if [ "$TOTAL_MEMORY" -gt 600000 ]; then
	if [ -f /usr/sbin/swapoff ]; then
		/usr/sbin/swapoff -a
		systemctl stop rpi-zram-writeback.timer
	fi
fi

# Avoid rare issues with not getting time from time servers on Broadcom chipsets
if [ -f /sbin/iptables ]; then
    /sbin/iptables -t mangle -I POSTROUTING 1 -o wlan0 -p udp --dport 123 -j TOS --set-tos 0x00
fi

# Do not show blinking cursor
echo 0 > /sys/class/graphics/fbcon/cursor_blink

if [ -e "/bin/ply-image" ] && [ -e /dev/fb0 ] && [ -f "$BOOT_DIR/splash.png" ] && [ -f "$BOOT_DIR/splash180.png" ]; then
	chvt 6
	if [ ! -f /boot/firmware/candle_developer.txt ] ; then
		if [ -e "$BOOT_DIR/rotate180.txt" ]; then
	        /bin/ply-image $BOOT_DIR/splash180.png
	    else
	        /bin/ply-image $BOOT_DIR/splash.png
	    fi
	    sleep 1
	fi
fi




# Set DHCPCD value
#sysctl -w net.ipv6.neigh.wlan0.retrans_time_ms=1000

#if [ -f $BOOT_DIR/candle_island.txt ] && [ -f /home/pi.webthings/addons/hotspot/island.sh ]
#then
#    echo "Candle: early: starting Island mode" >> /dev/kmsg
#	chmod +x /home/pi.webthings/addons/hotspot/island.sh
#    /home/pi.webthings/addons/hotspot/island.sh &
#fi

# For bluetooth keyboard
if lsmod | grep hidp &> /dev/null ; then
  echo "candle early: hidp kernel module already loaded" >> /dev/kmsg
else
  echo "candle early: manually loading modprobe hidp" >> /dev/kmsg
  modprobe hidp
fi

# Delete addons
if [ -f $BOOT_DIR/candle_delete_these_addons.txt ]; then
    echo "candle early: spotted candle_delete_these_addons.txt" >> /dev/kmsg
    while IFS= read -r addon || [ -n "$addon" ]; do
      addon=$(printf '%s' "$addon" | tr -d '\r' | xargs)
      # An empty name or a path would make rm -rf delete more than one addon
      case "$addon" in
        ""|.|..|*/*) continue ;;
      esac
      if [ -d "/home/pi/.webthings/addons/$addon" ]; then
          rm -rf "/home/pi/.webthings/addons/$addon"
          echo "deleting addon: $addon" >> /dev/kmsg
          echo "deleting addon: $addon" >> $BOOT_DIR/candle_log.txt
      else
          echo "addon not found, cannot delete: $addon" >> /dev/kmsg
          echo "addon not found, cannot delete: $addon" >> $BOOT_DIR/candle_log.txt
      fi
    done <$BOOT_DIR/candle_delete_these_addons.txt
    rm $BOOT_DIR/candle_delete_these_addons.txt
fi

if [ ! -d /home/pi/.webthings/work ]; then
	mkdir -p /home/pi/.webthings/work
fi
chown -R pi:pi /home/pi/.webthings/work



# Install and manage Github addons
if [ -f $BOOT_DIR/candle_install_these_addons.txt ]; then
    echo "candle early: spotted candle_install_these_addons.txt" >> /dev/kmsg
    if [ ! -d /home/pi/.webthings/addons ]; then
		mkdir -p /home/pi/.webthings/addons
		chown pi:pi /home/pi/.webthings/addons
	fi
	
	if [ -d /home/pi/.webthings/addons ]; then
        
        while IFS= read -r addon_git || [ -n "$addon_git" ]; do
            addon_git=$(printf '%s' "$addon_git" | tr -d '\r' | xargs)
            cd /home/pi/.webthings/addons
            if [ -n "$addon_git" ]; then
                if ! [[ ${addon_git} = http* ]]; then
                    addon_git="https://github.com/createcandle/$addon_git.git"
                    # This only works with Candle addons
                    echo "candle: early: modified addon name into git url: $addon_git" >> /dev/kmsg
                fi
                
                addon=$(basename "$addon_git" .git)
                if [ -n "$addon" ]; then
                    if [ -d "/home/pi/.webthings/addons/$addon" ]; then
                        if ! [ -d "/home/pi/.webthings/addons/$addon/.git" ]; then
                            echo "deleting old non-git addon folder first: $addon" >> /dev/kmsg
                            rm -rf "/home/pi/.webthings/addons/$addon"
                            git clone "$addon_git"
                        else
                            cd "/home/pi/.webthings/addons/$addon"
                            git pull
                        fi
                    else
                        echo "candle: early: addon not found, installing via git clone: $addon_git" >> /dev/kmsg
                        echo "candle: early: addon not found, installing via git clone: $addon_git" >> $BOOT_DIR/candle_log.txt
                        git clone "$addon_git"
                    fi

					if [ -d "/home/pi/.webthings/addons/$addon" ]; then
						cd "/home/pi/.webthings/addons/$addon"
						chmod +x package.sh
						echo "candle: early: starting build of addon: $addon_git" >> /dev/kmsg
						echo "candle: early: starting build of addon: $addon_git" >> $BOOT_DIR/candle_log.txt
						./package.sh
						chown -R pi:pi "/home/pi/.webthings/addons/$addon"
						echo "candle: early: completed build of addon: $addon_git" >> /dev/kmsg
						echo "candle: early: completed build of addon: $addon_git" >> $BOOT_DIR/candle_log.txt
					fi
                fi
            fi
        done <$BOOT_DIR/candle_install_these_addons.txt
    else
        echo "Error, the addons folder could not be found" >> $BOOT_DIR/candle_log.txt
    fi
fi



# Enable WiFi power save
if [ -f $BOOT_DIR/candle_wifi_power_save.txt ] && [ ! -f $BOOT_DIR/candle_hotspot.txt ];
then
  if [ -f /sbin/iw ]; then

	if ip link show | grep -q "mlan0:" ; then
  		if /sbin/iw dev mlan0 get power_save | grep -q "Power save: off"; then
			echo "Candle: early: enabling wifi power saving for mlan0" >> /dev/kmsg
	    	/sbin/iw dev mlan0 set power_save on
		fi
	fi
	if ip link show | grep -q "wlan0:" ; then
  		if /sbin/iw dev wlan0 get power_save | grep -q "Power save: off"; then
			echo "Candle: early: enabling wifi power saving for wlan0" >> /dev/kmsg
	    	/sbin/iw dev wlan0 set power_save on
		fi
	fi
  	

  fi
else
  if [ -f /sbin/iw ]; then
    
    if ip link show | grep -q "mlan0:" ; then
		if /sbin/iw dev mlan0 get power_save | grep -q "Power save: on"; then
			echo "Candle: early: disabling wifi power saving for mlan0" >> /dev/kmsg
	    	/sbin/iw dev mlan0 set power_save off
		fi
    fi
    
    if ip link show | grep -q "wlan0:" ; then
		if /sbin/iw dev wlan0 get power_save | grep -q "Power save: on"; then
			echo "Candle: early: disabling wifi power saving for wlan0" >> /dev/kmsg
	    	/sbin/iw dev wlan0 set power_save off
		fi
    fi
	
  fi
fi


# Create emergency backup
if [ -f $BOOT_DIR/candle_make_emergency_backup.txt ]; 
then
    rm $BOOT_DIR/candle_make_emergency_backup.txt
    if [ -d /home/pi/.webthings/data ] && [ -d /home/pi/.webthings/config ]; then
        echo "$(date) - creating candle_emergency_backup.tar"
        cd /home/pi/.webthings
        find ./config ./data ./hasdata -maxdepth 2 -name "*.json" -o -name "*.xtt" -o -name "*.yaml" -o -name "*.xml" -o -name "*.sqlite3" -o -name "*.blacklisted_devices" -o -name "*.trusted_devices" -o -name "*.ignored_devices" -o -name "*.db" -o -name "*.txt" -o -name "*.ini" -o -name "*.backup" -o -name "*.data" -o -name "chip*" -o -name "thread" -o -name "hasdata" -o -name "data" | grep -v "/._" | tar -cf $BOOT_DIR/candle_emergency_backup.tar -T -
    	
	else
        echo "$(date) - ERROR, could not create emergency backup, config and data directories did not exist?"
    fi
fi



# If the emergency file is detected, stop here.
if [ -e $BOOT_DIR/emergency.txt ]; 
then
  systemctl start ssh.service
  chvt 3
  echo "candle: early.sh: emergency file detected. Stopping (120 minutes sleep)" >> /dev/kmsg
  sleep 7200
  exit 0
fi



# Enable SSH once
if [ -e $BOOT_DIR/candle_ssh_once.txt ]; then
	systemctl start ssh.service
	rm $BOOT_DIR/candle_ssh_once.txt
fi



# If it's provided, copy a controller_backup.tar file from the boot partition into the system partition
if [ -f $BOOT_DIR/controller_backup.tar ]; 
then
  if [ -d /ro ]; then
    sudo mount -o remount,rw /ro
    rm /ro/home/pi/boot/controller_backup.tar
    mv $BOOT_DIR/controller_backup.tar /ro/home/pi/controller_backup.tar
    sudo mount -o remount,ro /ro
  else
    rm /home/pi/boot/controller_backup.tar
    mv $BOOT_DIR/controller_backup.tar /home/pi/controller_backup.tar
  fi
fi



if [ -d /home/pi/.webthings/chromium/BrowserMetrics ]; then
    rm -rf /home/pi/.webthings/chromium/BrowserMetrics/*
fi





# Generate debug.sh output if requested
if [ -f $BOOT_DIR/generate_debug.txt ]; then
  rm $BOOT_DIR/generate_debug.txt
  rm $BOOT_DIR/debug.txt
  sleep 15
  echo "Candle: generating debug file" >> /dev/kmsg
  /home/pi/candle/debug.sh > $BOOT_DIR/debug.txt
fi

# Generate raspinfo debug output if requested
if [ -f $BOOT_DIR/generate_raspinfo.txt ]; then
  rm $BOOT_DIR/generate_raspinfo.txt
  rm $BOOT_DIR/raspinfo.txt
  sleep 15
  echo "Candle: generating raspinfo file" >> /dev/kmsg
  raspinfo > $BOOT_DIR/raspinfo.txt
fi

# Automatically generates a file that lists which files on the controller are missing.
if [ -f /home/pi/candle/files_check.sh ]; then
  if [ -n "$(/home/pi/candle/files_check.sh)" ]; then
    /home/pi/candle/files_check.sh > $BOOT_DIR/candle_missing_files.txt
  elif [ -f $BOOT_DIR/candle_missing_files.txt ]; then
    rm $BOOT_DIR/candle_missing_files.txt
  fi
fi

if [ -f $BOOT_DIR/candle_rw_once.txt ]; then
  echo "Candle: removing candle_rw_once.txt" >> /dev/kmsg
  rm $BOOT_DIR/candle_rw_once.txt
fi

# Forget the wifi password
if [ -f $BOOT_DIR/candle_forget_wifi.txt ]; then
  rm $BOOT_DIR/candle_forget_wifi.txt
  echo -e 'ctrl_interface=DIR=/var/run/wpa_supplicant GROUP=netdev\nupdate_config=1\ncountry=NL\n' > /home/pi/.webthings/etc/wpa_supplicant/wpa_supplicant.conf
  nmcli --terse connection show | grep 802-11-wireless | cut -d : -f 1 | while read -r name; do nmcli connection delete "$name"; done
fi

# Forget all users
if [ -f $BOOT_DIR/candle_forget_users.txt ]; then
  rm $BOOT_DIR/candle_forget_users.txt
  sqlite3 "/home/pi/.webthings/config/db.sqlite3" "DELETE FROM users"
fi


totalk=$(awk '/^MemTotal:/{print $2}' /proc/meminfo)
#logger total memory: $totalk
echo "early.sh: total memory: $totalk"
free -h
echo

if [ "$totalk" -lt 600000 ]
then
  echo "Candle: low memory, so enabling swap: $totalk" >> /dev/kmsg
  
  if [ -f /usr/sbin/dphys-swapfile ]; then
  	if [ -f /usr/sbin/dphys-swapfile ]; then
    	touch $BOOT_DIR/candle_swap_enabled.txt
    	/usr/sbin/dphys-swapfile setup
    	/usr/sbin/dphys-swapfile swapon
	fi

	# TODO: add trixie swap
	
  fi
else
  echo "Candle: early: enough memory, no need to enable swap: $totalk" >> /dev/kmsg
  if [ -e $BOOT_DIR/candle_swap_enabled.txt ] 
  then
    rm $BOOT_DIR/candle_swap_enabled.txt
  fi
  if [ -f /usr/sbin/dphys-swapfile ]; then
  	/usr/sbin/dphys-swapfile swapoff
  fi
  if [ -e /home/pi/.webthings/swap ] 
  then
    rm /home/pi/.webthings/swap
  fi
fi





# RUN BOOTUP SCRIPT IF IT EXISTS
if [ -f $BOOT_DIR/bootup_actions.sh ]
then
  echo " "
  echo "Candle: early: detected bootup_actions.sh file." >> /dev/kmsg
  echo "$(date) - early: detected bootup_actions.sh file." >> $BOOT_DIR/candle_log.txt
  
  
  # Avoid bootloops
  if [ -f $BOOT_DIR/bootup_actions_failed.sh ]; then
    rm $BOOT_DIR/bootup_actions_failed.sh
  fi
  mv -f $BOOT_DIR/bootup_actions.sh $BOOT_DIR/bootup_actions_failed.sh

  if [ -f $BOOT_DIR/rotate180.txt ]
  then
    /bin/ply-image $BOOT_DIR/splash_updating180.png
  else
    /bin/ply-image $BOOT_DIR/splash_updating.png
  fi

  # Wait for IP address for at most 30 seconds
  echo "waiting for IP address"
  for i in {1..30}
  do
    #echo "current hostname: $(hostname -I)"
    if [ "$(hostname -I)" = "" ]
    then
      echo "Candle: early: doing bootup_actions: no network yet $i" >> /dev/kmsg
      echo "no network yet $i"
      sleep 1    
    else
      echo "Candle: early doing bootup_actions: IP address detected: $(hostname -I)" >> /dev/kmsg
      break
    fi
  done

  # Force a synchronisation with a time server to avoid certificate issues
  if [ -f $BOOT_DIR/candle_hardware_clock.txt ]
  then
    echo "Candle: early: doing bootup_actions: hardware clock detected, forcing sync with NTP server" >> /dev/kmsg
    rm $BOOT_DIR/candle_hardware_clock.txt
    sudo systemctl start systemd-timesyncd
  fi

  if [ -f $BOOT_DIR/developer.txt ]
  then
    systemctl start ssh.service
  fi
  
  echo "Candle: early doing bootup_actions: STARTING" >> /dev/kmsg
  chmod +x $BOOT_DIR/bootup_actions_failed.sh
  
  /bin/bash $BOOT_DIR/bootup_actions_failed.sh
  echo "Candle: early: bootup_actions.sh file is done" >> /dev/kmsg
  echo "Candle: early: bootup_actions.sh file is done" >> $BOOT_DIR/candle_log.txt
  echo " " >> /dev/kmsg
  # rm $BOOT_DIR/bootup_actions_failed.sh # Scripts should clean themselves up. If the self-cleanup failed, power-settings addon uses that as an indicator the script failed.
 
  # if $BOOT_DIR/bootup_actions_failed.sh still exists now, that means the bootup_actions script didn't clean up after itself.
  if [ -f $BOOT_DIR/bootup_actions_failed.sh ]; then
      echo "warning, bootup_actions_failed.sh still existed after the script completed" >> /dev/kmsg
  fi
 
  sleep 1
fi


if [ -d /home/pi/.local/share/xorg ]; then
	rm -f /home/pi/.local/share/xorg/*.log
fi

# make tty accessible for startx
#chown pi /dev/tty0
#chown pi /dev/tty1
#chown pi /dev/tty2
#chown pi /dev/tty3


loginctl enable-linger pi

#chown pi /dev/tty0
#chown pi /dev/tty1
#chown pi /dev/tty2
#chown pi /dev/tty3

chmod 0660 /dev/tty0
#chmod 0660 /dev/tty1
chmod 0660 /dev/tty2
chmod 0660 /dev/tty3

echo "End of Candle early"
echo "$(date) - End of Candle early." >> /dev/kmsg

exit 0
