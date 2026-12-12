require("Vec3")
local V = Vec3
--require("rikky_module")
local function Clamp(x) return (x<=0 and 0) or (x>=1 and 1) or x end
local function Clampm(x,min,max) return (x<=min and min) or (x>=max and max) or x end
local function Clamp_vec3(v) return {Clamp(v[1]),Clamp(v[2]),Clamp(v[3])} end
local function Linear(t,a,b,A,B) return Clamp((t-a)/(b-a)) * (B-A)+A end
local function Linear0(t,a,b,A,B) return ((t-a)/(b-a)) * (B-A)+A end
local function Lerp(t,a,b) return a + (b-a)*t end
local function Lerp_vec3(t,a,b) return {Lerp(t,a[1],b[1]),Lerp(t,a[2],b[2]),Lerp(t,a[3],b[3])} end
local function Lerp_vec4(t,a,b) return {Lerp(t,a[1],b[1]),Lerp(t,a[2],b[2]),Lerp(t,a[3],b[3]),Lerp(t,a[4],b[4])} end
local function Lerp_vecn(t,a,b)
	local tmp={}
	for i=1,#a do
		tmp[i] = Lerp(t,a[i],b[i])
	end
	return tmp
end
local function is_tbl(t) return tostring(t):find("table:") end
opr = {
	__add = function(a,b)
		if not is_tbl(b) then
			return V.add(a,{b,b,b})
		end
		return V.add(a,b)
	end,

	__sub = function(a,b)
		if not is_tbl(b) then
			return V.sub(a,{b,b,b})
		end
		return V.sub(a,b)
	end,
	__mul = function(a,b)
		if not is_tbl(b) then
			return V.mul(a,{b,b,b})
		end
		return V.mul(a,b)
	end
}

local gv = obj.getvalue
function Gl(l)
	l = ("layer"..l)
	return {
		gv(l..".x"),gv(l..".y"),gv(l..".z")
		-- ,gv(l..".rx"),gv(l..".ry"),gv(l..".rz")
		-- ,gv(l..".zoom"),gv(l..".alpha"),gv(l..".aspect")
	}
end

local function Colorize(col,mode,amount,seed)
	local h,s,v = HSV(col)
	math.randomseed(seed or 0)
	if mode == 0 then
		return HSV(h + obj.rand(-1,1,seed,1)*30,s,v)
	elseif mode == 1 then
		return HSV(h + obj.rand(-1,1,seed,1)*60,s,v)
	elseif mode == 2 then
		return
	elseif mode == 3 then
	elseif mode == 4 then
	end
end

-- colを正規化 + 強度
function Col_vec3(col,strength)
	return V.scale({RGB(col)},(strength or 1)/255)
end

-- colをHSVで調整してから正規化
function Col_vec3hsv(col,strength,h,s,v)
	local H0,S0,V0 = HSV(col)
	H0 = H0 + h
	S0 = Clampm(S0* s,0,100)
	V0 = Clampm(V0* v,0,100)
	local colnew = HSV(H0,S0,V0)
	return V.scale({RGB(colnew)},(strength or 1)/255)
end

-- ライトの作成 任意のレイヤーで実行 (omni)
-- 個別オブジェクトなら個別オブジェクト分ライトが生成される
function Createlight(pos,col,intensity,radius,falloff_dist,outer_angle,inner_angle)
	if not LightObject then LightObject = {} end
	if not col then col = obj.getpixel(0,0) end
	intensity = intensity or 1
	pos = pos or {obj.x+obj.ox, obj.y+obj.oy, obj.z+obj.oz}
	local rgb = Clamp_vec3( V.scale({ RGB(col) }, 1/255 * intensity) )
	radius = radius or 1
	falloff_dist = falloff_dist or 1000
	falloff_dist = radius + falloff_dist
	outer_angle = (outer_angle or 180) / 180 --math.cos(math.rad(outer_angle or 180))
	inner_angle = math.min( outer_angle, (inner_angle or 0) / 180 )
	local i = obj.index+1
	if (i==1) then
		light_tmp = {}
	end
	light_tmp[i] = {}
	light_tmp[i].rgb = rgb
	light_tmp[i].pos = pos
	light_tmp[i].intensity = intensity
	light_tmp[i].radius = radius
	light_tmp[i].falloff_dist = falloff_dist
	light_tmp[i].outer_angle = outer_angle
	light_tmp[i].inner_angle = inner_angle
	if i==obj.num then
		LightObject[obj.layer] = light_tmp
		light_tmp = nil
	end
end

function Visiblelight(dist, zoom, fade, density, target_layer)
	obj.setoption("billboard",3)
	local V = Vec3
	dist = dist or 50 -- 長さ%
	zoom = zoom or 10 -- 拡大率
	fade = fade or 5	-- 減衰強度
	density = density or 50 -- 描画数
	local vc = {-obj.x-obj.ox,-obj.y-obj.oy,-obj.z-obj.oz}
	if (target_layer) then
		vc = V.sub(Gl(target_layer),{obj.x+obj.ox,obj.y+obj.oy,obj.z+obj.oz})
	end
	local deg = math.pi*180
	local norm,l =  V.normalize(vc)
	l = l * dist * 0.01
	density = math.max(density,1)
	for i=0,density-1 do
		local v  = V.scale(norm,i/density * l)
		local zm = i/density
		local alp =  1/math.exp(zm * fade)
		if alp < 0.001 then break end
		obj.draw(v[1],v[2],v[3], 1 + zm*zoom , alp )
	end
	obj.setoption("billboard",0)
end

-- カメラデータ
function Cameraparam()
	local cam = obj.getoption("camera_param")
	cam.pos = {cam.x,cam.y,cam.z}
	cam.tgt = {cam.tx,cam.ty,cam.tz}
	cam.v = V.sub(cam.tgt,cam.pos)
	cam.l = V.length(cam.v)
	if cam.l==0 then
		cam.n = {0,0,-1}
	else
		cam.n = V.scale( cam.v, 1/cam.l )
	end
	return cam
end

-- 初期情報削除
local function Delete_param()
		obj.rx,obj.ry,obj.rz = 0,0,0
		obj.ox,obj.oy,obj.oz = 0,0,0
		obj.cx,obj.cy,obj.cz = 0,0,0
end


-- ////////////////////////////////////////////////////////////////////////////
-- ////////////////////////////////////////////////////////////////////////////

local shader = {}

-- フェースの初期設定、ループの外で実行する
-- マテリアルカラーは頂点から引っ張ってくるのでここでは指定しない

function shader:init(startfade,vanish,ambient_col,diff_strength,spec_strength,shininess,emissive,is_rikkymod)
	local cam = Cameraparam()
	self.cam = cam
	self.startfade = startfade or 50
	self.vanish = vanish or 200
	self.vanish = self.startfade + self.vanish
	self.ambi_col = ambient_col or {0.01,0.01,0.01}
	self.diff_strength = diff_strength or 0.5
	self.spec_strength = spec_strength or 1
	self.shininess = shininess or 4
	LightObject = LightObject or {}
	local light_array = {}
	for k,v in pairs(LightObject) do
		if obj.getvalue("layer"..k..".x") then
			for i=1,#v do
				table.insert(light_array,v[i])
			end
		else
			LightObject[k]=nil
		end
	end
	self.light_array = light_array
	self.light_num = #light_array

	-- rikky_module.materialdraw用 ----------------------------------------------
	-- local init = {
	-- 	emissive = {R = 0, G = 0, B = 0},
	-- 	specular = {R = 128, G = 128, B = 128, shininess = 2000},
	-- 	-- ambientは0 ~ 100
	-- 	ambient =  {R = ambient_col[1]*100, G = ambient_col[2]*100, B = ambient_col[3]*100}
	-- }
	-- local n = 1
	-- for k,v in pairs(LightObject) do
	-- 	-- 個別オブジェクトの場合でも一つだけ使う
	-- 	local light = v[1]
	-- 	-- ライトオブジェクトのカラー
	-- 	init["light"..n] = {R = light.rgb[1]*255,G = light.rgb[2]*255,B = light.rgb[3]*255}
	-- 	-- ライト位置はライトオブジェクトの基準座標を使う
	-- 	init["position"..n] = {object = "L"..k }
	-- 	if (n==4) then break end
	-- 	n = n + 1
	-- end
	-- init.light_num = n
	-- rikky_module.materialdraw_init(init)
	-- self.is_rikkymod = is_rikkymod
	------------------------------------------------------------------------------
end


-- ============================================================================
-- 頂点を受け取って法線を作成
function shader:Face_norm(a,b,c)
	local maxlen = math.max(V.lensq(b,a),V.lensq(c,b),V.lensq(a,c))^0.5
	self.maxlen = maxlen
	self.alpha = 0
	-- 頂点距離フェード
	if (self.maxlen < self.vanish) then
		self.alpha = Linear(maxlen,self.startfade,self.vanish,1,0) ^ 2
	end
	-- 面法線
	self.normal = V.normalize(V.cross(V.sub(b,a),V.sub(c,b)))
	-- 面重心座標
	self.center = {(a[1]+b[1]+c[1])/3, (a[2]+b[2]+c[2])/3, (a[3]+b[3]+c[3])/3}
	self.center = V.add(self.center,{obj.x,obj.y,obj.z})
	-- カメラの面方向視線ベクトル
	self.eye = V.normalize( V.sub(self.center, self.cam.pos ))
	-- 面法線とカメラベクトルの内積
	-- カメラ側に面が向いていればあれば0以上
	self.coscam = V.dot(self.eye,self.normal)
end

-- shader本体 =================================================================
-- ディフューズカラーの計算 戻り値にrgb
-- ライトの数だけ実行する
function shader:Diffuse(face_rgb,light)
	-- ライト方向ベクトル、面とライトの距離
	local light_vec,light_distance = V.normalize(V.sub(self.center,light.pos))
	--[[
		local function Dist_p_line(p,a,b)
			local ab,ap = V.sub(b,a), V.sub(p,a)
			local len = V.length(ab)
			if (len < 1e-08 ) then return V.length(ap) end
			return V.length( V.cross(ab,ap) ) / len
		end
		-- 半径はライトの距離で増加
		-- ライトターゲットの位置で最大にする(ターゲットはライト側で設定)
		radius = Clamp(light_distance / target_distance) * radius

		-- 強度は半径とlight > target の線距離を使う
		Dist_p_line()
	]]

	-- ライトの距離で減衰
	local falloff = Linear(light_distance,light.radius,light.falloff_dist,1,0)^2

	-- 面法線とライト方向ベクトルの内積
	-- 面がライトを向いていれば0以上
	local coslight = V.dot(light_vec,self.normal)

	-- カメラとライトの間に面があれば0にする
	local obstacle = (self.coscam * coslight) > 0 and 1 or 0

	-- specularで再利用するためにfaceに入れ込む
	-- self.light_distance = light_distance
	self.falloff = falloff --* obstacle
	self.light_vec = light_vec

	if (self.diff_strength * light.intensity * falloff * obstacle <=0) then
		return {0,0,0}
	end

	-- 裏側でも表示するので絶対値
	local v = math.abs( coslight )
	-- スポットライトのアングルの範囲に限定
	v = v * Linear(v,0,1,light.inner_angle,light.outer_angle)

	-- 強度パラメータをすべて乗算
	v = v * falloff * obstacle * self.diff_strength

	--ディフューズカラーは facecolor * lightcolor * v
	local diffuse_color = V.scale(V.mul(face_rgb,light.rgb),v)

	return diffuse_color
end

-- ============================================================================
-- スペキュラの計算 戻り値にrgb
-- ライトの数だけ実行する
function shader:Specular(face_rgb,light)

	if (light.intensity * self.falloff * self.spec_strength <= 0) then
		return {0,0,0}
	end

	-- 面法線とライトベクトルの反射
	local r = V.reflect(self.light_vec,self.normal)

	-- カメラと反射ベクトルの内積
	-- 0 ~ 1 の範囲に限定
	local v = Clamp(-V.dot(self.eye,r))
	v = math.pow(v,self.shininess) * self.falloff * self.spec_strength

	-- 乗算+加算
	-- local specular_color = V.scale(V.mul(face_rgb,light.rgb),v)

	-- 加算のみ
	local specular_color = V.scale(light.rgb,v)

	return Clamp_vec3(specular_color)
end

-- ============================================================================
-- スペキュラの計算(ハーフベクトル) 戻り値にrgb
-- ライトの数だけ実行する
function shader:Specular_hv(face_rgb,light)
	if (light.intensity * self.falloff * self.spec_strength <= 0) then
		return {0,0,0}
	end

	-- 視線と面法線のハーフベクトル
	local hv = V.scale( V.add(self.eye,self.normal), 0.5 )

	-- 面法線とハーフベクトルの内積
	-- 0 ~ 1 の範囲に限定
	local v = Clamp(V.dot(self.normal,hv))
	v = math.pow(v,self.shininess) * self.falloff * self.spec_strength

	local specular_color = V.scale(light.rgb,v)

	return Clamp_vec3(specular_color)
end

-- ============================================================================
-- diffuse,specularの戻り値を全て加算
function shader:Phong(face_rgb)
	-- if self.alpha==0 then return {0,0,0,0} end
	if self.light_num==0 then return face_rgb,self.alpha end
	local rgb = {0,0,0}
	for i=1,self.light_num do
		local light = self.light_array[i]
		local diff_col = self:Diffuse(face_rgb,light)
		rgb = V.add(rgb,diff_col)
		local spec_col = self:Specular(face_rgb,light)
		rgb = V.add(rgb,spec_col)
	end
	local ambient = V.mul(face_rgb,self.ambi_col)
	return Clamp_vec3(V.add(rgb,ambient)),self.alpha
end


-- ============================================================================
-- 面を描画
-- 事前に Createlight(), shader:init() が実行されている必要がある
function shader:Drawface(v0,v1,v2,normcolor)
	-- 透明だったら元の色だけ返して終了
	if v0[7]*v1[7]*v2[7]==0 then return {v0[4],v0[5],v0[6],v0[7]} end

	-- 初めに元の色で塗る
	--obj.load("figure","四角形",0,1)
	self:Face_norm(v0,v1,v2)
	local face_rgb = {v0[4],v0[5],v0[6]}
	obj.pixeloption("type","rgb")
	if (normcolor) then
		face_rgb = self.normal
		obj.putpixel(0,0,face_rgb[1]*255,face_rgb[2]*255,face_rgb[3]*255,255)
	else
		obj.putpixel(0,0,v0[4]*255,v0[5]*255,v0[6]*255,255)
	end
	local rgb,a = {v0[4],v0[5],v0[6]},v0[7]
	if (self.light_num>0) then
		if self.alpha==0 then return {rgb[1],rgb[2],rgb[3],a} end
		rgb,a = self:Phong(face_rgb)
		obj.putpixel(0,0,rgb[1]*255,rgb[2]*255,rgb[3]*255,a*v0[7]*255)
	else
		obj.putpixel(0,0,v0[4]*255,v0[5]*255,v0[6]*255,v0[7]*255)
	end
	rgb[4] = a
	Delete_param()
 	obj.drawpoly(
	v0[1],v0[2],v0[3],
	v0[1],v0[2],v0[3],
	v1[1],v1[2],v1[3],
	v2[1],v2[2],v2[3],
	0,0, 0,0, 0,0, 0,0, a
	)

	return rgb
end

function shader:Drawface0(v0,v1,v2)
	obj.pixeloption("type","rgb")
	if v0[7]*v1[7]*v2[7]==0 then return {v0[4],v0[5],v0[6],v0[7]} end
	local maxlen = math.max(V.lensq(v1,v0),V.lensq(v2,v1),V.lensq(v0,v2))^0.5
	self.alpha = 0
	if (maxlen < self.vanish) then
		self.alpha = v0[7] * Linear(maxlen,self.startfade,self.vanish,1,0) ^ 2
	end
	if self.alpha==0 then return {v0[4],v0[5],v0[6],v0[7]} end
	obj.putpixel(0,0,v0[4]*255,v0[5]*255,v0[6]*255,v0[7]*255*self.alpha)
	Delete_param()
	obj.drawpoly(
	v0[1],v0[2],v0[3],
	v0[1],v0[2],v0[3],
	v1[1],v1[2],v1[3],
	v2[1],v2[2],v2[3]
	--,0,0, 0,0, 1,1, 0,1, alpha
	)
end

function shader:DrawfaceR(v0,v1,v2)
	-- obj.putpixel(0,0,RGB(v0[4]*255,v0[5]*255,v0[6]*255),v0[7])
	Delete_param()
	rikky_module.materialdraw(
	v0[1],v0[2],v0[3],
	v0[1],v0[2],v0[3],
	v1[1],v1[2],v1[3],
	v2[1],v2[2],v2[3],
	0,0, 0,0, 0,0, 0,0, v0[7]
	)
end

function DF(v0,v1,v2)
	obj.drawpoly(
	v0[1],v0[2],v0[3],
	v0[1],v0[2],v0[3],
	v1[1],v1[2],v1[3],
	v2[1],v2[2],v2[3],
	0,0, 0,0, 0,0, 0,0, 1
	)
end


function shader:Drawline_init(st,va,st_n,va_n)
	st,va,st_n,va_n = st or 1000, va or 2000,st_n or 1 ,va_n or 0
	st_n = math.min(st,st_n)
	va_n = math.max(0,math.min(st_n-1,va_n))
	self.line_st = st
	self.line_va  = va
	self.line_st_n = st_n
	self.line_va_n = va_n
	obj.pixeloption("type","rgb")
end

function shader:Drawline(p0,p1,width,alp, st, va, st_n, va_n,  ofs)
	if (alp*width==0) then return 0,p1 end
	local cam = self.cam
	ofs = ofs or 0
	local vc = V.sub(p1,p0)
	local len = V.length(vc)
	if len>(st+va) then return 0,p1 end
	if len<(va_n) then return 0,p1 end
	local fd = Linear(len,st,st+va,1,0)*Linear(len,st_n,va_n,1,0)
	alp = alp*fd
	local n = V.cross( vc,{cam.x-p0[1], cam.y-p0[2], cam.z-p0[3]} )
	local l = V.length(n)
	local nx,ny,nz = (n[1]/l)*width*.5*fd, (n[2]/l)*width*.5*fd ,(n[3]/l)*width*.5*fd
	local v0,v1 = p0,p1
	if (ofs<0) then
		v1 = Lerp_vec3(Clamp(ofs+1),p0,p1)
	elseif (ofs>0) then
		v0 = Lerp_vec3(Clamp(ofs),p0,p1)
	end
	-- if col and (col<1) then
	obj.putpixel(0,0,p0[4]*255,p0[5]*255,p0[6]*255,p0[7]*255*alp)
	obj.putpixel(1,0,p1[4]*255,p1[5]*255,p1[6]*255,p1[7]*255*alp)
	obj.putpixel(1,1,p1[4]*255,p1[5]*255,p1[6]*255,p1[7]*255*alp)
	obj.putpixel(0,1,p0[4]*255,p0[5]*255,p0[6]*255,p0[7]*255*alp)
		obj.drawpoly(
		v0[1]-nx,v0[2]-ny,v0[3]-ny,
		v1[1]-nx,v1[2]-ny,v1[3]-ny,
		v1[1]+nx,v1[2]+ny,v1[3]+ny,
		v0[1]+nx,v0[2]+ny,v0[3]+ny
		-- ,0,0,1,0,1,1,0,1,math.min(1,alp)
	)
	-- else
	-- 	if col then obj.putpixel(0,0,col,1) end
	-- 	obj.drawpoly(
	-- 		p0[1]-nx,p0[2]-ny,p0[3]-nz,
	-- 		p1[1]-nx,p1[2]-ny,p1[3]-nz,
	-- 		p1[1]+nx,p1[2]+ny,p1[3]+nz,
	-- 		p0[1]+nx,p0[2]+ny,p0[3]+nz,
	-- 		0,0,0,0,0,0,0,0,math.min(1,alp)
	-- 	)
	-- end
	return 1,p1
end

return shader
