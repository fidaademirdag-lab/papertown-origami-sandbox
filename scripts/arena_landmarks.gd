extends RefCounted
## Cut, scored and folded landmarks. Static panels are batched per landmark,
## while hinges, individual toy blocks and the bell have independent pivots.
const Fold := preload("res://scripts/arena_papercraft.gd")
const EDGE := "f3deb5"
const GILT := "e7ac54"
const INK := "543e50"
const BRASS := "a4673c"
const WOOD := "895345"
const LACQUER := "a24d54"
const LAMP := "ffce80"

static func terrace(f: Fold, index: int, h: float, previous: float) -> void:
	var cap: String = ["a2b29b","8bad9c","a7b799"][index]
	var side: String = ["657f77","678884","7e9180"][index]
	var p := Vector3(-4.15,0,-4.2-index*2.2)
	f.box(p+Vector3.UP*(h-.085)*.5,Vector3(3.294,h-.085,2.193),side)
	var top := p+Vector3.UP*h
	f.box(top-Vector3.UP*.066,Vector3(3.303,.046,2.196),"875b51")
	f.box(top-Vector3.UP*.024,Vector3(3.31,.043,2.20),EDGE)
	f.box(top-Vector3.UP*.009,Vector3(3.30,.018,2.197),cap)
	# Open corrugated cut face below the top sheet, with two exposed liners.
	var nose := top+Vector3(0,-.046,1.102)
	for i in 75:
		var x := (i-37.5)*.044
		var a := nose+Vector3(x,0,0)
		var b := a+Vector3(.022,-.042,0)
		var c := a+Vector3(.044,0,0)
		f.panel([a,b,b-Vector3.BACK*.037,a-Vector3.BACK*.037],"bf885e")
		f.beam(a,b,.005,"e3bf8c")
		f.beam(b,c,.005,"ffdca9")
	f.beam(nose+Vector3(-1.65,-.044,0),nose+Vector3(1.65,-.044,0),.009,"f4d593")
	# A continuous cream paper runner falls over each lip and turns underneath.
	var width := .63+.032*index
	var front := top+Vector3.BACK*1.109
	var bottom := front-Vector3.UP*(h-previous-.005)
	var end := top-Vector3.BACK*1.095
	var a := front+Vector3.UP*.006
	var b := end+Vector3.UP*.006
	for pair in [[-width,width,"d5b58c"],[-width+.026,width-.026,"a36863"],[-width+.041,width-.041,"e0c599"]]:
		var lift := (width-float(pair[1]))*.052
		var l := Vector3(pair[0],lift,0)
		var r := Vector3(pair[1],lift,0)
		var forward := Vector3.BACK*lift
		f.panel([a+l,b+l,b+r,a+r],pair[2])
		f.panel([bottom+l+forward,a+l+forward,a+r+forward,bottom+r+forward],pair[2])
	for s: float in [-1.,1.]:
		# Die-cut corner tabs turn up just above a second sheet.
		var outer := top+Vector3(s*1.645,.002,1.093)
		var lip := outer-Vector3(s*.28,0,.05)
		var crease := outer-Vector3(0,0,.31)
		f.panel([outer,lip,crease],"d9bc95")
		f.panel([lip,crease,outer+Vector3(-s*.14,.087,-.213)],"ead2a6")
		for j in 3:
			var stamp := top+Vector3(s*(.79+.13*j),.005,.07-.089*j)
			f.star(stamp, .043+.021*j, "efdbaa",.11,true)
		# Dwarf paper lanterns flank the runner.
		var light := top+Vector3(s*1.34,0,.57)
		f.band(light,.115,.084,.047,8,INK,WOOD)
		f.lantern(light+Vector3.UP*.158,.088,"e29661","f3af6c")
	for j in index+1:
		f.star(front+Vector3((j-index*.5)*.209,-(h-previous)*.55,.012),.073,BRASS)
	var peak := top+Vector3(0,.012,-.21)
	for s: float in [-1.,1.]:
		var tail := peak+Vector3(s*.26,0,.26)
		f.panel([peak,tail,peak+Vector3(0,0,.114)],"b67956")
		f.panel([peak,peak+Vector3(0,0,.114),tail-Vector3(s*.111,0,.023)],"fce1a0",.25)
	f.star(peak+Vector3(0,0,-.17),.08,"fff1ae",.55,true)

static func gate(f: Fold, festive: bool) -> void:
	var width := 1.2 if festive else 1.16
	var height := 1.72 if festive else 1.64
	var timber := LACQUER if festive else WOOD
	var trim := "e39e60" if festive else "d5a36b"
	for s: float in [-1.,1.]:
		var foot := Vector3(s*width,0,0)
		var joint := Vector3(s*(width-.086),height,0)
		var side := Vector3(s*.052,0,.075)
		f.box(foot+Vector3.UP*.07,Vector3(.34,.14,.34),INK)
		f.box(foot+Vector3.UP*.14,Vector3(.30,.036,.30),trim)
		f.beam(foot,joint,.158,timber)
		f.beam(foot+side,joint+side,.015,trim)
		f.beam(foot-side+Vector3.BACK*.15,joint-side+Vector3.BACK*.15,.013,trim)
		f.beam(joint-Vector3.UP*.50,joint-Vector3.RIGHT*s*.40,.082,timber)
		for v in [.12,.23,.70,.87]:
			f.box(foot.lerp(joint,v),Vector3(.185,.042,.186),BRASS)
			f.box(foot.lerp(joint,v)+Vector3.UP*.026,Vector3(.188,.011,.19),GILT,.15)
		f.star(foot.lerp(joint,.79)+Vector3.BACK*.104,.068,"ffe99a",.51)
		var pin := Vector3(s*.82,height-.09,.004)
		f.beam(pin,pin-Vector3.UP*.145,.011,GILT)
		f.lantern(pin-Vector3.UP*.28,.124,"dc6450" if festive else "de995b","bc4e4e" if festive else "f3bd74")
		var corner := Vector3(s*1.46,height+.182,0)
		f.beam(corner,corner-Vector3.UP*.247,.013,GILT)
		f.band(corner-Vector3.UP*.22,.015,.068,-.099,8,GILT,BRASS)
		f.band(corner-Vector3.UP*.33,.022,.051,-.178,10,LACQUER,"d46659")
	f.box(Vector3(0,height-.086,0),Vector3(width*2.2,.092,.135),timber)
	f.box(Vector3(0,height-.118,.074),Vector3(width*2.2,.014,.018),trim)
	# Fold up the outer eaves. Each side has a ridge, a rose underside
	# and a hand-cut gold edge rather than a solid extruded roof.
	for s: float in [-1.,1.]:
		var path := [Vector3(0,height+.16,0), Vector3(s*.77,height+.065,0),
			Vector3(s*1.18,height+.091,0),Vector3(s*1.57,height+.244,0)]
		for i in range(1,path.size()):
			var a: Vector3 = path[i-1]
			var b: Vector3 = path[i]
			f.beam(a,b,.13,INK,0,.225)
			for depth: float in [-1.,1.]:
				var overhang := Vector3(0,-.076,depth*.255)
				var ridge := Vector3.UP*.094
				f.panel([a+ridge,b+ridge,b+overhang,a+overhang],"9c4e5e" if festive else "65737c")
				f.beam(a+overhang,b+overhang,.03,trim,.13)
				f.panel([a+overhang,b+overhang,b-Vector3.UP*.055,a-Vector3.UP*.055],"7c4350")
			f.beam(a+Vector3.UP*.094,b+Vector3.UP*.094,.038,GILT,.18)
	f.star(Vector3(0,height+.084,.262),.198,INK,.05,false,8)
	f.star(Vector3(0,height+.084,.297),.133,"ffdb83",.68)
	if not festive:
		return
	# A pleated fan and cut tassel garlands spread as the hinge rises.
	for i in 24:
		var a := PI*i/24.
		var b := PI*(i+1)/24.
		var origin := Vector3(0,height+.11,-.059)
		var left := origin+Vector3(cos(a)*.59,sin(a)*.58,.078*(i%2))
		var right := origin+Vector3(cos(b)*.59,sin(b)*.58,.078*((i+1)%2))
		f.panel([origin,left,right],"bd575a" if i%2 else "e29c73",.14)
		f.beam(left,right,.018,"ffda8a",.26)
	for i in 5:
		var x := (i-2)*.259
		var length := .18+.113*(i%2)+.127*(1.-absf(x)*1.9)
		var stem := Vector3(x,height-.11,0)
		f.beam(stem,stem-Vector3.UP*length,.008,EDGE,.35)
		f.lantern(stem-Vector3.UP*(length+.075),.082 if i!=2 else .131,"dd6053","f09362")

static func wind_chime(f: Fold) -> void:
	# Coordinates are relative to the actual suspended pivot.
	f.beam(Vector3.ZERO,Vector3(0,-.13,0),.019,GILT)
	f.band(Vector3(0,-.088,0),.044,.082,-.062,8,BRASS,GILT)
	f.band(Vector3(0,-.145,0),.073,.215,-.098,16,"ffe39a","dd974c",.32,0,.88)
	f.band(Vector3(0,-.243,0),.215,.266,-.198,16,"ffc864","d78738",.25,0,.88)
	f.band(Vector3(0,-.441,0),.266,.347,-.074,16,"ffe69e","ebac54",.34,0,.88)
	f.band(Vector3(0,-.515,0),.347,.331,-.031,16,BRASS,"edba62",.14,0,.88)
	f.band(Vector3(0,-.546,0),.331,.225,.124,16,"885048",INK,0.,0,.88)
	for i in 8:
		var dir := Fold.radial((i-.25)*TAU/8.0)
		var base := dir*.191-Vector3.UP*.478
		var length := .228+.104*(.5+.5*sin(i*2.23))
		var tip := base-Vector3.UP*(.109+length)
		f.beam(base,base-Vector3.UP*.13,.008,INK)
		f.band(base-Vector3.UP*.108,.03,.033,-length,7,"ffdf79","d78843",.42)
		f.band(tip,.038,.038,.027,7,BRASS,GILT)
		f.band(tip-Vector3.UP*.01,.032,.027,-.021,7,"ffdf87",GILT,.45)
	f.star(Vector3(0,-.343,.263),.077,"fff5b7",1.4)
	f.beam(Vector3(0,-.45,0),Vector3(0,-.827,0),.009,GILT)
	f.band(Vector3(0,-.713,0),0,.072,-.083,8,"c55a48","de7761")
	f.band(Vector3(0,-.796,0),.072,0,-.068,8,"ab4f50","de7761")
	var a := Vector3(-.085,-.84,0)
	var b := Vector3(.085,-.84,0)
	var c := Vector3(.14,-1.126,.035)
	var d := Vector3(-.035,-1.215,.035)
	f.panel([a,b,c,d],"d16358")
	f.panel([d,c,c+Vector3(-.023,-.104,-.032),d+Vector3(-.023,-.104,-.032)],"a54852")
	f.star(Vector3(.035,-1.028,.034),.067,"ffe195",.85)
	f.beam(a,d,.008,EDGE)
	f.beam(b,c,.008,EDGE)


static func lighthouse(f: Fold) -> void:
	# Tapered wraps overlap the cream tower. The open crown carries the fire.
	f.band(Vector3.ZERO,.49,.445,.093,10,INK,"795767")
	f.disk(Vector3.UP*.093,.446,10,BRASS)
	f.band(Vector3.UP*.082,.453,.453,.025,10,"dfad71",EDGE)
	f.disk(Vector3.UP*.107,.452,10,EDGE)
	var levels := [[.103,.387],[.285,.351],[.427,.307],[.626,.287],[.76,.229],[.883,.213]]
	for j in range(1,levels.size()):
		var a: Array = levels[j-1]
		var b: Array = levels[j]
		var accent := j%2==0
		f.band(Vector3.UP*float(a[0]),a[1],b[1],b[0]-a[0],8,
			"b95c5c" if accent else "f6dab2","a94b51" if accent else "dcbd98")
		f.band(Vector3.UP*float(a[0]),a[1]+.005,a[1]+.004,.011,8,"e9b067" if accent else EDGE)
	f.box(Vector3(0,.226,.351),Vector3(.151,.24,.045),INK)
	f.box(Vector3(0,.213,.377),Vector3(.113,.209,.008),"935655")
	f.star(Vector3(0,.251,.386),.037,"ffdc81",.65)
	for side: float in [-1.,1.]:
		f.box(Vector3(side*.082,.239,.369),Vector3(.019,.261,.042),BRASS)
		f.beam(Vector3(0,.415,.384),Vector3(side*.119,.346,.384),.028,INK,0.,.13)
	for j in 8:
		var dir := Fold.radial(TAU*j/8.)
		var win := dir*.286+Vector3.UP*.545
		var rail := dir*.377+Vector3.UP*.916
		var adj := Fold.radial(TAU*(j+1)/8.)*.377+Vector3.UP*.916
		f.beam(win-Vector3.UP*.056,win+Vector3.UP*.056,.078,INK)
		f.beam(win-Vector3.UP*.04+dir*.025,win+Vector3.UP*.04+dir*.025,.047,LAMP,.8)
		f.beam(rail,rail+Vector3.UP*.108,.017,BRASS)
		f.beam(rail+Vector3.UP*.106,adj+Vector3.UP*.106,.016,GILT,.23)
		f.beam(dir*.248+Vector3.UP*.756,rail,.028,WOOD)
	f.band(Vector3.UP*.83,.252,.418,.054,8,INK,"725262")
	f.band(Vector3.UP*.884,.418,.418,.04,8,BRASS,GILT)
	f.disk(Vector3.UP*.924,.418,8,"f2bd7c")
	f.band(Vector3.UP*.918,.183,.19,.25,8,"516476","344250",.06)
	for i in 8:
		var dir := Fold.radial(TAU*(i-.5)/8.)
		f.beam(dir*.194+Vector3.UP*.921,dir*.202+Vector3.UP*1.175,.027,WOOD)
	f.band(Vector3.UP*1.151,.221,.35,.074,12,"894d49","b76c4a")
	f.band(Vector3.UP*1.225,.35,.35,.041,12,GILT,"ffd182",.15)
	f.band(Vector3.UP*1.266,.35,.286,.081,12,"743c4c","9c5860")
	f.band(Vector3.UP*1.347,.299,.329,.025,12,"e8a354","ffda81",.24)
	f.disk(Vector3.UP*1.369,.316,12,"593944")
	for i in 8:
		var a := Fold.radial(TAU*i/8.)*.29+Vector3.UP*1.358
		var b := Fold.radial(TAU*(i+1)/8.)*.29+Vector3.UP*1.358
		var peak := (a+b)*.5+Vector3.UP*.093
		f.panel([a,b,peak],"efb561")
		f.beam(a,peak,.012,"ffe9a6",.23)

static func beacon(f: Fold) -> void:
	f.band(Vector3.UP*.928,.186,.189,.213,8,"ffd394","ffab56",2.7)
	f.disk(Vector3.UP*1.376,.292,12,"ffb554",2.6)

static func fire(f: Fold) -> void:
	for i in 9:
		var axis := Fold.radial(i*TAU/9.)
		var p := axis*.122
		var shoulder := p+Vector3.UP*(.211+.032*(i%2))+axis*.063
		var tip := p+Vector3.UP*(.375+.168*sin(i*1.59))+Vector3(.076,0,-.054)
		var across := axis.cross(Vector3.UP)*.112
		var gold := "ffca5a" if i%2 else "ff8b30"
		f.panel([p-across,p+across,shoulder],gold,2.4)
		f.panel([p-across,shoulder,tip],gold,2.8)
		f.panel([p+across,tip,shoulder],"ff762e",1.92)
	f.band(Vector3.UP*.016,.141,.10,.367,9,"ffcd66","ffe597",3.7,.2)
	f.band(Vector3.UP*.383,.10,0,.262,9,"ffe681","ffb44a",3.45)

static func carton(f: Fold, size: Vector3, variant: int, parcel: bool) -> void:
	var paper: String = ["c97669","8ba395","d6ab76","8d7890","ba846d"][variant%5]
	var tab: String = ["ecad87","bcc6a4","efcc94","ba9aa0","dcad85"][variant%5]
	var shadow: String = ["a65657","678079","b38354","785e76","975e57"][variant%5]
	if parcel:
		paper = "d4a670"
		tab = "ecc796"
		shadow = "a77253"
	var x := size.x*.5-.007
	var y := size.y*.5-.006
	var z := size.z*.5-.006
	f.box(Vector3.ZERO,Vector3(x*2.,y*2.,z*2.),paper)
	# Turn in the envelope side flaps and seal the top flap over them.
	for s: float in [-1.,1.]:
		var face := Vector3.BACK*(z+.001)*s
		var a := face+Vector3(-x,y,0)
		var b := face+Vector3(x,y,0)
		var c := face+Vector3(x,-y,0)
		var d := face+Vector3(-x,-y,0)
		var middle := face+Vector3.BACK*.0015*s
		f.panel([a,d,middle],shadow)
		f.panel([c,b,middle],tab)
		f.panel([c,d,middle+Vector3.UP*.024],paper)
		var point := middle+Vector3(0,-.063,.002*s)
		f.panel([a,b,point],tab)
		f.beam(a,point,.006,EDGE)
		f.beam(b,point,.006,EDGE)
		f.beam(d,c,.007,shadow)
		f.star(middle+Vector3(0,-.034,.005*s),.071 if parcel else .045,"744859" if parcel else shadow)
		f.star(middle+Vector3(0,-.034,.021*s),.044 if parcel else .026,"ffe095",.16)
		var side := Vector3.RIGHT*(x+.001)*s
		f.panel([side+Vector3(0,y,z),side+Vector3(0,y,-z),side+Vector3(.003*s,-.021,0)],tab)
		f.beam(side+Vector3(0,-y,z),side+Vector3(0,y,z),.006,EDGE)
		f.beam(side+Vector3(0,y,-z),side+Vector3(0,y,z),.006,EDGE)
	f.box(Vector3(0,y+.001,-z*.5),Vector3(x*2.,.003,z),tab)
	f.box(Vector3(0,y+.003,0),Vector3(x*2.,.003,.008),shadow)
	if parcel:
		for s: float in [-1.,1.]:
			f.box(Vector3(x*.704*s,0,0),Vector3(.047,y*2.+.008,z*2.+.009),"56817f")
			f.box(Vector3(0,0,z*.706*s),Vector3(x*2.+.012,y*2.+.01,.047),"56817f")
		f.star(Vector3.UP*(y+.006),.147,"87545a",.0,true,8)
		f.star(Vector3.UP*(y+.036),.094,"ffd687",.27,true)
		for d in [Vector3.LEFT,Vector3.RIGHT]:
			var notch: Vector3 = d*(x+.006)
			f.box(notch,Vector3(.012,.041,.118),INK)

static func plinth(f: Fold) -> void:
	var base := Vector3.UP*.004
	f.band(base,.636,.591,.021,16,INK,BRASS)
	f.disk(Vector3.UP*.025,.592,16,"976140")
	f.band(Vector3.UP*.025,.578,.571,.012,16,"e5a554","f7cd83",.27)
	f.band(Vector3.UP*.037,.572,.50,0,16,"e0a15c","ffdc8f",.24)
	f.band(Vector3.UP*.038,.513,.491,.002,16,"ffcb72","fff1ae",1.36)
	for i in 8:
		var tip := Fold.radial(TAU*i/8.)*.673
		var center := Fold.radial(TAU*i/8.)*.546
		f.star(center+Vector3.UP*.041,.035,"fff6c5",1.1,true)
		f.star(tip+Vector3.UP*.006,.044,GILT,.38,true)

static func switch_cap(f: Fold) -> void:
	f.band(Vector3.ZERO,.481,.47,.049,16,BRASS,GILT)
	f.disk(Vector3.UP*.049,.471,16,"c4894e")
	f.band(Vector3.UP*.050,.43,.412,0,16,"fce4ac","fdd37f",.35)
	f.star(Vector3.UP*.051,.35,"72494b",0.,true,8)
	f.star(Vector3.UP*.073,.256,"ffd978",.81,true)

