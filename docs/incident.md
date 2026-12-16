# Isolating the failure

December 8, 2026 · Costa Rica (UTC−6) · [Source, pages 3–4](../evidence/report.pdf)

| Local time | Observation |
|---|---|
| 13:03:01 | Run C began. |
| 13:03:06 | Memory reached the 524288 KiB cgroup ceiling. The kernel killed a worker. |
| 13:03:07 | systemd recorded PHP-FPM failure with result `oom-kill`. |
| 13:03:29 | Static HTTP 200, PHP HTTP 503, MariaDB SELECT 1 succeeded. |
| 13:03:39 | PHP-FPM started after rollback and restart. |
| 13:03:43 | PHP returned 200. All three services were active. |

The 37 seconds from kill to verified recovery bound the observation window. Continuous downtime was not measured.

## Evidence chain

Selected excerpts transcribed from the report. Ellipses indicate omissions.

```text
php-fpm invoked oom-killer ... PID: 9580
constraint=CONSTRAINT_MEMCG ... task=php-fpm,pid=8523
Memory cgroup out of memory: Killed process 8523 (php-fpm)
AH01067: Failed to read FastCGI header
AH01075: Error dispatching request to :
```

The FastCGI errors identify where Apache lost its upstream. The kernel identifies the constraint and victim. PID 9580 triggered the allocation and PID 8523 was killed. Neither fact alone identifies the largest historical memory consumer. The independent database check only confirms basic connectivity.

## Capacity decision

The synthetic endpoint held a 64 MiB allocation for five seconds. A single request reported 66 MiB of PHP-managed memory. I budgeted 80 MiB per busy worker and reserved 100 MiB for overhead. Rounding (512 − 100) / 80 down gave five workers. These are estimates for this VM.

Compare [original](../config/original.ini) and [tuned](../config/tuned.ini) pool excerpts. Runs A and B had no explicit service ceiling. Only C and D matched on ceiling, swap and concurrency.

Run D reported `server reached pm.max_children setting (5)`. Saturation explains why waiting matters even after the outage is fixed. Before raising the cap, measure queue depth, worker memory and tail latency under sustained traffic.
