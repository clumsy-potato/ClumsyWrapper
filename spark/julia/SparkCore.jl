
module SparkCore

export load_sparks, call_spark
export remove_instance, remove_spark!, clear_sparks!

const SPARKS = Dict{String, Function}()
const MEMORIES = Dict{Tuple{String, Int}, Dict{Symbol, Any}}()

function register_spark!(name, func)
    SPARKS[name] = func
end

function load_sparks(directory)
    for file in sort(readdir(directory))
        endswith(file, ".jl") || continue

        name = splitext(file)[1]
        path = joinpath(directory, file)

        mod = Module(gensym(:SparkModule))
        Base.include(mod, path)

        if !isdefined(mod, :spark)
            @warn "Spark has no spark function" file
            continue
        end

        register_spark!(name, getfield(mod, :spark))
    end
end

function call_spark(name, instance_id, pixels, dt; kwargs...)
    haskey(SPARKS, name) || error("Spark not found: $name")

    key = (name, Int(instance_id))

    mem = get!(MEMORIES, key) do
        Dict{Symbol, Any}()
    end

    spark = SPARKS[name]

    Base.invokelatest(
        spark,
        pixels,
        Float64(dt),
        mem;
        kwargs...
    )

    return pixels
end

function remove_instance(instance_id)
    id = Int(instance_id)

    for key in collect(keys(MEMORIES))
        key[2] == id && delete!(MEMORIES, key)
    end
end

function remove_spark!(name)
    delete!(SPARKS, name)

    for key in collect(keys(MEMORIES))
        key[1] == name && delete!(MEMORIES, key)
    end
end

function clear_sparks!()
    empty!(SPARKS)
    empty!(MEMORIES)
end

end

