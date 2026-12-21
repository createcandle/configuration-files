#!/bin/bash

if [ -f /boot/firmware/emergency.txt ]; then
	sleep 11
	exit 0
fi

BOOT_DIR="/boot"
if [ -d $BOOT_DIR/firmware ]; then
    BOOT_DIR="$BOOT_DIR/firmware"
fi

while true; do
	sleep 1
	if [ ! -f $BOOT_DIR/candle_skip_out_of_memory_check.txt ] && [ ! -f $BOOT_DIR/candle_ran_out_of_memory.txt ]; then
		AVAILABLE_MB=$(free -m | awk '/^Mem:/{print $7}')
		FREE_MB=$(free -m | awk 'NR==2{print $4}')
		THRESHOLD=30
		
		if [ "$FREE_MB" -lt "$THRESHOLD" ] && [ "$AVAILABLE_MB" -lt "$THRESHOLD" ]; then
			echo "candle: every_few_seconds.sh: $(date) WARNING: Only ${AVAILABLE_MB}MB available and ${FREE_MB}MB free (threshold: ${THRESHOLD}MB)" >> /dev/kmsg
			touch $BOOT_DIR/candle_safe_mode.txt
			touch $BOOT_DIR/candle_ran_out_of_memory.txt
		fi
	fi

	if [ -d /home/pi/.dbus/session-bus ]; then
		cd /home/pi/.dbus/session-bus
		for filename in *; do 
			if grep "'" -q "$filename" ; then
				sed -i "s/'//g" "$filename"
				echo "candle: every_few_seconds.sh: removed single quotes from dbus file"
				echo "candle: every_few_seconds.sh: removed single quotes from dbus file" >> /dev/kmsg
			fi
	    done
	fi
	cd /home/pi
	
	# limit the size of the dnsmasq log
	if [ -f /run/dnsmasq_log.txt ] && [ -s /run/dnsmasq_log.txt ]; then
		
		DNSMASQ_PID=$(pidof dnsmasq | tr -d '\n')
		if [ -n "$DNSMASQ_PID" ]; then

			if ps aux| grep hotspot | grep -q addons/hotspot/main.py; then
				cp /run/dnsmasq_log.txt /run/dnsmasq_now.txt
				chown pi:pi /run/dnsmasq_now.txt
				chmod 755 /run/dnsmasq_now.txt
				rm /run/dnsmasq_log.txt
				kill -USR2 "$DNSMASQ_PID" &> /dev/null
			elif [ -d /home/pi/.webthings/addons/hotspot ]; then
				# allow the log file to keep growing until the hotspot addon starts
				maximumsize=100
				logsize=$(du -b /run/dnsmasq_log.txt | cut -f 1)
				if [ $logsize -ge $maximumsize ]; then
				    tail -c 80K /run/dnsmasq_log.txt > /tmp/dzqxH4ZMiSQb91uMMMgPhsgmpncE && rm /run/dnsmasq_log.txt && mv /tmp/dzqxH4ZMiSQb91uMMMgPhsgmpncE /run/dnsmasq_log.txt
				fi
			else
				rm /run/dnsmasq_log.txt
				kill -USR2 "$DNSMASQ_PID" &> /dev/null
			fi
		else
			rm /run/dnsmasq_log.txt
			if [ -f /run/dnsmasq_now.txt ]; then
				rm /run/dnsmasq_now.txt
			fi
			
		fi
	fi

	sleep 1
	
	# Make sure uap0 always exists
	if ip link show | grep -q "mlan0:" ; then
		if ip link show | grep -q "uap0:" ; then
			:
		else
			echo "every_few_seconds: possibly missing uap0" >> /dev/kmsg
			sleep 1
			if nmcli | grep -q "uap0:" ; then
				:
			else
				echo "every_few_seconds: fixing missing uap0"
				echo "candle: every_few_seconds.sh: fixing missing uap0" >> /dev/kmsg
				/sbin/iw dev mlan0 interface add uap0 type __ap
			fi
		fi
	        
	elif ip link show | grep -q "wlan0:" ; then
		if ip link show | grep -q "uap0:"; then
			:
		else
			echo "every_few_seconds: possibly missing uap0" >> /dev/kmsg
			sleep 1
			if nmcli | grep -q "uap0:" ; then
				:
			else
				echo "every_few_seconds: fixing missing uap0"
				echo "candle: every_few_seconds.sh: fixing missing uap0" >> /dev/kmsg
				/sbin/iw dev wlan0 interface add uap0 type __ap
			fi
		fi
	fi

	
	
	
	
	#IP4=$(hostname -I | awk '{print $1}')
	#IP4S=$(hostname -I | sed -r 's/192.168.12.1//' | xargs)
	IPS=$(hostname -I | sed -E 's/(^| )172\.16\.[0-9]+\.1( |$)/ /' | xargs)
	
	if [ -n "$IPS" ]; then
		for IP4 in $IPS; do
			#echo "every_few_seconds: IP4: -->$IP4<--"
			
			# Check if the variable is a valid IP address
			if [[ $IP4 =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
			
		  		# Add additional firewall rules
				if [ -f /usr/sbin/iptables ] ; then
			
					if iptables -S | grep -q "$IP4" ; then
						#echo "Candle every_few_seconds: IP4 address already in iptables: -->$IP4<--"
						:
					else
						echo "Candle every_few_seconds: adding iptables port 80 and 433 redirect rules for IP4: -->$IP4<--" 
						echo "Candle every_few_seconds: adding iptables port 80 and 433 redirect rules for IP4: $IP4" >> /dev/kmsg
			
						iptables -t mangle -I PREROUTING -s $IP4/24 -p tcp -d $IP4 --dport 80 -j MARK --set-mark 1
						iptables -t mangle -I PREROUTING -s $IP4/24 -p tcp -d $IP4 --dport 443 -j MARK --set-mark 1
						iptables -t nat -I PREROUTING -s $IP4/24 -p tcp -d $IP4 --dport 80 -j REDIRECT --to-port 8080
						iptables -t nat -I PREROUTING -s $IP4/24 -p tcp -d $IP4 --dport 443 -j REDIRECT --to-port 4443
						iptables -I INPUT -s $IP4/24 -m state --state NEW -m tcp -p tcp -d $IP4 --dport 8080 -m mark --mark 1 -j ACCEPT
						iptables -I INPUT -s $IP4/24 -m state --state NEW -m tcp -p tcp -d $IP4 --dport 4443 -m mark --mark 1 -j ACCEPT
			
						if [ -d /boot/firmware ]; then
							echo $IP4 > /boot/firmware/candle_last_known_ip_address.txt
						fi
					fi
				fi
			fi
		done
	fi

	IP4_FORWARDING=$(cat /proc/sys/net/ipv4/ip_forward)
	if [ "$IP4_FORWARDING" -eq 0 ]; then
		if [ -f $BOOT_DIR/candle_hotspot.txt ]; then
			if [ ! -f $BOOT_DIR/candle_hotspot_block_ip4_internet.txt ]; then
				sysctl -w net.ipv4.ip_forward=1
				echo "candle: every_few_seconds.sh: enabled IPv4 forwarding" >> /dev/kmsg
			fi
		fi
	fi
	if [ "$IP4_FORWARDING" -eq 1 ]; then
		if [ -f $BOOT_DIR/candle_hotspot_block_ip4_internet.txt ]; then
			sysctl -w net.ipv4.ip_forward=0
			echo "candle: every_few_seconds.sh: disabled IPv4 forwarding" >> /dev/kmsg
		fi
	fi

	IP6_FORWARDING=$(cat /proc/sys/net/ipv6/conf/all/forwarding)
	if [ "$IP6_FORWARDING" -eq 0 ]; then
		if [ -f $BOOT_DIR/candle_hotspot.txt ]; then
			if [ ! -f $BOOT_DIR/candle_hotspot_block_ip6_internet.txt ]; then
				sysctl -w net.ipv6.conf.all.forwarding=1
				echo "candle: every_few_seconds.sh: enabled IPv6 forwarding" >> /dev/kmsg
			fi
		fi
	fi
	if [ "$IP6_FORWARDING" -eq 1 ]; then
		if [ -f $BOOT_DIR/candle_hotspot_block_ip6_internet.txt ]; then
			sysctl -w net.ipv6.conf.all.forwarding=0
			echo "candle: every_few_seconds.sh: disabled IPv6 forwarding" >> /dev/kmsg
		fi
	fi

	sleep 1

done
