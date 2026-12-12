"""Test riêng của học viên cho B1 — canary sticky theo session.

Ý đồ: mỗi test phải FAIL nếu `assign` bốc thăm lại theo tỉ lệ hiện tại ở mỗi lượt gọi,
tức là bắt đúng lỗi mà slide §3 cảnh báo (hash ổn định theo session_id vẫn chưa đủ).
"""

import pytest

from lab.canary import StickyRouter


def _session_in_canary_at(percent: int) -> str:
    """Tìm một session_id rơi vào canary khi tỉ lệ là `percent` (dùng bucket có sẵn, không bốc thăm)."""
    r = StickyRouter()
    for i in range(1000):
        sid = f"probe-{i}"
        if r.bucket(sid) < percent:
            return sid
    raise AssertionError(f"Không tìm được session nào có bucket < {percent}")


def test_session_da_gan_khong_doi_cohort_khi_tang_ti_le():
    """Ticket đang mở ở stable KHÔNG được nhảy sang canary khi tăng 5% -> 25% -> 50%.

    Nếu `assign` đánh giá lại theo canary_percent ở mỗi lượt, session có bucket trong [5, 25)
    sẽ đổi từ "stable" sang "canary" giữa chừng và test này fail.
    """
    router = StickyRouter()
    router.set_percent(5)
    # Session có bucket nằm trong [5, 25): ở 5% là stable, nhưng ở 25% sẽ là canary nếu bốc thăm lại.
    sid = next(s for s in (f"ticket-{i}" for i in range(1000)) if 5 <= router.bucket(s) < 25)

    first = router.assign(sid)
    assert first == "stable", "ở 5% thì session có bucket >= 5 phải vào stable"

    for percent in (25, 50, 100):
        router.set_percent(percent)
        assert router.assign(sid) == first, (
            f"session {sid} đã đổi cohort khi tỉ lệ canary lên {percent}% — assign đang bốc thăm lại"
        )


def test_abort_tra_ve_session_canary_va_khong_doi_cohort_cua_chung():
    """Abort: session mới về stable, nhưng session canary đang mở vẫn ở canary để drain có kiểm soát."""
    router = StickyRouter()
    router.set_percent(50)
    in_canary = _session_in_canary_at(50)
    assert router.assign(in_canary) == "canary"

    draining = router.abort()

    assert router.aborted is True
    assert router.canary_percent == 0, "abort phải đưa tỉ lệ canary về 0 cho session MỚI"
    assert draining == sorted(draining), "danh sách drain phải sắp xếp tăng dần"
    assert in_canary in draining, "session đang ở canary phải được liệt kê để drain"
    # Điểm cốt lõi: ticket đang mở không bị đổi bundle giữa chừng, kể cả sau abort.
    assert router.assign(in_canary) == "canary", "session canary đang mở không được đổi sang stable khi abort"
    # Session MỚI sau abort thì phải đi stable, dù bucket của nó rất nhỏ.
    assert router.assign("session-moi-sau-abort") == "stable"


def test_end_session_giai_phong_assignment_va_gan_lai_theo_ti_le_moi():
    """Ticket đóng (end_session) thì assignment được giải phóng: lần sau gán lại theo tỉ lệ hiện tại."""
    router = StickyRouter()
    router.set_percent(100)
    sid = "ticket-dong-roi-mo-lai"
    assert router.assign(sid) == "canary"

    router.end_session(sid)
    router.set_percent(0)
    assert router.assign(sid) == "stable", "sau end_session, session mới phải theo tỉ lệ hiện tại (0% -> stable)"


def test_bucket_on_dinh_va_percent_khong_hop_le_bi_tu_choi():
    """bucket phải ổn định theo session_id, và set_percent chỉ nhận 0..100."""
    r1, r2 = StickyRouter(), StickyRouter()
    assert r1.bucket("abc") == r2.bucket("abc"), "bucket phải ổn định giữa hai router cùng salt"
    assert 0 <= r1.bucket("abc") <= 99

    for bad in (-1, 101):
        with pytest.raises(ValueError):
            r1.set_percent(bad)
