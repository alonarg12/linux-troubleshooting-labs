# Validate the tuned pool

Use a disposable, isolated AlmaLinux 9 VM with a snapshot, Apache, PHP-FPM, MariaDB, ApacheBench, curl and cgroup v2. The recorded VM used PHP 8.0.30, Apache 2.4.62 and 1,707 MiB usable RAM. Use a local-only Apache listener on 127.0.0.1 port 80 with PHP handled by php-fpm.service, document root /var/www/html and a single www pool. Keep the VM disconnected from external networks.

The original fault run is documented in the [report](../evidence/report.pdf). This guide repeats only the tuned workload. Even a bounded test can disrupt a service. Use a fresh VM with no other applications. Run as root from the repository root.

1. Take a snapshot. Merge the five settings from [tuned.ini](../config/tuned.ini) into the existing [www] section of /etc/php-fpm.d/www.conf. Preserve socket, user and other directives. Both INI files are excerpts.
2. Validate and apply the temporary budget. Stop if any command fails.

```bash
php-fpm -t &&
systemctl set-property --runtime php-fpm.service MemoryMax=512M MemorySwapMax=0 &&
systemctl restart php-fpm.service
systemctl show php-fpm.service -p MemoryMax -p MemorySwapMax -p OOMPolicy
ss -ltn
mariadb -e 'SELECT 1'
```

3. Confirm only loopback web access. Run the script below. It creates a temporary endpoint, removes it on exit and writes new local evidence under runs/. It refuses to run without the specified limits. Never copy the endpoint into a public site.

```bash
bash scripts/validate.sh
```

4. Review the new report, event counters and journal. Expect 20 completions, zero failed or non-2xx responses, unchanged OOM counters and an active PHP-FPM service. Timing varies by VM. Verify static content, a normal dynamic page and database connectivity separately. If the run fails, inspect the saved output before changing settings.

```bash
journalctl -k --since '10 minutes ago'
journalctl -u php-fpm --since '10 minutes ago'
systemctl is-active httpd php-fpm mariadb
mariadb -e 'SELECT 1'
```

5. Keep any needed measurements outside the VM after reviewing them for private data. Revert the VM snapshot to restore the pool, files and service limits. A reboot alone leaves pool edits in place.
