vim9script

# Maximum time to wait for Fuzzbox to be idle, in seconds
var max_wait = 5
var fs = has('win32') ? '\' : '/'

var bufnr: number
var winnr: number
var buffers: list<number>
var other_jobs: list<job>
var other_timers: list<number>
var oldfiles: list<string>
var devicons: bool
var mru_cwd_only: bool
var splitright: bool
var splitbelow: bool
var confirm: bool

export def Setup()
    # ignore anything already running, e.g. a language server or other plugins
    other_jobs = job_info()
    other_timers = timer_info()->mapnew((_, timer) => timer.id)
    bufnr = bufnr()
    winnr = winnr()
    buffers = getbufinfo({buflisted: 1})->map((_, buf) => buf.bufnr)
    execute ':cd ' .. fnamemodify(expand('<script>'), ':p:h')
    splitright = &splitright
    splitbelow = &splitbelow
    set splitright
    set splitbelow
    # with confirm Vim prompts to save changes, instead of failing with an error
    confirm = &confirm
    set noconfirm
    # ignore file history, it could include files matching those in the tests
    oldfiles = v:oldfiles
    v:oldfiles = []
    # mru_cwd_only = exists('g:fuzzbox_mru_cwd_only') ? g:fuzzbox_mru_cwd_only : 0
    # g:fuzzbox_mru_cwd_only = 1
    devicons = exists('g:fuzzbox_devicons') ? g:fuzzbox_devicons : 1
    g:fuzzbox_devicons = 0
enddef

export def Teardown()
    # ignore unsaved changes in files opened by the tests, otherwise when a test
    # fails, Vim refuses to leave the file and the tests after it also fail
    for buf in getbufinfo({buflisted: 1})
        if index(buffers, buf.bufnr) == -1
            setbufvar(buf.bufnr, '&modified', false)
        endif
    endfor
    execute ':' .. winnr .. 'wincmd w'
    execute ':buffer ' .. bufnr
    for buf in getbufinfo({buflisted: 1})
        if index(buffers, buf.bufnr) == -1
            execute 'bwipe ' .. buf.bufnr
        endif
    endfor
    setqflist([], 'f')
    cd -
    &splitright = splitright
    &splitbelow = splitbelow
    &confirm = confirm
    v:oldfiles = oldfiles
    # g:fuzzbox_mru_cwd_only = mru_cwd_only
    g:fuzzbox_devicons = devicons
enddef

def IsIdle(): bool
    if !empty(timer_info()->filter((_, timer) => index(other_timers, timer.id) == -1))
        return false
    endif
    for job in job_info()
        if index(other_jobs, job) != -1
            continue
        endif
        # the channel can still have output to read after the job has ended
        if job_status(job) == 'run' || index(['open', 'buffered'], ch_status(job)) != -1
            return false
        endif
    endfor
    return true
enddef

# Wait until all timers and jobs have finished, a fixed time is either too short
# on slow machines, or makes the tests slow to run
export def Wait()
    var start = reltime()
    while !IsIdle()
        if reltimefloat(reltime(start)) > max_wait
            assert_report($'Timed out waiting, timers: {timer_info()}, jobs: {job_info()}')
            return
        endif
        sleep 5m
    endwhile
enddef

export def Type(str: string)
    feedkeys(str, 'x')
    Wait()
enddef

export def Execute(cmd: string)
    execute(cmd)
    Wait()
enddef

export def Enter()
    feedkeys("\<CR>", 'x')
    Wait()
enddef

export def Escape()
    feedkeys("\<Esc>", 'x')
    Wait()
enddef
