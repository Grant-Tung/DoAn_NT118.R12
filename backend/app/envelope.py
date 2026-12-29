"""Envelope response — HÌNH DẠNG LÀ THIẾT KẾ CỦA NHÓM (chưa biết envelope thật).

Client gốc có file api_envelope nhưng tên trường thật chưa khôi phục được.
Dùng tạm {"ok": true, "data": ...} + "meta" cho phân trang; khi có dữ liệu thật
thì đổi ở đúng file này (mọi endpoint đều đi qua đây) + cập nhật README.
"""


def ok(data=None, meta: dict | None = None) -> dict:
    result: dict = {"ok": True, "data": data}
    if meta is not None:
        result["meta"] = meta
    return result


def page(items, total: int, skip: int, limit: int) -> dict:
    return ok(items, {"total": total, "skip": skip, "limit": limit})
