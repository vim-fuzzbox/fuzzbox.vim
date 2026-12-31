vim9script

var root_patterns = exists('g:fuzzbox_root_patterns')
    && type(g:fuzzbox_root_patterns) == v:t_list ?
    g:fuzzbox_root_patterns : ['.git', '.hg', '.svn']
var reuse_windows = exists('g:fuzzbox_reuse_windows')
    && type(g:fuzzbox_reuse_windows) == v:t_list ?
    g:fuzzbox_reuse_windows : ['netrw']

var iswin = has('win32') || has('win64')
var fs = iswin ? '\' : '/'

export def IsWin(): bool
    return iswin
enddef

export def PathSep(): string
    return fs
enddef

export def InsideGitRepo(cwd: string): bool
    return stridx(system($'git -C "{cwd}" rev-parse --is-inside-work-tree'), 'true') == 0
enddef

export def Warn(msg: string)
    # Use echowindow to avoid "Press ENTER to continue" with multiple messages
    if has('patch-9.0.0321')
        # Close any open message window, so messages don't pile up on screen
        if exists_compiled('*popup_findecho')
            popup_close(popup_findecho())
        endif
        echow msg
    else
        timer_start(100, (_) => {
            echohl WarningMsg | echom msg | echohl None
        }, { repeat: 0 })
    endif
enddef

export def Debug(msg: string)
    if exists('g:fuzzbox_debug') && g:fuzzbox_debug
        Warn(msg)
    endif
enddef

export def Error(msg: string)
    # Redraw first, as any pending redraw would clear the message
    redraw
    echohl ErrorMsg | echom msg | echohl None
enddef

export def Split(str: string): list<string>
    # On Windows output can contain a mix of CRLF and LF line endings
    var sep = iswin ? '\r\?\n' : '\n'
    return split(str, sep)
enddef

export def GetRootDir(): string
  var dir = getcwd()
  var cur: string
  while 1
    for pattern in root_patterns
      if !empty(globpath(dir, pattern, 1))
        return dir
      endif
    endfor
    [cur, dir] = [dir, fnamemodify(dir, ':h')]
    if cur == dir | break | endif
  endwhile
  return getcwd()
enddef

export def MoveToUsableWindow(buf: any = null)
    var c = 0
    var wincount = winnr('$')
    var buftype = !empty(buf) && !getbufvar(buf, '&buftype') ?
        getbufvar(buf, '&buftype') : null
    var filetype = !empty(buf) && !getbufvar(buf, '&filetype') ?
        getbufvar(buf, '&filetype') : null
    while ( !empty(&buftype) && index(reuse_windows + [buftype], &buftype) == -1 &&
            index(reuse_windows + [filetype], &filetype) == -1 && c < wincount )
        wincmd w
        c = c + 1
    endwhile
enddef
