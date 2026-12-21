#!/bin/bash
df -h /; free -h; du -sh rom artifact logs 2>/dev/null || true
