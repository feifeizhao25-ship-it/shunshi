from app.services.memory_system import memory_system


def test_memory_detail_is_owner_only():
    uid = "memory-detail-owner"
    item = memory_system.update_user_memory(
        user_id=uid,
        memory_type="preference",
        content="晚饭后散步",
        confidence=1.0,
        source="manual",
    )
    try:
        own = memory_system.get_own_memory(item.id, uid)
        assert own is not None
        assert own["content"] == "晚饭后散步"
        assert own["type"] == "preference"
        assert memory_system.get_own_memory(item.id, "someone-else") is None
        assert memory_system.get_own_memory("missing-id", uid) is None
    finally:
        memory_system.delete_all_memories(uid)
