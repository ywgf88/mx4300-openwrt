#!/bin/sh
#
# bench.sh — HomeWRK 一键基准跑分
# 输出：CoreMark 单核 / 四核聚合 + OpenSSL 对称加密吞吐（1024 字节 / 1K 报文列）
# 依赖包：coremark、openssl-util（已编入固件）
# 用法：bench.sh
#

# --- 调频：跑分期间拉满 performance，结束恢复原 governor（无 cpufreq 则跳过）---
GOV0=/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor
ORIG_GOV=""
restore_gov() {
  [ -n "$ORIG_GOV" ] || return
  for c in /sys/devices/system/cpu/cpu[0-9]/cpufreq/scaling_governor; do
    echo "$ORIG_GOV" > "$c" 2>/dev/null
  done
}
if [ -w "$GOV0" ]; then
  ORIG_GOV=$(cat "$GOV0")
  trap restore_gov EXIT
  for c in /sys/devices/system/cpu/cpu[0-9]/cpufreq/scaling_governor; do
    echo performance > "$c" 2>/dev/null
  done
fi

# 核数（cpuinfo 计数）
NCPU=$(grep -c processor /proc/cpuinfo)
HAS_TASKSET=0
command -v taskset >/dev/null 2>&1 && HAS_TASKSET=1

echo "===== CPU CoreMark（单核，绑核0，满频）====="
if [ "$HAS_TASKSET" -eq 1 ]; then
  taskset 0x1 coremark 2>&1 | awk '/Iterations\/Sec/{print "CoreMark 单核: " $3}'
else
  coremark 2>&1 | awk '/Iterations\/Sec/{print "CoreMark 单核: " $3}'
fi

echo
echo "===== CPU CoreMark（多核并行聚合）====="
if [ "$NCPU" -gt 1 ] && [ "$HAS_TASKSET" -eq 1 ]; then
  total=0
  c=0
  while [ "$c" -lt "$NCPU" ]; do
    mask=$(printf '0x%x' $((1<<c)))
    taskset "$mask" coremark > /tmp/cm_$c.log 2>&1 &
    c=$((c+1))
  done
  wait
  c=0
  while [ "$c" -lt "$NCPU" ]; do
    v=$(grep 'Iterations/Sec' /tmp/cm_$c.log | awk '{print $3}')
    printf "core%s = %s\n" "$c" "$v"
    total=$(awk -v a="$total" -v b="$v" 'BEGIN{printf "%.2f", a+b}')
    c=$((c+1))
  done
  echo "CoreMark 多核聚合: $total"
  rm -f /tmp/cm_*.log
else
  echo "（单核心或无 taskset，跳过聚合）"
fi

echo
echo "===== OpenSSL speed (1024 bytes) ====="
# openssl speed 表头列序：16 / 64 / 256 / 1024 / 8192 / 16384 字节，第 5 列即 1K 列
for alg in aes-128-gcm aes-256-gcm chacha20-poly1305; do
  val=$(openssl speed -evp "$alg" 2>/dev/null | awk 'NR>1 {v=$5} END{print v}')
  printf "%-26s %s\n" "$alg(1K)" "$val"
done

exit 0
