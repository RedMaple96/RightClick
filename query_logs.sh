#!/bin/bash
log show --predicate 'process == "pkd" || process == "Finder"' --last 15m > pkd_logs.txt
grep -i rightclick pkd_logs.txt | tail -n 20
