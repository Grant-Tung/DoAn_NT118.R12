from collections import defaultdict
from typing import Iterable


def compute_settlements(
    expenses: Iterable[dict],
    trip_title: str = '',
) -> list[dict]:
    """Thuật toán Splitwise thu gọn công nợ (debt simplification).

    Mỗi expense gồm: amount_vnd (int), paid_by (str), split_with (list[str]).
    Trả về danh sách {from, to, amountVnd, tripTitle}.
    """
    balances: dict[str, int] = defaultdict(int)

    for exp in expenses:
        amount = int(exp.get('amount_vnd', 0))
        paid_by = str(exp.get('paid_by', '')).strip()
        split_with = [str(p).strip() for p in exp.get('split_with', []) if str(p).strip()]
        if amount <= 0 or not paid_by:
            continue
        if not split_with:
            split_with = [paid_by]

        n = len(split_with)
        share, remainder = divmod(amount, n)
        balances[paid_by] += amount
        for idx, person in enumerate(split_with):
            balances[person] -= share + (1 if idx < remainder else 0)

    debtors = [[person, -bal] for person, bal in balances.items() if bal < 0]
    creditors = [[person, bal] for person, bal in balances.items() if bal > 0]
    debtors.sort(key=lambda x: x[0])
    creditors.sort(key=lambda x: x[0])

    settlements: list[dict] = []
    i = j = 0
    while i < len(debtors) and j < len(creditors):
        debtor, owed = debtors[i]
        creditor, due = creditors[j]
        pay = min(owed, due)
        if pay > 0 and debtor != creditor:
            settlements.append(
                {
                    'from': debtor,
                    'to': creditor,
                    'amountVnd': pay,
                    'tripTitle': trip_title,
                }
            )
        debtors[i][1] -= pay
        creditors[j][1] -= pay
        if debtors[i][1] == 0:
            i += 1
        if creditors[j][1] == 0:
            j += 1

    return settlements
