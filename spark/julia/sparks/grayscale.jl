
function spark(pixels, dt, mem; intensity=1.0)

    intensity = clamp(Float64(intensity), 0.0, 1.0)

    @inbounds for y in axes(pixels, 2)
        for x in axes(pixels, 1)

            r = Float64(pixels[x, y, 1])
            g = Float64(pixels[x, y, 2])
            b = Float64(pixels[x, y, 3])

            gray = 0.299r + 0.587g + 0.114b

            pixels[x, y, 1] = round(UInt8,
                clamp(r + (gray - r) * intensity, 0, 255))

            pixels[x, y, 2] = round(UInt8,
                clamp(g + (gray - g) * intensity, 0, 255))

            pixels[x, y, 3] = round(UInt8,
                clamp(b + (gray - b) * intensity, 0, 255))
        end
    end

    return pixels
end

