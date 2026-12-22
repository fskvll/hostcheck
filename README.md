# hostcheck

Check disk and memory usage on a Linux host from a shell or a scheduled job.
Run `./hostcheck` to check the root filesystem and memory. Pass mount points
to check other filesystems.

```sh
./hostcheck / "/mnt/mix sessions"
```

Example from the test data:

```text
OK disk /: 32% used (limit 85%)
WARN disk /mnt/mix sessions: 94% used (limit 85%)
OK memory: 40% used (limit 90%)
```

This exits with `1`. To allow the same disk to reach 95% before warning:

```sh
DISK_LIMIT=95 MEM_LIMIT=90 ./hostcheck / "/mnt/mix sessions"
```

Both limits take whole percentages from 1 to 100. A reading at the limit
counts as a warning. If a limit is invalid, the script names it on stderr
and exits before checking the host.

| Exit | Meaning |
| --- | --- |
| 0 | All readings are below their limits. |
| 1 | At least one reading reached its limit. |
| 2 | A check failed or a limit was invalid. This takes priority over a warning. |

Use the exact mount paths shown by `df -Pk`. If a drive drops out and its
directory still exists, checking that directory would report space on the
parent filesystem. The script compares the reported mount with the path you
asked for to catch that case. It still checks the other mounts and memory.

Memory use is the percentage of `MemTotal` left after subtracting
`MemAvailable`, rounded down. This accounts for reclaimable cache.

## Tests

Run `./tests/check.sh` with Bash, awk and standard Unix tools. The tests
substitute sample `df` output and point `MEMINFO_PATH` at a temporary file.
They run without root access or a full disk.
