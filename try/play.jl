# Types a session into a real Julia prompt, a paragraph at a time, and shows what comes back with its time.
#     julia play.jl session.jl times.tsv -- <command that opens the prompt>
# The comment above a paragraph is shown and not typed. A time runs from Enter to the next prompt.
const QUIET = 0.05                      # s without output: a prompt is there to stay
const COLS, ROWS = 110, 50

"the paragraphs of a session file: (comment, code)"
function paragraphs(file)
    out = Tuple{String,String}[]
    for p in split(read(file, String), r"\n[ \t]*\n+"; keepempty = false)
        ls = split(strip(p, '\n'), '\n')
        n = something(findfirst(l -> !startswith(l, "#"), ls), length(ls) + 1)
        push!(out, (join(ls[1:n-1], '\n'), join(ls[n:end], '\n')))
    end
    return out
end

"opens `cmd` on a pseudo-terminal: (its process, our end)"
function terminal(cmd)
    flags = Base.Filesystem.JL_O_RDWR | Base.Filesystem.JL_O_NOCTTY
    m = @ccall posix_openpt(flags::Cint)::Cint
    (m >= 0 && (@ccall grantpt(m::Cint)::Cint) == 0 && (@ccall unlockpt(m::Cint)::Cint) == 0) || error("no pseudo-terminal")
    s = @ccall open((@ccall ptsname(m::Cint)::Cstring)::Cstring, flags::Cint)::Cint
    size = UInt16[ROWS, COLS, 0, 0]
    @ccall ioctl(s::Cint, 0x5414::Culong; size::Ptr{UInt16})::Cint      # TIOCSWINSZ
    p = run(addenv(cmd, "TERM" => "xterm"), RawFD(s), RawFD(s), RawFD(s); wait = false)
    @ccall close(s::Cint)::Cint
    return p, Base.TTY(RawFD(m))
end

const RAW = UInt8[]                     # all that came, as it came
function listen(tty)
    @async try
        while !eof(tty); append!(RAW, readavailable(tty)); end
    catch                               # the terminal's other end is closed: the session has ended
    end
end
plain(s) = replace(s, r"\e\[[0-9;?]*[a-zA-Z]|\e[=>]|\r|\a" => "")
since(n) = String(RAW[n+1:end])
# the prompt turns bracketed paste on when it waits for input and off when it takes one
const ON, OFF = "\e[?2004h", "\e[?2004l"
function await(f, p; limit = 1200)
    t0 = time()
    while time() - t0 < limit
        f() && return true
        process_running(p) || return false
        sleep(0.002)
    end
    return false
end
function prompt(p, n)                   # the time at which a prompt stood there, and nothing came after it
    t = Ref(0.0)
    ok = await(p) do
        s = since(n); i = findlast(ON, s)
        (i !== nothing && endswith(plain(s[i[1]:end]), "julia> ")) || return false
        t[] = time(); k = length(RAW); sleep(QUIET)
        return length(RAW) == k
    end
    return ok ? t[] : nothing
end

function play(session, times, cmd)
    steps = paragraphs(session)
    t0 = time(); p, tty = terminal(cmd); listen(tty)
    rows = Tuple{String,Float64}[]
    t = prompt(p, 0)
    t === nothing && (print(plain(since(0))); error("the session did not reach a prompt"))
    push!(rows, ("start", t - t0))
    for (note, code) in steps
        printstyled('\n', note, '\n'; color = :cyan)
        isempty(code) && continue
        println("julia> ", replace(code, "\n" => "\n       "))
        if code[1] in "?;]"; write(tty, code[1]); sleep(0.3); code = code[2:end]; end    # a mode's key is typed, not pasted
        write(tty, "\e[200~", code, "\e[201~")
        k = -1; while k != length(RAW); k = length(RAW); sleep(0.15); end
        n = length(RAW); a = time(); write(tty, "\r")
        # show the output as it comes: what stands between the prompt's two marks
        shown = Ref(0)
        show_new(last) = begin
            s = since(n); i = findfirst(OFF, s); i === nothing && return
            e = findnext(ON, s, i[end]); body = plain(s[i[end]+1:(e === nothing ? end : e[1]-1)])
            # whole lines while it runs, all of it at the end; never the blank lines and the prompt after it
            body = last ? replace(body, r"(julia> )?$" => "") : body[1:something(findlast('\n', body), 0)]
            body = rstrip(body, '\n'); body = isempty(body) ? "" : string(body, '\n')
            ncodeunits(body) > shown[] && (print(SubString(body, shown[] + 1)); flush(stdout); shown[] = ncodeunits(body))
        end
        watch = Timer(_ -> show_new(false), 0.2; interval = 0.2)
        b = prompt(p, n); close(watch); show_new(true)
        b === nothing && error("the session ended here")
        printstyled("  (", round(b - a; digits = 2), " s)\n"; color = :light_black)
        push!(rows, (String(first(split(code, '\n'))), b - a))
    end
    write(tty, "\x04"); wait(p); close(tty)
    write(times, join((string(round(s; digits = 3), '\t', c, '\n') for (c, s) in rows)))
    print("\nFrom the start of Julia to the last line: ", round(sum(last, rows); digits = 1), " s. The times: ", times, "\n")
end
let i = findfirst(==("--"), ARGS)
    play(ARGS[1], ARGS[2], Cmd(ARGS[i+1:end]))
end
