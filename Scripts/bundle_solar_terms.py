"""Bundle annotated solar-term dates from Hong Kong Observatory calendar tables."""
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import re
from urllib.request import urlopen

ROOT = Path(__file__).resolve().parents[1]
URL = 'https://www.hko.gov.hk/en/gts/time/calendar/text/files/T{}e.txt'
TERMS = '小寒 大寒 立春 雨水 惊蛰 春分 清明 谷雨 立夏 小满 芒种 夏至 小暑 大暑 立秋 处暑 白露 秋分 寒露 霜降 立冬 小雪 大雪 冬至'.split()


def fetch(year):
    with urlopen(URL.format(year), timeout=70) as response:
        text = response.read().decode('utf-8-sig', errors='replace').replace('\r\n', '\n')
    dates = re.findall(r'(?m)^\s*(\d{4})/(\d{1,2})/(\d{1,2})\s+.*?\b(?:Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday)[ \t]+([A-Za-z][^\r\n]*)$', text)
    if len(dates) != len(TERMS) or any(int(y) != year for y, *_ in dates):
        raise ValueError(f'Unexpected solar-term rows for {year}: {len(dates)}')
    return {f'{int(y):04}-{int(m):02}-{int(d):02}': term for (y, m, d, _), term in zip(dates, TERMS)}


if __name__ == '__main__':
    dates = {}
    with ThreadPoolExecutor(max_workers=6) as pool:
        for year in pool.map(fetch, range(2020, 2031)):
            dates.update(year)
    output = ROOT / 'MGHolidayAlarm/Shared/BundledData/solar-terms.json'
    output.write_text(json.dumps(dates, ensure_ascii=False, indent=2) + '\n')
