vim9script

import autoload './devicons.vim'
import autoload './popup.vim'
import autoload './previewer.vim'
import autoload './utils.vim'

var iswin = utils.IsWin()

# Note: for actions that open or preview files, fnamemodify() is used to ensure
# a readable path. On Unix emulation envinronments like Git-Bash / Mingw-w64,
# external programs like rg may return file paths with Windows file separators,
# but Vim thinks it has Unix so needs a Unix file separator to read the file.
# While this could be addressed using --path-separator option with rg and fd,
# not all programs have such an option, so addressing it here just works, and
# also means anyone creating a custom command does not need to think about it.

# Parse result and return a list with file, line number, column number and
# text. Line and column are set to 0 when they are not included in the result,
# and text is set to an empty string
# Do not change these defaults without updating any callers relying on them
def ParseResult(result: string): list<any>
    # Find the first :line or :line:col followed by a colon or end of string
    # Everything before it is the file, and everything after it is the text
    # If there is no match the result contains only a file path
    # Note: A file path containing :digits: or ending in :digits will be parsed
    # as a file with line number, assumed to be an acceptably rare edge case
    var [sep, start, end] = matchstrpos(result, '\v:\zs\d+%(:\d+)?\ze%(:|$)')
    if start == -1
        return [result, 0, 0, '']
    endif
    var [line, col] = split(sep .. ':0', ':')[0 : 1]
    return [strpart(result, 0, start - 1), str2nr(line), str2nr(col), strpart(result, end + 1)]
enddef

def BufNrExact(path: string): number
    if bufnr(path) == -1
        return -1
    endif
    var fullpath = fnamemodify(path, ':p')
    var match = getbufinfo()->filter((_, val) => val.name == fullpath)
    if empty(match)
        return -1
    endif
    return match[0].bufnr
enddef

def FnameForOpen(path: string): string
    # Hack for relative paths beginning with + or > on Windows, these have
    # special meaning for :edit and friends and are escaped by fnameescape(),
    # resulting in paths like \+\foo.md, interpreted as relative to drive root
    if iswin && path =~ '\v^(\+|>)'
        return fnameescape(fnamemodify(path, ':p:~'))
    endif
    return fnameescape(fnamemodify(path, ':p:~:.'))
enddef

export def PreviewFile(wid: number, result: string, opts: dict<any> = {})
    if empty(result)
        previewer.PreviewText(wid, '')
        return
    endif
    var cwd = len(get(opts, 'cwd', '')) > 0 ? opts.cwd : getcwd()
    var [file, line, col, _] = ParseResult(result)
    var path = cwd ==# getcwd() ? file : cwd .. '/' .. file
    previewer.PreviewFile(wid, fnamemodify(path, ':p'), line, col)
enddef

export def OpenFile(wid: number, result: string, opts: dict<any> = {})
    if empty(result)
        return
    endif
    popup_close(wid)
    var cwd = len(get(opts, 'cwd', '')) > 0 ? opts.cwd : getcwd()
    var [file, line, col, _] = ParseResult(result)
    var path = cwd ==# getcwd() ? file : cwd .. '/' .. file
    var bufnr = BufNrExact(path)
    var fname = FnameForOpen(path)
    utils.MoveToUsableWindow()
    # add the current position to the jumplist, then use :keepjumps to avoid
    # adding any other positions while opening the file and moving the cursor
    execute "norm! m'"
    if bufnr != -1
        execute 'keepjumps buffer ' .. bufnr
    else
        execute 'keepjumps edit ' .. fname
    endif
    if line > 0
        if col > 0
            cursor(line, col)
        else
            exe 'keepjumps norm! ' .. line .. 'G'
        endif
        exe 'norm! zz'
    endif
enddef

export def OpenFileTab(wid: number, result: string, opts: dict<any> = {})
    if empty(result)
        return
    endif
    popup_close(wid)
    var cwd = len(get(opts, 'cwd', '')) > 0 ? opts.cwd : getcwd()
    var [file, line, col, _] = ParseResult(result)
    var path = cwd ==# getcwd() ? file : cwd .. '/' .. file
    var bufnr = BufNrExact(path)
    var fname = FnameForOpen(path)
    # :tabnew adds the current position to the jumplist, use :keepjumps afterwards
    execute 'tabnew'
    if bufnr != -1
        execute 'keepjumps buffer ' .. bufnr
    else
        execute 'keepjumps edit ' .. fname
    endif
    if line > 0
        if col > 0
            cursor(line, col)
        else
            exe 'keepjumps norm! ' .. line .. 'G'
        endif
        exe 'norm! zz'
    endif
enddef

export def OpenFileVSplit(wid: number, result: string, opts: dict<any> = {})
    if empty(result)
        return
    endif
    popup_close(wid)
    var cwd = len(get(opts, 'cwd', '')) > 0 ? opts.cwd : getcwd()
    var [file, line, col, _] = ParseResult(result)
    var path = cwd ==# getcwd() ? file : cwd .. '/' .. file
    var bufnr = BufNrExact(path)
    var fname = FnameForOpen(path)
    execute 'vsplit'
    # add the current position to the jumplist, then use :keepjumps to avoid
    # adding any other positions while opening the file and moving the cursor
    execute "norm! m'"
    if bufnr != -1
        execute 'keepjumps buffer ' .. bufnr
    else
        execute 'keepjumps edit ' .. fname
    endif
    if line > 0
        if col > 0
            cursor(line, col)
        else
            exe 'keepjumps norm! ' .. line .. 'G'
        endif
        exe 'norm! zz'
    endif
enddef

export def OpenFileSplit(wid: number, result: string, opts: dict<any> = {})
    if empty(result)
        return
    endif
    popup_close(wid)
    var cwd = len(get(opts, 'cwd', '')) > 0 ? opts.cwd : getcwd()
    var [file, line, col, _] = ParseResult(result)
    var path = cwd ==# getcwd() ? file : cwd .. '/' .. file
    var bufnr = BufNrExact(path)
    var fname = FnameForOpen(path)
    execute 'split'
    # add the current position to the jumplist, then use :keepjumps to avoid
    # adding any other positions while opening the file and moving the cursor
    execute "norm! m'"
    if bufnr != -1
        execute 'keepjumps buffer ' .. bufnr
    else
        execute 'keepjumps edit ' .. fname
    endif
    if line > 0
        if col > 0
            cursor(line, col)
        else
            exe 'keepjumps norm! ' .. line .. 'G'
        endif
        exe 'norm! zz'
    endif
enddef

# Open file with the system opener, using Vim's dist#vim9#Open(),
# which handles macOS, Linux, Windows, WSL, etc. and respects g:Openprg
export def OpenFileSystem(wid: number, result: string, opts: dict<any> = {})
    if empty(result)
        return
    endif
    if !has('patch-9.1.1054')
        utils.Warn('Fuzzbox: opening with system opener requires Vim 9.1.1054 or later')
        return
    endif
    var cwd = len(get(opts, 'cwd', '')) > 0 ? opts.cwd : getcwd()
    var [file, _, _, _] = ParseResult(result)
    var path = cwd ==# getcwd() ? file : cwd .. '/' .. file
    dist#vim9#Open(fnamemodify(path, ':p'))
    echo 'Opening ' .. fnamemodify(path, ':~:.')
enddef

export def SendToQuickfix(wid: number, result: string, opts: dict<any>)
    var has_devicons = has_key(opts, 'devicons') && opts.devicons && devicons.Enabled()
    var cwd = len(get(opts, 'cwd', '')) > 0 ? opts.cwd : getcwd()
    var bufnr = winbufnr(wid)
    var lines: list<any>
    lines = reverse(getbufline(bufnr, 1, "$"))
    filter(lines, (_, val) => !empty(val))
    setqflist(map(lines, (_, val) => {
        var [file, line, col, text] = ParseResult(val)
        line = line > 0 ? line : 1
        col = col > 0 ? col : 1
        text = empty(text) ? file : text
        if has_devicons
            if file == text
                text = devicons.RemoveDevicon(text)
            endif
            file = devicons.RemoveDevicon(file)
        endif
        var path = cwd ==# getcwd() ? file : cwd .. '/' .. file
        var dict = {
            filename: path,
            lnum: line,
            col: col,
            text: text }
        return dict
    }))

    if has_key(opts, 'prompt_title') && !empty(opts.prompt_title)
        var title = opts.prompt_title
        var input = popup.GetPrompt()
        if !empty(input)
            title = title .. ' (' .. input .. ')'
        endif
        setqflist([], 'a', {title: title})
    endif

    popup_close(wid)
    exe 'copen'
enddef
