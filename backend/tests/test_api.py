import os
import sys
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from app.main import app  # noqa: E402


@pytest.fixture()
def client(tmp_path, monkeypatch):
    db_file = tmp_path / 'test_ondetour.db'
    monkeypatch.setenv('ONDETOUR_DB_PATH', str(db_file))
    with TestClient(app) as c:
        yield c


def test_auth_register_login_refresh_and_me(client: TestClient):
    res = client.post(
        '/v1/api/auth/register',
        json={
            'displayName': 'Tester',
            'email': 'tester@ondetour.app',
            'password': 'password123',
        },
    )
    assert res.status_code == 200
    data = res.json()
    assert data['user']['email'] == 'tester@ondetour.app'
    assert data['user']['aiCredits'] == 500
    access = data['accessToken']
    refresh = data['refreshToken']

    me = client.get('/v1/api/users/me', headers={'Authorization': f'Bearer {access}'})
    assert me.status_code == 200
    assert me.json()['displayName'] == 'Tester'

    refreshed = client.post('/v1/api/auth/refresh', json={'refreshToken': refresh})
    assert refreshed.status_code == 200
    assert refreshed.json()['accessToken']


def test_checkin_daily_50_stars_cap(client: TestClient):
    reg = client.post(
        '/v1/api/auth/register',
        json={'displayName': 'StarUser', 'email': 'star@ondetour.app', 'password': 'password123'},
    ).json()
    headers = {'Authorization': f"Bearer {reg['accessToken']}"}

    total_earned = 0
    for i in range(6):
        r = client.post(
            '/v1/api/checkins',
            headers=headers,
            json={'placeName': f'Place {i}', 'caption': 'Ok', 'rating': 5, 'hasPhoto': True},
        )
        assert r.status_code == 200
        total_earned += r.json()['starsEarned']

    assert total_earned == 50
    me = client.get('/v1/api/users/me', headers=headers).json()
    assert me['stars'] == 50


def test_trip_join_expense_and_splitwise_settlement(client: TestClient):
    reg = client.post(
        '/v1/api/auth/register',
        json={'displayName': 'An', 'email': 'an@ondetour.app', 'password': 'password123'},
    ).json()
    headers = {'Authorization': f"Bearer {reg['accessToken']}"}

    created = client.post(
        '/v1/api/trips',
        headers=headers,
        json={'title': 'Đà Lạt 2N1D', 'destinations': ['Đà Lạt'], 'dayCount': 2, 'budgetLimitVnd': 3000000},
    )
    assert created.status_code == 200
    trip = created.json()
    code = trip['inviteCode']

    # Second user joins by invite code
    reg2 = client.post(
        '/v1/api/auth/register',
        json={'displayName': 'Bình', 'email': 'binh@ondetour.app', 'password': 'password123'},
    ).json()
    headers2 = {'Authorization': f"Bearer {reg2['accessToken']}"}
    joined = client.post('/v1/api/trips/join-by-code', headers=headers2, json={'code': code})
    assert joined.status_code == 200
    assert len(joined.json()['members']) == 2

    # Add 200,000 VND paid by An, split between An & Bình -> Bình owes An 100,000 VND
    exp = client.post(
        f"/v1/api/trips/{trip['id']}/expenses",
        headers=headers,
        json={
            'title': 'Lẩu gà',
            'category': 'Ăn uống',
            'amountVnd': 200000,
            'paidBy': 'An',
            'splitWith': ['An', 'Bình'],
        },
    )
    assert exp.status_code == 200

    settle = client.get(f"/v1/api/settlements?tripId={trip['id']}")
    assert settle.status_code == 200
    assert settle.json() == [
        {'from': 'Bình', 'to': 'An', 'amountVnd': 100000, 'tripTitle': 'Đà Lạt 2N1D'}
    ]


def test_feed_marketplace_chat_and_ai_trip(client: TestClient):
    reg = client.post(
        '/v1/api/auth/register',
        json={'displayName': 'Tester2', 'email': 't2@ondetour.app', 'password': 'password123'},
    ).json()
    headers = {'Authorization': f"Bearer {reg['accessToken']}"}

    # Feed like & comment
    feed = client.get('/v1/api/posts/feed', headers=headers).json()
    post_id = feed[0]['id']
    liked = client.post(f'/v1/api/posts/{post_id}/like', headers=headers).json()
    assert liked['isLiked'] is True
    cmt = client.post(
        '/v1/api/content-comments',
        headers=headers,
        json={'postId': post_id, 'content': 'Hay quá!'},
    )
    assert cmt.status_code == 200

    # Marketplace cart -> order
    items = client.get('/v1/api/public/marketplace-activities').json()
    client.post(
        '/v1/api/marketplace-cart/items',
        headers=headers,
        json={'itemId': items[0]['id'], 'delta': 1},
    )
    order = client.post('/v1/api/activity-orders', headers=headers)
    assert order.status_code == 200
    assert order.json()['totalVnd'] == items[0]['priceVnd']

    # Chat Pengoo
    convs = client.get('/v1/api/assistant/conversations', headers=headers).json()
    pengoo = next(c for c in convs if c['isAi'])
    reply = client.post(
        f"/v1/api/assistant/conversations/{pengoo['id']}/messages",
        headers=headers,
        json={'text': 'Gợi ý quán ăn ngon'},
    ).json()
    assert reply['aiReply']['proposalTitle'] is not None

    # Saved places (/v1/api/saved-places, /overview, /remove)
    places = client.get('/v1/api/places/search').json()
    pid = places[0]['id']
    assert client.post('/v1/api/saved-places', headers=headers, json={'placeId': pid}).json()['isSaved'] is True
    overview = client.get('/v1/api/saved-places/overview', headers=headers).json()
    assert any(p['placeId'] == pid for p in overview)
    assert client.post('/v1/api/saved-places/remove', headers=headers, json={'placeId': pid}).json()['isSaved'] is False

    # AI Trip (chờ traffic thật xác nhận giá credits -> cost=0)
    ai_trip = client.post(
        '/v1/api/ai-trip-generations/stream',
        headers=headers,
        json={'destination': 'Huế', 'days': 3, 'style': 'Ẩm thực & Chill'},
    ).json()
    assert len(ai_trip['steps']) == 3
    assert ai_trip['remainingCredits'] == 500
