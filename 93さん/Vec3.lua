
-- 引数の a,b,v はvector、xは数値、nは正規化したvector
-- normalize(v)は二つ目の戻り値にlength(v)を返す
local eps	= 1e-08
--============================================================================
Vec2 = {}

Vec2.sub	= function(a,b) return {a[1]-b[1],a[2]-b[2]} end
Vec2.add	= function(a,b) return {a[1]+b[1],a[2]+b[2]} end
Vec2.scale	= function(v,x) return {v[1]*x,v[2]*x} end
Vec2.mul	= function(a,b) return {a[1]*b[1],a[2]*b[2]} end
Vec2.unm	= function(v) return {-v[1], -v[2]} end
Vec2.div	= function(a,b) return {a[1]/b[1], a[2]/b[2]} end
Vec2.len	= function(v) return (v[1]*v[1]+v[2]*v[2]) end
Vec2.lensq	= function(a,b) return Vec2.len( Vec2.sub(a,b) ) end
Vec2.length	= function(v) return (v[1]*v[1]+v[2]*v[2])^.5 end
Vec2.normalize  = function(v) local l=Vec2.length(v); return {v[1]/l,v[2]/l},l end
Vec2.cross	= function(a,b) return  {-(b[2]-a[2]),b[1]-a[1]} end
Vec2.dot	= function(a,b) return (a[1]*b[1] + a[2]*b[2]) end
Vec2.lerp = function(t,a,b) return { a[1]+(b[1]-a[1])*t, a[2]+(b[2]-a[2])*t} end
Vec2.slide   	= function(v,n) return Vec2.add(v,Vec2.scale(n,-Vec2.dot(v,n))) end
Vec2.reflect 	= function(v,n)
	local d = 2*(v[1]*n[1] + v[2]*n[2])
	return {v[1]-n[1]*d,  v[2]-n[2]*d}
end

 --============================================================================
Vec3 = {}

Vec3.sub	= function(a,b) return {a[1]-b[1],a[2]-b[2],a[3]-b[3]} end
Vec3.add	= function(a,b) return {a[1]+b[1],a[2]+b[2],a[3]+b[3]} end
Vec3.scale	= function(v,x) return {v[1]*x,v[2]*x,v[3]*x} end
Vec3.mul	= function(a,b) return {a[1]*b[1],a[2]*b[2],a[3]*b[3]} end
Vec3.unm	= function(v) return {-v[1], -v[2], -v[3]} end
Vec3.div	= function(a,b) return {a[1]/b[1], a[2]/b[2], a[3]/b[3]} end
Vec3.len	= function(v) return (v[1]*v[1]+v[2]*v[2]+v[3]*v[3]) end
Vec3.lensq	= function(a,b) return Vec3.len( Vec3.sub(a,b) ) end
Vec3.length	= function(v) return (v[1]*v[1]+v[2]*v[2]+v[3]*v[3])^0.5 end
Vec3.normalize  = function(v) local l=math.max(eps,Vec3.length(v)); return {v[1]/l,v[2]/l,v[3]/l},l end
Vec3.cross	= function(a,b) return  {a[2]*b[3]-a[3]*b[2],a[3]*b[1]-a[1]*b[3],a[1]*b[2]-a[2]*b[1]} end
Vec3.dot	= function(a,b) return (a[1]*b[1] + a[2]*b[2] + a[3]*b[3]) end
Vec3.lerp = function(t,a,b) return { a[1]+(b[1]-a[1])*t, a[2]+(b[2]-a[2])*t, a[3]+(b[3]-a[3])*t } end
Vec3.slide   	= function(v,n) return Vec3.add( v,Vec3.scale(n,-Vec3.dot(v,n) ) ) end
Vec3.reflect 	= function(v,n) --return Vec3.add( v,Vec3.scale(n, -2 * Vec3.dot(v,n) ) ) end
	local d = 2*(v[1]*n[1] + v[2]*n[2] + v[3]*n[3])
	return {v[1]-n[1]*d,  v[2]-n[2]*d, v[3]-n[3]*d}
end

-- 点pと線abの距離
Vec3.dist_p_line = function(p,a,b)
	local V = Vec3
	local ab,ap = V.sub(b,a), V.sub(p,a)
	local len = V.length(ab)
	if (len < 1e-08 ) then return V.length(ap) end
	return V.length( V.cross(ab,ap) ) / len
end

-- 点pと線分abの距離
Vec3.dist_p_segment = function(p,a,b)
	local V = Vec3
	local ab = V.sub(b,a)
	local ap = V.sub(p,a)
	local bp = V.sub(p,b)
	if ( V.dot( ab,ap ) < eps ) then
		return V.length( ap )
	elseif (V.dot( ab, bp ) > eps ) then
		return V.length( bp )
	else
		local len = V.length(ab)
		if (len < 1e-08 ) then return V.length(ap) end
		return V.length( V.cross(ab,ap) ) / len
	end
end

-- 点pと線ab上の最近点とその距離
Vec3.pos_p_on_line = function(p,a,b)
	local V = Vec3
	local ab = V.sub(b,a)
	local ap = V.sub(p,a)
	local n = V.normalize(ab)
	local d = V.dot(n,ap)	--apベクトルとnの内積
	-- 最近点
	local ret = V.add( a,V.scale(n,d) ) -- a + n*d
	return ret, V.length( V.sub(ret,p) )
end

-- 点pと平面上の最近点
-- (p=点 a=平面上の任意の点 n=平面の法線 )
Vec3.pos_p_nearplane = function(p,a,n)
	local d = Vec3.dot( n, Vec3.sub(p,a) )
	return {p[1]-(n[1]*d), p[2]-(n[2]*d), p[3]-(n[3]*d)}
end


-- 単純な回転 ===================================================================
Vec3.cosx,Vec3.sinx = 1,0
Vec3.cosy,Vec3.siny = 1,0
Vec3.cosz,Vec3.sinz = 1,0

-- 先にVec3:Rotsetを実行して回転値をセット
function Vec3:Rotset(r)
	r = self.scale( (r or {obj.rx,obj.ry,obj.rz}), math.pi/180 )
	self.cosx,self.sinx = math.cos(r[1]),math.sin(r[1])
	self.cosy,self.siny = math.cos(r[2]),math.sin(r[2])
	self.cosz,self.sinz = math.cos(r[3]),math.sin(r[3])
end

-- 回転の実行
function Vec3:Rot(v)
	local x,y,z = v[1],v[2],v[3]
	x,y = (x*self.cosz - y*self.sinz),(x*self.sinz + y*self.cosz) -- z軸
	x,z = (z*self.siny + x*self.cosy),(z*self.cosy - x*self.siny) -- y軸
	y,z = (y*self.cosx - z*self.sinx),(y*self.sinx + z*self.cosx) -- x軸
	return {x,y,z}
end

-- x軸のみ
function Vec3:Rotx(v)
	return {
		v[1],
		v[2]*self.cosx - v[3]*self.sinx,
		v[2]*self.sinx + v[3]*self.cosx
	}
end

-- y軸のみ
function Vec3:Roty(v)
	return {
		v[3]*self.cosy - v[1]*self.siny,
		v[2],
		v[3]*self.siny + v[1]*self.cosy
	}
end

-- z軸のみ
function Vec3:Rotz(v)
	return {
		v[1]*self.cosz - v[2]*self.sinz,
		v[1]*self.sinz + v[2]*self.cosz,
		v[3]
	}
end

-- 単位ベクトル周り回転
function Vec3.Rotn(n,v,ang)
	local cos = math.cos(ang)
	local sin = math.sin(ang)
	return {
		v[1]*(n[1]*n[1]*(1-cos) + cos)      + v[2]*(n[1]*n[2]*(1-cos) - n[3]*sin) + v[3]*(n[3]*n[1]*(1-cos) - n[2]*sin),
		v[1]*(n[1]*n[2]*(1-cos) + n[3]*sin) + v[2]*(n[2]*n[2]*(1-cos) + cos)      + v[3]*(n[2]*n[3]*(1-cos) - n[1]*sin),
		v[1]*(n[3]*n[1]*(1-cos) - n[2]*sin) + v[2]*(n[2]*n[3]*(1-cos) + n[1]*sin) + v[3]*(n[3]*n[3]*(1-cos) + cos)
	}
end

-- φ = ph
-- θ = t
-- ψ = ps
-- ξ = xi
--v をロールph,ピッチth,ヨーpsで回転
function Vec3:Rotset_rpy(r)
	r = self.scale( (r or {obj.rz,obj.ry,obj.rx}), math.pi/180 )
	self.cosp,self.sinp = math.cos(r[1]),math.sin(r[1])
	self.cost,self.sint = math.cos(r[2]),math.sin(r[2])
	self.coss,self.sins = math.cos(r[3]),math.sin(r[3])
end

function Vec3:Rotrpy(v)
	local cosp,sinp = self.cosp,self.sinp
	local cost,sint = self.cost,self.sint
	local coss,sins = self.coss,self.sins
	return {
		v[1]*(cosp*cost) + v[2]*(cosp*sint*sins-sinp*coss) + v[3]*(cosp*sint*coss+sinp*sins),
		v[1]*(sinp*cost) + v[2]*(sinp*sint*sins+cosp*coss) + v[3]*(sinp*sint*coss-cosp*sins),
		v[1]*(-sint)     + v[2]*(cost*sins)                + v[3]*(cost*coss)
	}
end

-- 先にVec3:Rotsetを実行して回転値をセット
function Vec3.Rotset_(r)
	r = Vec3.scale( (r or {obj.rx,obj.ry,obj.rz}), math.pi/180 )
	local m = {}
	m.cosx,m.sinx = math.cos(r[1]),math.sin(r[1])
	m.cosy,m.siny = math.cos(r[2]),math.sin(r[2])
	m.cosz,m.sinz = math.cos(r[3]),math.sin(r[3])
	return m
end

-- 回転の実行
function Vec3.Rot_(v,m)
		v[1],v[2] = (v[1]*m.cosz - v[2]*m.sinz),(v[1]*m.sinz + v[2]*m.cosz) -- z軸
		v[1],v[3] = (v[3]*m.siny + v[1]*m.cosy),(v[3]*m.cosy - v[1]*m.siny) -- y軸
		v[2],v[3] = (v[2]*m.cosx - v[3]*m.sinx),(v[2]*m.sinx + v[3]*m.cosx) -- x軸
		return v
end
---------------------------------------------------------------------

-- 回転行列 戻り値に行列を内蔵した関数(引数に頂点を入れると回転後の頂点が返る)
function Vec3.Setmtx(ang,rotatemode)
	ang = ang or {obj.rx,obj.ry,obj.rz}

	if not (rotatemode) then
		-- Euler角αβγ(xyz)で回転
		ang = Vec3.scale(ang, math.pi/180 )
		local cosx,sinx = math.cos(ang[1]),math.sin(ang[1])
		local cosy,siny = math.cos(ang[2]),math.sin(ang[2])
		local cosz,sinz = math.cos(ang[3]),math.sin(ang[3])
		-- x>y>z順で回転させないと正しく動作しないので
		local m = {
			-- cosx*cosy*cosz-sinx*sinz, -cosx*cosy*sinz-sinx*cosz, cosx*siny,
			-- sinx*cosy*cosz+cosx*sinz, -sinx*cosy*sinz+cosx*cosz, sinx*siny,
			-- -siny*cosz, siny*sinz, cosy
		}
		local function f(v)
				v[1],v[2] = (v[1]*cosz - v[2]*sinz),(v[1]*sinz + v[2]*cosz) -- z軸
				v[1],v[3] = (v[3]*siny + v[1]*cosy),(v[3]*cosy - v[1]*siny) -- y軸
				v[2],v[3] = (v[2]*cosx - v[3]*sinx),(v[2]*sinx + v[3]*cosx) -- x軸
				return v
		end
		return m,f
	else
		-- ロール,ピッチ,ヨーφθψで回転
		ang = Vec3.scale( {ang[3],ang[2],ang[1]} , math.pi/180 )
		local cosp,sinp = math.cos(ang[1]),math.sin(ang[1])
		local cost,sint = math.cos(ang[2]),math.sin(ang[2])
		local coss,sins = math.cos(ang[3]),math.sin(ang[3])
		local m = {
			cosp*cost, cosp*sint*sins-sinp*coss, cosp*sint*coss+sinp*sins,
			sinp*cost, sinp*sint*sins+cosp*coss, sinp*sint*coss-cosp*sins,
			-sint    , cost*sins              , cost*coss
		}
		local function f(v)
			return {
				v[1]*m[1] + v[2]*m[2] + v[3]*m[3],
				v[1]*m[4] + v[2]*m[5] + v[3]*m[6],
				v[1]*m[7] + v[2]*m[8] + v[3]*m[9]
			}
		end
		return m,f
	end
end

-- 単位ベクトル周り回転
function Vec3.Setmtx_vrot(v,rot)
  local  rad = rot * math.pi / 180
  local  cos = math.cos(rad)
  local  sin = math.sin(rad)
	local m = {
    (1-cos)*v[1]*v[1] + cos,      (1-cos)*v[2]*v[1] + sin*v[3], (1-cos)*v[3]*v[1] - sin*v[2],
    (1-cos)*v[1]*v[2] - sin*v[3], (1-cos)*v[2]*v[2] + cos,      (1-cos)*v[3]*v[2] + sin*v[1],
    (1-cos)*v[1]*v[3] + sin*v[2], (1-cos)*v[2]*v[3] - sin*v[1], (1-cos)*v[3]*v[3] + cos,
		0,0,0
  }
	local function f(v)
		return {
			v[1]*m[1] + v[2]*m[2] + v[3]*m[3],
			v[1]*m[4] + v[2]*m[5] + v[3]*m[6],
			v[1]*m[7] + v[2]*m[8] + v[3]*m[9]
		}
	end
  return m,f

end
