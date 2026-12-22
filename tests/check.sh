#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

cat > "$tmp/df" <<'STUB'
#!/usr/bin/env bash
target=$2
case "$target" in
    /) used=32 ;;
    /mnt/backup) used=32; target=/ ;;
    '/mnt/mix sessions') used=94 ;;
    *) exit 1 ;;
esac
printf 'Filesystem 1024-blocks Used Available Capacity Mounted on\n'
printf '/dev/test 100 %d %d %d%% %s\n' "$used" "$((100 - used))" "$used" "$target"
STUB
chmod +x "$tmp/df"
export PATH="$tmp:$PATH" MEMINFO_PATH="$tmp/meminfo"
export DISK_LIMIT=85 MEM_LIMIT=90

check() {
    local expected=$1 line=$2 actual=0 output
    shift 2
    output=$(./hostcheck "$@" 2>"$tmp/stderr") || actual=$?
    if [[ $actual != "$expected" || -s "$tmp/stderr" ]] || ! grep -Fxq "$line" <<< "$output"; then
        printf 'Expected exit %s and "%s", got exit %s:\n%s\n' \
            "$expected" "$line" "$actual" "$output" >&2
        cat "$tmp/stderr" >&2
        exit 1
    fi
    printf 'ok (exit %s) %s\n' "$actual" "$line"
}

check_error() {
    local error=$1 readings=$2 actual=0 output
    shift 2
    output=$(./hostcheck "$@" 2>"$tmp/stderr") || actual=$?
    if [[ $actual != 2 || $(<"$tmp/stderr") != "$error" || $output != "$readings" ]]; then
        printf 'Expected exit 2 and "%s", got exit %s:\n%s\n' "$error" "$actual" "$output" >&2
        cat "$tmp/stderr" >&2
        exit 1
    fi
    printf 'ok (exit 2) %s\n' "$error"
}

printf 'MemTotal: 10000 kB\nMemFree: 200 kB\nMemAvailable: 6000 kB\n' > "$MEMINFO_PATH"
check 0 'OK disk /: 32% used (limit 85%)'
check 0 'OK memory: 40% used (limit 90%)'
check 1 'WARN disk /mnt/mix sessions: 94% used (limit 85%)' / '/mnt/mix sessions'
DISK_LIMIT=95 check 0 'OK disk /mnt/mix sessions: 94% used (limit 95%)' '/mnt/mix sessions'

disk_error='hostcheck: DISK_LIMIT must be a whole percentage from 1 to 100'
mem_error='hostcheck: MEM_LIMIT must be a whole percentage from 1 to 100'
DISK_LIMIT=0 check_error "$disk_error" ''
DISK_LIMIT=85.5 check_error "$disk_error" ''
MEM_LIMIT=101 check_error "$mem_error" ''
MEM_LIMIT='' check_error "$mem_error" ''
DISK_LIMIT=1 MEM_LIMIT=100 check 1 'WARN disk /: 32% used (limit 1%)'

check_error 'ERROR /mnt/backup is on /, expected a separate mount' \
    'OK memory: 40% used (limit 90%)' /mnt/backup

printf 'MemTotal: 10000 kB\nMemAvailable: 1000 kB\n' > "$MEMINFO_PATH"
check 1 'WARN memory: 90% used (limit 90%)'
check_error 'ERROR cannot read mount /mnt/missing' \
    'WARN memory: 90% used (limit 90%)' /mnt/missing
