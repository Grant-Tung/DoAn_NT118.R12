"""Base Pydantic model: field JSON trả về dạng camelCase (theo API contract của nhóm),
nhưng code Python vẫn dùng snake_case.

Ví dụ: field `display_name` → JSON `displayName`; `birth_year` → `birthYear`.
FastAPI serialize response với by_alias=True nên client nhận camelCase.
Request body chấp nhận cả camelCase lẫn snake_case (populate_by_name=True).
"""
from pydantic import BaseModel, ConfigDict


def to_camel(name: str) -> str:
    parts = name.split("_")
    return parts[0] + "".join(word.capitalize() for word in parts[1:])


class CamelModel(BaseModel):
    model_config = ConfigDict(
        from_attributes=True,
        populate_by_name=True,
        alias_generator=to_camel,
    )
