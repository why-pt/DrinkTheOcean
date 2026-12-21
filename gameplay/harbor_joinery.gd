extends RefCounted
## Chamfered solid lumber in the exact original beam envelope.
static var _cache: Dictionary = {}

static func make(size: Vector3, requested: float) -> ArrayMesh:
	var bevel := minf(requested, minf(size.x,minf(size.y,size.z)) * 0.21)
	var key := Vector4(size.x, size.y, size.z, bevel)
	if _cache.has(key):
		return _cache[key]
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := size * 0.5
	var inset := half - Vector3.ONE * bevel
	for axis in 3:
		var b := (axis + 1) % 3
		var c := (axis + 2) % 3
		for sign_at: float in [-1,1]:
			var normal := Vector3.ZERO
			normal[axis] = sign_at
			var a := normal * half[axis]
			var p := a
			var q := a
			var r := a
			p[b] = -inset[b]; p[c] = -inset[c]
			q[b] = inset[b]; q[c] = -inset[c]
			r[b] = inset[b]; r[c] = inset[c]
			a[b] = -inset[b]; a[c] = inset[c]
			_quad(out, p,q,r,a,normal)
		for sign_b: float in [-1,1]:
			for sign_c: float in [-1,1]:
				var p := Vector3.ZERO
				var q := Vector3.ZERO
				p[axis] = -inset[axis]; p[b] = sign_b * half[b]; p[c] = sign_c * inset[c]
				q[axis] = -inset[axis]; q[b] = sign_b * inset[b]; q[c] = sign_c * half[c]
				var r := q
				var t := p
				r[axis] = inset[axis]
				t[axis] = inset[axis]
				var normal := Vector3.ZERO
				normal[b] = sign_b; normal[c] = sign_c
				_quad(out,p,q,r,t,normal.normalized())
	for x: float in [-1,1]:
		for y: float in [-1,1]:
			for z: float in [-1,1]:
				var signs := Vector3(x,y,z)
				var p := inset * signs
				var q := p
				var r := p
				p.x = half.x*x
				q.y = half.y*y
				r.z = half.z*z
				_tri(out,p,q,r,signs.normalized())
	var mesh := out.commit()
	_cache[key] = mesh
	return mesh

static func _quad(m: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3) -> void:
	_tri(m,a,b,c,n)
	_tri(m,a,c,d,n)

static func _tri(m: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,n: Vector3) -> void:
	var vertices := PackedVector3Array([a,c,b]) if (b-a).cross(c-a).dot(n) > 0 else PackedVector3Array([a,b,c])
	for p in vertices:
		m.set_normal(n)
		m.add_vertex(p)
