#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
for tool in ab curl systemctl awk; do command -v "$tool" >/dev/null; done
unit=php-fpm.service
systemctl is-active --quiet "$unit"
group=$(systemctl show "$unit" -p ControlGroup --value)
[[ "$group" == /* ]]
cg=/sys/fs/cgroup$group
[[ $(cat "$cg/memory.max") == 536870912 && $(cat "$cg/memory.swap.max") == 0 ]] || {
  echo "Expected 512 MiB and zero cgroup swap" >&2
  exit 1
}
awk '/^pm[.]max_children[[:space:]]*=/ {n++; split($0,a,"="); cap=a[2]+0}
 END {exit !(n==1 && cap==5)}' /etc/php-fpm.d/www.conf || {
  echo "Check worker cap in www.conf" >&2
  exit 1
}
mkdir -p runs
out=$(mktemp -d runs/validation.XXXXXX)
echo "Saving measurements in $out"
file=$(mktemp --suffix=.php /var/www/html/lab-XXXXXXXX)
trap 'rm -f -- "$file"' EXIT
cat > "$file" <<'PHP'
<?php
if ($_SERVER['REMOTE_ADDR'] !== '127.0.0.1') { http_response_code(403); exit; }
if (PHP_SAPI !== 'fpm-fcgi') { http_response_code(500); exit; }
if (isset($_GET['probe'])) { echo "ready"; exit; }
$data = str_repeat('x', 64 * 1024 * 1024);
sleep(5);
echo strlen($data);
PHP
chmod 644 "$file"
url="http://127.0.0.1/${file##*/}"
[[ $(curl --noproxy '*' -fsS --max-time 5 "$url?probe") == ready ]]
events() { awk '$1=="oom" || $1=="oom_kill" {print}' "$cg/memory.events"; }
events > "$out/before.txt"
status=0
ab -n 20 -c 10 -s 20 "$url" > "$out/ab.txt" 2>&1 || status=$?
events > "$out/after.txt"
cat "$out/ab.txt"
[[ $status == 0 && -s "$out/before.txt" ]]
diff -u "$out/before.txt" "$out/after.txt"
systemctl is-active --quiet "$unit"
grep -Eq '^Complete requests: +20$' "$out/ab.txt"
grep -Eq '^Failed requests: +0$' "$out/ab.txt"
if grep -Eq '^Non-2xx responses: +[1-9]' "$out/ab.txt"; then exit 1; fi
echo "PASS: 20 completions, no HTTP failures or new OOM events"
