vim9script

import autoload '../internal/selector.vim'
import autoload '../internal/previewer.vim'
import autoload '../internal/utils.vim'

var tag_list: list<string>
var tag_files = []
var tag_dirs = []
var cwd: string
var fs = utils.PathSep()

def ParseResult(result: string): list<any>
    # Tags file format, see https://docs.ctags.io/en/latest/man/tags.5.html
    # {tagname}<Tab>{tagfile}<Tab>{tagaddress}[;"<Tab>{tagfield}..]
    var parts = result->split("\t")
    var [tagname, tagfile] = parts[0 : 1]
    var rest = parts[2 : -1]->join("\t")
    var tagaddress = rest->split(';"\t')[0]
    return [tagname, tagfile, tagaddress]
enddef

def EscQuotes(str: string): string
    return substitute(str, "'", "''", 'g')
enddef

# Find the first readable path relative to tagfiles locations. Can potentially
# expand to the wrong path if there is more than one match, but should be rare.
def ExpandPath(path: string): string
    for tag_dir in tag_dirs
        if filereadable(tag_dir .. fs .. path)
            return tag_dir .. fs .. path
        endif
    endfor
    return path
enddef

def JumpToAddress(tagaddress: string)
    # can be a line number and pattern, but patterns can also contain a semicolon
    for excmd in tagaddress->split('^\d\+\zs;')
        if trim(excmd) =~ '^\d\+$'
            execute("silent! cursor(" .. excmd .. ", 1)")
        else
            var pattern = excmd->substitute('^\/', '', '')->substitute('\M\/;\?"\?$', '', '')
            execute("silent! search('\\M" .. EscQuotes(pattern) .. "', 'cw')")
        endif
    endfor
    execute('norm! zz')
enddef

def Select(wid: number, result: string)
    if empty(result)
        return
    endif
    var [_, tagfile, tagaddress] = ParseResult(result)
    var path = ExpandPath(tagfile)
    if filereadable(path)
        utils.MoveToUsableWindow()
        if fnamemodify(path, ':p') ==# expand('%:p')
            # already open, :edit fails with E37 if the file has been modified
            exe "norm! m'" # add to jumplist, as :edit does
        else
            exe 'edit ' .. fnameescape(path)
        endif
        JumpToAddress(tagaddress)
    endif
enddef

def Preview(wid: number, result: string)
    if empty(result)
        previewer.PreviewText(wid, '')
        return
    endif
    var [_, tagfile, tagaddress] = ParseResult(result)
    var path = ExpandPath(tagfile)
    previewer.PreviewFile(wid, path)
    # can be a line number and pattern, but patterns can also contain a semicolon
    for excmd in tagaddress->split('^\d\+\zs;')
        if trim(excmd) =~ '^\d\+$'
            win_execute(wid, "silent! cursor(" .. excmd .. ", 1)")
        else
            var pattern = excmd->substitute('^\/', '', '')->substitute('\M\/;\?"\?$', '', '')
            win_execute(wid, "silent! search('\\M" .. EscQuotes(pattern) .. "', 'cw')")
            clearmatches(wid)
            win_execute(wid, "silent! matchadd('fuzzboxPreviewMatch', '\\M" .. EscQuotes(pattern) .. "')")
        endif
    endfor
    win_execute(wid, 'norm! zz')
enddef

def Close(wid: number)
    # release memory
    tag_list = []
enddef

def OpenFileTab(wid: number, result: string, opts: dict<any>)
    if empty(result)
        return
    endif
    popup_close(wid)
    var [_, tagfile, tagaddress] = ParseResult(result)
    var path = ExpandPath(tagfile)
    if filereadable(path)
        exe 'tabnew ' .. fnameescape(path)
        JumpToAddress(tagaddress)
    endif
enddef

def OpenFileVSplit(wid: number, result: string, opts: dict<any>)
    if empty(result)
        return
    endif
    popup_close(wid)
    var [_, tagfile, tagaddress] = ParseResult(result)
    var path = ExpandPath(tagfile)
    if filereadable(path)
        exe 'vsplit ' .. fnameescape(path)
        JumpToAddress(tagaddress)
    endif
enddef

def OpenFileSplit(wid: number, result: string, opts: dict<any>)
    if empty(result)
        return
    endif
    popup_close(wid)
    var [_, tagfile, tagaddress] = ParseResult(result)
    var path = ExpandPath(tagfile)
    if filereadable(path)
        exe 'split ' .. fnameescape(path)
        JumpToAddress(tagaddress)
    endif
enddef

export def Start(opts: dict<any> = {})
    opts.title = has_key(opts, 'title') ? opts.title : 'Tags'

    cwd = len(get(opts, 'cwd', '')) > 0 ? opts.cwd : getcwd()
    var original_cwd = getcwd()
    exe 'silent lcd ' .. cwd
    try
        tag_files = tagfiles()
        if empty(tag_files)
            # copied from fzf.vim, thanks @junegunn
            inputsave()
            echohl WarningMsg
            var gen = input('No tags file in ' .. fnamemodify(cwd, ':~') .. ', generate? (y/N) ')
            echohl None
            inputrestore()
            redraw
            if gen =~? '^y'
                if ! executable('ctags')
                    throw "Missing executable ctags, please install Universal Ctags"
                elseif system('ctags --version') !~? "Universal"
                    throw "Incompatible ctags version, please install Universal Ctags"
                endif
                var out = system('ctags -R')
                tag_files = tagfiles()
                if empty(tag_files)
                    throw 'Failed to create tags file: ' .. out
                endif
                echo 'Created tags file'
            endif
        endif

        utils.Debug('tags files: ' .. tag_files->join(', '))

        tag_list = []
        # Possible TODO: use readtags program here, would remove additional info
        # and could also be used to format the lines nicely (fzf.vim does this)
        for path in tag_files
            var lines = readfile(path)
            var start = match(lines, '^[^!]')
            if start != -1 # no tags if there are only header lines
                tag_list += lines[start : -1]
            endif
        endfor

        tag_dirs = tag_files->map((_, val) => {
            return fnamemodify(stridx(val, fs) == 0 ? val : cwd .. fs .. val, ':h')
        })
    catch
        echoerr v:exception
    finally
        exe 'silent lcd ' .. original_cwd
    endtry

    if empty(tag_list)
        echo "No tags found"
        return
    endif

    selector.Start(tag_list, extend(opts, {
        async: true,
        counter: true,
        select_cb: function('Select'),
        preview_cb: function('Preview'),
        close_cb: function('Close'),
        default_actions: false,
        actions: {
            "\<c-v>": function('OpenFileVSplit'),
            "\<c-s>": function('OpenFileSplit'),
            "\<c-x>": function('OpenFileSplit'),
            "\<c-t>": function('OpenFileTab'),
        }
    }))
enddef
