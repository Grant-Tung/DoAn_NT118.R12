import json
import secrets
import time
from contextlib import asynccontextmanager
from datetime import datetime, timezone
from typing import Optional

from fastapi import Depends, FastAPI, HTTPException, Query, status
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from .auth_utils import (
    create_access_token,
    create_refresh_token,
    get_current_user,
    get_optional_user,
    hash_password,
    verify_password,
)
from .db import get_connection, init_db, seed_db
from .settlement import compute_settlements


@asynccontextmanager
async def lifespan(_app: FastAPI):
    init_db()
    seed_db()
    yield


app = FastAPI(title='OnDetour MVP API', version='1.0.0', lifespan=lifespan)

app.add_middleware(
    CORSMiddleware,
    allow_origins=['*'],
    allow_credentials=True,
    allow_methods=['*'],
    allow_headers=['*'],
)


def _user_dto(row: dict) -> dict:
    return {
        'id': row['id'],
        'email': row['email'],
        'displayName': row['display_name'],
        'username': row['username'],
        'bio': row.get('bio') or '',
        'isPro': bool(row.get('is_pro', 0)),
        'stars': int(row.get('stars', 0)),
        'aiCredits': int(row.get('ai_credits', 500)),
    }


def _today_str() -> str:
    return datetime.now(timezone.utc).strftime('%Y-%m-%d')


def _ensure_user_conversations(conn, user_id: str) -> None:
    count = conn.execute(
        'SELECT COUNT(*) FROM conversations WHERE user_id = ?', (user_id,)
    ).fetchone()[0]
    if count > 0:
        return
    cid = f'conv_pengoo_{user_id}'
    conn.execute(
        'INSERT INTO conversations VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        (
            cid,
            user_id,
            'Pengoo',
            'Chào bạn, mình là Pengoo — bạn đồng hành du lịch của bạn!',
            'Hôm nay',
            'AI',
            0,
            1,
        ),
    )
    conn.execute(
        'INSERT INTO messages VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        (
            f'msg_{secrets.token_hex(6)}',
            cid,
            'Pengoo',
            0,
            'Chào bạn, mình là Pengoo 🐧 — bạn muốn mình gợi ý quán ăn, lịch trình hay xem thời tiết điểm đến nào?',
            '09:00',
            None,
            None,
            int(time.time()),
        ),
    )


# ----------------- Schemas -----------------


class RegisterBody(BaseModel):
    displayName: str = Field(min_length=1)
    email: str = Field(min_length=3)
    password: str = Field(min_length=6)


class LoginBody(BaseModel):
    email: str
    password: str


class RefreshBody(BaseModel):
    refreshToken: str


class TogglePlaceBody(BaseModel):
    placeId: str


class CreatePostBody(BaseModel):
    placeName: str = Field(min_length=1)
    address: str = 'Việt Nam'
    category: str = 'Tham quan'
    caption: str = ''


class CreateCommentBody(BaseModel):
    postId: str
    content: str = Field(min_length=1)


class CreateCheckinBody(BaseModel):
    placeName: str = Field(min_length=1)
    caption: str = ''
    rating: int = Field(default=5, ge=1, le=5)
    isPublic: bool = True
    hasPhoto: bool = True


class CreateTripBody(BaseModel):
    title: str = Field(min_length=1)
    destinations: list[str] = Field(min_length=1)
    dayCount: int = Field(default=3, ge=1, le=30)
    budgetLimitVnd: int = Field(default=6000000, ge=0)


class JoinTripBody(BaseModel):
    code: str = Field(min_length=1)


class CreateActivityBody(BaseModel):
    dayIndex: int = Field(default=1, ge=1)
    time: str = '09:00'
    title: str = Field(min_length=1)
    category: str = 'Tham quan'
    costVnd: int = Field(default=0, ge=0)
    distanceKm: float = 1.0


class CreateExpenseBody(BaseModel):
    title: str = Field(min_length=1)
    category: str = 'Ăn uống'
    amountVnd: int = Field(gt=0)
    paidBy: Optional[str] = None
    dateLabel: str = 'Hôm nay'
    splitWith: list[str] = Field(default_factory=list)


class CreateNoteBody(BaseModel):
    text: str = Field(min_length=1)
    isTodo: bool = True


class CartMutateBody(BaseModel):
    itemId: str
    delta: int = 1


class ChatMessageBody(BaseModel):
    text: str = Field(min_length=1)


class AiTripBody(BaseModel):
    destination: str = Field(min_length=1)
    days: int = Field(default=3, ge=1, le=14)
    style: str = 'Ẩm thực & Chill'


# ----------------- Health & Config -----------------


@app.get('/health')
def health():
    return {'status': 'ok', 'service': 'ondetour-mvp'}


@app.get('/v1/api/public/configs')
def public_configs():
    return {
        'appName': 'OnDetour',
        'version': '1.0.27',
        'currencies': ['VND', 'USD', 'EUR', 'JPY', 'KRW', 'THB'],
        'maxDailyCheckinStars': 50,
    }


# ----------------- Auth & Users -----------------


@app.post('/v1/api/auth/register')
def register(body: RegisterBody):
    email = body.email.strip().lower()
    with get_connection() as conn:
        existing = conn.execute('SELECT id FROM users WHERE email = ?', (email,)).fetchone()
        if existing:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail='Email đã được đăng ký',
            )
        user_id = f'u_{secrets.token_hex(6)}'
        username = email.split('@')[0].lower()
        conn.execute(
            '''
            INSERT INTO users (id, email, password_hash, display_name, username, bio, is_pro, stars, ai_credits)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            ''',
            (
                user_id,
                email,
                hash_password(body.password),
                body.displayName.strip(),
                username,
                '',
                0,
                0,
                500,
            ),
        )
        _ensure_user_conversations(conn, user_id)
        access = create_access_token(user_id)
        refresh = create_refresh_token(conn, user_id)
        row = dict(conn.execute('SELECT * FROM users WHERE id = ?', (user_id,)).fetchone())
    return {'accessToken': access, 'refreshToken': refresh, 'user': _user_dto(row)}


@app.post('/v1/api/auth')
def login(body: LoginBody):
    email = body.email.strip().lower()
    with get_connection() as conn:
        row = conn.execute('SELECT * FROM users WHERE email = ?', (email,)).fetchone()
        if not row or not verify_password(body.password, row['password_hash']):
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail='Sai email hoặc mật khẩu',
            )
        row_dict = dict(row)
        _ensure_user_conversations(conn, row_dict['id'])
        access = create_access_token(row_dict['id'])
        refresh = create_refresh_token(conn, row_dict['id'])
    return {'accessToken': access, 'refreshToken': refresh, 'user': _user_dto(row_dict)}


@app.post('/v1/api/auth/google')
def google_demo_login():
    with get_connection() as conn:
        row = conn.execute('SELECT * FROM users WHERE id = ?', ('u_demo_01',)).fetchone()
        if not row:
            raise HTTPException(status_code=404, detail='Demo user missing')
        row_dict = dict(row)
        access = create_access_token(row_dict['id'])
        refresh = create_refresh_token(conn, row_dict['id'])
    return {'accessToken': access, 'refreshToken': refresh, 'user': _user_dto(row_dict)}


@app.post('/v1/api/auth/refresh')
def refresh_token(body: RefreshBody):
    with get_connection() as conn:
        row = conn.execute(
            'SELECT * FROM refresh_tokens WHERE token = ?', (body.refreshToken,)
        ).fetchone()
        if not row:
            raise HTTPException(status_code=401, detail='Refresh token không hợp lệ')
        user_id = row['user_id']
        conn.execute('DELETE FROM refresh_tokens WHERE token = ?', (body.refreshToken,))
        new_access = create_access_token(user_id)
        new_refresh = create_refresh_token(conn, user_id)
    return {'accessToken': new_access, 'refreshToken': new_refresh}


@app.post('/v1/api/auth/logout')
def logout(user: dict = Depends(get_current_user)):
    with get_connection() as conn:
        conn.execute('DELETE FROM refresh_tokens WHERE user_id = ?', (user['id'],))
    return {'success': True}


@app.get('/v1/api/users/me')
def get_me(user: dict = Depends(get_current_user)):
    return _user_dto(user)


@app.get('/v1/api/users/top-active')
def top_active_users():
    with get_connection() as conn:
        rows = conn.execute(
            '''
            SELECT user_id, user_name, COUNT(*) AS cnt
            FROM checkins
            GROUP BY user_id, user_name
            ORDER BY cnt DESC
            LIMIT 10
            '''
        ).fetchall()
    if not rows:
        return [
            {'rank': 1, 'id': 'u_m', 'name': 'Matchaa', 'checkinCount': 31},
            {'rank': 2, 'id': 'u_l', 'name': 'Linsie', 'checkinCount': 6},
            {'rank': 3, 'id': 'u_n', 'name': 'Nhu Ngoc Nguyen', 'checkinCount': 4},
        ]
    return [
        {
            'rank': idx + 1,
            'id': r['user_id'],
            'name': r['user_name'],
            'checkinCount': r['cnt'],
        }
        for idx, r in enumerate(rows)
    ]


# ----------------- Explore / Places / Foods / Weather -----------------


@app.get('/v1/api/places/search')
def search_places(
    city: Optional[str] = Query(default=None),
    q: Optional[str] = Query(default=None),
    user: Optional[dict] = Depends(get_optional_user),
):
    uid = user['id'] if user else ''
    with get_connection() as conn:
        rows = conn.execute('SELECT * FROM places').fetchall()
        saved_ids = set()
        if uid:
            saved_rows = conn.execute(
                'SELECT place_id FROM saved_places WHERE user_id = ?', (uid,)
            ).fetchall()
            saved_ids = {r['place_id'] for r in saved_rows}

    q_lower = (q or '').strip().lower()
    result = []
    for r in rows:
        if city and city != 'Tất cả' and r['city'] != city:
            continue
        if q_lower and (
            q_lower not in r['name'].lower()
            and q_lower not in r['address'].lower()
            and q_lower not in r['category'].lower()
        ):
            continue
        result.append(
            {
                'id': r['id'],
                'name': r['name'],
                'city': r['city'],
                'category': r['category'],
                'address': r['address'],
                'rating': r['rating'],
                'reviewCount': r['review_count'],
                'lat': r['lat'],
                'lng': r['lng'],
                'openHours': r['open_hours'],
                'description': r['description'],
                'accentColor': r['accent_color'],
                'foodScore': r['food_score'],
                'priceScore': r['price_score'],
                'spaceScore': r['space_score'],
                'serviceScore': r['service_score'],
                'isSaved': r['id'] in saved_ids,
            }
        )
    return result


@app.get('/v1/api/saved-places/overview')
def saved_places_overview(user: dict = Depends(get_current_user)):
    with get_connection() as conn:
        rows = conn.execute(
            'SELECT p.* FROM saved_places sp JOIN places p ON p.id = sp.place_id WHERE sp.user_id = ?',
            (user['id'],),
        ).fetchall()
    return [{'placeId': r['id'], 'name': r['name'], 'city': r['city']} for r in rows]


@app.get('/v1/api/saved-places/recent')
def saved_places_recent(user: dict = Depends(get_current_user)):
    return saved_places_overview(user)


@app.post('/v1/api/saved-places')
def save_place(body: TogglePlaceBody, user: dict = Depends(get_current_user)):
    with get_connection() as conn:
        exists = conn.execute(
            'SELECT 1 FROM saved_places WHERE user_id = ? AND place_id = ?',
            (user['id'], body.placeId),
        ).fetchone()
        if not exists:
            conn.execute(
                'INSERT INTO saved_places (user_id, place_id) VALUES (?, ?)',
                (user['id'], body.placeId),
            )
    return {'placeId': body.placeId, 'isSaved': True}


@app.post('/v1/api/saved-places/remove')
def remove_saved_place(body: TogglePlaceBody, user: dict = Depends(get_current_user)):
    with get_connection() as conn:
        conn.execute(
            'DELETE FROM saved_places WHERE user_id = ? AND place_id = ?',
            (user['id'], body.placeId),
        )
    return {'placeId': body.placeId, 'isSaved': False}


@app.get('/v1/api/foods')
def get_foods(city: Optional[str] = Query(default=None)):
    with get_connection() as conn:
        rows = conn.execute('SELECT * FROM foods').fetchall()
    items = [
        {
            'id': r['id'],
            'name': r['name'],
            'city': r['city'],
            'placeName': r['place_name'],
            'rating': r['rating'],
            'reviewCount': r['review_count'],
            'ingredients': json.loads(r['ingredients_json']),
            'howToEat': r['how_to_eat'],
            'regionalVariant': r['regional_variant'],
            'accentColor': r['accent_color'],
        }
        for r in rows
    ]
    if city and city != 'Tất cả':
        filtered = [i for i in items if i['city'] == city]
        if filtered:
            return filtered
    return items


@app.get('/v1/api/weather')
def get_weather(city: str = Query(default='Hà Nội')):
    presets = {
        'Đà Lạt': {
            'city': 'Đà Lạt',
            'tempC': 18,
            'feelsLikeC': 17,
            'condition': 'Se lạnh, nhiều mây',
            'humidity': 82,
            'windKmh': 11,
            'aqiLabel': 'Tốt (AQI 22)',
        },
        'Huế': {
            'city': 'Huế',
            'tempC': 27,
            'feelsLikeC': 29,
            'condition': 'Nắng nhẹ',
            'humidity': 74,
            'windKmh': 14,
            'aqiLabel': 'Tốt (AQI 31)',
        },
    }
    return presets.get(
        city,
        {
            'city': city,
            'tempC': 24,
            'feelsLikeC': 25,
            'condition': 'Trời quang, dễ chịu',
            'humidity': 68,
            'windKmh': 12,
            'aqiLabel': 'Khá (AQI 48)',
        },
    )


# ----------------- Feed / Posts / Comments / Check-in -----------------


@app.get('/v1/api/posts/feed')
def get_posts_feed(user: Optional[dict] = Depends(get_optional_user)):
    uid = user['id'] if user else ''
    with get_connection() as conn:
        posts = conn.execute('SELECT * FROM posts ORDER BY created_ts DESC').fetchall()
        comments_rows = conn.execute(
            'SELECT * FROM comments ORDER BY created_ts ASC'
        ).fetchall()
        likes_rows = conn.execute('SELECT post_id, user_id FROM post_likes').fetchall()
        saved_rows = (
            conn.execute('SELECT post_id FROM saved_posts WHERE user_id = ?', (uid,)).fetchall()
            if uid
            else []
        )

    comments_by_post: dict[str, list[dict]] = {}
    for c in comments_rows:
        comments_by_post.setdefault(c['post_id'], []).append(
            {
                'id': c['id'],
                'authorName': c['author_name'],
                'content': c['content'],
                'createdAtLabel': c['created_at_label'],
            }
        )

    like_counts: dict[str, int] = {}
    liked_by_me: set[str] = set()
    for lk in likes_rows:
        like_counts[lk['post_id']] = like_counts.get(lk['post_id'], 0) + 1
        if uid and lk['user_id'] == uid:
            liked_by_me.add(lk['post_id'])
    saved_by_me = {r['post_id'] for r in saved_rows}

    return [
        {
            'id': p['id'],
            'authorName': p['author_name'],
            'authorHandle': p['author_handle'],
            'title': p['title'],
            'placeName': p['place_name'],
            'address': p['address'],
            'category': p['category'],
            'createdAtLabel': p['created_at_label'],
            'caption': p['caption'],
            'rating': p['rating'],
            'reviewCount': p['review_count'],
            'foodScore': p['food_score'],
            'priceScore': p['price_score'],
            'spaceScore': p['space_score'],
            'serviceScore': p['service_score'],
            'likeCount': like_counts.get(p['id'], 0),
            'comments': comments_by_post.get(p['id'], []),
            'accentColor': p['accent_color'],
            'isTripShare': bool(p['is_trip_share']),
            'tripDays': p['trip_days'],
            'tripStops': p['trip_stops'],
            'tripMembers': p['trip_members'],
            'isLiked': p['id'] in liked_by_me,
            'isSaved': p['id'] in saved_by_me,
        }
        for p in posts
    ]


@app.post('/v1/api/posts')
def create_post(body: CreatePostBody, user: dict = Depends(get_current_user)):
    post_id = f'post_{secrets.token_hex(6)}'
    now_ts = int(time.time())
    with get_connection() as conn:
        conn.execute(
            'INSERT INTO posts VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
            (
                post_id,
                user['id'],
                user['display_name'],
                f"@{user['username']}",
                body.placeName.strip(),
                body.placeName.strip(),
                body.address.strip() or 'Việt Nam',
                body.category,
                'Vừa xong',
                body.caption.strip() or 'Trải nghiệm tuyệt vời!',
                5.0,
                1,
                5,
                5,
                5,
                5,
                '#FF10A3FE',
                0,
                None,
                None,
                None,
                now_ts,
            ),
        )
    return {
        'id': post_id,
        'authorName': user['display_name'],
        'authorHandle': f"@{user['username']}",
        'title': body.placeName.strip(),
        'placeName': body.placeName.strip(),
        'address': body.address.strip() or 'Việt Nam',
        'category': body.category,
        'createdAtLabel': 'Vừa xong',
        'caption': body.caption.strip() or 'Trải nghiệm tuyệt vời!',
        'rating': 5.0,
        'reviewCount': 1,
        'foodScore': 5,
        'priceScore': 5,
        'spaceScore': 5,
        'serviceScore': 5,
        'likeCount': 0,
        'comments': [],
        'accentColor': '#FF10A3FE',
        'isTripShare': False,
        'isLiked': False,
        'isSaved': False,
    }


@app.post('/v1/api/posts/{post_id}/like')
def toggle_like_post(post_id: str, user: dict = Depends(get_current_user)):
    with get_connection() as conn:
        exists = conn.execute(
            'SELECT 1 FROM post_likes WHERE user_id = ? AND post_id = ?',
            (user['id'], post_id),
        ).fetchone()
        if exists:
            conn.execute(
                'DELETE FROM post_likes WHERE user_id = ? AND post_id = ?',
                (user['id'], post_id),
            )
            liked = False
        else:
            conn.execute(
                'INSERT INTO post_likes (user_id, post_id) VALUES (?, ?)',
                (user['id'], post_id),
            )
            liked = True
        cnt = conn.execute(
            'SELECT COUNT(*) FROM post_likes WHERE post_id = ?', (post_id,)
        ).fetchone()[0]
    return {'postId': post_id, 'isLiked': liked, 'likeCount': cnt}


@app.post('/v1/api/posts/{post_id}/save')
def toggle_save_post(post_id: str, user: dict = Depends(get_current_user)):
    with get_connection() as conn:
        exists = conn.execute(
            'SELECT 1 FROM saved_posts WHERE user_id = ? AND post_id = ?',
            (user['id'], post_id),
        ).fetchone()
        if exists:
            conn.execute(
                'DELETE FROM saved_posts WHERE user_id = ? AND post_id = ?',
                (user['id'], post_id),
            )
            return {'postId': post_id, 'isSaved': False}
        conn.execute(
            'INSERT INTO saved_posts (user_id, post_id) VALUES (?, ?)',
            (user['id'], post_id),
        )
        return {'postId': post_id, 'isSaved': True}


@app.post('/v1/api/content-comments')
def add_comment(body: CreateCommentBody, user: dict = Depends(get_current_user)):
    comment_id = f'c_{secrets.token_hex(6)}'
    now_ts = int(time.time())
    with get_connection() as conn:
        conn.execute(
            'INSERT INTO comments VALUES (?, ?, ?, ?, ?, ?)',
            (
                comment_id,
                body.postId,
                user['display_name'],
                body.content.strip(),
                'Vừa xong',
                now_ts,
            ),
        )
    return {
        'id': comment_id,
        'authorName': user['display_name'],
        'content': body.content.strip(),
        'createdAtLabel': 'Vừa xong',
    }


@app.post('/v1/api/checkins')
def create_checkin(body: CreateCheckinBody, user: dict = Depends(get_current_user)):
    today = _today_str()
    now_ts = int(time.time())
    checkin_id = f'chk_{secrets.token_hex(6)}'
    raw_reward = 10 if body.hasPhoto else 5

    with get_connection() as conn:
        earned_today = conn.execute(
            'SELECT COALESCE(SUM(stars_earned), 0) FROM checkins WHERE user_id = ? AND created_date = ?',
            (user['id'], today),
        ).fetchone()[0]
        remaining_cap = max(0, 50 - int(earned_today))
        stars_earned = min(raw_reward, remaining_cap)

        conn.execute(
            'INSERT INTO checkins VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
            (
                checkin_id,
                user['id'],
                user['display_name'],
                body.placeName.strip(),
                body.caption.strip(),
                body.rating,
                1 if body.isPublic else 0,
                1 if body.hasPhoto else 0,
                stars_earned,
                today,
                now_ts,
            ),
        )
        if stars_earned > 0:
            conn.execute(
                'UPDATE users SET stars = stars + ? WHERE id = ?',
                (stars_earned, user['id']),
            )
        if body.isPublic:
            post_id = f'post_{secrets.token_hex(6)}'
            conn.execute(
                'INSERT INTO posts VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
                (
                    post_id,
                    user['id'],
                    user['display_name'],
                    f"@{user['username']}",
                    body.placeName.strip(),
                    body.placeName.strip(),
                    'Đã xác thực vị trí',
                    'Tham quan',
                    'Vừa xong',
                    body.caption.strip() or f'Vừa check-in tại {body.placeName.strip()}!',
                    float(body.rating),
                    1,
                    body.rating,
                    body.rating,
                    body.rating,
                    body.rating,
                    '#FFFF3B6B',
                    0,
                    None,
                    None,
                    None,
                    now_ts,
                ),
            )
        total_stars = conn.execute(
            'SELECT stars FROM users WHERE id = ?', (user['id'],)
        ).fetchone()[0]

    return {
        'checkinId': checkin_id,
        'starsEarned': stars_earned,
        'totalStars': total_stars,
    }


# ----------------- Trips / Budget / Settlements / Notes -----------------


def _hydrate_trip(conn, trip_row) -> dict:
    tid = trip_row['id']
    members = conn.execute(
        'SELECT id, name, role FROM trip_members WHERE trip_id = ?', (tid,)
    ).fetchall()
    activities = conn.execute(
        'SELECT id, day_index, time, title, category, cost_vnd, distance_km FROM trip_activities WHERE trip_id = ? ORDER BY day_index ASC, time ASC',
        (tid,),
    ).fetchall()
    expenses = conn.execute(
        'SELECT id, title, category, amount_vnd, paid_by, date_label, split_with_json FROM trip_expenses WHERE trip_id = ?',
        (tid,),
    ).fetchall()
    notes = conn.execute(
        'SELECT id, text, is_todo, done FROM trip_notes WHERE trip_id = ?', (tid,)
    ).fetchall()
    return {
        'id': tid,
        'title': trip_row['title'],
        'dateRangeLabel': trip_row['date_range_label'],
        'destinations': json.loads(trip_row['destinations_json']),
        'dayCount': trip_row['day_count'],
        'budgetLimitVnd': trip_row['budget_limit_vnd'],
        'inviteCode': trip_row['invite_code'],
        'memoryLabels': json.loads(trip_row['memory_labels_json']),
        'members': [dict(m) for m in members],
        'activities': [
            {
                'id': a['id'],
                'dayIndex': a['day_index'],
                'time': a['time'],
                'title': a['title'],
                'category': a['category'],
                'costVnd': a['cost_vnd'],
                'distanceKm': a['distance_km'],
            }
            for a in activities
        ],
        'expenses': [
            {
                'id': e['id'],
                'title': e['title'],
                'category': e['category'],
                'amountVnd': e['amount_vnd'],
                'paidBy': e['paid_by'],
                'dateLabel': e['date_label'],
                'splitWith': json.loads(e['split_with_json']),
            }
            for e in expenses
        ],
        'notes': [
            {
                'id': n['id'],
                'text': n['text'],
                'isTodo': bool(n['is_todo']),
                'done': bool(n['done']),
            }
            for n in notes
        ],
    }


@app.get('/v1/api/trips')
def list_trips(user: Optional[dict] = Depends(get_optional_user)):
    with get_connection() as conn:
        if user:
            rows = conn.execute(
                '''
                SELECT DISTINCT t.* FROM trips t
                LEFT JOIN trip_members tm ON tm.trip_id = t.id
                WHERE t.owner_id = ? OR tm.user_id = ? OR t.id = 'trip_hue_2026'
                ''',
                (user['id'], user['id']),
            ).fetchall()
        else:
            rows = conn.execute('SELECT * FROM trips').fetchall()
        return [_hydrate_trip(conn, r) for r in rows]


@app.post('/v1/api/trips')
def create_trip(body: CreateTripBody, user: dict = Depends(get_current_user)):
    trip_id = f'trip_{secrets.token_hex(6)}'
    invite_code = f'OD{secrets.token_hex(2).upper()}'
    with get_connection() as conn:
        conn.execute(
            'INSERT INTO trips VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
            (
                trip_id,
                user['id'],
                body.title.strip(),
                f'{body.dayCount} ngày · Dự kiến',
                json.dumps(body.destinations),
                body.dayCount,
                body.budgetLimitVnd,
                invite_code,
                json.dumps([]),
            ),
        )
        conn.execute(
            'INSERT INTO trip_members VALUES (?, ?, ?, ?, ?)',
            (f'm_{secrets.token_hex(4)}', trip_id, user['id'], user['display_name'], 'owner'),
        )
        for idx, dest in enumerate(body.destinations):
            conn.execute(
                'INSERT INTO trip_activities VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
                (
                    f'act_{secrets.token_hex(4)}',
                    trip_id,
                    (idx % body.dayCount) + 1,
                    '09:00',
                    f'Khám phá {dest}',
                    'Tham quan',
                    0,
                    1.2,
                ),
            )
        conn.execute(
            'INSERT INTO trip_notes VALUES (?, ?, ?, ?, ?)',
            (f'n_{secrets.token_hex(4)}', trip_id, 'Kiểm tra giấy tờ tùy thân', 1, 0),
        )
        row = conn.execute('SELECT * FROM trips WHERE id = ?', (trip_id,)).fetchone()
        return _hydrate_trip(conn, row)


@app.post('/v1/api/trips/join-by-code')
def join_trip_by_code(body: JoinTripBody, user: dict = Depends(get_current_user)):
    code = body.code.strip().upper()
    with get_connection() as conn:
        row = conn.execute(
            'SELECT * FROM trips WHERE UPPER(invite_code) = ?', (code,)
        ).fetchone()
        if not row:
            raise HTTPException(status_code=404, detail='Không tìm thấy chuyến đi với mã này')
        already = conn.execute(
            'SELECT 1 FROM trip_members WHERE trip_id = ? AND (user_id = ? OR name = ?)',
            (row['id'], user['id'], user['display_name']),
        ).fetchone()
        if not already:
            conn.execute(
                'INSERT INTO trip_members VALUES (?, ?, ?, ?, ?)',
                (f'm_{secrets.token_hex(4)}', row['id'], user['id'], user['display_name'], 'editor'),
            )
        return _hydrate_trip(conn, row)


@app.post('/v1/api/trips/{trip_id}/activities')
def add_trip_activity(
    trip_id: str,
    body: CreateActivityBody,
    _user: dict = Depends(get_current_user),
):
    act_id = f'act_{secrets.token_hex(5)}'
    with get_connection() as conn:
        conn.execute(
            'INSERT INTO trip_activities VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            (
                act_id,
                trip_id,
                body.dayIndex,
                body.time,
                body.title.strip(),
                body.category,
                body.costVnd,
                body.distanceKm,
            ),
        )
    return {
        'id': act_id,
        'dayIndex': body.dayIndex,
        'time': body.time,
        'title': body.title.strip(),
        'category': body.category,
        'costVnd': body.costVnd,
        'distanceKm': body.distanceKm,
    }


@app.post('/v1/api/trips/{trip_id}/expenses')
def add_trip_expense(
    trip_id: str,
    body: CreateExpenseBody,
    user: dict = Depends(get_current_user),
):
    exp_id = f'exp_{secrets.token_hex(5)}'
    paid_by = (body.paidBy or user['display_name']).strip()
    split_with = body.splitWith if body.splitWith else [paid_by]
    with get_connection() as conn:
        conn.execute(
            'INSERT INTO trip_expenses VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            (
                exp_id,
                trip_id,
                body.title.strip(),
                body.category,
                body.amountVnd,
                paid_by,
                body.dateLabel,
                json.dumps(split_with),
            ),
        )
    return {
        'id': exp_id,
        'title': body.title.strip(),
        'category': body.category,
        'amountVnd': body.amountVnd,
        'paidBy': paid_by,
        'dateLabel': body.dateLabel,
        'splitWith': split_with,
    }


@app.get('/v1/api/settlements')
def get_settlements(tripId: Optional[str] = Query(default=None)):
    with get_connection() as conn:
        if tripId:
            trips = conn.execute('SELECT * FROM trips WHERE id = ?', (tripId,)).fetchall()
        else:
            trips = conn.execute('SELECT * FROM trips').fetchall()

        results = []
        for t in trips:
            exps = conn.execute(
                'SELECT amount_vnd, paid_by, split_with_json FROM trip_expenses WHERE trip_id = ?',
                (t['id'],),
            ).fetchall()
            parsed = [
                {
                    'amount_vnd': e['amount_vnd'],
                    'paid_by': e['paid_by'],
                    'split_with': json.loads(e['split_with_json']),
                }
                for e in exps
            ]
            results.extend(compute_settlements(parsed, trip_title=t['title']))
    return results


@app.post('/v1/api/trips/{trip_id}/notes')
def add_trip_note(
    trip_id: str,
    body: CreateNoteBody,
    _user: dict = Depends(get_current_user),
):
    note_id = f'n_{secrets.token_hex(5)}'
    with get_connection() as conn:
        conn.execute(
            'INSERT INTO trip_notes VALUES (?, ?, ?, ?, ?)',
            (note_id, trip_id, body.text.strip(), 1 if body.isTodo else 0, 0),
        )
    return {'id': note_id, 'text': body.text.strip(), 'isTodo': body.isTodo, 'done': False}


@app.patch('/v1/api/trips/{trip_id}/notes/{note_id}')
def toggle_trip_note(
    trip_id: str,
    note_id: str,
    _user: dict = Depends(get_current_user),
):
    with get_connection() as conn:
        row = conn.execute(
            'SELECT * FROM trip_notes WHERE id = ? AND trip_id = ?',
            (note_id, trip_id),
        ).fetchone()
        if not row:
            raise HTTPException(status_code=404, detail='Không tìm thấy ghi chú')
        next_done = 0 if row['done'] else 1
        conn.execute(
            'UPDATE trip_notes SET done = ? WHERE id = ?', (next_done, note_id)
        )
    return {'id': note_id, 'done': bool(next_done)}


# ----------------- Wallet / Marketplace / Chat / AI Trip -----------------


@app.get('/v1/api/wallet')
def get_wallet(user: dict = Depends(get_current_user)):
    with get_connection() as conn:
        trips = conn.execute(
            '''
            SELECT DISTINCT t.* FROM trips t
            LEFT JOIN trip_members tm ON tm.trip_id = t.id
            WHERE t.owner_id = ? OR tm.user_id = ? OR t.id = 'trip_hue_2026'
            ''',
            (user['id'], user['id']),
        ).fetchall()
        total_vnd = 0
        settlements = []
        for t in trips:
            exps = conn.execute(
                'SELECT amount_vnd, paid_by, split_with_json FROM trip_expenses WHERE trip_id = ?',
                (t['id'],),
            ).fetchall()
            parsed = [
                {
                    'amount_vnd': e['amount_vnd'],
                    'paid_by': e['paid_by'],
                    'split_with': json.loads(e['split_with_json']),
                }
                for e in exps
            ]
            total_vnd += sum(e['amount_vnd'] for e in parsed)
            settlements.extend(compute_settlements(parsed, trip_title=t['title']))

    return {
        'stars': int(user.get('stars', 0)),
        'aiCredits': int(user.get('ai_credits', 500)),
        'isPro': bool(user.get('is_pro', 0)),
        'totalExpenseVnd': total_vnd,
        'settlements': settlements,
    }


@app.get('/v1/api/public/marketplace-activities')
def list_marketplace_items():
    with get_connection() as conn:
        rows = conn.execute('SELECT * FROM marketplace_items').fetchall()
    return [
        {
            'id': r['id'],
            'title': r['title'],
            'city': r['city'],
            'type': r['type'],
            'priceVnd': r['price_vnd'],
            'rating': r['rating'],
            'partnerName': r['partner_name'],
            'isKlook': bool(r['is_klook']),
        }
        for r in rows
    ]


def _read_cart(conn, user_id: str) -> list[dict]:
    rows = conn.execute(
        '''
        SELECT mc.quantity, mi.*
        FROM marketplace_cart mc
        JOIN marketplace_items mi ON mi.id = mc.item_id
        WHERE mc.user_id = ?
        ''',
        (user_id,),
    ).fetchall()
    return [
        {
            'item': {
                'id': r['id'],
                'title': r['title'],
                'city': r['city'],
                'type': r['type'],
                'priceVnd': r['price_vnd'],
                'rating': r['rating'],
                'partnerName': r['partner_name'],
                'isKlook': bool(r['is_klook']),
            },
            'quantity': r['quantity'],
        }
        for r in rows
    ]


@app.get('/v1/api/marketplace-cart')
def get_cart(user: dict = Depends(get_current_user)):
    with get_connection() as conn:
        return _read_cart(conn, user['id'])


@app.post('/v1/api/marketplace-cart/items')
def mutate_cart(body: CartMutateBody, user: dict = Depends(get_current_user)):
    with get_connection() as conn:
        row = conn.execute(
            'SELECT quantity FROM marketplace_cart WHERE user_id = ? AND item_id = ?',
            (user['id'], body.itemId),
        ).fetchone()
        current_qty = row['quantity'] if row else 0
        next_qty = current_qty + body.delta
        if next_qty <= 0:
            conn.execute(
                'DELETE FROM marketplace_cart WHERE user_id = ? AND item_id = ?',
                (user['id'], body.itemId),
            )
        elif row:
            conn.execute(
                'UPDATE marketplace_cart SET quantity = ? WHERE user_id = ? AND item_id = ?',
                (next_qty, user['id'], body.itemId),
            )
        else:
            conn.execute(
                'INSERT INTO marketplace_cart VALUES (?, ?, ?)',
                (user['id'], body.itemId, next_qty),
            )
        return _read_cart(conn, user['id'])


@app.get('/v1/api/activity-orders')
def list_orders(user: dict = Depends(get_current_user)):
    with get_connection() as conn:
        rows = conn.execute(
            'SELECT * FROM marketplace_orders WHERE user_id = ? ORDER BY created_ts DESC',
            (user['id'],),
        ).fetchall()
    return [
        {
            'id': r['id'],
            'title': r['title'],
            'totalVnd': r['total_vnd'],
            'status': r['status'],
            'dateLabel': r['date_label'],
        }
        for r in rows
    ]


@app.post('/v1/api/activity-orders')
def checkout_cart(user: dict = Depends(get_current_user)):
    with get_connection() as conn:
        cart = _read_cart(conn, user['id'])
        if not cart:
            raise HTTPException(status_code=400, detail='Giỏ hàng đang trống')
        summary = ', '.join(f"{e['item']['title']} (x{e['quantity']})" for e in cart)
        total = sum(e['item']['priceVnd'] * e['quantity'] for e in cart)
        order_id = f'ORD-{secrets.token_hex(3).upper()}'
        conn.execute(
            'INSERT INTO marketplace_orders VALUES (?, ?, ?, ?, ?, ?, ?)',
            (order_id, user['id'], summary, total, 'Đã xác nhận', 'Hôm nay', int(time.time())),
        )
        conn.execute('DELETE FROM marketplace_cart WHERE user_id = ?', (user['id'],))
    return {
        'id': order_id,
        'title': summary,
        'totalVnd': total,
        'status': 'Đã xác nhận',
        'dateLabel': 'Hôm nay',
    }


@app.get('/v1/api/assistant/conversations')
def list_conversations(user: dict = Depends(get_current_user)):
    with get_connection() as conn:
        _ensure_user_conversations(conn, user['id'])
        convs = conn.execute(
            'SELECT * FROM conversations WHERE user_id = ?', (user['id'],)
        ).fetchall()
        result = []
        for c in convs:
            msgs = conn.execute(
                'SELECT * FROM messages WHERE conversation_id = ? ORDER BY created_ts ASC',
                (c['id'],),
            ).fetchall()
            result.append(
                {
                    'id': c['id'],
                    'title': c['title'],
                    'lastMessage': c['last_message'],
                    'timeLabel': c['time_label'],
                    'category': c['category'],
                    'unreadCount': c['unread_count'],
                    'isAi': bool(c['is_ai']),
                    'messages': [
                        {
                            'id': m['id'],
                            'senderName': m['sender_name'],
                            'isMe': bool(m['is_me']),
                            'text': m['text'],
                            'timeLabel': m['time_label'],
                            'proposalTitle': m['proposal_title'],
                            'proposalSubtitle': m['proposal_subtitle'],
                        }
                        for m in msgs
                    ],
                }
            )
    return result


@app.post('/v1/api/assistant/conversations/{conv_id}/messages')
def send_chat_message(
    conv_id: str,
    body: ChatMessageBody,
    user: dict = Depends(get_current_user),
):
    now_ts = int(time.time())
    user_msg_id = f'msg_{secrets.token_hex(5)}'
    text = body.text.strip()

    with get_connection() as conn:
        conv = conn.execute(
            'SELECT * FROM conversations WHERE id = ? AND user_id = ?',
            (conv_id, user['id']),
        ).fetchone()
        if not conv:
            raise HTTPException(status_code=404, detail='Không tìm thấy hội thoại')

        conn.execute(
            'INSERT INTO messages VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
            (user_msg_id, conv_id, user['display_name'], 1, text, 'Vừa xong', None, None, now_ts),
        )

        reply_payload = None
        last_text = text
        if conv['is_ai']:
            lower = text.lower()
            proposal_title = None
            proposal_sub = None
            if 'ăn' in lower or 'quán' in lower:
                ai_text = 'Gợi ý cho bạn: Bún chả 74 Hàng Quạt (Hà Nội) hoặc Cơm niêu Chạn (Huế). Bạn muốn mình thêm vào lịch trình không?'
                proposal_title = 'Đề xuất: Cơm niêu Chạn · Huế'
                proposal_sub = '4.6★ · Ước tính 150 N đ/người'
            elif 'thời tiết' in lower:
                ai_text = 'Thời tiết hôm nay dễ chịu (24–27°C, nắng nhẹ), rất hợp đi tham quan ngoài trời!'
            else:
                ai_text = f'Mình đã ghi nhận "{text}". Bạn có thể dùng Tạo chuyến đi AI để mình xếp chi tiết từng ngày nhé!'
                proposal_title = 'Đề xuất lịch trình 3N2D'
                proposal_sub = 'Tối ưu theo khung giờ & khoảng cách'

            ai_id = f'ai_{secrets.token_hex(5)}'
            conn.execute(
                'INSERT INTO messages VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
                (ai_id, conv_id, 'Pengoo', 0, ai_text, 'Vừa xong', proposal_title, proposal_sub, now_ts + 1),
            )
            last_text = ai_text
            reply_payload = {
                'id': ai_id,
                'senderName': 'Pengoo',
                'isMe': False,
                'text': ai_text,
                'timeLabel': 'Vừa xong',
                'proposalTitle': proposal_title,
                'proposalSubtitle': proposal_sub,
            }

        conn.execute(
            'UPDATE conversations SET last_message = ?, time_label = ?, unread_count = 0 WHERE id = ?',
            (last_text, 'Vừa xong', conv_id),
        )

    return {
        'userMessage': {
            'id': user_msg_id,
            'senderName': user['display_name'],
            'isMe': True,
            'text': text,
            'timeLabel': 'Vừa xong',
        },
        'aiReply': reply_payload,
    }


@app.post('/v1/api/ai-trip-generations/stream')
def generate_ai_trip(body: AiTripBody, user: dict = Depends(get_current_user)):
    cost = 0
    dest = body.destination.strip()
    with get_connection() as conn:
        credits = int(
            conn.execute('SELECT ai_credits FROM users WHERE id = ?', (user['id'],)).fetchone()[0]
        )
        if credits < cost:
            raise HTTPException(status_code=402, detail='Không đủ AI credits')
        conn.execute(
            'UPDATE users SET ai_credits = ai_credits - ? WHERE id = ?',
            (cost, user['id']),
        )
        remaining = credits - cost

    steps = []
    for d in range(1, body.days + 1):
        if d == 1:
            steps.append(f'Ngày 1: Đến {dest} · Nhận phòng & thưởng thức đặc sản ({body.style})')
        elif d == body.days:
            steps.append(f'Ngày {d}: Mua quà đặc sản & check-in trước giờ về')
        else:
            steps.append(f'Ngày {d}: Khám phá điểm nổi bật quanh {dest} · Cafe ngắm cảnh')

    return {'steps': steps, 'creditsUsed': cost, 'remainingCredits': remaining}
