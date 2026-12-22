extends RefCounted
## Permanent, island-local trunk bases shared by the tree meshes and the mover.
## The two arrays keep their seed order. The leaves are intentionally not solid.
const HARBOR: Array[Vector2] = [Vector2(-5.1, -2.03), Vector2(5.52, 1.51),
	Vector2(-3.92, 2.94), Vector2(4.6, 3.16), Vector2(-4.76, 2.16)]
const COAST: Array[Vector2] = [Vector2(-13.5, 0.0), Vector2(-14.6, 2.1), Vector2(-11.1, 5.2),
	Vector2(-10.2, 6.7), Vector2(-7.3, 10.1), Vector2(-6.3, 11.6),
	Vector2(3.2, 11.8), Vector2(4.6, 12.35), Vector2(6.1, 13.95),
	Vector2(8.7, 15.6), Vector2(13.45, 14.45), Vector2(15.1, 5.9)]
