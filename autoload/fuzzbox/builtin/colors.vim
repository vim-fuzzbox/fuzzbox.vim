vim9script

import autoload '../internal/selector.vim'

var old_color: string
var old_bg: string
var changed: bool

def GetColors(): list<string>
   return uniq(sort(map(
     globpath(&runtimepath, "colors/*.vim", 0, 1),
     'fnamemodify(v:val, ":t:r")'
   )))
enddef

def Change(wid: number, result: string)
    if empty(result)
        return
    endif
    var color = result
    &background = old_bg
    noautocmd execute 'colorscheme ' .. color
enddef

def Select(wid: number, result: string)
    if empty(result)
        return
    endif
    var color = result
    if color =~# 'light$'
        noautocmd &background = 'light'
    endif
    execute 'colorscheme ' .. color
    changed = true
enddef

def Close(wid: number)
    if !changed
        noautocmd &background = old_bg
        execute 'colorscheme ' .. old_color
    endif
enddef

export def Start(opts: dict<any> = {})
    opts.title = has_key(opts, 'title') ? opts.title : 'Color Schemes'
    opts.compact = has_key(opts, 'compact') ? opts.compact : true

    changed = false
    old_color = get(g:, 'colors_name', 'default')
    old_bg = &background
    var colors = GetColors()

    selector.Start(colors, extend(opts, {
        change_cb: function('Change'),
        select_cb: function('Select'),
        close_cb: function('Close'),
        default_actions: false,
        preview: 0,
    }))
enddef
