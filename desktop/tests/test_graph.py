"""Enumerate reachable narrative states, including every optional examination subset."""
import itertools,json,functools,unittest
from pathlib import Path
GRAPH=json.loads((Path(__file__).parents[1]/'data/story.json').read_text())['nodes']
RELEVANT={c["requires"] for n in GRAPH.values() for c in n.get("choices",[]) if "requires" in c}|{n["flag"] for n in GRAPH.values() if "flag" in n}
visited=set(); edges=0; endings=set(); traversed_nodes=set()
@functools.lru_cache(None)
def visit(node,flags=frozenset(),trust=0):
 global edges
 key=(node,flags,trust)
 assert key not in visited,'Cycle found: '+node
 visited.add(key);traversed_nodes.add(node)
 n=GRAPH[node];flags=flags|frozenset(k for k,v in n.get('set',{}).items() if v);trust+=n.get('trust',0)
 targets=[]
 if n.get('kind')=='ending':endings.add(node)
 elif n.get('kind')=='condition':
  condition=trust>=n['trust_min'] if 'trust_min' in n else n['flag'] in flags
  targets=[(n['yes'] if condition else n['no'],flags,trust)]
 elif 'choices' in n:
  for c in n['choices']:
   if 'requires' not in c or c['requires'] in flags:
    targets.append((c['to'],flags|frozenset(k for k,v in c.get('set',{}).items() if v),trust+c.get('trust',0)))
 elif n.get('kind') in ('walk','explore'):
  flags=flags|frozenset(n.get("needs",[]))
  spots=[s['flag'] for s in n.get('hotspots',[]) if 'flag' in s]
  for r in range(len(spots)+1):
   for selected in itertools.combinations(spots,r):targets.append((n['next'],flags|frozenset(selected),trust))
 else:targets=[(n['next'],flags,trust)]
 assert targets or n.get('kind')=='ending','Dead end: '+node
 for dest,fs,tr in targets:
  assert dest in GRAPH, dest
  edges+=1
  visit(dest,fs&RELEVANT,tr)
 visited.remove(key)
 return True
class GraphTests(unittest.TestCase):
 def test_all_states_reach_one_end(self):
  self.assertTrue(visit('start'))
  self.assertEqual(endings,{'credits'})
  self.assertEqual(traversed_nodes,set(GRAPH))
  print('Reachable unique states:',visit.cache_info().currsize,'edges:',edges,'nodes:',len(traversed_nodes))
 def test_choice_conditions_have_sources(self):
  flags={s['flag'] for n in GRAPH.values() for s in n.get('hotspots',[]) if 'flag' in s}
  for n in GRAPH.values():
   flags.update(n.get('set',{}))
   for c in n.get('choices',[]):flags.update(c.get('set',{}))
  for n in GRAPH.values():
   for c in n.get('choices',[]):
    if 'requires' in c:self.assertIn(c['requires'],flags)
 def test_all_walks_have_unconditional_exit(self):
  for n in GRAPH.values():
   if n.get('kind')=='walk':
    self.assertIn(n['next'],GRAPH)
    self.assertGreater(n['length'],0)
    self.assertTrue(all(20<s['x']<n['length']-95 for s in n.get('hotspots',[])))
if __name__=='__main__':unittest.main()
