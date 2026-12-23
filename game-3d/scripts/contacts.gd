class_name FutsalContacts
extends RefCounted

static func positions(players: Array[FutsalAthlete]) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for p in players: result.append(Vector2(p.global_position.x,p.global_position.z))
	return result

static func constrain(p: FutsalAthlete, point: Vector2, duel: bool) -> void:
	p.global_position.x = clampf(point.x,-4.6 if duel else -12.7,4.6 if duel else 12.7)
	p.global_position.z = clampf(point.y,-3.3 if duel else -7.2,3.3 if duel else 7.2)

static func resolve(players: Array[FutsalAthlete], previous: Array[Vector2], duel: bool) -> void:
	for iteration in range(3):
		for i in range(players.size()):
			var a := players[i]
			if not a.visible or a.penalty > 0: continue
			for j in range(i+1,players.size()):
				var b := players[j]
				if not b.visible or b.penalty > 0: continue
				# Paired fighters share an animated trajectory during a throw.
				if a.grapple_target==b.slot or b.grapple_target==a.slot: continue
				if absf(a.jump_height-b.jump_height)>1.55: continue
				var pa := Vector2(a.global_position.x,a.global_position.z)
				var pb := Vector2(b.global_position.x,b.global_position.z)
				var offset := pb-pa
				var radius := a.contact_radius()+b.contact_radius()
				var distance := offset.length()
				var normal := Vector2.ZERO
				var overlap := 0.0
				if iteration == 0 and i < previous.size() and j < previous.size():
					var start := previous[j]-previous[i]
					var travel := offset-start
					var aa := travel.length_squared()
					var bb := start.dot(travel)
					var cc := start.length_squared()-radius*radius
					var disc := bb*bb-aa*cc
					if aa > .000001 and cc >= 0 and bb < 0 and disc > 0:
						var t := (-bb-sqrt(disc))/aa
						if t >= 0 and t <= 1:
							normal = (start+travel*t)/radius
							overlap = maxf(0,radius-offset.dot(normal))
				if overlap <= 0 and distance < radius:
					normal = offset/distance if distance > .00001 else Vector2.RIGHT
					overlap = radius-distance
				if overlap <= 0: continue
				constrain(a,pa-normal*overlap*.5,duel)
				constrain(b,pb+normal*overlap*.5,duel)
				# Transfer correction blocked by the edge of the court.
				var after_a := Vector2(a.global_position.x,a.global_position.z)
				var after_b := Vector2(b.global_position.x,b.global_position.z)
				var remaining := radius-(after_b-after_a).dot(normal)
				if remaining > 0:
					constrain(b,after_b+normal*remaining,duel)
					after_b = Vector2(b.global_position.x,b.global_position.z)
					remaining = radius-(after_b-after_a).dot(normal)
					if remaining > 0: constrain(a,after_a-normal*remaining,duel)
