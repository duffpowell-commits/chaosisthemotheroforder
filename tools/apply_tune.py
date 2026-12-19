#!/usr/bin/env python3
"""Writes TUNE lines from tools/mission_table.gd into data/missions.json.
  godot --headless --path . --script tools/mission_table.gd -- 300 all tune > tune.log
  python3 tools/apply_tune.py tune.log
Standard goes on the mission itself (guards, extra_pct, wave_n); story and brutal under "levels".
Only the balance numbers change: maps, routes and words are left exactly as they are."""
import json
import re
import sys

PATH = 'data/missions.json'


def main():
    text = open(PATH, encoding='utf-8').read()
    data = json.loads(text)
    by_id = {m['id']: m for m in data['missions']}
    n = 0
    for log in sys.argv[1:]:
        for line in open(log, encoding='utf-8', errors='replace'):
            hit = re.match(r'^TUNE (\{.*\})\s*$', line)
            if not hit:
                continue
            t = json.loads(hit.group(1))
            m = by_id[t['id']]
            if t['level'] == 'standard':
                m['guards'] = t['guards']
                m['extra_pct'] = t['extra_pct']
                if 'wave_n' in m or t['wave_n']:
                    m['wave_n'] = t['wave_n']
            else:
                m.setdefault('levels', {})[t['level']] = {'guards': t['guards'], 'extra_pct': t['extra_pct'], 'wave_n': t['wave_n']}
            n += 1
    # Keep the file's own layout (one row of the map per line): write with the same dump the file was made with.
    out = json.dumps(data, indent=1, ensure_ascii=False) + '\n'
    open(PATH, 'w', encoding='utf-8').write(out)
    print('applied %d tune lines' % n)


if __name__ == '__main__':
    main()
