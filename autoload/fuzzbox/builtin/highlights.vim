
vim9script

import autoload '../internal/selector.vim'
import autoload '../internal/utils.vim'

var preview_wid: number
var preview_mid: number

# For CTRL-K backwards compatibility only
var emacs_keys = exists('g:fuzzbox_emacs_keys') && g:fuzzbox_emacs_keys

def Preview(wid: number, result: string)
    win_execute(wid, "silent! search('\\M\^" .. result .. "\\s\\+xxx', 'cw')")
    win_execute(wid, 'norm! zz')
    if preview_mid > 0
        matchdelete(preview_mid, wid)
    endif
    var lnum = getcurpos(wid)[1]
    preview_mid = matchaddpos('fuzzboxPreviewMatch', [[lnum, 1, len(result)]], 999, -1,  {window: wid})
enddef

def Select(wid: number, result: string)
    setreg(v:register, result)
enddef

def TogglePreviewBg()
    var old = getwinvar(preview_wid, '&wincolor')
    if old == 'fuzzboxHighlights_whitebg'
        setwinvar(preview_wid, '&wincolor', 'Normal')
    else
        setwinvar(preview_wid, '&wincolor', 'fuzzboxHighlights_whitebg')
    endif
enddef

hi fuzzboxHighlights_whitebg ctermbg=white ctermfg=black guibg=white guifg=black

export def Start(opts: dict<any> = {})
    opts.title = has_key(opts, 'title') ? opts.title : 'Highlight Groups'
    opts.preview_ratio = has_key(opts, 'preview_ratio') ? opts.preview_ratio : 0.7

    # var highlights = execute('hi')->substitute('\v\n\s+', ' ', 'g')->split("\n")
    var highlights = execute('hi')->split("\n")

    var li: list<string> = getcompletion('', 'highlight')

    var _actions = { "\<c-y>": function('TogglePreviewBg') }
    if !emacs_keys
        _actions["\<c-k>"] = () => {
            utils.Warn('Fuzzbox: CTRL-K mapping deprecated, use CTRL-Y')
            function('TogglePreviewBg')()
        }
    endif

    var wids = selector.Start(li, extend(opts, {
        preview_cb: function('Preview'),
        select_cb: function('Select'),
        default_actions: false,
        actions: _actions
    }))

    preview_wid = wids.preview
    preview_mid = 0 # always reset to 0 to avoid clearing invalid match ids

    # set preview buffer's content
    setwinvar(preview_wid, '&number', 0)
    popup_settext(preview_wid, highlights)

    # add highlight to preview buffer, using text properties rather than matches,
    # as Vim checks every match in a window for each line it redraws
    var bufnr = winbufnr(preview_wid)
    var lnum: number
    for line in getbufline(bufnr, 1, '$')
        lnum += 1
        var xxxidx = line->match('xxx')
        if xxxidx == -1
            continue
        endif
        var hlgroup = line->matchstr('\v^\zs\S+')
        prop_type_add(hlgroup, {bufnr: bufnr, highlight: hlgroup})
        prop_add(lnum, xxxidx + 1, {length: 3, type: hlgroup, bufnr: bufnr})
    endfor
enddef
