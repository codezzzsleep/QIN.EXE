class_name FieldAssets
extends RefCounted
## Original reusable meshes, built in metres, with vertex colours and shared materials.
static var cache: Dictionary={}
static var solid: StandardMaterial3D
static var parts: Array=[]
static var grain: ImageTexture

static func grain_texture() -> ImageTexture:
	if grain!=null:return grain
	var pixels:=Image.create(128,128,false,Image.FORMAT_RGB8)
	var rng:=RandomNumberGenerator.new();rng.seed=731
	for y in range(128):
		for x in range(128):
			var value:=rng.randf_range(.83,1.0);pixels.set_pixel(x,y,Color(value,value,value))
	grain=ImageTexture.create_from_image(pixels);return grain

static func material() -> StandardMaterial3D:
	if solid==null:
		solid=StandardMaterial3D.new();solid.vertex_color_use_as_albedo=true
		solid.vertex_color_is_srgb=false;solid.roughness=.88;solid.metallic=.02
	return solid

static func mesh(id: String) -> ArrayMesh:
	if cache.has(id):return cache[id]
	parts=[]
	match id:
		"soldier":soldier()
		"worker":worker("builders")
		"medic":worker("medicine")
		"porter":worker("ropes")
		"leg":leg()
		"wagon":wagon()
		"ship":ship(true)
		"skiff":ship(false)
		"wheel":wheel()
		"horse":horse()
		"horse_leg":horse_leg()
		"sack":sack()
		"tent":tent()
		"tower":tower()
		"stone":stone()
		"tree":tree()
		"grass":grass()
		"crate":crate()
		"well":well()
		"banner":banner()
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for item in parts:
		var shape: PrimitiveMesh=item[0];var transform: Transform3D=item[1];var color: Color=item[2]
		var arrays: Array=shape.get_mesh_arrays()
		var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():indices=PackedInt32Array(range(vertices.size()))
		for index in indices:
			st.set_color(color);st.set_normal((transform.basis.inverse().transposed()*normals[index]).normalized())
			st.add_vertex(transform*vertices[index])
	st.index();var built:=st.commit();built.surface_set_material(0,material());cache[id]=built
	parts=[];return built

static func add(shape: PrimitiveMesh,at: Vector3,color: Color,rotation: Vector3=Vector3.ZERO,scale: Vector3=Vector3.ONE) -> void:
	parts.append([shape,Transform3D(Basis.from_euler(rotation).scaled(scale),at),color])
static func box(at: Vector3,size: Vector3,color: Color,rotation: Vector3=Vector3.ZERO) -> void:
	var shape:=BoxMesh.new();shape.size=size;add(shape,at,color,rotation)
static func ellipsoid(at: Vector3,size: Vector3,color: Color) -> void:
	var shape:=SphereMesh.new();shape.radius=.5;shape.height=1;shape.radial_segments=12;shape.rings=6;add(shape,at,color,Vector3.ZERO,size)
static func cylinder(at: Vector3,radius: float,height: float,color: Color,rotation: Vector3=Vector3.ZERO,top: float=-1) -> void:
	var shape:=CylinderMesh.new();shape.top_radius=radius if top<0 else top;shape.bottom_radius=radius;shape.height=height;shape.radial_segments=12;add(shape,at,color,rotation)
static func beam(a: Vector3,b: Vector3,width: float,color: Color) -> void:
	var shape:=CylinderMesh.new();shape.top_radius=width;shape.bottom_radius=width;shape.height=a.distance_to(b);shape.radial_segments=6
	var up: Vector3=(b-a).normalized();var right: Vector3=Vector3.FORWARD.cross(up).normalized()
	if right.length_squared()<.1:right=Vector3.RIGHT
	var basis:=Basis(right,up,right.cross(up).normalized())
	parts.append([shape,Transform3D(basis,(a+b)*.5),color])

static func soldier() -> void:
	var armor:=Color("#333b3a");var bronze:=Color("#a58c58");var cloth:=Color("#5b302a");var skin:=Color("#bc9173")
	box(Vector3(0,1.07,0),Vector3(.43,.52,.28),armor)
	box(Vector3(0,.82,0),Vector3(.48,.16,.33),cloth)
	for x in [-1,1]:
		ellipsoid(Vector3(x*.25,1.18,0),Vector3(.18,.24,.3),armor)
		beam(Vector3(x*.28,1.1,0),Vector3(x*.32,.82,-.08),.065,armor)
		ellipsoid(Vector3(x*.32,.8,-.08),Vector3(.1,.12,.1),skin)
		box(Vector3(x*.14,.7,0),Vector3(.17,.27,.32),armor,Vector3(0,0,-x*.08))
	for row in range(4):
		for col in range(4):box(Vector3(-.15+col*.1,.92+row*.09,-.15),Vector3(.075,.06,.02),armor.lightened(.12 if (col+row)%2 else .03))
	cylinder(Vector3(0,1.38,0),.07,.12,skin)
	ellipsoid(Vector3(0,1.52,-.005),Vector3(.27,.33,.26),skin)
	ellipsoid(Vector3(0,1.65,.015),Vector3(.3,.2,.3),armor)
	box(Vector3(0,1.57,.12),Vector3(.26,.19,.07),armor)
	box(Vector3(0,1.73,.025),Vector3(.09,.09,.12),bronze)
	box(Vector3(0,1.54,-.135),Vector3(.16,.025,.015),Color("#35251e"))
	beam(Vector3(-.34,.75,-.12),Vector3(-.34,2.25,-.12),.018,Color("#6f4a2a"))
	var blade:=PrismMesh.new();blade.size=Vector3(.09,.22,.035);add(blade,Vector3(-.34,2.34,-.12),Color("#b4bab0"))
	box(Vector3(.38,1,-.1),Vector3(.09,.44,.32),armor,Vector3(0,.15,-.1))
	box(Vector3(.43,1,-.1),Vector3(.015,.37,.27),bronze.darkened(.3),Vector3(0,.15,-.1))
	box(Vector3(0,1.03,.19),Vector3(.39,.54,.035),cloth,Vector3(.13,0,0))

static func worker(kind: String) -> void:
	var cloth:=Color("#967958") if kind=="builders" else Color("#b7b39b") if kind=="medicine" else Color("#647969")
	box(Vector3(0,1,0),Vector3(.4,.55,.28),cloth)
	box(Vector3(0,.76,0),Vector3(.46,.14,.33),cloth.darkened(.15))
	for x in [-1,1]:
		beam(Vector3(x*.25,1.15,0),Vector3(x*.3,.8,-.08),.065,cloth)
		ellipsoid(Vector3(x*.3,.78,-.08),Vector3(.1,.12,.1),Color("#bc9173"))
	ellipsoid(Vector3(0,1.48,0),Vector3(.27,.32,.26),Color("#bc9173"))
	ellipsoid(Vector3(0,1.61,.01),Vector3(.31,.15,.29),cloth.darkened(.4))
	if kind=="builders":
		beam(Vector3(-.32,.75,-.1),Vector3(-.32,1.65,-.1),.025,Color("#6c5035"))
		box(Vector3(-.32,1.7,-.1),Vector3(.24,.16,.08),Color("#555c54"))
	elif kind=="medicine":
		box(Vector3(.35,.85,-.03),Vector3(.15,.25,.33),Color("#695139"))
		box(Vector3(.35,.99,-.03),Vector3(.09,.045,.22),Color("#9c8352"))
	else:
		var coil:=TorusMesh.new();coil.inner_radius=.09;coil.outer_radius=.15;coil.rings=10;coil.ring_segments=10
		add(coil,Vector3(.3,1.12,0),Color("#c5b387"),Vector3(PI/2,0,0))

static func leg() -> void:
	beam(Vector3.ZERO,Vector3(0,-.32,.025),.075,Color("#373c38"))
	beam(Vector3(0,-.32,.025),Vector3(0,-.56,-.02),.055,Color("#50422e"))
	box(Vector3(0,-.58,-.06),Vector3(.14,.12,.24),Color("#262b29"))

static func wagon() -> void:
	var wood:=Color("#735137");var cut:=Color("#ab8657");var iron:=Color("#303b39")
	box(Vector3(0,.56,0),Vector3(1.18,.12,1.9),wood)
	for i in range(9):box(Vector3(0,.64,-.84+i*.21),Vector3(1.14,.04,.175),cut.darkened(.1 if i%2 else .0))
	for z in [-.65,.65]:cylinder(Vector3(0,.43,z),.045,1.6,iron,Vector3(0,0,PI/2))
	for x in [-.59,.59]:
		for y in [.76,1.0]:box(Vector3(x,y,0),Vector3(.07,.1,2.02),cut)
		for z in [-.96,.96]:box(Vector3(x,.9,z),Vector3(.09,.64,.08),wood)
	for y in [.77,1.0]:box(Vector3(0,y,.97),Vector3(1.2,.09,.08),cut)
	for x in [-.45,.45]:box(Vector3(x,.63,-1.75),Vector3(.07,.08,1.85),cut,Vector3(-.05,0,0))
	beam(Vector3(-.55,.9,-.9),Vector3(.55,.9,-.9),.028,iron)

static func ship(sails: bool) -> void:
	var timber:=Color("#73543a");var edge:=Color("#a58a5c")
	for i in range(12):
		var z: float=-1.9+i*.34;var width: float=.25+sqrt(maxf(0,1-pow(z/2.15,2)))*1.25
		box(Vector3(0,.23,z),Vector3(width,.36,.35),timber)
		box(Vector3(0,.43,z),Vector3(width-.09,.05,.32),edge)
		for side in [-1,1]:box(Vector3(side*width*.48,.62,z),Vector3(.07,.35,.35),timber)
	beam(Vector3(0,.2,-2.2),Vector3(0,.9,-2.25),.06,edge)
	if not sails:return
	for z in [-.65,.75]:
		beam(Vector3(0,.45,z),Vector3(0,3.2,z),.035,Color("#5a4834"))
		box(Vector3(.53,2.15,z),Vector3(1.05,1.65,.035),Color("#d0ba8e"),Vector3(.02,0,.09))
		for y in [1.4,1.75,2.1,2.45,2.8]:beam(Vector3(.03,y,z),Vector3(1.04,y+.08,z),.018,Color("#88714a"))
		beam(Vector3(0,3,z),Vector3(-.65,.7,z-.9),.009,Color("#bda776"))
	box(Vector3(0,.66,1.35),Vector3(.85,.43,.7),timber)

static func wheel() -> void:
	var ring:=TorusMesh.new();ring.inner_radius=.27;ring.outer_radius=.36;ring.rings=12;ring.ring_segments=12
	add(ring,Vector3.ZERO,Color("#423d32"),Vector3(0,0,PI/2))
	cylinder(Vector3.ZERO,.1,.15,Color("#554936"),Vector3(0,0,PI/2))
	for i in range(8):
		var angle: float=i*TAU/8
		beam(Vector3.ZERO,Vector3(0,cos(angle)*.31,sin(angle)*.31),.022,Color("#a18050"))

static func horse() -> void:
	var hide:=Color("#694733");var dark:=Color("#2b2b27")
	ellipsoid(Vector3(0,.89,0),Vector3(.52,.68,1.15),hide)
	ellipsoid(Vector3(0,1.06,-.47),Vector3(.38,.57,.4),hide)
	beam(Vector3(0,1.03,-.45),Vector3(0,1.48,-.66),.15,hide)
	ellipsoid(Vector3(0,1.5,-.76),Vector3(.26,.32,.55),hide)
	for x in [-.09,.09]:
		var ear:=PrismMesh.new();ear.size=Vector3(.075,.2,.11);add(ear,Vector3(x,1.75,-.64),dark)
		ellipsoid(Vector3(x*1.5,1.57,-.8),Vector3(.025,.035,.025),dark)
	beam(Vector3(0,1.5,-.52),Vector3(0,1.12,-.28),.055,dark)
	beam(Vector3(0,1.05,.52),Vector3(0,.55,.77),.04,dark)
	box(Vector3(0,1.17,0),Vector3(.56,.08,.65),Color("#3c3027"))
	for z in [-.24,.24]:beam(Vector3(-.29,1.17,z),Vector3(.29,1.17,z),.025,Color("#bfac7d"))

static func horse_leg() -> void:
	beam(Vector3.ZERO,Vector3(0,-.32,.06),.055,Color("#624331"))
	beam(Vector3(0,-.32,.06),Vector3(0,-.67,-.02),.035,Color("#45392c"))
	box(Vector3(0,-.7,-.055),Vector3(.1,.11,.14),Color("#242826"))

static func sack() -> void:
	ellipsoid(Vector3(0,.22,0),Vector3(.4,.4,.62),Color("#c7ad78"))
	cylinder(Vector3(0,.35,-.23),.07,.16,Color("#c7ad78"),Vector3(.45,0,0),.035)
	beam(Vector3(-.18,.26,0),Vector3(.18,.26,0),.014,Color("#766747"))
	beam(Vector3(0,.405,-.24),Vector3(.075,.42,-.23),.016,Color("#64573c"))

static func tent() -> void:
	var cloth:=Color("#bca27b");var timber:=Color("#6c5035")
	var roof:=PrismMesh.new();roof.size=Vector3(2.6,1.1,3.2);add(roof,Vector3(0,1.6,0),cloth)
	for x in [-1.1,1.1]:box(Vector3(x,.7,0),Vector3(.06,1.6,2.9),cloth.darkened(.12))
	for z in [-1.35,1.35]:
		beam(Vector3(0,0,z),Vector3(0,2.15,z),.045,timber)
		for x in [-1.5,1.5]:beam(Vector3(0,1.9,z),Vector3(x,0,z*1.3),.013,Color("#675a3d"))
	box(Vector3(0,.6,1.46),Vector3(2.2,1.2,.04),cloth.darkened(.08))

static func tower() -> void:
	var stone_color:=Color("#7e8072");var timber:=Color("#6d5236")
	box(Vector3(0,.85,0),Vector3(1.3,1.7,1.3),stone_color)
	box(Vector3(0,1.8,0),Vector3(1.6,.2,1.6),timber)
	for x in [-.63,.63]:
		for z in [-.63,.63]:beam(Vector3(x,1.85,z),Vector3(x,2.75,z),.05,timber)
	var roof:=PrismMesh.new();roof.size=Vector3(2,.65,2);add(roof,Vector3(0,2.9,0),Color("#454f4b"))
	for z in [-.67,.67]:box(Vector3(0,2.1,z),Vector3(1.45,.35,.08),timber)

static func stone() -> void:
	var shape:=SphereMesh.new();shape.radius=.5;shape.height=1;shape.radial_segments=7;shape.rings=3;add(shape,Vector3.ZERO,Color("#938c73"),Vector3(.18,.6,.2),Vector3(1.2,.7,.9))
static func tree() -> void:
	cylinder(Vector3(0,.6,0),.1,1.2,Color("#5b4c32"),Vector3.ZERO,.055)
	for y in [.9,1.4,1.85]:cylinder(Vector3(0,y,0),.7-(y-.9)*.28,.8,Color("#4c6450"),Vector3.ZERO,0)
static func grass() -> void:
	for i in range(3):
		var leaf:=PrismMesh.new();leaf.size=Vector3(.075,.33,.025);add(leaf,Vector3(i*.06,.15,0),Color("#8b925f"),Vector3(0,i*.9,(i-1)*.22))
static func crate() -> void:
	box(Vector3(0,.28,0),Vector3(.6,.56,.6),Color("#8f6b45"))
	for z in [-.31,.31]:
		for y in [.1,.45]:box(Vector3(0,y,z),Vector3(.64,.07,.04),Color("#594b32"))
		box(Vector3(0,.28,z),Vector3(.055,.52,.04),Color("#594b32"),Vector3(0,0,.7))
static func well() -> void:
	var ring:=TorusMesh.new();ring.inner_radius=.42;ring.outer_radius=.62;ring.rings=12;ring.ring_segments=12;add(ring,Vector3(0,.2,0),Color("#928e78"))
	for x in [-.6,.6]:beam(Vector3(x,0,0),Vector3(x,1.7,0),.055,Color("#745638"))
	beam(Vector3(-.64,1.7,0),Vector3(.64,1.7,0),.045,Color("#745638"))
	beam(Vector3(0,1.7,0),Vector3(0,.6,0),.012,Color("#c3b48b"))
static func banner() -> void:
	beam(Vector3.ZERO,Vector3(0,2.2,0),.025,Color("#715337"))
	box(Vector3(.35,1.83,0),Vector3(.65,.62,.025),Color("#263c3a"))
	box(Vector3(.35,2.12,-.02),Vector3(.65,.035,.035),Color("#c5ac72"))
