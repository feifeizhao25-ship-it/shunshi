"""节气天文表覆盖 2024–2035；法定节假日只保留已经录入的 2026 年。"""
from app.utils.solar_term_calendar import (
    TERM_NAMES,
    covered_years,
    recorded_holiday_years,
    term_dates,
)


def test_solar_table_covers_every_term_from_2024_through_2035():
    assert covered_years() == (2024, 2035)
    for year in range(2024, 2036):
        rows = term_dates(year)
        assert [row["name"] for row in rows] == list(TERM_NAMES)
        assert all("approximate" not in row for row in rows)


def test_years_outside_the_table_stay_approximate():
    for year in (2023, 2036):
        rows = term_dates(year)
        assert len(rows) == 24
        assert all(row.get("approximate") is True for row in rows)


def test_public_holidays_are_recorded_only_for_2026():
    assert recorded_holiday_years() == ("2026",)
    assert "2027" not in recorded_holiday_years()
