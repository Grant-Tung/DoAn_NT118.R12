#!/usr/bin/env python3
"""Backup / restore database SQLite của backend TravelPlanner.

Dùng SQLite online backup API nên chạy được cả khi server đang chạy
(không cần dừng server để backup).

Dùng::

    # Backup (mặc định lưu vào backups/app-YYYYmmdd-HHMMSS.db, giữ 7 bản mới nhất)
    python scripts/backup_db.py
    python scripts/backup_db.py --keep 14

    # Restore (CẦN dừng server trước; cần cờ --yes để xác nhận)
    python scripts/backup_db.py --restore backups/app-20261205-170000.db --yes

Đường dẫn DB lấy từ DATABASE_URL (env hoặc .env), mặc định
sqlite:///./data/app.db. Không hỗ trợ :memory: hay PostgreSQL (với
Postgres dùng pg_dump — xem DEPLOY.md).
"""
from __future__ import annotations

import argparse
import sqlite3
import sys
from datetime import datetime
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(BACKEND_DIR))

from app.config import settings  # noqa: E402


def sqlite_path() -> Path:
    url = settings.DATABASE_URL
    if not url.startswith("sqlite:///"):
        raise SystemExit(f"DATABASE_URL không phải SQLite file: {url}")
    path = url[len("sqlite:///"):]
    if not path or path == ":memory:":
        raise SystemExit("Không backup được DB :memory: — đặt DATABASE_URL trỏ tới file.")
    return Path(path).expanduser()


def backup(keep: int) -> Path:
    src = sqlite_path()
    if not src.is_file():
        raise SystemExit(f"Không thấy file DB: {src} (chạy `python -m app.seed` trước?)")
    dest_dir = BACKEND_DIR / "backups"
    dest_dir.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
    dest = dest_dir / f"app-{stamp}.db"
    src_conn = sqlite3.connect(f"file:{src}?mode=ro", uri=True)
    try:
        dst_conn = sqlite3.connect(str(dest))
        try:
            src_conn.backup(dst_conn)
        finally:
            dst_conn.close()
    finally:
        src_conn.close()
    # Kiểm tra file backup mở được + có bảng users.
    check = sqlite3.connect(str(dest))
    try:
        tables = {r[0] for r in check.execute(
            "SELECT name FROM sqlite_master WHERE type='table'")}
    finally:
        check.close()
    if "users" not in tables:
        dest.unlink(missing_ok=True)
        raise SystemExit("File backup không có bảng users — backup lỗi, đã xóa file.")
    # Giữ lại `keep` bản mới nhất.
    old = sorted(dest_dir.glob("app-*.db"))[:-keep] if keep > 0 else []
    for f in old:
        f.unlink(missing_ok=True)
    print(f"Backup xong: {dest} ({dest.stat().st_size} bytes)")
    if old:
        print(f"Đã xóa {len(old)} bản backup cũ.")
    return dest


def restore(backup_file: Path, yes: bool) -> None:
    if not backup_file.is_file():
        raise SystemExit(f"Không thấy file backup: {backup_file}")
    if not yes:
        raise SystemExit(
            "Restore sẽ GHI ĐÈ database hiện tại. DỪNG SERVER trước, rồi "
            "chạy lại với cờ --yes."
        )
    check = sqlite3.connect(str(backup_file))
    try:
        tables = {r[0] for r in check.execute(
            "SELECT name FROM sqlite_master WHERE type='table'")}
    finally:
        check.close()
    if "users" not in tables:
        raise SystemExit("File backup không hợp lệ (không có bảng users).")
    dest = sqlite_path()
    dest.parent.mkdir(parents=True, exist_ok=True)
    import shutil

    shutil.copyfile(backup_file, dest)
    print(f"Restore xong: {backup_file} -> {dest}")
    print("Khởi động lại server để dùng dữ liệu đã restore.")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--keep", type=int, default=7,
                        help="Số bản backup mới nhất giữ lại (mặc định 7)")
    parser.add_argument("--restore", type=str, default=None,
                        help="Đường dẫn file backup để restore")
    parser.add_argument("--yes", action="store_true",
                        help="Xác nhận ghi đè DB khi restore")
    args = parser.parse_args()
    if args.restore:
        restore(Path(args.restore), args.yes)
    else:
        backup(args.keep)


if __name__ == "__main__":
    main()
