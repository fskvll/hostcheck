#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

cat > "$tmp/df" <<'STUB'
#!/usr/bin/env bash
case "$2" in
    /) used=32 ;;
    '/mnt/mix sessions') used=94 ;;
    *) exit 1 ;;
esac
printf 'Filesystem 1024-blocks Used Available Capacity Mounted on\n'
printf '/dev/test 100 %d %d %d%% %s\n' "$used" "$((100 - used))" "$used" "$2"
STUB
chmod +x "$tmp/df"
export PATH="$tmp:$PATH" MEMINFO_PATH="$tmp/meminfo"
export DISK_LIMIT=85 MEM_LIMIT=90

check() {
    local expected=$1 line=$2 actual=0 output
    shift 2
    output=$(./hostcheck "$@") || actual=$?
    if [[ $actual != "$expected" ]] || ! grep -Fxq "$line" <<< "$output"; then
        printf 'Expected exit %s and "%s", got exit %s:\n%s\n' \
            "$expected" "$line" "$actual" "$output" >&2
        exit 1
    fi
    printf 'ok (exit %s) %s\n' "$actual" "$line"
}

printf 'MemTotal: 10000 kB\nMemFree: 200 kB\nMemAvailable: 6000 kB\n' > "$MEMINFO_PATH"
check 0 'OK disk /: 32% used (limit 85%)'
check 0 'OK memory: 40% used (limit 90%)'
check 1 'WARN disk /mnt/mix sessions: 94% used (limit 85%)' / '/mnt/mix sessions'
DISK_LIMIT=95 check 0 'OK disk /mnt/mix sessions: 94% used (limit 95%)' '/mnt/mix sessions'

printf 'MemTotal: 10000 kB\nMemAvailable: 1000 kB\n' > "$MEMINFO_PATH"
check 1 'WARN memory: 90% used (limit 90%)'
