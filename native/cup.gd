extends RefCounted
## One saved season at each difficulty. Only the classification is persisted.
## Scores, seed order and tie-breakers are derived so they cannot get out of sync.
const Heat=preload("res://heat.gd")
const POINTS=[12,9,7,5,3,1]
const SERIES=[
	{"track":0,"wet":false,"day":0,"laps":1,"title":"Alpine Sprint"},
	{"track":1,"wet":false,"day":1,"laps":1,"title":"Harbor Sunset"},
	{"track":2,"wet":false,"day":0,"laps":2,"title":"Mesa Chase"},
	{"track":0,"wet":true,"day":0,"laps":2,"title":"Summit Rain"},
	{"track":1,"wet":true,"day":2,"laps":2,"title":"Bay Lights"}
]
var history=[]
var mixed:=false
var titles:=0
var seasons:=0
var points:=[]
var ranking:=[]
var place:=[]
var wins:=0
var level:int

func _init(difficulty:int=1):
	level=clampi(difficulty,0,2)
	score()

func read(data):
	if not data is Dictionary:return
	var completed=data.get("seasons",0)
	var victories=data.get("titles",0)
	seasons=clampi(completed,0,999999) if completed is int else 0
	titles=clampi(victories,0,seasons) if victories is int else 0
	var results=data.get("history",[])
	if not results is Array or results.size()>SERIES.size():return
	var entries=[]
	for order in results:
		if not order is Array or order.size()!=Heat.COUNT:return
		var seen=[]
		for id in order:
			if not id is int or id<0 or id>=Heat.COUNT or id in seen:return
			seen.append(id)
		entries.append(seen)
	mixed=bool(data.get("mixed",false))
	history=entries
	score()

func write():
	return {"mixed":mixed,"history":history,"titles":titles,"seasons":seasons}

func clear():
	history=[]
	score()

func complete() -> bool:
	return history.size()==SERIES.size()

func next_grid() -> int:
	if history.is_empty() or complete():return 3
	return 5-history.back().find(0)

func next_field() -> Array:
	if history.is_empty() or complete():return []
	var seed_order=history.back().duplicate()
	seed_order.reverse()
	return seed_order

func leading(a:int,b:int) -> bool:
	if points[a]!=points[b]:return points[a]>points[b]
	for rank in Heat.COUNT:
		var x=0
		var y=0
		for order in history:
			if order[rank]==a:x+=1
			if order[rank]==b:y+=1
		if x!=y:return x>y
	if history:return history.back().find(a)<history.back().find(b)
	return a<b

func score():
	wins=0
	ranking=range(Heat.COUNT)
	place=range(Heat.COUNT)
	points=[0,0,0,0,0,0]
	for order in history:
		for k in Heat.COUNT:points[order[k]]+=POINTS[k]
		if order[0]==0:wins+=1
	ranking.sort_custom(leading)
	for i in Heat.COUNT:place[ranking[i]]=i+1

func record(race) -> bool:
	if not race.classified or complete() or not race.team or race.phase!=Heat.FLAG:return false
	if race.difficulty!=level or race.heat!=history.size():return false
	var round_spec=SERIES[race.heat]
	if race.track.course!=round_spec.track or race.count_laps!=round_spec.laps or race.cars[0].wet!=round_spec.wet:return false
	if not history.is_empty() and race.mixed!=mixed:return false
	mixed=race.mixed
	var order=[]
	for e in race.order:order.append(e.id)
	history.append(order)
	score()
	if complete():
		seasons+=1
		if ranking[0]==0:titles+=1
	return true
