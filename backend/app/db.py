import hashlib
import json
import os
import secrets
import sqlite3
from contextlib import contextmanager
from pathlib import Path

DEFAULT_DB_PATH = Path(__file__).resolve().parent.parent / 'ondetour.db'


def get_db_path() -> str:
    return os.environ.get('ONDETOUR_DB_PATH', str(DEFAULT_DB_PATH))


@contextmanager
def get_connection():
    conn = sqlite3.connect(get_db_path(), check_same_thread=False)
    conn.row_factory = sqlite3.Row
    conn.execute('PRAGMA foreign_keys = ON')
    try:
        yield conn
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def _hash_seed_password(password: str) -> str:
    salt = secrets.token_hex(16)
    digest = hashlib.pbkdf2_hmac(
        'sha256', password.encode('utf-8'), salt.encode('utf-8'), 100_000
    ).hex()
    return f'{salt}${digest}'


def init_db() -> None:
    with get_connection() as conn:
        conn.executescript(
            '''
            CREATE TABLE IF NOT EXISTS users (
                id TEXT PRIMARY KEY,
                email TEXT UNIQUE NOT NULL,
                password_hash TEXT NOT NULL,
                display_name TEXT NOT NULL,
                username TEXT NOT NULL,
                bio TEXT DEFAULT '',
                is_pro INTEGER DEFAULT 0,
                stars INTEGER DEFAULT 0,
                ai_credits INTEGER DEFAULT 500
            );

            CREATE TABLE IF NOT EXISTS refresh_tokens (
                token TEXT PRIMARY KEY,
                user_id TEXT NOT NULL,
                expires_at TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS places (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                city TEXT NOT NULL,
                category TEXT NOT NULL,
                address TEXT NOT NULL,
                rating REAL NOT NULL,
                review_count INTEGER NOT NULL,
                lat REAL NOT NULL,
                lng REAL NOT NULL,
                open_hours TEXT NOT NULL,
                description TEXT NOT NULL,
                accent_color TEXT NOT NULL,
                food_score REAL DEFAULT 4.6,
                price_score REAL DEFAULT 4.5,
                space_score REAL DEFAULT 4.7,
                service_score REAL DEFAULT 4.6
            );

            CREATE TABLE IF NOT EXISTS saved_places (
                user_id TEXT NOT NULL,
                place_id TEXT NOT NULL,
                PRIMARY KEY (user_id, place_id)
            );

            CREATE TABLE IF NOT EXISTS foods (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                city TEXT NOT NULL,
                place_name TEXT NOT NULL,
                rating REAL NOT NULL,
                review_count INTEGER NOT NULL,
                ingredients_json TEXT NOT NULL,
                how_to_eat TEXT NOT NULL,
                regional_variant TEXT NOT NULL,
                accent_color TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS posts (
                id TEXT PRIMARY KEY,
                author_id TEXT,
                author_name TEXT NOT NULL,
                author_handle TEXT NOT NULL,
                title TEXT NOT NULL,
                place_name TEXT NOT NULL,
                address TEXT NOT NULL,
                category TEXT NOT NULL,
                created_at_label TEXT NOT NULL,
                caption TEXT NOT NULL,
                rating REAL NOT NULL,
                review_count INTEGER NOT NULL,
                food_score INTEGER NOT NULL,
                price_score INTEGER NOT NULL,
                space_score INTEGER NOT NULL,
                service_score INTEGER NOT NULL,
                accent_color TEXT NOT NULL,
                is_trip_share INTEGER DEFAULT 0,
                trip_days INTEGER,
                trip_stops INTEGER,
                trip_members INTEGER,
                created_ts INTEGER NOT NULL
            );

            CREATE TABLE IF NOT EXISTS post_likes (
                user_id TEXT NOT NULL,
                post_id TEXT NOT NULL,
                PRIMARY KEY (user_id, post_id)
            );

            CREATE TABLE IF NOT EXISTS saved_posts (
                user_id TEXT NOT NULL,
                post_id TEXT NOT NULL,
                PRIMARY KEY (user_id, post_id)
            );

            CREATE TABLE IF NOT EXISTS comments (
                id TEXT PRIMARY KEY,
                post_id TEXT NOT NULL,
                author_name TEXT NOT NULL,
                content TEXT NOT NULL,
                created_at_label TEXT NOT NULL,
                created_ts INTEGER NOT NULL
            );

            CREATE TABLE IF NOT EXISTS checkins (
                id TEXT PRIMARY KEY,
                user_id TEXT NOT NULL,
                user_name TEXT NOT NULL,
                place_name TEXT NOT NULL,
                caption TEXT NOT NULL,
                rating INTEGER NOT NULL,
                is_public INTEGER NOT NULL,
                has_photo INTEGER NOT NULL,
                stars_earned INTEGER NOT NULL,
                created_date TEXT NOT NULL,
                created_ts INTEGER NOT NULL
            );

            CREATE TABLE IF NOT EXISTS trips (
                id TEXT PRIMARY KEY,
                owner_id TEXT,
                title TEXT NOT NULL,
                date_range_label TEXT NOT NULL,
                destinations_json TEXT NOT NULL,
                day_count INTEGER NOT NULL,
                budget_limit_vnd INTEGER NOT NULL,
                invite_code TEXT UNIQUE NOT NULL,
                memory_labels_json TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS trip_members (
                id TEXT PRIMARY KEY,
                trip_id TEXT NOT NULL,
                user_id TEXT,
                name TEXT NOT NULL,
                role TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS trip_activities (
                id TEXT PRIMARY KEY,
                trip_id TEXT NOT NULL,
                day_index INTEGER NOT NULL,
                time TEXT NOT NULL,
                title TEXT NOT NULL,
                category TEXT NOT NULL,
                cost_vnd INTEGER NOT NULL,
                distance_km REAL DEFAULT 1.2
            );

            CREATE TABLE IF NOT EXISTS trip_expenses (
                id TEXT PRIMARY KEY,
                trip_id TEXT NOT NULL,
                title TEXT NOT NULL,
                category TEXT NOT NULL,
                amount_vnd INTEGER NOT NULL,
                paid_by TEXT NOT NULL,
                date_label TEXT NOT NULL,
                split_with_json TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS trip_notes (
                id TEXT PRIMARY KEY,
                trip_id TEXT NOT NULL,
                text TEXT NOT NULL,
                is_todo INTEGER DEFAULT 0,
                done INTEGER DEFAULT 0
            );

            CREATE TABLE IF NOT EXISTS marketplace_items (
                id TEXT PRIMARY KEY,
                title TEXT NOT NULL,
                city TEXT NOT NULL,
                type TEXT NOT NULL,
                price_vnd INTEGER NOT NULL,
                rating REAL NOT NULL,
                partner_name TEXT NOT NULL,
                is_klook INTEGER DEFAULT 0
            );

            CREATE TABLE IF NOT EXISTS marketplace_cart (
                user_id TEXT NOT NULL,
                item_id TEXT NOT NULL,
                quantity INTEGER NOT NULL,
                PRIMARY KEY (user_id, item_id)
            );

            CREATE TABLE IF NOT EXISTS marketplace_orders (
                id TEXT PRIMARY KEY,
                user_id TEXT NOT NULL,
                title TEXT NOT NULL,
                total_vnd INTEGER NOT NULL,
                status TEXT NOT NULL,
                date_label TEXT NOT NULL,
                created_ts INTEGER NOT NULL
            );

            CREATE TABLE IF NOT EXISTS conversations (
                id TEXT PRIMARY KEY,
                user_id TEXT NOT NULL,
                title TEXT NOT NULL,
                last_message TEXT NOT NULL,
                time_label TEXT NOT NULL,
                category TEXT NOT NULL,
                unread_count INTEGER DEFAULT 0,
                is_ai INTEGER DEFAULT 0
            );

            CREATE TABLE IF NOT EXISTS messages (
                id TEXT PRIMARY KEY,
                conversation_id TEXT NOT NULL,
                sender_name TEXT NOT NULL,
                is_me INTEGER NOT NULL,
                text TEXT NOT NULL,
                time_label TEXT NOT NULL,
                proposal_title TEXT,
                proposal_subtitle TEXT,
                created_ts INTEGER NOT NULL
            );
            '''
        )


def seed_db() -> None:
    with get_connection() as conn:
        user_count = conn.execute('SELECT COUNT(*) FROM users').fetchone()[0]
        if user_count > 0:
            return

        # Demo user + leaderboard seed
        conn.execute(
            '''
            INSERT INTO users (id, email, password_hash, display_name, username, bio, is_pro, stars, ai_credits)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            ''',
            (
                'u_demo_01',
                'traveler@ondetour.app',
                _hash_seed_password('123456'),
                'Minh Anh',
                'minhanh.travel',
                'Thích khám phá ẩm thực và cung đường đẹp Việt Nam',
                0,
                20,
                500,
            ),
        )

        # Places
        places = [
            ('p_hanoi_1', 'Hồ Hoàn Kiếm', 'Hà Nội', 'Tham quan', 'Hoàn Kiếm, Hà Nội', 4.7, 12641, 21.0285, 105.8542, 'Cả ngày', 'Biểu tượng trung tâm thủ đô với Tháp Rùa, cầu Thê Húc và phố đi bộ cuối tuần.', '#FF10A3FE', 4.6, 4.5, 4.9, 4.6),
            ('p_hanoi_2', 'Nhà Thờ Lớn Hà Nội', 'Hà Nội', 'Tham quan', '40 Nhà Chung, Hoàn Kiếm, Hà Nội', 4.6, 7586, 21.0288, 105.8490, '05:00 - 20:00', 'Kiến trúc Gothic cổ kính, điểm hẹn trà chanh và check-in quen thuộc.', '#FF6366F1', 4.5, 4.7, 4.8, 4.5),
            ('p_hanoi_3', 'Lăng Chủ tịch Hồ Chí Minh', 'Hà Nội', 'Tham quan', '8 Hùng Vương, Ba Đình, Hà Nội', 4.5, 8420, 21.0368, 105.8347, '07:30 - 10:30', 'Quảng trường Ba Đình lịch sử, nghi lễ thượng cờ lúc 06:00 sáng.', '#FF0DBA66', 4.4, 5.0, 4.9, 4.8),
            ('p_dalat_1', 'Airdream Forest Station', 'Đà Lạt', 'Đồ uống', '07 Trần Quang Diệu, Xuân Hương – Đà Lạt', 4.4, 130, 11.9465, 108.4583, '07:00 - 22:00', 'Quán cafe giữa rừng thông, không gian mở ngắm hoàng hôn Đà Lạt.', '#FFF59E0B', 5.0, 5.0, 5.0, 4.8),
            ('p_dalat_2', 'Lẩu Gà Hiểm ORIN', 'Đà Lạt', 'Nhà hàng', 'Phường Lâm Viên – Đà Lạt', 4.8, 412, 11.9404, 108.4383, '10:00 - 22:30', 'Lẩu gà lá é & ớt hiểm cay ấm hợp tiết trời se lạnh.', '#FFFF3B6B', 5.0, 5.0, 5.0, 5.0),
            ('p_hue_1', 'Chùa Thiên Mụ', 'Huế', 'Tham quan', 'Kim Long, TP. Huế', 4.8, 5320, 16.4536, 107.5449, '06:00 - 18:00', 'Ngôi chùa cổ bên dòng sông Hương với tháp Phước Duyên 7 tầng.', '#FF8B5CF6', 4.5, 5.0, 4.9, 4.8),
        ]
        conn.executemany(
            '''
            INSERT INTO places VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ''',
            places,
        )

        # Foods
        foods = [
            ('f_hn_1', 'Kem Tràng Tiền', 'Hà Nội', '35 Tràng Tiền, Hoàn Kiếm', 4.4, 12542, json.dumps(['Sữa tươi', 'Cốm xanh', 'Đậu xanh', 'Ốc quế giòn']), 'Ăn đứng ngay tại sảnh hoặc vừa đi bộ quanh Hồ Gươm.', 'Vị cốm & sữa dừa đặc trưng Hà Nội từ năm 1958.', '#FF10A3FE'),
            ('f_hn_2', 'Bún chả 74 Hàng Quạt', 'Hà Nội', 'Ngõ 74 Hàng Quạt, Hoàn Kiếm', 4.3, 681, json.dumps(['Thịt ba chỉ nướng than hoa', 'Chả băm', 'Bún rối', 'Nước mắm chua ngọt']), 'Chấm bún và rau sống vào bát nước chấm ấm kèm đu đủ ngâm.', 'Chả nướng xém cạnh đậm vị Bắc.', '#FFF59E0B'),
            ('f_hue_1', 'Bánh bèo – Nậm – Lọc', 'Huế', 'Quán Hương – Huế', 4.7, 940, json.dumps(['Bột gạo', 'Tôm cháy', 'Tóp mỡ', 'Nước mắm ớt xanh']), 'Chan nước mắm ngọt vừa, thêm ớt xanh Huế.', 'Bánh nhỏ thanh tao kiểu cung đình Huế.', '#FFFF3B6B'),
        ]
        conn.executemany('INSERT INTO foods VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', foods)

        # Posts & Comments
        posts = [
            ('post_1', None, 'Nhu Ngoc Nguyen', '@nhungoc', 'Airdream Forest Station', 'Airdream Forest Station', '07 Trần Quang Diệu, Xuân Hương – Đà Lạt', 'Đồ uống', '2 giờ trước', 'View rừng thông cực chill buổi chiều, đồ uống ổn áp!', 4.4, 130, 5, 5, 5, 5, '#FF0DBA66', 0, None, None, None, 1000),
            ('post_2', None, 'kimdidau', '@kimdidau', 'Huế 3N2D 2026', 'TP. Huế', '13.11 → 15.11.2026', 'Chuyến đi', '21/06/2026', 'Chuyến đi team building vui vẻ cùng 11 người bạn.', 4.9, 27, 5, 4, 5, 5, '#FF10A3FE', 1, 3, 27, 12, 900),
            ('post_3', None, 'alexanartist', '@alexanartist', 'Lễ hội Đèn lồng Quốc tế Hội An 2026', 'Quảng trường sông Hoài', 'Phường Hội An, Đà Nẵng', 'Tham quan', 'Hôm qua', 'Buổi tối rực rỡ ánh đèn lồng bên sông Hoài.', 4.7, 540, 4, 5, 5, 4, '#FFF59E0B', 0, None, None, None, 800),
            ('post_4', None, 'Maya', '@maya.food', 'Quán Bò Tơ Ông Minh', 'Quán Bò Tơ Ông Minh', '49 Lê Hồng Phong, Xuân Hương – Đà Lạt', 'Nhà hàng', '2 ngày trước', 'Thịt bò mềm ngọt, phục vụ nhanh dù quán đông.', 4.6, 2913, 5, 4, 4, 5, '#FFFF3B6B', 0, None, None, None, 700),
        ]
        conn.executemany('INSERT INTO posts VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', posts)
        conn.execute(
            'INSERT INTO comments VALUES (?, ?, ?, ?, ?, ?)',
            ('c1', 'post_1', 'Matchaa', 'Cuối tuần này mình cũng ghé Đà Lạt nè!', '1 giờ trước', 1001),
        )
        conn.execute(
            'INSERT INTO comments VALUES (?, ?, ?, ?, ?, ?)',
            ('c2', 'post_2', 'Linsie', 'Lịch trình gọn và hợp lý quá!', '3 giờ trước', 901),
        )

        # Trip seed: Huế 3N2D 2026
        conn.execute(
            'INSERT INTO trips VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
            (
                'trip_hue_2026',
                'u_demo_01',
                'Huế 3N2D 2026',
                '13.11 → 15.11.2026',
                json.dumps(['Huế']),
                3,
                12000000,
                'HUE2026',
                json.dumps(['Cửa sổ máy bay sáng sớm', 'Chùa Thiên Mụ hoàng hôn', 'Bún bò Huế nóng hổi', 'Đại Nội rực nắng']),
            ),
        )
        conn.executemany(
            'INSERT INTO trip_members VALUES (?, ?, ?, ?, ?)',
            [
                ('m1', 'trip_hue_2026', None, 'Kim', 'owner'),
                ('m2', 'trip_hue_2026', 'u_demo_01', 'Minh Anh', 'editor'),
                ('m3', 'trip_hue_2026', None, 'Linh', 'viewer'),
            ],
        )
        conn.executemany(
            'INSERT INTO trip_activities VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            [
                ('a1', 'trip_hue_2026', 1, '05:30', 'Cảng hàng không Quốc tế Phú Bài', 'Di chuyển', 200000, 15.0),
                ('a2', 'trip_hue_2026', 1, '08:30', 'Quán Hương – Bèo Nậm Lọc', 'Nhà hàng', 285000, 1.4),
                ('a3', 'trip_hue_2026', 1, '09:00', 'Cung An Định', 'Tham quan', 420000, 0.9),
                ('a4', 'trip_hue_2026', 1, '10:00', 'Lăng vua Tự Đức', 'Tham quan', 1130000, 4.5),
                ('a5', 'trip_hue_2026', 1, '12:00', 'Cơm niêu Chạn', 'Nhà hàng', 1090000, 2.0),
                ('a6', 'trip_hue_2026', 1, '14:00', 'Meliá Vinpearl Hue', 'Khách sạn', 57000, 0.6),
                ('a7', 'trip_hue_2026', 1, '17:00', 'Chùa Thiên Mụ', 'Tham quan', 564000, 4.2),
                ('a8', 'trip_hue_2026', 2, '08:00', 'Đại Nội Huế', 'Tham quan', 800000, 1.8),
                ('a9', 'trip_hue_2026', 3, '09:30', 'Chợ Đông Ba mua quà', 'Mua sắm', 650000, 1.1),
            ],
        )
        conn.executemany(
            'INSERT INTO trip_expenses VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            [
                ('e1', 'trip_hue_2026', 'Ăn uống đặc sản Huế', 'Ăn uống', 2680000, 'Kim', '13/11/2026', json.dumps(['Kim', 'Minh Anh', 'Linh'])),
                ('e2', 'trip_hue_2026', 'Thuê xe di chuyển', 'Di chuyển', 158000, 'Minh Anh', '13/11/2026', json.dumps(['Kim', 'Minh Anh', 'Linh'])),
                ('e3', 'trip_hue_2026', 'Vé tham quan di tích', 'Hoạt động', 2900000, 'Kim', '14/11/2026', json.dumps(['Kim', 'Minh Anh', 'Linh'])),
                ('e4', 'trip_hue_2026', 'Chi phí phát sinh & quà', 'Khác', 4130000, 'Linh', '15/11/2026', json.dumps(['Kim', 'Minh Anh', 'Linh'])),
            ],
        )
        conn.executemany(
            'INSERT INTO trip_notes VALUES (?, ?, ?, ?, ?)',
            [
                ('n1', 'trip_hue_2026', 'Mang theo nón lá & kem chống nắng', 1, 1),
                ('n2', 'trip_hue_2026', 'Đặt vé thuyền rồng sông Hương buổi tối', 1, 0),
                ('n3', 'trip_hue_2026', 'Quán chè Hẻm mở từ 15:00', 0, 0),
            ],
        )

        # Marketplace items
        conn.executemany(
            'INSERT INTO marketplace_items VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            [
                ('mk_1', 'Meliá Vinpearl Hue — Phòng Deluxe', 'Huế', 'Khách sạn', 1850000, 4.8, 'Meliá Partner', 0),
                ('mk_2', 'Du thuyền Sông Hương & Ca Huế tối', 'Huế', 'Hoạt động', 250000, 4.7, 'Klook Experience', 1),
                ('mk_3', 'Tour Săn mây Cầu Đất + Đồi chè', 'Đà Lạt', 'Hoạt động', 390000, 4.9, 'Dalat Local', 0),
                ('mk_4', 'Homestay Nhà Thông Xanh', 'Đà Lạt', 'Khách sạn', 920000, 4.6, 'Thong Xanh Host', 0),
            ],
        )
        conn.execute(
            'INSERT INTO marketplace_orders VALUES (?, ?, ?, ?, ?, ?, ?)',
            ('ORD-202601', 'u_demo_01', 'Meliá Vinpearl Hue — Phòng Deluxe', 1850000, 'Đã xác nhận', '13/11/2026', 1000),
        )

        # Conversations
        conn.executemany(
            'INSERT INTO conversations VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            [
                ('conv_pengoo', 'u_demo_01', 'Pengoo', 'Chào bạn, mình là Pengoo — bạn đồng hành du lịch của bạn!', 'Th 6', 'AI', 0, 1),
                ('conv_hue_group', 'u_demo_01', 'Nhóm Huế 3N2D 2026', 'Kim: Mọi người nhớ mang nón lá nhé!', '14:20', 'Nhóm', 2, 0),
                ('conv_partner', 'u_demo_01', 'Meliá Vinpearl Hue', 'Xác nhận phòng check-in lúc 14:00.', 'Hôm qua', 'Đặt chỗ', 0, 0),
                ('conv_friend', 'u_demo_01', 'Matchaa', 'Cuối tuần đi cafe Hồ Tây không?', '10:05', 'Tin nhắn', 1, 0),
            ],
        )
        conn.executemany(
            'INSERT INTO messages VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
            [
                ('m1', 'conv_pengoo', 'Pengoo', 0, 'Chào bạn, mình là Pengoo 🐧 — bạn muốn mình gợi ý quán ăn, lịch trình hay xem thời tiết điểm đến nào?', '09:00', None, None, 1000),
                ('m2', 'conv_hue_group', 'Kim', 0, 'Mọi người nhớ mang nón lá nhé!', '14:20', None, None, 1001),
                ('m3', 'conv_partner', 'Meliá Vinpearl Hue', 0, 'Xác nhận phòng check-in lúc 14:00.', 'Hôm qua', None, None, 1002),
                ('m4', 'conv_friend', 'Matchaa', 0, 'Cuối tuần đi cafe Hồ Tây không?', '10:05', None, None, 1003),
            ],
        )
