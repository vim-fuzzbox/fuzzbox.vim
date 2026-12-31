vim9script

import autoload '../internal/selector.vim'
import autoload '../internal/previewer.vim'

var markdict: dict<any>

var separator = g:fuzzbox_menu_separator

def Select(wid: number, result: string)
    if empty(result)
        return
    endif
    var mark = result->matchstr('\v^\s*\zs\S+')
    exe $"normal! `{mark}"
enddef

def ParseResult(result: string): list<any>
    var mark = result->matchstr('\v^\s*\zs\S+')
    var [file, bufnr, lnum, col] = markdict[mark]
    return [file, bufnr, lnum, col]
enddef

def Preview(wid: number, result: string)
    if empty(result)
        previewer.PreviewText(wid, '')
        return
    endif
    var [file, bufnr, lnum, col] = ParseResult(result)
    if filereadable(fnamemodify(file, ':p'))
        previewer.PreviewFile(wid, fnamemodify(file, ':p'), lnum, col)
    elseif bufloaded(bufnr) && bufname(bufnr) == file
        previewer.PreviewText(wid, getbufline(bufnr, 1, '$'), lnum, col)
    else
        previewer.PreviewText(wid, '')
    endif
enddef

def OpenFileTab(wid: number, result: string)
    if empty(result)
        return
    endif
    popup_close(wid)
    var [file, bufnr, lnum, col] = ParseResult(result)
    # :tabnew adds the current position to the jumplist, use :keepjumps afterwards
    exe 'tabnew'
    if empty(file)
        exe 'keepjumps buffer ' .. bufnr
    else
        exe 'keepjumps edit ' .. fnameescape(file)
    endif
    cursor(lnum, col)
    exe 'norm! zz'
enddef

def OpenFileVSplit(wid: number, result: string)
    if empty(result)
        return
    endif
    popup_close(wid)
    var [file, bufnr, lnum, col] = ParseResult(result)
    exe 'vsplit'
    if bufnr == winbufnr(0)
        # already open, :edit fails with E37 if the file has been modified
        exe "norm! m'" # add to jumplist, as :edit does
    elseif empty(file)
        exe 'buffer ' .. bufnr
    else
        exe 'edit ' .. fnameescape(file)
    endif
    cursor(lnum, col)
    exe 'norm! zz'
enddef

def OpenFileSplit(wid: number, result: string)
    if empty(result)
        return
    endif
    popup_close(wid)
    var [file, bufnr, lnum, col] = ParseResult(result)
    exe 'split'
    if bufnr == winbufnr(0)
        # already open, :edit fails with E37 if the file has been modified
        exe "norm! m'" # add to jumplist, as :edit does
    elseif empty(file)
        exe 'buffer ' .. bufnr
    else
        exe 'edit ' .. fnameescape(file)
    endif
    cursor(lnum, col)
    exe 'norm! zz'
enddef

export def Start(opts: dict<any> = {})
    opts.title = has_key(opts, 'title') ? opts.title : 'Marks'

    var marklist = extend(getmarklist(), getmarklist(bufnr()))
    reduce(marklist, (acc, item) => {
        acc[item.mark[1]] = [
            get(item, 'file', bufname(item.pos[0])),
            item.pos[0],
            item.pos[1],
            item.pos[2],
        ]
        return acc
    }, markdict)

    var lines = execute('marks')->split("\n")->slice(1)->map((_, val) => {
        var mark = val->matchstr('\v^\s*\zs\S+')
        var [fname, bufnr, lnum, col] = markdict[mark]
        if empty(fname)
            fname = "[No Name]"
        endif
        var text: string
        if bufloaded(bufnr)
            # note: getbufoneline() only added in vim 9.1.0916
            var lines = getbufline(bufnr, lnum)
            if !empty(lines)
                text = lines[0]
            endif
        endif
        return printf($" %s %s %s:%d:%d:%s", mark, separator, fname, lnum, col, text)
    })

    selector.Start(lines, extend(opts, {
        select_cb: function('Select'),
        preview_cb: function('Preview'),
        default_actions: false,
        actions: {
            "\<c-v>": function('OpenFileVSplit'),
            "\<c-s>": function('OpenFileSplit'),
            "\<c-x>": function('OpenFileSplit'),
            "\<c-t>": function('OpenFileTab'),
        }
    }))
enddef
