"""Định dạng response chung của API theo contract của dự án.

Thành công trả {"ok": true, "data": ...}, kèm "meta" khi phân trang.
Mọi endpoint đều đi qua file này để giữ định dạng thống nhất.
"""


def ok(data=None, meta: dict | None = None) -> dict:
    result: dict = {"ok": True, "data": data}
    if meta is not None:
        result["meta"] = meta
    return result


def page(items, total: int, skip: int, limit: int) -> dict:
    return ok(items, {"total": total, "skip": skip, "limit": limit})
