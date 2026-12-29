# Backend TravelPlanner

Backend của đồ án TravelPlanner, viết bằng FastAPI và SQLite. Server cung
cấp API cho ứng dụng Flutter: đăng nhập, chuyến đi, lịch trình, chi tiêu và
chia tiền, địa điểm, đánh giá, bảng tin, chat, thông báo và trợ lý Grunt.
Phần cốt lõi nhóm trình diễn nằm trong API contract 15 endpoint ở
`../docs/API_CONTRACT.md`; các endpoint còn lại phục vụ tính năng phụ.

## Chạy nhanh

```bash
python3 -m venv venv
./venv/bin/pip install -r requirements.txt
./venv/bin/python -m app.seed
./run.sh
```

Server chạy ở `http://127.0.0.1:8000`, tài liệu API tại `/docs`.

Kiểm tra:

```bash
./venv/bin/pytest -q
curl http://127.0.0.1:8000/health
```

## Dữ liệu demo

Lệnh seed tạo dữ liệu mẫu để trình diễn: tài khoản demo, chuyến Huế 3 ngày
2 đêm với chi tiêu và quyết toán, địa điểm và quán ăn ở Hà Nội, Huế, Đà Lạt,
đánh giá, thông báo và bạn bè. Tài khoản chính là `tung@demo.local`, mật
khẩu `demo1234`. Chạy seed lại sẽ bỏ qua nếu dữ liệu đã có; dùng `--reset`
khi muốn tạo lại từ đầu.

## Công nghệ và bảo mật

- FastAPI, Python, SQLAlchemy, SQLite.
- Mật khẩu băm bằng bcrypt, đăng nhập bằng JWT.
- Giới hạn tần suất gọi các API đăng nhập.
- Cấu hình qua biến môi trường, xem `.env.example`. Khi triển khai thật,
  `SECRET_KEY` phải được đặt từ biến môi trường và đủ dài.
- Đóng gói bằng Docker, hướng dẫn triển khai trong `DEPLOY.md`.

## Cấu trúc

```
app/
  main.py            Khởi tạo FastAPI và gắn router
  config.py          Cấu hình qua biến môi trường
  database.py        Kết nối SQLAlchemy và SQLite
  security.py        Băm mật khẩu và JWT
  seed.py            Dữ liệu demo
  routers/           API theo nhóm tính năng
  *_models.py        Model dữ liệu từng nhóm
  schemas_*.py       Schema request và response
tests/               Kiểm thử backend bằng pytest
```

## Giới hạn hiện tại

- Một số dịch vụ ngoài như thời tiết và gợi ý nâng cao đang dùng dữ liệu
  mẫu trong server.
- SQLite phù hợp cho quy mô đồ án và demo; khi lượng người dùng lớn cần
  chuyển sang cơ sở dữ liệu máy chủ như PostgreSQL.
- Gói triển khai miễn phí có thể ngủ khi không dùng và dữ liệu tự thêm có
  thể mất khi server khởi động lại, nên dữ liệu demo được nạp lại lúc khởi
  động.
