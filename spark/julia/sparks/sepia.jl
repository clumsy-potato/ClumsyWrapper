function spark(pixels, dt, mem; intensity=1.0)

    intensity = clamp(Float64(intensity), 0.0, 1.0)

    @inbounds for y in axes(pixels, 2)
        for x in axes(pixels, 1)

            r = Float64(pixels[x, y, 1])
            g = Float64(pixels[x, y, 2])
            b = Float64(pixels[x, y, 3])

            tr = clamp(0.393r + 0.769g + 0.189b, 0, 255)
            tg = clamp(0.349r + 0.686g + 0.168b, 0, 255)
            tb = clamp(0.272r + 0.534g + 0.131b, 0, 255)

            pixels[x, y, 1] = round(UInt8, r + (tr - r) * intensity)
            pixels[x, y, 2] = round(UInt8, g + (tg - g) * intensity)
            pixels[x, y, 3] = round(UInt8, b + (tb - b) * intensity)
        end
    end

    return pixels
end
