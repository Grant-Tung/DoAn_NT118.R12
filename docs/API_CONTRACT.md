# API Contract - TravelPlanner

Base URL: `https://<ten-app>.onrender.com/v1/api`

- Trừ `/auth/login` và `/auth/refresh`, hãy gửi header `Authorization: Bearer <accessToken>`.
- Thành công: `{"ok": true, "data": ...}`; danh sách có thêm `meta` (`total`, `skip`, `limit`). Phân trang bằng `?skip=0&limit=20`.
- Tiền là số nguyên VND. Ngày dạng `YYYY-MM-DD`.
- Tài khoản demo: `tung@demo.local` / `demo1234`.
- ID và token trong ví dụ sẽ khác trên server của bạn. Mảng trong ví dụ chỉ giữ phần tử đầu.

## 1. Đăng nhập

`POST /auth/login`

Lấy token. Access token hết hạn sau 60 phút.

Request:
```json
{
  "email": "tung@demo.local",
  "password": "demo1234"
}
```

Response 200:
```json
{
  "ok": true,
  "data": {
    "accessToken": "<token>",
    "refreshToken": "<token>",
    "user": {
      "id": "0cf4970fd9da402697449aeafa133b00",
      "email": "tung@demo.local",
      "username": "tung",
      "displayName": "Tùng Công (Grunt)",
      "avatarUrl": null,
      "bio": "Tài khoản demo (seed)",
      "birthYear": null,
      "referralCode": "TUNG01",
      "referredBy": null,
      "isPro": false,
      "role": "user",
      "proUntil": null,
      "createdAt": "2026-12-26T15:56:40"
    }
  }
}
```

## 2. Làm mới token

`POST /auth/refresh`

Đổi refresh token lấy token mới.

Request:
```json
{
  "refreshToken": "<refreshToken>"
}
```

Response 200:
```json
{
  "ok": true,
  "data": {
    "accessToken": "<token>"
  }
}
```

## 3. Hồ sơ của tôi

`GET /users/me`

Thông tin tài khoản đang đăng nhập.

Response 200:
```json
{
  "ok": true,
  "data": {
    "id": "0cf4970fd9da402697449aeafa133b00",
    "email": "tung@demo.local",
    "username": "tung",
    "displayName": "Tùng Công (Grunt)",
    "avatarUrl": null,
    "bio": "Tài khoản demo (seed)",
    "birthYear": null,
    "referralCode": "TUNG01",
    "referredBy": null,
    "isPro": false,
    "role": "user",
    "proUntil": null,
    "createdAt": "2026-12-26T15:56:40",
    "tripCount": 2,
    "checkinCount": 1,
    "reviewCount": 1
  }
}
```

## 4. Danh sách chuyến đi

`GET /trips`

Các chuyến của tôi.

Response 200:
```json
{
  "ok": true,
  "data": [
    {
      "id": "b81cec270abf4861bdb813a3bf9103f6",
      "ownerId": "0cf4970fd9da402697449aeafa133b00",
      "title": "Hà Nội",
      "startDate": "2026-12-10",
      "endDate": "2026-12-24",
      "budgetMinor": null,
      "currency": "VND",
      "status": "upcoming",
      "visibility": "private",
      "inviteCode": "HN1226",
      "createdAt": "2026-12-26T15:56:40",
      "updatedAt": null
    }
  ],
  "meta": {
    "total": 2,
    "skip": 0,
    "limit": 20
  }
}
```

## 5. Chi tiết chuyến đi

`GET /trips/{trip_id}`

Một chuyến, kèm thành viên và điểm đến.

Response 200:
```json
{
  "ok": true,
  "data": {
    "id": "a7bde9f1141e486da1ab79fb95303ca3",
    "ownerId": "0baf3a4e32154260b842d61977556af3",
    "title": "Huế 3N2D",
    "startDate": "2026-11-13",
    "endDate": "2026-11-15",
    "budgetMinor": 9868104,
    "currency": "VND",
    "status": "done",
    "visibility": "public",
    "inviteCode": "HUE3N2",
    "createdAt": "2026-12-26T15:56:40",
    "updatedAt": null,
    "destinations": [
      {
        "id": "d5f867246cb14403a08aff6ca51c2884",
        "tripId": "a7bde9f1141e486da1ab79fb95303ca3",
        "placeId": "san-bay-phu-bai",
        "name": "Cảng hàng không Quốc tế",
        "dayIndex": 1,
        "orderIndex": 0,
        "startTime": "08:00",
        "priceMinor": 200000,
        "note": null
      }
    ],
    "members": [
      {
        "id": "29f4e10d45f84c6788fd924c46301d3e",
        "tripId": "a7bde9f1141e486da1ab79fb95303ca3",
        "userId": "0cf4970fd9da402697449aeafa133b00",
        "role": "member",
        "joinedAt": "2026-12-26T15:56:40"
      }
    ],
    "stats": {
      "memberCount": 12,
      "destinationCount": 12,
      "totalCost": 4417000
    },
    "coverImage": "assets/images/places/resort_pool.jpg"
  }
}
```

## 6. Tạo chuyến đi

`POST /trips`

Tốn 10 sao của người tạo.

Request:
```json
{
  "title": "Đà Lạt 2N1D",
  "startDate": "2027-01-09",
  "endDate": "2027-01-10",
  "budgetMinor": 3000000
}
```

Response 200:
```json
{
  "ok": true,
  "data": {
    "id": "676f446968224499a3eb71c7f7f7bc4e",
    "ownerId": "0cf4970fd9da402697449aeafa133b00",
    "title": "Đà Lạt 2N1D",
    "startDate": "2027-01-09",
    "endDate": "2027-01-10",
    "budgetMinor": 3000000,
    "currency": "VND",
    "status": "upcoming",
    "visibility": "private",
    "inviteCode": "8CDKUC",
    "createdAt": "2026-12-26T15:56:40",
    "updatedAt": null,
    "destinations": [],
    "members": [
      {
        "id": "232266fe56834609ba9cab8bf8c72393",
        "tripId": "676f446968224499a3eb71c7f7f7bc4e",
        "userId": "0cf4970fd9da402697449aeafa133b00",
        "role": "owner",
        "joinedAt": "2026-12-26T15:56:40"
      }
    ],
    "stats": {
      "memberCount": 1,
      "destinationCount": 0,
      "totalCost": 0
    },
    "coverImage": null
  }
}
```

## 7. Tham gia bằng mã

`POST /trips/join-by-code`

Tham gia chuyến bằng mã mời (ví dụ `QT4D26`).

Request:
```json
{
  "code": "QT4D26"
}
```

Response 200:
```json
{
  "ok": true,
  "data": {
    "id": "c76430a0943e4e6c8791d8e4bc1c9b03",
    "ownerId": "e5649a0b71d04db4b8e3e6ac1012ba46",
    "title": "Quảng Trị 4 ngày",
    "startDate": "2026-12-01",
    "endDate": "2026-12-04",
    "budgetMinor": null,
    "currency": "VND",
    "status": "done",
    "visibility": "public",
    "inviteCode": "QT4D26",
    "createdAt": "2026-12-26T15:56:40",
    "updatedAt": null,
    "destinations": [],
    "members": [
      {
        "id": "dac9889223cf4c9998d18f27802b5d7c",
        "tripId": "c76430a0943e4e6c8791d8e4bc1c9b03",
        "userId": "e5649a0b71d04db4b8e3e6ac1012ba46",
        "role": "owner",
        "joinedAt": "2026-12-26T15:56:40"
      }
    ],
    "stats": {
      "memberCount": 2,
      "destinationCount": 0,
      "totalCost": 0
    },
    "coverImage": null
  }
}
```

## 8. Danh sách khoản chi

`GET /personal-expenses?tripId={trip_id}`

Mọi khoản chi của chuyến (tên đường dẫn là `personal-expenses`).

Response 200:
```json
{
  "ok": true,
  "data": [
    {
      "id": "8d8bc3631df0478aa631c1bbfebdfbda",
      "tripId": "a7bde9f1141e486da1ab79fb95303ca3",
      "payerId": "0baf3a4e32154260b842d61977556af3",
      "amountMinor": 2680000,
      "amount": 2680000,
      "currency": "VND",
      "description": "Chi tiêu Ăn uống — trip Huế",
      "category": "Ăn uống",
      "date": "2026-11-14",
      "receiptUrl": null,
      "createdAt": "2026-12-26T15:56:40",
      "splits": [
        {
          "id": "a1afbac085fd4c62848b8250acf21997",
          "expenseId": "8d8bc3631df0478aa631c1bbfebdfbda",
          "userId": "0cf4970fd9da402697449aeafa133b00",
          "shareMinor": 223333,
          "share": 223333,
          "settled": false
        }
      ]
    }
  ],
  "meta": {
    "total": 4,
    "skip": 0,
    "limit": 20
  }
}
```

## 9. Thêm khoản chi

`POST /personal-expenses`

`category` mặc định `Khác`; `splitWith` là danh sách userId cùng chia.

Request:
```json
{
  "tripId": "676f446968224499a3eb71c7f7f7bc4e",
  "amount": 150000,
  "description": "Ăn sáng",
  "category": "Ăn uống",
  "date": "2027-01-09",
  "splitWith": [
    "0cf4970fd9da402697449aeafa133b00"
  ]
}
```

Response 200:
```json
{
  "ok": true,
  "data": {
    "id": "fbc8713017ad428f9fd09c72dd116269",
    "tripId": "676f446968224499a3eb71c7f7f7bc4e",
    "payerId": "0cf4970fd9da402697449aeafa133b00",
    "amountMinor": 150000,
    "amount": 150000,
    "currency": "VND",
    "description": "Ăn sáng",
    "category": "Ăn uống",
    "date": "2027-01-09",
    "receiptUrl": null,
    "createdAt": "2026-12-26T15:56:40",
    "splits": [
      {
        "id": "b3ae5cb3392048ac90bcc6883a667e2c",
        "expenseId": "fbc8713017ad428f9fd09c72dd116269",
        "userId": "0cf4970fd9da402697449aeafa133b00",
        "shareMinor": 150000,
        "share": 150000,
        "settled": false
      }
    ]
  }
}
```

## 10. Ai trả cho ai

`GET /settlements?tripId={trip_id}`

Các khoản cần chuyển để cân nợ.

Response 200:
```json
{
  "ok": true,
  "data": [
    {
      "fromUserId": "65b4c121e7c745c2ba07f9185c09bec6",
      "toUserId": "27a0b9e5677a400489e9de439aaddadd",
      "amount": 822340
    }
  ]
}
```

## 11. Danh sách địa điểm

`GET /places?city={city}`

Lọc theo thành phố (nhớ URL-encode).

Response 200:
```json
{
  "ok": true,
  "data": [
    {
      "id": "chua-thien-mu",
      "name": "Chùa Thiên Mụ",
      "originalName": null,
      "address": null,
      "city": "Huế",
      "category": "Di tích",
      "subType": null,
      "rating": 4.5,
      "reviewCount": 2,
      "lat": 16.4533,
      "lng": 107.5442,
      "description": "Điểm dừng ngày 1 trip Huế 3N2D",
      "images": [
        "assets/images/places/hue_temple.jpg"
      ],
      "createdAt": "2026-12-26T15:56:40",
      "tripCount": null,
      "coverImage": "assets/images/places/hue_temple.jpg"
    }
  ],
  "meta": {
    "total": 13,
    "skip": 0,
    "limit": 20
  }
}
```

## 12. Chi tiết địa điểm

`GET /places/{place_id}`

Một địa điểm.

Response 200:
```json
{
  "ok": true,
  "data": {
    "id": "chua-thien-mu",
    "name": "Chùa Thiên Mụ",
    "originalName": null,
    "address": null,
    "city": "Huế",
    "category": "Di tích",
    "subType": null,
    "rating": 4.5,
    "reviewCount": 2,
    "lat": 16.4533,
    "lng": 107.5442,
    "description": "Điểm dừng ngày 1 trip Huế 3N2D",
    "images": [
      "assets/images/places/hue_temple.jpg"
    ],
    "createdAt": "2026-12-26T15:56:40",
    "tripCount": 1,
    "coverImage": "assets/images/places/hue_temple.jpg"
  }
}
```

## 13. Review của địa điểm

`GET /reviews/places/{place_id}`

Danh sách review.

Response 200:
```json
{
  "ok": true,
  "data": [
    {
      "id": "81a4b5927dea401498d155b17cbe2cde",
      "userId": "0cf4970fd9da402697449aeafa133b00",
      "targetType": "place",
      "targetId": "chua-thien-mu",
      "scores": {
        "overall": 5
      },
      "text": "Chùa yên tĩnh, ngắm sông Hương rất đẹp.",
      "photoUrls": [],
      "helpfulCount": 0,
      "createdAt": "2026-12-26T15:56:40"
    }
  ],
  "meta": {
    "total": 2,
    "skip": 0,
    "limit": 20
  }
}
```

## 14. Viết review

`POST /reviews`

`targetType` là `place` hoặc `activity`.

Request:
```json
{
  "targetType": "place",
  "targetId": "cung-an-dinh",
  "scores": {
    "overall": 5
  },
  "text": "Đáng ghé."
}
```

Response 200:
```json
{
  "ok": true,
  "data": {
    "id": "c064a9ef947547408b2a4be095a080a0",
    "userId": "0cf4970fd9da402697449aeafa133b00",
    "targetType": "place",
    "targetId": "cung-an-dinh",
    "scores": {
      "overall": 5
    },
    "text": "Đáng ghé.",
    "photoUrls": [],
    "helpfulCount": 0,
    "createdAt": "2026-12-26T15:56:40"
  }
}
```

## 15. Thông báo

`GET /notifications`

Thông báo của tôi.

Response 200:
```json
{
  "ok": true,
  "data": [
    {
      "id": "b49e6e480d044eba91ff3e4819d66fbd",
      "userId": "0cf4970fd9da402697449aeafa133b00",
      "type": "trip_member",
      "title": "Bạn đã tham gia Huế 3N2D",
      "body": "kimdidau đã thêm bạn vào chuyến đi.",
      "refType": "trip",
      "refId": "a7bde9f1141e486da1ab79fb95303ca3",
      "isRead": false,
      "createdAt": "2026-12-26T15:56:40"
    }
  ],
  "meta": {
    "total": 3,
    "skip": 0,
    "limit": 20
  }
}
```

## Mã lỗi

`401` thiếu hoặc sai token, `403` không có quyền, `404` không tìm thấy, `422` dữ liệu gửi lên sai, `429` đăng nhập quá nhiều lần. Ví dụ body lỗi:

```json
{
  "ok": false,
  "error": {
    "code": 401,
    "message": "Chưa đăng nhập"
  }
}
```
