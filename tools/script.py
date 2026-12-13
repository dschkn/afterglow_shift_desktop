from pathlib import Path
import json
base=Path(__file__).resolve().parents[1]
def read(n):return json.loads((base/'desktop/data'/f'{n}.json').read_text())
p=read('prologue')
s=['# Afterglow Shift · Режиссёрский сценарий','Маршруты обозначены внутренними именами эпизодов. Порядок чтения задают ссылки.','## Пролог','  \n'.join(p['first_lines'])]+['  \n'.join(x) for x in p['second_blocks']]
def ref(k):return f'[{k}](#{k})'
for k,n in read('story')['nodes'].items():
 s+=['## '+k,'**'+(n.get('speaker') or 'Сцена')+'**  \n'+n.get('text','')]
 if n.get('goal'):s.append(n['goal']+' → '+n['ready'])
 for a in read('room_objects') if k=='waiting' else n.get('hotspots',[]):
  s+=['- '+a['name']+' · '+a.get('text',a.get('image','Переход'))]
 for c in n.get('choices',[]):
  s+=['- '+c['text']+' → '+ref(c['to'])+(' · при условии '+c['requires'] if 'requires' in c else '')]
 if 'next' in n:s.append('Далее → '+ref(n['next']))
 if 'yes' in n:s.append(str(n.get('flag','Доверие ≥ 2'))+' → '+ref(n['yes'])+' / иначе → '+ref(n['no']))
(base/'docs/SCRIPT.md').write_text('\n\n'.join(s))
