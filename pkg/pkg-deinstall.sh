#!/bin/sh
# Copyright 2026 Jeff Nelson
# Licensed under the Apache License, Version 2.0.
#
# pkg deinstall hook. The build embeds this in +MANIFEST with $2 set to the phase.
# pkg(8) exports PKG_UPGRADE=true to scripts run as part of an upgrade
# (pkg-script(5) ENVIRONMENT; libpkg/scripts.c pkg_script_run()). Current pkg
# runs only the old pre-deinstall during an upgrade, but older or other code
# paths may run post-deinstall too, so it must never delete the Ookla binary
# or stored results while PKG_UPGRADE is set. The self-updater (update.sh)
# holds /var/run/speedtest/update.lock for the whole pkg add, including
# forced reinstalls and rollbacks that may not set PKG_UPGRADE.
case "${2}" in
DEINSTALL)
	/usr/local/bin/php -f /etc/rc.packages pfSense-pkg-speedtest DEINSTALL
	;;
POST-DEINSTALL)
	/usr/local/bin/php -f /etc/rc.packages pfSense-pkg-speedtest POST-DEINSTALL
	if [ -n "${PKG_UPGRADE:-}" ]; then
		exit 0
	fi
	# A crashed updater can leave its directory behind. Only a live
	# updater needs the forced reinstall/rollback exception.
	pid=$(cat /var/run/speedtest/update.lock/pid 2>/dev/null || true)
	case "$pid" in
		''|0*|*[!0-9]*) ;;
		*) if kill -0 "$pid" 2>/dev/null; then exit 0; fi ;;
	esac
	rm -f /usr/local/libexec/speedtest/ookla-speedtest
	rm -rf /var/run/speedtest
	# Results are kept unless the settings page left the removal marker.
	for db in /var/db/speedtest /usr/local/share/pfSense-pkg-speedtest/db; do
		if [ -f "$db/.remove-on-deinstall" ]; then
			rm -rf "$db"
		fi
	done
	;;
esac
exit 0
