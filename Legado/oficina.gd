extends RefCounted
# Geometria agrupada por material, sem texturas externas.
var batches = {}
var mats = {}
var box_mesh = BoxMesh.new()
var tubes = {}

const BLACK="141429"
const DARK="282439"
const STEEL="665e7b"
const BONE="ffda9d"
const CYAN="!62f6ef"
const RED="!ff4939"

func part(mesh,at,size,col,rot=Basis.IDENTITY):
	if not batches.has(col):
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[col]=st
	batches[col].append_from(mesh,0,Transform3D(rot.scaled_local(size),at))

func box(at,size,col,ang=0.0):
	part(box_mesh,at,size,col,Basis(Vector3.RIGHT,ang))

func rod(a,b,r,col,end=1.0,n=8):
	var key=str(end,"/",n)
	if not tubes.has(key):
		var mesh=CylinderMesh.new()
		mesh.radial_segments=n
		mesh.rings=0
		mesh.height=1
		mesh.top_radius=end
		mesh.bottom_radius=1
		tubes[key]=mesh
	var dir=b-a
	var rot=Basis(Quaternion(Vector3.UP,dir.normalized()))
	part(tubes[key],(a+b)*0.5,Vector3(r,dir.length(),r),col,rot)

func flush(parent,title):
	var group=Node3D.new()
	parent.add_child(group)
	group.name=title
	for col in batches:
		if not mats.has(col):
			var mat=StandardMaterial3D.new()
			mat.albedo_color=Color(col.trim_prefix("!"))
			mat.roughness=0.86
			if col.begins_with("!"):
				mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			mats[col]=mat
		var m=MeshInstance3D.new()
		m.mesh=batches[col].commit()
		m.material_override=mats[col]
		group.add_child(m)
	batches.clear()
	return group

func bike(root,enemy):
	var body="233b89" if enemy else "af2025"
	var hi=CYAN if enemy else RED
	var plate="b8c2d4" if enemy else "7c7180"
	var bike_root=Node3D.new()
	root.add_child(bike_root)
	bike_root.name="Rival" if enemy else "Piloto"
	for n in ["Moto","Corpo","Elmo"]:
		var pivot=Node3D.new()
		bike_root.add_child(pivot)
		pivot.name=n
	rod(Vector3(0,0,0.36),Vector3(0,0,-3.48),0.067,STEEL,0.61)
	rod(Vector3(0,0,-0.08),Vector3(0,0,-0.52),0.28,plate,0.39)
	rod(Vector3(0,0,-0.1),Vector3(0,0,-0.16),0.29,BLACK,0.94)
	for j in 6:
		rod(Vector3(0,0,-0.6-j*0.46),Vector3(0,0,-0.8-j*0.46),0.069,hi)
	rod(Vector3(0,0,-3.36),Vector3(0,0,-4.36),0.144,"!fff6cb",0,5)
	var lance=flush(bike_root,"Lanca")
	lance.position=Vector3(-0.51,1.24,-0.82)
	return bike_root

