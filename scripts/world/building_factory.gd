extends RefCounted
class_name BuildingFactory

const SHELL_COLORS: Array[Color] = [Color("537588"),Color("945642"),Color("d6bfa0"),Color("604e66"),Color("8e8467"),Color("f2dbb5")]
const GLASS_COLORS: Array[Color] = [Color("244357"),Color("364853"),Color("43575e"),Color("302e48"),Color("39494b"),Color("316776")]
const ACCENTS = [Color("a2d9e0"),Color("eca446"),Color("52756f"),Color("f36883"),Color("953f31"),Color("22b3ae")]

# A single shared shader. Window spacing comes from local coordinates in metres.
# Vertex alpha encodes the facade type. Trim and roof meshes have zero alpha.
static func city_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
uniform float night = 0.0;
varying vec3 local;
varying vec3 face_axis;
varying vec2 lot;
void vertex() {
	local = VERTEX;
	face_axis = abs(NORMAL);
	lot = MODEL_MATRIX[3].xz;
}
void fragment() {
	vec3 base = COLOR.rgb;
	float kind = round(COLOR.a*10.0);
	vec3 n = face_axis;
	float u = n.x > n.z ? local.z : local.x;
	ROUGHNESS = 0.77;
	if (kind > 0.5 && kind < 7.0 && max(n.x,n.z)>n.y && local.y>3.2) {
		bool tower = kind == 1.0;
		bool shed = kind == 2.0;
		vec2 grid = vec2(u/(tower?1.65:3.2)+0.5,(local.y-3.2)/3.2);
		vec2 cell = abs(fract(grid)-0.5);
		float rnd = fract(sin(dot(floor(grid)+lot,vec2(12.9898,78.233)))*43758.5453);
		vec2 span = tower ? vec2(0.46,0.42) : vec2(0.31,0.29);
		if (shed) {
			base *= 0.87 + 0.12*smoothstep(0.2,0.3,fract(u*2.0));
			span = vec2(0.46,0.14);
		}
		if (cell.x < span.x && cell.y < span.y) {
			base = mix(vec3(0.022,0.052,0.078), vec3(0.16,0.32,0.39),rnd*0.54+0.32);
			if (cell.x<0.017 || cell.y>span.y-0.035) {base*=0.32;}
			else if (rnd>0.69) {EMISSION = night*vec3(1.0,0.64,0.29)*(rnd-0.37);}
			ROUGHNESS = 0.24;
		}
	}
	if (kind>8.5) { EMISSION = COLOR.rgb*night*2.0; }
	ALBEDO = base;
}
"""
	mat.shader = shader
	return mat

static func create_building(width:float,depth:float,floors:int,style:int,seed:int,shared_material:ShaderMaterial=null) -> StaticBody3D:
	var k := posmod(style,6)
	var h := 3.2*maxi(1,floors)+0.4
	var wall := SHELL_COLORS[k].lightened(posmod(seed,7)*0.035)
	var glass := GLASS_COLORS[k]
	var trim:Color = ACCENTS[k]
	if k==3 and seed%2==0:
		trim = Color("41e2cc")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st,Vector3(0,h/2-0.06,0),Vector3(width,h+0.12,depth),wall,k+1)
	var front := -depth/2
	_add_box(st,Vector3(0,h,0),Vector3(width+0.44,0.32,depth+0.44),wall.lightened(0.23))
	var bays := maxi(2,int(width/4.5))
	var step := width/bays
	for i in range(bays):
		var x := -width/2+(i+0.5)*step
		var door := i==bays/2
		var pane := step*0.78 if k!=2 and k!=4 else 1.65
		_add_box(st,Vector3(x,1.44,front-0.08),Vector3(pane,2.72 if door else 1.94,0.17),glass)
		_add_box(st,Vector3(x,1.48,front-0.18),Vector3(0.09,2.48,0.05),wall)
		if k==1:
			for j in range(5):
				_add_box(st,Vector3(x,0.55+j*0.4,front-0.2),Vector3(pane,0.06,0.05),wall)
	if k==0 or k==3 or k==5:
		_add_box(st,Vector3(0,3.05,front-0.76),Vector3(width,0.23,1.65),trim,9)
	if k==0:
		for s in [-1,1]:
			_add_box(st,Vector3(s*(width/2-0.25),h/2,front-0.18),Vector3(0.43,h,0.46),wall.lightened(0.26))
		_add_box(st,Vector3(0,h+1.8,0),Vector3(width*0.72,3.6,depth*0.65),glass)
		_add_box(st,Vector3(0,h+3.6,0),Vector3(width*0.74,0.28,depth*0.67),trim,9)
	elif k==2 or k==4:
		# Stepped eaves with a narrow ridge and a masonry chimney.
		for i in range(5):
			_add_box(st,Vector3(0,h+0.21+i*0.43,0),Vector3(width+0.75,0.46,depth*(1.0-i*0.19)+0.7),trim)
		_add_box(st,Vector3(width*0.28,h+1.5,0),Vector3(1,3.2,1),wall)
	elif k==3:
		_add_box(st,Vector3(width*0.41,h*0.6,front-0.6),Vector3(1.12,h*0.64,1.2),trim,9)
		for i in range(4):
			_add_box(st,Vector3(width*0.41,h*(0.38+i*0.14),front-1.23),Vector3(0.76,0.23,0.12),glass)
	elif k==5:
		for i in range(1,floors):
			_add_box(st,Vector3(0,3.2*i+0.4,front-0.62),Vector3(width,0.2,1.5),wall.lightened(0.2))
			_add_box(st,Vector3(0,3.2*i+1,front-1.32),Vector3(width,0.8,0.09),trim)
	else:
		for i in range(3):
			_add_box(st,Vector3(0,h+0.41,depth*(i-1)*0.26),Vector3(width*0.83,0.78,1.6),glass)
	var building := StaticBody3D.new()
	building.name = "Building_%d" % seed
	building.set_meta("floors",floors)
	building.set_meta("style",k)
	var visual := MeshInstance3D.new()
	visual.name = "DetailedFacade"
	visual.mesh = st.commit()
	visual.material_override = city_material() if shared_material == null else shared_material
	visual.visibility_range_end = 650 if floors>6 else 385
	visual.visibility_range_end_margin = 20
	building.add_child(visual)
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width,h+0.12,depth)
	collision.shape = box
	collision.position.y = h/2-0.06
	building.add_child(collision)
	return building


static func _add_box(st:SurfaceTool,p:Vector3,size:Vector3,c:Color,tag:int=0) -> void:
	# Explicit normals keep all six faces flat without a mesh-wide pass.
	c.a = tag/10.0
	for n:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]:
		var u := Vector3.RIGHT if n.x==0 else Vector3.BACK
		var v := n.cross(u)
		st.set_normal(n)
		st.set_color(c)
		for offset in [n-u-v,n-u+v,n+u+v,n-u-v,n+u+v,n+u-v]:
			st.add_vertex(p+size*offset*0.5)
