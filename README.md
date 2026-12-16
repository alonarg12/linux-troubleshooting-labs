# Linux troubleshooting labs

**Alonso Arguedas Miranda** · [LinkedIn](https://www.linkedin.com/in/alonso-arguedas-miranda-1a081285/) · Personal infrastructure lab

## 01 · Apache returned 200 for static files and 503 for PHP

**19 of 20 requests failed.** Apache still served static files and MariaDB answered a query. That narrowed the investigation to the dynamic request path. Kernel logs showed a PHP-FPM worker had exceeded the service's shared memory budget together with its peers. With `OOMPolicy=stop`, the pool went offline.

[Original investigation (PDF)](evidence/report.pdf) · [Incident timeline](docs/incident.md) · [Validation guide](docs/validation.md) · [Benchmark data](evidence/results.csv)

```mermaid
flowchart TD
    A[ApacheBench] --> B[Apache on localhost]
    B --> C[Static file · 200]
    B --> D[FastCGI · 503 during outage]
    D --> E[PHP-FPM · 512 MiB cgroup]
    F[Independent SQL probe] --> G[MariaDB · SELECT 1 passed]
```

### What changed

I reduced the PHP-FPM worker cap and adjusted the spare worker settings. Both runs used 20 requests at concurrency 10 with a 512 MiB service limit and no cgroup swap.

| Measurement | C · Original pool | D · Tuned pool |
|---|---:|---:|
| Worker cap | 50 | 5 |
| Failed requests | 19 (95%) | 0 (0%) |
| Successful requests | 1 | 20 |
| Total elapsed | 5.284 s | 25.553 s |

The fast run failed early. The tuned pool queued work and completed every request, with a median latency of **10.012 seconds**. Peak memory reached 336.43 MiB and no new OOM event was observed. A real service would also need a latency target and repeated tests with representative traffic.

### Explore locally

Run `python3 scripts/compare.py` from the repository root to analyze the recorded measurements offline. For a fresh validation in a disposable VM, follow the [lab guide](docs/validation.md).

The December 8, 2026 measurements come from my personal AlmaLinux VM. The scripts and configuration excerpts were reconstructed from the report. No customer systems or data were involved.
