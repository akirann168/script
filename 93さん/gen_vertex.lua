require("Vec3")
local V = Vec3
local gv = obj.getvalue
local palettes = {
	{0x3db6b7,0xca6b5f,0xf9f3ee,0x1c1109},
	{0xf9f3ee,0xb63d40,0x8b7b67,0x1c1108},
	{0x1a1406,0xad4d32,0x3b5e5b,0xdcd9d7},
	{0x390b22,0xa0103e,0xf89c34,0xfde2bb,0x6ca5a4}
}
function Inout(x) return -(math.cos(math.pi*2*x)-1)*0.5 end
function Smoothstep(x) return x*x*(3-2*x) end
function Clamp(x) return (x<=0 and 0) or (x>=1 and 1) or x end
function Clamp_vec3(v) return {Clamp(v[1]),Clamp(v[2]),Clamp(v[3])} end
function Linear(t,a,b,A,B) return Clamp((t-a)/(b-a)) * (B-A)+A end
function Linear0(t,a,b,A,B) return ((t-a)/(b-a)) * (B-A)+A end
function Easeio(t,a,b,A,B) local v = Clamp((t-a)/(b-a)); return v*v*(3-2*v) * (B-A)+A end
function Lerp(t,a,b) return a + (b-a)*t end
function Lerp_vec3(t,a,b) return {Lerp(t,a[1],b[1]),Lerp(t,a[2],b[2]),Lerp(t,a[3],b[3])} end
function Lerp_vec4(t,a,b) return {Lerp(t,a[1],b[1]),Lerp(t,a[2],b[2]),Lerp(t,a[3],b[3]),Lerp(t,a[4],b[4])} end
function Lerp_t(t,a,b)
	local ret = {}
	for i=1,#a do
		ret[i] = (b[i]-a[i]) * t + a[i]
	end
	return ret
end
function split(str, del)
	del = del or "[,/:]"
	local p,nrep = str:gsub("%s*"..del.."%s*", "")
	return { str:match((("%s*(.-)%s*"..del.."%s*"):rep(nrep).."(.*)")) }
end

function Shuffle_tbl(tbl,seed)
	local count = #tbl
	math.randomseed(seed or 0)
	local j
	for i = count,2,-1 do
		j = math.random(i)
		tbl[i], tbl[j] = tbl[j], tbl[i]
	end
	return tbl
end

-- t,delayは0~1の範囲
-- iにループカウンター(0スタート),numはループ数(num-1)
function Sequence(t,delay,i,num)
	if (delay == 0) then return t end
  	if (t < 0) then t,i = -t,num-i end
	return Clamp(t*(1+delay*num) - delay*i)
end

function to_luminance(rgb,cnt)
	return Clamp(0.29891*rgb[1]*cnt + 0.58662*rgb[2]*cnt + 0.11447*rgb[3]*cnt)
end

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

--//////////////////////////////////////////////////////////////////////////////

-- local gen_vertex = require("gen_vertex")
-- gen_vertex:init(xn,yn,rep) 			-- 分割数設定して
-- gen_vertex:Get_rgb()				-- 頂点カラーをとって
-- gen_vertex:Gen_v_index(front,top,side)	-- face用の頂点indexを作成

-- gen_vertex:Plane(rep_scl,width,height)		-- モデルを生成
-- gen_vertex:Torus(rep_scl,radius,radius2) 		-- モデルを生成(二つ以上必要)
-- gen_vertex:Morph_model(t,mod_a,mod_b) 	-- モデルモーフして描画用の頂点生成

-- gen_vertex:Deform_noise() 			-- 頂点変位エフェクタ
-- gen_vertex:Deform_twist() 			-- 頂点変位エフェクタ
-- gen_vertex:Deform_color() 			-- 頂点変位エフェクタ


-- local shader = require("flat_shader")
-- Createlight()				-- ライトを作成
-- shader:init()				-- マテリアル設定
-- shader:Draw_face()				-- 描画

--//////////////////////////////////////////////////////////////////////////////


local gen_vertex = {}

-- モデルの初期設定 ============================================================

function gen_vertex:init(xn,yn,replicate,total_scale,rotatemode)
	-- 分割、複製数
	self[1] = xn
	self[2] = yn
	self[3] = replicate
	self.total_scale = total_scale or 1

	-- モデルの頂点を追加するフィールド
	self.model = {}

	-- 実際に描画する頂点データ
	self.vertex = {}

	-- 回転行列をmtxにセット
	local angle = {obj.rx,obj.ry,obj.rz}
	local mtx,Dmtx = Vec3.Setmtx(angle,rotatemode)
	self.mtx = mtx
	self.Dmtx = Dmtx
	self.angle = angle
	self.rotatemode = rotatemode
	self.is_rotated = false

	-- 相対座標の保存 (最後に加算)
	local oxyz = {obj.ox,obj.oy,obj.oz}

	-- アンカーは座標に変換して相対座標に含める
	-- obj.loadで復活してしまうのでその時に0にする方針
	local zoom = obj.getvalue("zoom")*0.01
	local cxyz = {-obj.cx*zoom, -obj.cy*zoom, -obj.cz}
	cxyz = Dmtx(cxyz,self.mtx)
	self.oxyz = V.add(oxyz,cxyz)

	-- デフォーム用のマップをここへ
	self.map = nil

	-- カメラデータをセット
	self.cam = Cameraparam()
end

--=============================================================================

-- 回転
function gen_vertex:Rotate()
	for i=1, #self.vertex do
		-- local v = V.Rotmtx(self.vertex[i],self.mtx)
		local v = self.Dmtx(self.vertex[i])
		self.vertex[i][1] = v[1]
		self.vertex[i][2] = v[2]
		self.vertex[i][3] = v[3]
	end
	self.is_rotated = true
end

-- 平面のRGBデータの作成 ========================================================
-- xn,yn はマイナスだと分割間隔(pixel)指定
function gen_vertex:Get_rgb(col,layer)
	local xn,yn,replicate = self[1],self[2],self[3]
	if xn==0 or yn==0 then return end
	--画像サイズと画像分割数はここで生成して再利用
	local W,H = obj.getpixel()
	if (layer) then
		obj.copybuffer("tmp","obj")
		obj.load("layer"..layer,true)
		W,H = obj.getpixel()
	end
	if (xn<0) then xn = math.max(1,math.floor(W/-xn)) end
	if (yn<0) then yn = math.max(1,math.floor(H/-yn)) end
	local dw,dh = (W-1)/xn,(H-1)/yn
	local N = 1/255
	local r,g,b,a,c,h,s,l
	local color = {}
	local v_color = {}
	local map = {}

	if (col) then
		-- 単色指定
		r,g,b = RGB(col)
		r,g,b = r*N,g*N,b*N
		a = 1
		for i=0,xn do
			color[i+1] = {}
			for j=0,yn do
				color[i+1][j+1] = {
					r,g,b,a,
					map={ [0]=0,0,0,0,0}
			}
				--map[i+1][j+1] = {[0]=0, h/359 ,s*0.01, (0.29891*r + 0.58662*g + 0.11447*b)*N, a*N }
			end
		end
	else
		-- 画像色取得
		for i=0,xn do
			color[i+1] = {}
			for j=0,yn do
				c,a = obj.getpixel(i*dw,j*dh,"col")
				r,g,b = RGB(c)
				h,s = HSV(c)
				l = (0.29891*r + 0.58662*g + 0.11447*b)*N
				-- 正規化しておく
				color[i+1][j+1] = {
					r*N ,g*N, b*N, a,
					map = {l,h/359,s*0.01,a,i/xn,j/yn}
				}
			end
		end

	end
	-- 頂点カラーはモデルの合成時に頂点に追加
	self.color = color

	-- 描画数を更新
	self[1] = xn
	self[2] = yn
	self.w = W
	self.h = H
	self.dw = dw
	self.dh = dh
	return color
end

-- fase用頂点インデックス生成、xn,yn,replicate が同じなら他のモデルでも流用 ========
function gen_vertex:Gen_v_index(front,top,side)
	local xn,yn,replicate = self[1],self[2],self[3]
	self.v_index = {}
	local zn = (xn+1)*(yn+1)
 if (front==1) then
	 for rep=0,replicate do
		 local Z = rep*(xn+1)*(yn+1) -- math.floor(i/(xn+1)*(yn+1))
		 for i=0,xn-1 do
			 local X = i*(yn+1)
			 for j=0,yn-1 do
				 local p0 = Z+X+j+1
				 local p1 = p0+yn+1
					 table.insert(self.v_index,{p0,p1,p1 + 1})
					 table.insert(self.v_index,{p0,p1 + 1,p0 + 1})
			 end
		 end
	 end
 end

 if (front==-1) then
	 for rep=0,replicate do
		 local Z = rep*(xn+1)*(yn+1)
		 for i=0,xn-1 do
			 local X = i*(yn+1)
			 for j=0,yn-1 do
				 local p0 = Z+X+j+1
				 local p1 = p0+yn+1
				 -- p2 = p1 + 1
				 -- p3 = p0 + 1
				 --if j%2==0 or i%2==0 then
				if obj.rand(0,1,i,X+j+1)==0 then
					 table.insert(self.v_index,{p0,p1,p1 + 1})
					 table.insert(self.v_index,{p0,p1 + 1,p0 + 1})
				else
					table.insert(self.v_index,{p0,p1,p0 + 1})
					table.insert(self.v_index,{p1,p1 + 1,p0 + 1})
				end

			 end
		 end
	 end
 end

 if (top==1)then
	 for rep=0,replicate-1 do
		 local Z = rep*zn + 1
		 for i=0,xn-1 do
			 local X = i*(yn+1)
			 for j=0,yn do
				--  p0 = Z+zn + X + j
				--  p1 = p0 + zn
				--  p2 = p1 + yn
				--  p3 = p0 - zn
				 table.insert(self.v_index,{
					 Z+zn + X    + j,
					 Z+zn + X+yn + j + 1,
					 Z    + X+yn + j + 1
				 })
				 table.insert(self.v_index,{
					 Z+zn + X    + j,
					 Z    + X+yn + j + 1,
					 Z    + X    + j
				 })
			 end
		 end
	 end
 end

 if (side==1) then
	 for rep=0,replicate-1 do
		 local Z = rep*zn + 1
		 for i=0,xn do
			 local X = i*(yn+1)
			 for j=0,yn-1 do
				 table.insert(self.v_index,{
					 Z+zn + X + j,
					 Z    + X + j,
					 Z    + X + j + 1
				 })
				 table.insert(self.v_index,{
					 Z+zn + X + j,
					 Z    + X + j + 1,
					 Z+zn + X + j + 1
				 })
			 end
		 end
	 end
 end
 --return self.v_index
end


-- モデル生成 ==================================================================
 -- 実行するとgen_vertex.model[i] に追加される
 -- rep_sclは複製した時のスケール影響度
 -- gen_vertex:Plane   (rep_scl,width ,height)
 -- gen_vertex:Disc    (rep_scl,radius,radius2)
 -- gen_vertex:Cylinder(rep_scl,radius,height)
 -- gen_vertex:Sphere  (rep_scl,radius,height)
 -- gen_vertex:Torus   (rep_scl,radius,radius2)

 function gen_vertex:Twist(twist)
	 local xn,yn,replicate = self[1],self[2],self[3]
	 twist = math.rad(twist)
	 local p = math.pi/xn
	 local t = math.pi/yn
	 local tmp = {}
	 for i=0,xn do
		 tmp[i+1] = {}
		 local cosp = math.cos(p*i + twist)
		 local sinp = math.sin(p*i + twist)
		 for j=0,yn do
			 local cost = math.cos(t*j + twist)
			 local sint = math.sin(t*j + twist)
			 tmp[i+1][j+1] = {cosp,sinp,cost,sint}
		 end
	 end
	 self.twister = tmp
 end

function gen_vertex:Plane(rep_scl,width,height,displace,disp_from,disp_offset)
	local xn,yn,replicate = self[1],self[2],self[3]
	width,height = width or self.w,height or self.h
	width,height = width/xn,height/yn
	displace,disp_from = displace or 0, disp_from or 1
	local ofs = (disp_offset or 0) * 0.5 - 0.5
	local pos = {}
	math.randomseed(1)
	for rep=0,replicate do
		pos[rep+1]={}

		-- z軸複製間隔は横幅を使用
		local z = (rep-replicate/2) * rep_scl
		for i=0,xn do
			pos[rep+1][i+1] = {}
			for j=0,yn do
				local map = {
					[0] = math.random(),
					to_luminance(self.color[i+1][j+1],1),
					self.color[i+1][j+1][4],
					i/xn,
					j/yn
				}
					pos[rep+1][i+1][j+1] = {
						(i-xn/2) * width,
						(j-yn/2) * height,
						z + (map[disp_from] + ofs) * displace
					}
			end
		end
	end
	if #self.model<10 then
  	table.insert(self.model, pos)
	end
	return pos
end

function gen_vertex:Disc(rep_scl,radius_o,radius_i,slice_from,slice_to,displace,disp_from,disp_offset)
	local xn,yn,replicate = self[1],self[2],self[3]
	if xn==0 or yn==0 then return end
	rep_scl = rep_scl or 0
	slice_from,slice_to = slice_from or 0,slice_to or (math.pi*2)
	displace,disp_from = displace or 0, disp_from or 1
	local ofs = (disp_offset or 0) * 0.5 - 0.5
	local pos = {}
	radius_i =  (radius_i or 0)
	for rep=0,replicate do
		pos[rep+1]={}
		local z = (rep - replicate/2) * rep_scl
		for i=0,xn do
			pos[rep+1][i+1]={}
			local ii = Linear(i,0,xn,slice_from,slice_to)
			local cosp = math.cos(ii + math.pi/2)
			local sinp = -math.sin(ii + math.pi/2)
			for j=0,yn do
				self.color[i+1][j+1].map[0] = math.random()
				local rad = Linear(j,0,yn,radius_i,radius_o)
				pos[rep+1][i+1][j+1]={cosp*rad, sinp*rad, z + (self.color[i+1][j+1].map[disp_from] + ofs) * displace}
			end
		end
	end
	if #self.model<10 then
  	table.insert(self.model, pos)
	end
	return pos
end


function gen_vertex:Cylinder(rep_scl,radius,height,twist,slice_from,slice_to, displace,disp_from,disp_offset)
	local xn,yn,replicate = self[1],self[2],self[3]
	if xn==0 or yn==0 then return end
	displace,disp_from = displace or 0, disp_from or 1
	local ofs = (disp_offset or 0) * 0.5 - 0.5
	rep_scl = rep_scl or 0

	slice_from,slice_to = slice_from or 0,slice_to or (math.pi*2)
	twist = math.rad(twist or 0)
	local t = math.pi*2/xn
	height = height or 100
	local pos = {}
	for rep=0,replicate do
		pos[rep+1]={}
		local r = radius + radius*rep_scl*rep
		for i=0,xn do
			pos[rep+1][i+1] = {}
			local ii = math.pi/2 + Linear(i,0,xn,slice_from,slice_to)
			-- local tw = t*i*twist
			-- local cost = math.cos(ii + tw)
			-- local sint = math.sin(ii + tw)
			for j=0,yn do
				local tw = (j-yn*0.5) * t * twist
				local cost = math.cos(ii + tw)
				local sint = math.sin(ii + tw)
				self.color[i+1][j+1].map[0] = math.random()
				local rd = r + (self.color[i+1][j+1].map[disp_from] + ofs) * displace
				pos[rep+1][i+1][j+1] = {
					cost * rd,
					(j-yn/2) * height/yn,
					sint * rd
				}
			end
		end
	end
	if #self.model<10 then
  	table.insert(self.model, pos)
	end
	return pos
end


function gen_vertex:Sphere(rep_scl,radius, s_from,s_to, s1_from,s1_to,twist,twist1,displace,disp_from,disp_offset)
	local xn,yn,replicate = self[1],self[2],self[3]
	if xn==0 or yn==0 then return end
	displace,disp_from = displace or 0, disp_from or 1
	local ofs = (disp_offset or 0) * 0.5 - 0.5
	rep_scl = rep_scl or 0

	s_from,s_to = s_from or 0,s_to or (math.pi*2)
	s1_from,s1_to = s1_from or 0,s1_to or (math.pi)
	twist,twist1 = twist or 0,twist1 or 0
	local tmp = {}
	local p = math.pi*2/xn
	local t = math.pi/yn
	for i=0,xn do
		tmp[i+1]={}
		-- local tw = (i-xn*0.5) * t * twist
		local ii = Linear(i,0,xn,s_from,s_to)
		local cosp = math.cos(ii)
		local sinp = math.sin(ii)
		for j=0,yn do
			-- local tw2 = (j-yn*0.5) * p * twist1
			local jj = Linear(j,0,yn,s1_from,s1_to)
			local sint = math.sin(jj)
			local x = sint * cosp
			local y = sint * sinp
			local cost = math.cos(jj)
			-- x,y 反転で法線を外へ
			tmp[i+1][j+1] = {-y,-cost,x}
		end
	end

	-- 複製とスケール
	local pos = {}
	for rep=0,replicate do
		pos[rep+1] = {}
		local r = radius + radius*rep_scl*rep
		for i=0,xn do
			pos[rep+1][i+1]={}
			for j=0,yn do
				self.color[i+1][j+1].map[0] = math.random()
				pos[rep+1][i+1][j+1] = V.scale(tmp[i+1][j+1],r + (self.color[i+1][j+1].map[disp_from] + ofs) * displace)
			end
		end
	end
	if #self.model<10 then
  	table.insert(self.model, pos)
	end
	return pos
end

function gen_vertex:Torus(rep_scl,radius,radius2,xx,yy,rot1,rot2, displace,disp_from,disp_offset)
	local xn,yn,replicate = self[1],self[2],self[3]
	if xn==0 or yn==0 then return end
	displace,disp_from = displace or 0, disp_from or 1
	local ofs = (disp_offset or 0) * 0.5 - 0.5
	rep_scl = rep_scl or 0

	slice_from,slice_to = slice_from or 0,slice_to or (math.pi*2)
	local t = math.pi*2/xn * (xx or 1)
	local p = math.pi*2/yn * (yy or 1)
	local rt = math.rad(rot1 or 0)
	local rp = math.rad(rot2 or 0)
	local cost,sint,cosp,sinp

	local tmp = {}
	for i=0,xn do
		tmp[i+1] = {}
		local sint = math.sin(t*i + math.pi/2 + rt)
		local cost = math.cos(t*i + math.pi/2 + rt)
		for j=0,yn do
			tmp[i+1][j+1] = {
				cost,sint,math.cos(p*j + rp),math.sin(p*j + rp)
			}
		end
	end

	-- 複製とスケール
	local pos = {}
	for rep=0,replicate do
		pos[rep+1]={}
		-- local R = radius2 + radius2*rep_scl*rep
		-- local r = radius
		local R = radius2
		local r = radius + radius*rep_scl*rep
		for i=0,xn do
			pos[rep+1][i+1]={}
			for j=0,yn do
				cost,sint = tmp[i+1][j+1][1],tmp[i+1][j+1][2]
				cosp,sinp = tmp[i+1][j+1][3],tmp[i+1][j+1][4]
				self.color[i+1][j+1].map[0] = math.random()
				local rm = r + (self.color[i+1][j+1].map[disp_from] + ofs) * displace
				pos[rep+1][i+1][j+1] = {
									cost*R + (-cosp*cost*rm),
									sint*R + (-cosp*sint*rm),
									sinp * rm
								}
			end
		end
	end
	if #self.model<10 then
  	table.insert(self.model, pos)
	end
	return pos
end

-- 直前のモデルのトランスフォーム=================================================
function gen_vertex:Transform_model(pos,rot,scl)
	local xn,yn,replicate = self[1],self[2],self[3]
	pos,rot,scl = pos or{0,0,0},rot or {0,0,0},scl or 1
	local mtx,Dmtx = V.Setmtx(rot,self.rotatemode)
	local v = table.remove(self.model,#self.model)
	local tmp = {}
	for rep=0,replicate do
		tmp[rep+1] = {}
		for i=0,xn do
			tmp[rep+1][i+1] = {}
			for j=0,yn do
				local p = {v[rep+1][i+1][j+1][1],v[rep+1][i+1][j+1][2],v[rep+1][i+1][j+1][3]}
				p = V.scale(p,scl)
				p = Dmtx(p)
				p = V.add(p,pos)
				tmp[rep+1][i+1][j+1] = {p[1],p[2],p[3],v[4],v[5],v[6],v[7]}
			end
		end
	end
	table.insert(self.model,tmp)
end

--==============================================================================
local noise = require("noise")
-- 直前に生成したモデル単体へのノイズエフェクター
function gen_vertex:Deform_noise_model(amount,scl,oct,lac,gain,evolution,wx,wy,wz)
	local xn,yn,replicate = self[1],self[2],self[3]
	scl,oct,lac,gain = scl or 1 ,oct or 0,lac or 2,gain or 0.25
	scl = scl * 0.001
	local ox,oy,oz = obj.x*scl,obj.y*scl,obj.z*scl
	wx,wy,wz = wx or 0,wy or 0,wz or 0
	wx,wy,wz = wx*obj.time + ox, wy*obj.time + oy, wz*obj.time + oz
	local et = (evolution or 0) * obj.time
	local pos = {}
	local tmp = table.remove(self.model,#self.model) --self.model[#self.model]
	for rep=0,replicate do
		pos[rep+1]={}
		for i=0,xn do
			pos[rep+1][i+1]={}
			for j=0,yn do
				local v = tmp[rep+1][i+1][j+1]
				local rv = V.Rotmtx(v,self.mtx)
				local x,y,z = rv[1]*scl,rv[2]*scl,rv[3]*scl --tmp[rep+1][i+1][j+1][1],tmp[rep+1][i+1][j+1][2],tmp[rep+1][i+1][j+1][3]
				local nx = noise.fbm(x+wx+16 		,y+wy+32+et ,z+wz+64 		,oct,lac,gain) * amount
				local ny = noise.fbm(x+wx+64 		,y+wy+16 		,z+wz+32+et ,oct,lac,gain) * amount
				local nz = noise.fbm(x+wx+32+et ,y+wy+64 		,z+wz+16 		,oct,lac,gain) * amount
				pos[rep+1][i+1][j+1]={v[1] + nx, v[2] + ny, v[3] + nz}
			end
		end
	end
	table.insert(self.model,pos)
end

--==============================================================================
-- モデルのモーフィング
-- {x,y,z,r,g,b,a}
function gen_vertex:Morph_model(time,pos_a,pos_b,delay,order,random,seed,fade)
	delay = delay or 0
	fade = fade or 0
	local pos = {}
	local model = {}
	local rep = #pos_a
	local xn  = #pos_a[1]
	local yn  = #pos_a[1][1]
	local total = xn*yn*rep
	random = random or 0
	local t=0
	local I,J,K = 1,1,1
	-- map = {l, h/359, s*0.01, a, i/xn, j/yn }
	local sq = function(time,delay,i,j,k,rep,xn,yn,order) return Sequence(time,delay,self.color[j][k].map[order-3]*10,10) end
	local Sq = ({
		[-1]= function(time,delay,i,j,k,rep,xn,yn) return Sequence(time,delay,obj.rand(1,total,3,i*xn*yn + j*yn + k)/total*10,10) end,
		[0] = function(time,delay,i,j,k,rep,xn,yn) return Sequence(time,delay,(k-1)/yn*10,(yn-1)/yn*10) end, -- 上から
		[1] = function(time,delay,i,j,k,rep,xn,yn) return Sequence(time,delay,(j-1)/xn*10,(xn-1)/xn*10) end, -- 左から
		[2] = function(time,delay,i,j,k,rep,xn,yn) return Sequence(time,delay,i-1,rep) end, -- 複製順
		[3] = function(time,delay,i,j,k,rep,xn,yn) return Sequence(time,delay,((i-1)*xn*yn + (j-1)*yn + k-1)/total*10,(rep*xn*yn-1)/total*10) end, -- 頂点毎
		[4] = sq,
		[5] = sq,
		[6] = sq,
		[7] = sq,
		[8] = sq,
		[9] = sq
	})[order]
	math.randomseed(seed or 1)
	for i=1,rep do
		model[i]={}
		for j=1,xn do
			model[i][j]={}
			local ii = (i-1)*xn*yn
			for k=1,yn do
				local index = #pos+1
				local jj = (j-1)*yn
				local t = Sq(time,delay,i,j,k,rep,xn,yn,order)
				-- モデルのモーフ
				local p = Lerp_vec3(t*t*(3-2*t),pos_a[i][j][k],pos_b[i][j][k])
				-- モーフ中ランダム移動
				local alpha = self.color[j][k][4]
				if random~=0 then
					local rnd0 = { (math.random()-0.5)*random, (math.random()-0.5)*random,(math.random()-0.5)*random }
					rnd = Lerp_vec3(t,rnd0,{ (math.random()-0.5)*random, (math.random()-0.5)*random,(math.random()-0.5)*random })
					p = Lerp_vec3( Inout(t) ,p, V.add(rnd,p) )
				end
				alpha = Lerp( fade , alpha, (1 - Inout(t)) * alpha )
				-- 回転は後回しにした
				-- p = V:Rot(p)
				-- 相対座標を加算
				pos[index] = V.add(p,self.oxyz)
				model[i][j][k] = p
				-- 頂点にカラーを追加
				pos[index][4] = self.color[j][k][1]
				pos[index][5] = self.color[j][k][2]
				pos[index][6] = self.color[j][k][3]
				pos[index][7] = alpha --self.color[j][k][4]
			end
		end
	end
	-- gen_vertex.vertex に頂点データ
	self.vertex = pos
	if #self.model<10 then
		table.insert(self.model,model)
	end
	return pos
end

function gen_vertex:Array_model()
	local pos = {}
	local p = self.model[#self.model]
	for i=1,#p do
		for j=1,#p[i] do
			for k=1,#p[i][j] do
				local index = #pos+1
				-- 相対座標を加算
				pos[index] = V.add(p[i][j][k],self.oxyz)
				-- 頂点にカラーを追加
				pos[index][4] = self.color[j][k][1]
				pos[index][5] = self.color[j][k][2]
				pos[index][6] = self.color[j][k][3]
				pos[index][7] = self.color[j][k][4]
			end
		end
	end
	self.vertex = pos
end

--==============================================================================
-- model全体,morph_modelの後で使う全体へのノイズエフェクター
-- ノイズの設定 Noise_init
function gen_vertex:Noise_init(scl,oct,lac,gain,evolution,wind,global,bias,clampvalue)
	-- scl = Linear(scl,0,10,1,0.0001)
	if (global==1) then
		if self.is_rotated==false then
			gen_vertex:Rotate()
		end
	end
	local clamp = ({
		[0] = function(x) return x end,
		[1] = function(x) return (x<=-1 and -1) or (x>=1 and 1) or x end
	})[clampvalue or 0]
	--setmetatable(bias  or {0,0,0},{__index={0,0,0}})
	if not tostring(scl):find("table:") then scl = {scl or 1,scl or 1,scl or 1} end
	if not tostring(bias):find("table:") then bias = {bias or 0,bias or 0,bias or 0} end
	scl = Vec3.scale(scl, 0.001)
	wind = Vec3.mul(wind,{-obj.time,obj.time,-obj.time})
	self.noise_init = {
		scl,
		oct or 2,
		lac or 2,
		gain or 0.25,
		(evolution or 0) * obj.time,
		wind,
		global,
		bias or {0,0,0},
		clamp
	}
end

-- ノイズで移動 Deform_noise
-- ノイズ値をgen_vertex.noiseに保存する
-- am_pos はテーブルで{x,y,z}個別に指定する
function gen_vertex:Deform_noise(am_pos, am_col, am_alp)
	--ノイズは設定無しでも動作する
	self.noise_init = self.noise_init or {0.005, 2, 2, 0.25,0,{0,0,0},1}
	local scl,oct,lac,gain,evo,wind,global,bias,clamp = unpack(self.noise_init)
	if not tostring(am_pos):find("table:") then am_pos = {am_pos,am_pos,am_pos} end
	local ox,oy,oz = obj.x*scl[1]*global, obj.y*scl[2]*global, obj.z*scl[3]*global
	local wx,wy,wz = (wind[1] + ox), (wind[2] + oy), (wind[3] + oz)
	self.noise = {}
	--if block then fbm = noise.block end
	for i=1,#self.vertex do
		local v = self.vertex[i]
		local x,y,z = v[1]*scl[1],v[2]*scl[2],v[3]*scl[3]
		local nx = clamp(noise.fbm(x+wx+16 			 ,y+wy+32+evo*0 ,z+wz+64-evo  ,oct,lac,gain)  + bias[1])
		local ny = clamp(noise.fbm(x+wx+64-evo*0 ,y+wy+16 		 ,z+wz+32+evo 	,oct,lac,gain)  + bias[2])
		local nz = clamp(noise.fbm(x+wx+32+evo*0 ,y+wy+64-evo*0 ,z+wz+16-evo  ,oct,lac,gain)  + bias[3])
		self.vertex[i] = {
			v[1] + nx*am_pos[1], v[2] + ny*am_pos[2], v[3] + nz*am_pos[3],
			Clamp(v[4] + nx*am_col) ,Clamp(v[5] + ny*am_col) ,Clamp(v[6] + nz*am_col) ,
			v[7] * Linear( am_alp, 0, 1, 1, Clamp( nz*am_alp + 1/(0.01+am_alp) ) )
		}
		self.noise[i]  = {nx,ny,nz}
	end
end

--==============================================================================
-- 頂点全体のねじりエフェクター
-- 複数掛けできる
function gen_vertex:Deform_twist(tx,ty,tz,scl,time,fixed)
	-- 周期を100pixel 基準にする
	local freq = (math.pi/360 * scl + obj.time * math.rad(time)) * 0.01
	fixed = fixed or 0
	local ox,oy,oz = (obj.x+self.oxyz[1])*fixed,(obj.y+self.oxyz[2])*fixed,(obj.z+self.oxyz[3])*fixed
	for i=1, #self.vertex do
		local v = self.vertex[i]
		local x,y,z = v[1],v[2],v[3]
		local cosx,sinx = math.cos((tx*(x-ox)) * freq), math.sin((tx*(x-ox)) * freq)
		local cosy,siny = math.cos((ty*(y-oy)) * freq), math.sin((ty*(y-oy)) * freq)
		local cosz,sinz = math.cos((tz*(z-oz)) * freq), math.sin((tz*(z-oz)) * freq)
		x,y = (x*cosz - y*sinz),(x*sinz + y*cosz) -- z軸
		z,x = (z*cosy - x*siny),(z*siny + x*cosy) -- y軸
		y,z = (y*cosx - z*sinx),(y*sinx + z*cosx) -- x軸
		self.vertex[i] = {x,y,z,v[4],v[5],v[6],v[7]}
	end
end

--==============================================================================
-- 押し分けエフェクター
-- locationに押し分け基準になる座標を入れる

local function Sphiricalfield(p,a,radius,strength,attract)
	local ap  = {p[1]-a[1],p[2]-a[2],p[3]-a[3]}
	local len = math.sqrt(ap[1]*ap[1] + ap[2]*ap[2] + ap[3]*ap[3])
	if (len <= 1e-6) then len = 1e-6 end
	if (attract~=1 and len<radius) or (attract==1 and len>radius) then
		local n = {ap[1]/len, ap[2]/len, ap[3]/len}
		local push = (radius - len) * strength
		push = math.max(push,-len)
		local pv = {n[1]*push,n[2]*push,n[3]*push}
		return {p[1]+pv[1],p[2]+pv[2],p[3]+pv[3]}, 1-(len/radius)
	else
		--範囲外は何もせずpをそのまま返す
		return {p[1],p[2],p[3]},0
	end
end

-- colorは正規化したべクターrgb
function gen_vertex:Deform_pushapart(location,radius,strength,attract,alpha_strength,color,color_strength)
	location,radius = location or {{0,0,0}}, radius or 200
	for i=1,#location do
		location[i] = V.sub(location[i], V.add(self.oxyz,{obj.x,obj.y,obj.z} ))
	end
	strength,attract = strength or 1,attract or 0
	alpha_strength = alpha_strength or 0
	color = color or {1,1,1}
	color_strength = color_strength or 0
	for i=1,#self.vertex do
		local l,ll = 0,0
		local v = self.vertex[i]
		local p = {v[1],v[2],v[3]}
		for j=1,#location do
			p,l = Sphiricalfield(p,location[j],radius,strength,attract)
			ll = (ll<l and l) or ll
		end
		local rgb = V.lerp( Clamp(ll*color_strength) , {v[4],v[5],v[6]}, color)
		self.vertex[i] = {
			p[1],p[2],p[3],
			rgb[1],rgb[2],rgb[3],
			Clamp( Lerp(alpha_strength,v[7], v[7]*(1-ll) ) )
		}
	end
end

--==============================================================================
-- カラーエフェクター
-- direcdtion,funcはテーブルで設定
-- func
function gen_vertex:Deform_color(drection,map)
	local meta_dir,meta_map = {0,0,0}, {3,3,3,4}
	drection = drection or meta_dir
	map = map or meta_map
	setmetatable(drection,{__index = meta_d})
	setmetatable(map,{__index = meta_map})
	for i=1, #self.vertex do
		local v = self.vertex[i]
		local H_,S_,V_ = HSV(RGB(v[4]*255,v[5]*255,v[6]*255))
		local l = (0.29891*v[4] + 0.58662*v[5] + 0.11447*v[6])
		local list = {[0]=0,H_/360, S_*0.01,l-0.5, v[7] , (v.depth or 0),(v.depthd or 0)}
		self.vertex[i] = {
			v[1] + list[map[1]] * drection[1],
			v[2] + list[map[2]] * drection[2],
			v[3] + list[map[3]] * drection[3],
			v[4],v[5],v[6],
			v[7] * list[map[4]]
		}
	end
end

-- ============================================================================
-- デプスエフェクタ
local function Cameradepth(p,focalpoint,focusmode,startfade,vanish,near_startfade,near_vanish,cam)
		local d 	= (focusmode) and (cam.l+focalpoint) or (1024+focalpoint)
		local plane = V.scale(cam.n,d)
		local pv    = {p[1]+obj.x-cam.x, p[2]+obj.y-cam.y, p[3]+obj.z-cam.z}
		local distance = V.dot(V.sub(pv,plane),cam.n)
		if (distance<0) then
	        startfade,vanish = near_startfade,near_vanish
	  end
		local depth = math.abs(distance)-startfade
		depth = depth<0 and 0 or depth
		depth = depth>vanish and vanish or depth
		return depth/vanish, distance/vanish
end

function gen_vertex:Depth(focalpoint,focusmode,startfade,vanish,near_startfade,near_vanish)
	focalpoint = focalpoint or 0
	startfade,vanish = startfade or 500,vanish or 2000
	near_startfade,near_vanish = near_startfade or (startfade),near_vanish or (vanish)
	for i=1,#self.vertex do
		local p = self.vertex[i]
		local depth,dist = Cameradepth(p,focalpoint,focusmode,startfade,vanish,near_startfade,near_vanish,self.cam)
		self.vertex[i][7] = p[7] -- * (1-depth)
		self.vertex[i].depth = depth
		self.vertex[i].depthd = dist
	end
end


--==============================================================================
function gen_vertex:make_normal()
	local norm = {}
	for i=1,#self.v_index do
		local a = self.vertex[i][1]
		local b = self.vertex[i][2]
		local c = self.vertex[i][3]
	  norm [i] = V.normalize(V.cross(V.sub(b,a),V.sub(c,b)))
	end
 self.normal = f_norm
end

function Draw_face(v0,v1,v2)
 	obj.drawpoly(
	v0[1],v0[2],v0[3],
	v0[1],v0[2],v0[3],
	v1[1],v1[2],v1[3],
	v2[1],v2[2],v2[3],
	0,0, 0,0, 0,0, 0,0, 1
	)
end

function Draw_face(v0,v1,v2)
	if v0[7]==0 then return end
	obj.putpixel(0,0,RGB(v0[4]*255,v0[5]*255,v0[6]*255),v0[7])
 	obj.drawpoly(
	v0[1],v0[2],v0[3],
	v0[1],v0[2],v0[3],
	v1[1],v1[2],v1[3],
	v2[1],v2[2],v2[3],
	0,0, 0,0, 0,0, 0,0, 1
	)
end
--===============================================================================
function RGBtoHSV(r,g,b)
	local max = r > g and r or g
	max = max > b and max or b
	local min = r < g and r or g
	min = min < b and min or b
	local h = max - min
		if (h > 0) then
			if (max == r) then
				h = (g - b) / h
				if (h < 0) then
					h = h + 6
				end
			elseif (max == g) then
				h = 2 + (b - r) / h
			else
				h = 4 + (r - g) / h
			end
		end
	h = h/6
	local s = (max - min)
	if (max ~= 0) then
		s = s/max
	end
	return h,s,max
end

--=============================================================================
function Orbit(t,p0,p1)
	local k = 1-t
	return {
		( p0[1]*3*k*k + (p1[1]*3*k + t) * t ) * t,
		( p0[2]*3*k*k + (p1[2]*3*k + t) * t ) * t,
		( p0[3]*3*k*k + (p1[3]*3*k + t) * t ) * t
	}
end

-- 二次ベジェ p1は制御点
function Quad_bezier(t,p0,p1,p2)
	local k = (1-t)
	return {
		p0[1]*(k*k) + p1[1]*(2*t*k) + p2[1]*(t*t),
		p0[2]*(k*k) + p1[2]*(2*t*k) + p2[2]*(t*t),
		p0[3]*(k*k) + p1[3]*(2*t*k) + p2[3]*(t*t)
	}
end

-- 三次ベジェ p1,p2は制御点
function Cubic_bezier(t,p0,p1,p2,p3)
	local k = (1-t)
	return {
		p0[1]*(k*k*k) + p1[1]*(3*t*k*k) + p2[1]*(3*t*t*k) + p3[1]*(t*t*t),
		p0[2]*(k*k*k) + p1[2]*(3*t*k*k) + p2[2]*(3*t*t*k) + p3[2]*(t*t*t),
		p0[3]*(k*k*k) + p1[3]*(3*t*k*k) + p2[3]*(3*t*t*k) + p3[3]*(t*t*t)
	}
end


-- ド・カステリョのスプライン
function Decasteljau(t,p1,p2,p3,p4)
    local p12 = Lerp_vec3(t,p1,p2)
    local p23 = Lerp_vec3(t,p2,p3)
    local p34 = Lerp_vec3(t,p3,p4)
    local p1223 = Lerp_vec3(t,p12,p23)
    local p2334 = Lerp_vec3(t,p23,p34)
    return Lerp_vec3(t,p1223,p2334)
end

-- 頂点数は n*3+1
-- local prog = 1
-- local p = {p0,p1,p2,p3,...}
-- obj.setoption("billboard",3)
-- for k=1,#p/3 do
-- 	for i=0,100*prog do
-- 		local v = Cubic_bezier(i*0.01,p[k*3-2],p[k*3-1],p[k*3],p[k*3+1])
-- 		obj.draw(v[1],v[2],v[3],.5)
-- 	end
-- end


function Spline_cn(t,p0,p1,radius)
	local C = V.cross(p0,p1)
	local P = V.normalize(C)
	P = V.scale(P,radius)
	return Cubic_bezier(t,p0,V.add(p0,P),V.add(p1,P),p1),C
end


function Interpolation3(t,a,b,c,d)
	return { obj.interpolation(t,a[1],a[2],a[3],b[1],b[2],b[3],c[1],c[2],c[3],d[1],d[2],d[3]) }
end

function Interpolation2(t,a,b,c,d)
	return { obj.interpolation(t,a[1],a[2],b[1],b[2],c[1],c[2],d[1],d[2]) }
end

return gen_vertex
