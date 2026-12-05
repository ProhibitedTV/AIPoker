extends RefCounted
## Shared, deterministic microstructure. No downloads, extra lights or render passes.
static var textures := {}

static func apply(mat: StandardMaterial3D, kind: String) -> StandardMaterial3D:
	if not textures.has(kind):
		var grain := Image.create(256,256,false,Image.FORMAT_RGB8)
		var relief := Image.create(256,256,false,Image.FORMAT_RGB8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7041
		for y in range(256):
			var brush := rng.randf_range(-0.045,0.045)
			for x in range(256):
				var noise := rng.randf_range(-1.0,1.0)
				var weave := sin(x*PI*0.5)*sin(y*PI*0.5)
				var value := 0.90 + brush + noise*0.025
				if kind == "rubber":
					value = 0.92 + noise*0.045
				elif kind == "cloth":
					value = 0.89 + weave*0.035 + noise*0.035
				grain.set_pixel(x,y,Color(value,value,value))
				var height := 0.5 + (brush*2.0 + noise*0.035 if kind == "metal" else weave*0.12+noise*0.10)
				relief.set_pixel(x,y,Color(height,height,height))
		relief.bump_map_to_normal_map(1.4 if kind == "metal" else 0.7)
		grain.generate_mipmaps()
		relief.generate_mipmaps()
		textures[kind] = [ImageTexture.create_from_image(grain),ImageTexture.create_from_image(relief)]
	mat.albedo_texture = textures[kind][0]
	mat.normal_enabled = true
	mat.normal_texture = textures[kind][1]
	mat.normal_scale = 0.32 if kind == "metal" else 0.48
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * (7.0 if kind == "metal" else 12.0)
	return mat
