#!/bin/bash
# Chạy server dev: ./run.sh  (mặc định http://127.0.0.1:8000)
cd "$(dirname "$0")"
exec ./venv/bin/uvicorn app.main:app --host 0.0.0.0 --port 8000
