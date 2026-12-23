#!/bin/sh
#
# bench.sh — HomeWRK 一键基准跑分
# 输出：CPU CoreMark 分数 + OpenSSL 对称加密吞吐（1024 字节 / 1K 报文列）
# 依赖包：coremark、openssl-util（已编入固件）
# 用法：bench.sh
#

echo "===== CPU CoreMark ====="
coremark 2>&1 | awk '/Iterations\/Sec/{print "CoreMark: " $3}'

echo
echo "===== OpenSSL speed (1024 bytes) ====="
# openssl speed 表头列序：16 / 64 / 256 / 1024 / 8192 / 16384 字节，第 5 列即 1K 列
for alg in aes-128-gcm aes-256-gcm chacha20-poly1305; do
  val=$(openssl speed -evp "$alg" 2>/dev/null | awk 'NR>1 {v=$5} END{print v}')
  printf "%-26s %s\n" "$alg(1K)" "$val"
done

exit 0
