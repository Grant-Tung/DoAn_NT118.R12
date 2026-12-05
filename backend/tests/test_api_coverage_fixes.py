"""Test các lỗi lệch API do hướng 2 (backend + API coverage) tìm ra.

- POST /posts/{id}/save KHÔNG tồn tại -> client đã chuyển sang contract
  có sẵn POST /saved-posts + DELETE /saved-posts/{id} (kiểm chứng
  vòng đời lưu/bỏ lưu + 409 khi lưu trùng tại đây).
- GET/POST /marketplace-chat/conversations/{id}/messages đã có sẵn
  (client cũ gọi sai đường dẫn gấp đôi '/conversations').
- POST /files/upload(+multiple) trước đây nhận mọi content-type
  (.exe/.html...) -> nay chỉ image/video/audio (415), và upload-multiple
  không lưu dở khi 1 file sai type.
- simplify_debts với đúng số seed Huế: 4 người trả, 12 người chia,
  tổng 9.868.104đ -> 11 khoản nợ, tung nợ kimdidau 664.348đ.

Chạy độc lập: venv/bin/pytest tests/test_api_coverage_fixes.py -q
"""
import io

import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient

import app.commerce_ai_models  # noqa: F401  (đăng ký bảng chat)
import app.feed_checkins_models  # noqa: F401  (đăng ký bảng posts)
import app.money_models  # noqa: F401  (đăng ký bảng expenses/settlements)
import app.system_models  # noqa: F401  (đăng ký bảng saved-posts/uploads)
import app.trips_places_models  # noqa: F401  (đăng ký bảng trips)
from app.commerce_ai_models import ChatConversation
from app.config import settings
from app.database import get_db
from app.routers.commerce_ai import routers as commerce_routers
from app.routers.feed_checkins import router as feed_router
from app.routers.money import simplify_debts
from app.routers.system import routers as system_routers
from app.system_models import SavedPost, UploadedFile


@pytest.fixture()
def client(db):
    test_app = FastAPI()
    for r in system_routers:
        test_app.include_router(r)
    test_app.include_router(feed_router)
    for r in commerce_routers:
        test_app.include_router(r)

    def _override_get_db():
        try:
            yield db
        finally:
            pass

    test_app.dependency_overrides[get_db] = _override_get_db
    return TestClient(test_app, raise_server_exceptions=False)


def _data(resp):
    assert resp.status_code == 200, resp.text
    assert resp.json()["ok"] is True
    return resp.json()["data"]


def _make_post(client, headers):
    post = _data(
        client.post("/v1/api/posts", headers=headers, json={"text": "Bài test"})
    )
    assert post["id"]
    return post["id"]


# ---------------------------------------------------------- saved-posts
def test_save_post_flow_save_409_unsave_404(client, auth_headers, db):
    headers, user = auth_headers()
    post_id = _make_post(client, headers)

    # Đường cũ POST /posts/{id}/save không tồn tại (lỗi gốc của client).
    assert (
        client.post(f"/v1/api/posts/{post_id}/save", headers=headers).status_code
        == 404
    )

    # Lưu bằng contract có sẵn.
    saved = _data(
        client.post("/v1/api/saved-posts", headers=headers, json={"postId": post_id})
    )
    assert saved["postId"] == post_id
    # Lưu trùng -> 409 (client coi như đã lưu).
    resp = client.post(
        "/v1/api/saved-posts", headers=headers, json={"postId": post_id}
    )
    assert resp.status_code == 409, resp.text
    # Liệt kê thấy đúng 1 dòng -> DELETE theo savedId -> hết.
    items = _data(client.get("/v1/api/saved-posts", headers=headers))
    assert [i["postId"] for i in items] == [post_id]
    _data(
        client.delete(f"/v1/api/saved-posts/{saved['id']}", headers=headers)
    )
    assert _data(client.get("/v1/api/saved-posts", headers=headers)) == []
    # Xóa lại -> 404 (client coi như đã bỏ lưu).
    assert (
        client.delete(f"/v1/api/saved-posts/{saved['id']}", headers=headers).status_code
        == 404
    )


def test_save_post_unauthorized(client, auth_headers):
    headers, _ = auth_headers()
    post_id = _make_post(client, headers)
    resp = client.post("/v1/api/saved-posts", json={"postId": post_id})
    assert resp.status_code == 401


# ---------------------------------------------------------- marketplace-chat
def test_marketplace_chat_list_and_message_paths(client, auth_headers, db):
    headers, user = auth_headers()
    _, partner = auth_headers(username="partner1", email="p1@example.com")
    conv = ChatConversation(
        type="marketplace", user_id=user.id, partner_id=partner.id, title="Hỏi tour"
    )
    db.add(conv)
    db.commit()
    db.refresh(conv)
    # Đúng đường dẫn client mới dùng (không gấp đôi '/conversations').
    body = client.get("/v1/api/marketplace-chat/conversations", headers=headers).json()
    assert body["ok"] is True
    assert body["meta"]["total"] == 1
    assert body["data"][0]["id"] == conv.id
    msg = _data(
        client.post(
            f"/v1/api/marketplace-chat/conversations/{conv.id}/messages",
            headers=headers,
            json={"text": "Còn chỗ không?"},
        )
    )
    assert msg["text"] == "Còn chỗ không?"
    assert msg["senderId"] == user.id
    # Đường cũ (gấp đôi) không tồn tại.
    assert (
        client.get(
            "/v1/api/marketplace-chat/conversations/conversations", headers=headers
        ).status_code
        == 404
    )


# ---------------------------------------------------------- upload types
def test_files_upload_rejects_executable_and_html(client, auth_headers, db, tmp_path, monkeypatch):
    headers, _ = auth_headers()
    monkeypatch.setattr(settings, "UPLOAD_DIR", str(tmp_path))
    for name, mime in [
        ("evil.exe", "application/x-msdownload"),
        ("page.html", "text/html"),
        ("blob.bin", "application/octet-stream"),
    ]:
        resp = client.post(
            "/v1/api/files/upload",
            files={"file": (name, io.BytesIO(b"x"), mime)},
            headers=headers,
        )
        assert resp.status_code == 415, (name, resp.text)
    assert db.query(UploadedFile).count() == 0


def test_files_upload_accepts_image_video_audio(client, auth_headers, db, tmp_path, monkeypatch):
    headers, _ = auth_headers()
    monkeypatch.setattr(settings, "UPLOAD_DIR", str(tmp_path))
    for name, mime in [
        ("a.png", "image/png"),
        ("b.mp4", "video/mp4"),
        ("c.mp3", "audio/mpeg"),
    ]:
        data = _data(
            client.post(
                "/v1/api/files/upload",
                files={"file": (name, io.BytesIO(b"x"), mime)},
                headers=headers,
            )
        )
        assert data["url"].startswith("/uploads/")
    assert db.query(UploadedFile).count() == 3


def test_files_upload_multiple_rejects_all_or_nothing(client, auth_headers, db, tmp_path, monkeypatch):
    headers, _ = auth_headers()
    monkeypatch.setattr(settings, "UPLOAD_DIR", str(tmp_path))
    resp = client.post(
        "/v1/api/files/upload-multiple",
        files=[
            ("files[]", ("a.png", io.BytesIO(b"1"), "image/png")),
            ("files[]", ("evil.exe", io.BytesIO(b"2"), "application/x-msdownload")),
        ],
        headers=headers,
    )
    assert resp.status_code == 415, resp.text
    # Không file nào được lưu (kể cả file png hợp lệ đứng trước).
    assert db.query(UploadedFile).count() == 0
    assert list(tmp_path.iterdir()) == []


# ---------------------------------------------------------- public hotels/activities note
def test_public_hotels_empty_table_note_not_missing_table(client, auth_headers, db):
    """Bảng hotels CÓ trong metadata nhưng seed không tạo khách sạn nào:
    note phải nói 'chưa có dữ liệu', không được báo 'bảng chưa tồn tại'."""
    headers, _ = auth_headers()
    body = client.get("/v1/api/public/hotels", headers=headers).json()
    assert body["ok"] is True
    assert body["data"] == []
    assert body["meta"]["total"] == 0
    assert body["meta"]["note"] == "Chưa có dữ liệu khách sạn — trả danh sách rỗng"


def test_public_activities_with_rows_note_is_none(client, auth_headers, db):
    from app.commerce_ai_models import Activity

    headers, _ = auth_headers()
    db.add(Activity(title="Tour phố cổ", city="Hà Nội", price_minor=100000))
    db.commit()
    body = client.get("/v1/api/public/marketplace-activities", headers=headers).json()
    assert body["ok"] is True
    assert body["meta"]["total"] == 1
    assert body["meta"]["note"] is None
    assert body["data"][0]["priceMinor"] == 100000


# ---------------------------------------------------------- settlements (số seed Huế)
def test_simplify_debts_hue_seed_numbers():
    """Số dư suy ra từ seed Huế (app/seed.py::_make_trip_hue):
    kimdidau trả 2.680.000, tung 158.000, nghia0183 2.900.000,
    quyennguyen 4.130.104; mỗi người gánh 822.340đ, phần dư chia lẻ
    dồn cho người trả nên tung gánh 822.348đ, kimdidau/nghia/quyen
    gánh 822.344/822.348/822.344đ."""
    balances = {
        "kimdidau": 2680000 - 822344,
        "nghia0183": 2900000 - 822348,
        "quyennguyen": 4130104 - 822344,
        "tung": 158000 - 822348,
        **{f"member{i}": -822340 for i in range(8)},
    }
    assert sum(balances.values()) == 0
    debts = simplify_debts(balances)
    assert len(debts) == 11
    assert sum(d["amount"] for d in debts) == 7243068
    assert {"fromUserId": "tung", "toUserId": "kimdidau", "amount": 664348} in debts
