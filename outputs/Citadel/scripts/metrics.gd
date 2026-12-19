extends RefCounted
## Only measure active gameplay. Exclude the first resumed frame and all menus.
const LIMIT = 900
var bins=[[],[],[],[]]
var heads=[0,0,0,0]
var entry_ms=0.0
var last_ms=0.0
var previous=0
var entries=0
func track(group):
	var now=Time.get_ticks_usec()
	last_ms=0.0
	if group<0:
		previous=0
		return
	if previous!=0:
		var sample=(now-previous)/1000.0
		last_ms=sample
		if bins[group].size()<LIMIT: bins[group].append(sample)
		else:
			bins[group][heads[group]]=sample
			heads[group]=(heads[group]+1)%LIMIT
		entries+=1
	previous=now

func report():
	var rows=[]
	for i in bins.size():
		var s=bins[i].duplicate()
		var count=s.size()
		if not count:
			rows.append([])
			continue
		s.sort()
		var sum_ms=0.
		var stalls=0
		for value in s:
			sum_ms+=value
			if value>33.34: stalls+=1
		rows.append([count,1000.*count/maxf(sum_ms,.01),s[ceili(.95*count)-1],s[ceili(.99*count)-1],s.back(),stalls])
	return rows
