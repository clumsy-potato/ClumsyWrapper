struct _Vec3
    x::Float64
    y::Float64
    z::Float64
end

Base.:+(a::_Vec3, b::_Vec3) = _Vec3(a.x + b.x, a.y + b.y, a.z + b.z)
Base.:-(a::_Vec3, b::_Vec3) = _Vec3(a.x - b.x, a.y - b.y, a.z - b.z)
Base.:*(a::_Vec3, s::Float64) = _Vec3(a.x * s, a.y * s, a.z * s)

_dot(a::_Vec3, b::_Vec3) = a.x * b.x + a.y * b.y + a.z * b.z
_cross(a::_Vec3, b::_Vec3) = _Vec3(
    a.y * b.z - a.z * b.y,
    a.z * b.x - a.x * b.z,
    a.x * b.y - a.y * b.x
)

function _norm(v::_Vec3)
    len = sqrt(_dot(v, v))
    len == 0.0 ? _Vec3(0.0, 0.0, 0.0) : _Vec3(v.x / len, v.y / len, v.z / len)
end

function _rot_x(v::_Vec3, a::Float64)
    c, s = cos(a), sin(a)
    return _Vec3(v.x, v.y * c - v.z * s, v.y * s + v.z * c)
end

function _rot_y(v::_Vec3, a::Float64)
    c, s = cos(a), sin(a)
    return _Vec3(v.x * c + v.z * s, v.y, -v.x * s + v.z * c)
end

function _rot_z(v::_Vec3, a::Float64)
    c, s = cos(a), sin(a)
    return _Vec3(v.x * c - v.y * s, v.x * s + v.y * c, v.z)
end

function _transform(v::_Vec3, pos::_Vec3, scale::Float64, rx::Float64, ry::Float64, rz::Float64)
    r = _Vec3(v.x * scale, v.y * scale, v.z * scale)
    r = _rot_x(r, rx)
    r = _rot_y(r, ry)
    r = _rot_z(r, rz)
    return r + pos
end

function _world_to_view(v::_Vec3, cam_pos::_Vec3, yaw::Float64, pitch::Float64)
    rel = v - cam_pos
    rel = _rot_y(rel, -yaw)
    rel = _rot_x(rel, -pitch)
    return rel
end

function _project(v::_Vec3, w::Int, h::Int, fov_deg::Float64)
    near = 0.15
    z_safe = v.z < near ? near : v.z
    f = 1.0 / tan(deg2rad(fov_deg * 0.5))
    aspect = w / max(h, 1)

    ndc_x = (v.x * f / aspect) / z_safe
    ndc_y = (v.y * f) / z_safe

    sx = (ndc_x * 0.5 + 0.5) * w
    sy = (-ndc_y * 0.5 + 0.5) * h
    return sx, sy, v.z
end

const _BOX_VERTS = [
    _Vec3(-1.0, -1.0, -1.0), _Vec3( 1.0, -1.0, -1.0),
    _Vec3( 1.0,  1.0, -1.0), _Vec3(-1.0,  1.0, -1.0),
    _Vec3(-1.0, -1.0,  1.0), _Vec3( 1.0, -1.0,  1.0),
    _Vec3( 1.0,  1.0,  1.0), _Vec3(-1.0,  1.0,  1.0)
]

const _BOX_TRIS = [
    (1, 2, 3), (1, 3, 4),
    (2, 6, 7), (2, 7, 3),
    (6, 5, 8), (6, 8, 7),
    (5, 1, 4), (5, 4, 8),
    (4, 3, 7), (4, 7, 8),
    (5, 6, 2), (5, 2, 1)
]

_edge(ax::Float64, ay::Float64, bx::Float64, by::Float64, px::Float64, py::Float64) =
    (px - ax) * (by - ay) - (py - ay) * (bx - ax)

function _raster_tri!(
    pixels::AbstractArray, zbuf::Matrix{Float64},
    p1::Tuple{Float64,Float64,Float64},
    p2::Tuple{Float64,Float64,Float64},
    p3::Tuple{Float64,Float64,Float64},
    col::NTuple{3,UInt8}
)
    w, h = size(zbuf)
    x1, y1, z1 = p1
    x2, y2, z2 = p2
    x3, y3, z3 = p3

    area = _edge(x1, y1, x2, y2, x3, y3)
    area <= 0.0 && return

    min_x = max(1, floor(Int, min(x1, x2, x3)))
    max_x = min(w, ceil(Int, max(x1, x2, x3)))
    min_y = max(1, floor(Int, min(y1, y2, y3)))
    max_y = min(h, ceil(Int, max(y1, y2, y3)))

    inv_area = 1.0 / area
    @inbounds for py in min_y:max_y
        for px in min_x:max_x
            fx = Float64(px)
            fy = Float64(py)
            w0 = _edge(x2, y2, x3, y3, fx, fy)
            w1 = _edge(x3, y3, x1, y1, fx, fy)
            w2 = _edge(x1, y1, x2, y2, fx, fy)
            if w0 >= 0.0 && w1 >= 0.0 && w2 >= 0.0
                z = (w0 * z1 + w1 * z2 + w2 * z3) * inv_area
                if z > 0.15 && z < zbuf[px, py]
                    zbuf[px, py] = z
                    pixels[px, py, 1] = col[1]
                    pixels[px, py, 2] = col[2]
                    pixels[px, py, 3] = col[3]
                end
            end
        end
    end
end

function _draw_box!(
    pixels::AbstractArray, zbuf::Matrix{Float64},
    pos::_Vec3, scale::Float64, rot::_Vec3,
    cam_pos::_Vec3, yaw::Float64, pitch::Float64, fov_deg::Float64,
    light_dir::_Vec3, base_col::NTuple{3,Float64}, intensity::Float64
)
    w, h = size(zbuf)
    view_verts = Vector{_Vec3}(undef, length(_BOX_VERTS))
    for (i, v) in enumerate(_BOX_VERTS)
        wv = _transform(v, pos, scale, rot.x, rot.y, rot.z)
        view_verts[i] = _world_to_view(wv, cam_pos, yaw, pitch)
    end

    for (ti, (i1, i2, i3)) in enumerate(_BOX_TRIS)
        v1, v2, v3 = view_verts[i1], view_verts[i2], view_verts[i3]
        n = _norm(_cross(v2 - v1, v3 - v1))
        ndotl = max(0.0, _dot(n, light_dir))
        shade = (0.22 + 0.78 * ndotl) * intensity

        face_boost = 0.85 + 0.15 * mod1(div(ti - 1, 2) + 1, 3)
        r = UInt8(clamp(round(Int, base_col[1] * shade * face_boost), 0, 255))
        g = UInt8(clamp(round(Int, base_col[2] * shade * face_boost), 0, 255))
        b = UInt8(clamp(round(Int, base_col[3] * shade * face_boost), 0, 255))

        p1 = _project(v1, w, h, fov_deg)
        p2 = _project(v2, w, h, fov_deg)
        p3 = _project(v3, w, h, fov_deg)
        _raster_tri!(pixels, zbuf, p1, p2, p3, (r, g, b))
    end
end

function spark(pixels, dt::Float64, mem::Dict{Symbol, Any}; kwargs...)
    w, h, _ = size(pixels)

    t::Float64 = get!(mem, :t, 0.0)
    zbuf::Matrix{Float64} = get!(mem, :zbuf) do
        fill(Inf, w, h)
    end
    if size(zbuf) != (w, h)
        zbuf = fill(Inf, w, h)
        mem[:zbuf] = zbuf
    end

    step_dt = dt > 0.0 ? dt : (1.0 / 60.0)
    t += step_dt
    mem[:t] = t

    intensity = Float64(get(kwargs, :intensity, 1.0))

    # 배경은 screen에 이미 있는 내용을 유지하고 Z-버퍼만 초기화
    fill!(zbuf, Inf)

    orbit_radius = 6.2
    cam_pos = _Vec3(
        sin(t * 0.55) * orbit_radius,
        2.1 + sin(t * 0.9) * 0.65,
        -cos(t * 0.55) * orbit_radius
    )
    yaw = atan(-cam_pos.x, -cam_pos.z)
    pitch = -0.22

    light_dir = _norm(_Vec3(-0.45, 0.75, -0.48))
    fov_deg = 75.0

    _draw_box!(
        pixels, zbuf,
        _Vec3(0.0, 0.2 + sin(t * 2.0) * 0.25, 0.0),
        1.15,
        _Vec3(t * 0.7, t * 1.1, t * 0.35),
        cam_pos, yaw, pitch, fov_deg, light_dir,
        (95.0, 195.0, 255.0), intensity
    )

    orbit_colors = [
        (255.0, 110.0, 145.0),
        (120.0, 240.0, 165.0),
        (255.0, 205.0, 95.0),
        (185.0, 130.0, 255.0)
    ]
    for k in 1:4
        ang = t * 1.25 + k * (pi / 2.0)
        sat_pos = _Vec3(cos(ang) * 2.7, sin(t * 1.8 + k) * 0.55, sin(ang) * 2.7)
        _draw_box!(
            pixels, zbuf,
            sat_pos,
            0.42,
            _Vec3(t * 1.5 + k, t * 0.9, t * 1.2),
            cam_pos, yaw, pitch, fov_deg, light_dir,
            orbit_colors[k], intensity
        )
    end

    for gx in -2:2, gz in -2:2
        is_alt = mod(gx + gz, 2) == 0
        tile_col = is_alt ? (42.0, 48.0, 68.0) : (28.0, 32.0, 46.0)
        _draw_box!(
            pixels, zbuf,
            _Vec3(Float64(gx) * 1.65, -1.45, Float64(gz) * 1.65),
            0.72,
            _Vec3(0.0, 0.0, 0.0),
            cam_pos, yaw, pitch, fov_deg, light_dir,
            tile_col, intensity
        )
    end

    return pixels
end
