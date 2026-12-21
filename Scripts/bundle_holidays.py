"""Refresh bundled data; review source announcements before shipping."""
import json
from pathlib import Path
from urllib.request import urlopen


def load(url):
    with urlopen(url, timeout=30) as response:
        return json.load(response)


datasets = []
for year in (2026, 2027):
    url = f"https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/{year}.json"
    try:
        data = load(url)
        datasets.append(dict(region="CN", year=year, source=" ".join(data.get("papers", [url])), days=data["days"]))
    except Exception as error:
        print(f"CN {year}: unavailable, not fabricated: {error}")
    for country in ("US", "DE"):
        url = f"https://date.nager.at/api/v3/PublicHolidays/{year}/{country}"
        data = load(url)
        regions = [country, "DE-BY"] if country == "DE" else [country]
        for region in regions:
            days = [dict(date=d["date"], name=d["name"], isOffDay=True)
                    for d in data if "Public" in d["types"] and
                    (d["global"] or region in (d["counties"] or []))]
            datasets.append(dict(region=region, year=year, source=url, days=days))

# Transcribed from the published GovHK general holiday tables (not statutory holidays).
hk = {
    2026: [("01-01", "元旦"), ("02-17", "农历年初一"), ("02-18", "农历年初二"),
           ("02-19", "农历年初三"), ("04-03", "耶稣受难节"), ("04-04", "耶稣受难节翌日"),
           ("04-06", "清明节补假"), ("04-07", "复活节补假"), ("05-01", "劳动节"),
           ("05-25", "佛诞补假"), ("06-19", "端午节"), ("07-01", "香港特别行政区成立纪念日"),
           ("09-26", "中秋节翌日"), ("10-01", "国庆日"), ("10-19", "重阳节补假"),
           ("12-25", "圣诞节"), ("12-26", "圣诞节后首个周日以外的日子")],
    2027: [("01-01", "元旦"), ("02-06", "农历年初一"), ("02-08", "农历年初三"),
           ("02-09", "农历年初四"), ("03-26", "耶稣受难节"), ("03-27", "耶稣受难节翌日"),
           ("03-29", "复活节星期一"), ("04-05", "清明节"), ("05-01", "劳动节"),
           ("05-13", "佛诞"), ("06-09", "端午节"), ("07-01", "香港特别行政区成立纪念日"),
           ("09-16", "中秋节翌日"), ("10-01", "国庆日"), ("10-08", "重阳节"),
           ("12-25", "圣诞节"), ("12-27", "圣诞节补假")]
}
for year, rows in hk.items():
    datasets.append(dict(region="HK", year=year,
                         source=f"https://www.gov.hk/en/about/abouthk/holiday/{year}.htm",
                         days=[dict(date=f"{year}-{day}", name=name, isOffDay=True) for day, name in rows]))
output = Path(__file__).resolve().parents[1] / "MGHolidayAlarm" / "Shared" / "BundledData" / "holidays.json"
output.parent.mkdir(parents=True, exist_ok=True)
existing = json.loads(output.read_text()) if output.exists() else []
by_region_year = {(row["region"], row["year"]): row for row in existing}
for row in datasets:
    if row["days"]:
        by_region_year[row["region"], row["year"]] = row
datasets = sorted(by_region_year.values(), key=lambda row: (row["year"], row["region"]))
output.write_text(json.dumps(datasets, ensure_ascii=False, indent=2) + "\n")
print(f"Wrote {len(datasets)} region/year datasets to {output}")
