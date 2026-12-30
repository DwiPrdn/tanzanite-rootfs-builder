#!/bin/sh
# Unlock MT6789 dynamic CPUFreq min frequency on little + big clusters
echo 500000 > /sys/devices/system/cpu/cpufreq/policy0/scaling_min_freq 2>/dev/null || true
echo 725000 > /sys/devices/system/cpu/cpufreq/policy6/scaling_min_freq 2>/dev/null || true
exit 0
